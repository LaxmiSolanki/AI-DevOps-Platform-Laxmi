
<#
.SYNOPSIS
    Verifies the AI-DevOps Platform Kubernetes deployment.

.DESCRIPTION
    Checks Deployment configuration, Pod readiness,
    runtime image availability, Service endpoints,
    ConfigMap values, DNS and HTTP connectivity.

.EXAMPLE
    .\verify-platform.ps1 -ImageTag ci-18

.EXAMPLE
    .\verify-platform.ps1 -ImageTag ci-18 -CheckLocalAccess
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$')]
    [string]$ImageTag,

    [string]$Context = 'docker-desktop',

    [ValidateRange(1, 10)]
    [int]$ExpectedReplicas = 2,

    [switch]$CheckLocalAccess,

    [ValidateRange(1, 65535)]
    [int]$LocalPort = 5002
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Namespace = 'ai-devops-platform'
$Deployment = 'ai-devops-platform'
$Service = 'ai-devops-platform'
$Selector = 'app.kubernetes.io/name=ai-devops-platform'

$ExpectedImage = "ai-devops-platform:${ImageTag}"

$ServiceDNS = "${Service}.${Namespace}.svc.cluster.local"

$Checks = [ordered]@{}

# --------------------------------------------------
# Helper function: Execute Kubernetes commands safely
# --------------------------------------------------

function Invoke-Kube {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    $Output = & kubectl "--context=$Context" @Arguments

    $ExitCode = $LASTEXITCODE

    if ($ExitCode -ne 0) {
        throw "kubectl failed ($ExitCode): $($Arguments -join ' ')"
    }

    $Output
}

# --------------------------------------------------
# Helper function: Record verification results
# --------------------------------------------------

function Add-Check {
    param(
        [string]$Name,
        [bool]$Passed
    )

    $Checks[$Name] = $Passed

    if ($Passed) {
        Write-Host "PASS: $Name" -ForegroundColor Green
    }
    else {
        Write-Host "FAIL: $Name" -ForegroundColor Red
    }
}

try {
    Write-Host "`n=== AI-DevOps Platform Verification ===" `
        -ForegroundColor Cyan

    Write-Host "Context: $Context"
    Write-Host "Namespace: $Namespace"
    Write-Host "Expected image: $ExpectedImage"
    Write-Host "Expected replicas: $ExpectedReplicas"

    # ----------------------------------------------
    # 1. Validate prerequisites and API readiness
    # ----------------------------------------------

    Get-Command kubectl -ErrorAction Stop | Out-Null

    if ($Context -ne 'docker-desktop') {
        throw 'Unsupported Kubernetes context.'
    }

    $ApiStatus = Invoke-Kube -Arguments @(
        'get', '--raw=/readyz'
    )

    Add-Check 'API readiness' (
        ($ApiStatus -join '').Trim() -eq 'ok'
    )

    # ----------------------------------------------
    # 2. Deployment verification
    # ----------------------------------------------

    $DeployRaw = Invoke-Kube -Arguments @(
        'get', 'deployment', $Deployment,
        '-n', $Namespace, '-o', 'json'
    )

    $Deploy = $DeployRaw |
        Out-String | ConvertFrom-Json

    Add-Check 'Desired replica count' (
        $Deploy.spec.replicas -eq $ExpectedReplicas
    )

    Add-Check 'Available replica count' (
        $Deploy.status.availableReplicas -eq $ExpectedReplicas
    )

    Add-Check 'Updated replica count' (
        $Deploy.status.updatedReplicas -eq $ExpectedReplicas
    )

    Add-Check 'Deployment generation observed' (
        $Deploy.status.observedGeneration -eq
        $Deploy.metadata.generation
    )

    $Container = $Deploy.spec.template.spec.containers[0]

    Add-Check 'Deployment image' (
        $Container.image -eq $ExpectedImage
    )

    Add-Check 'Image pull policy' (
        $Container.imagePullPolicy -eq 'Never'
    )

    Add-Check 'Startup probe configured' (
        $null -ne $Container.PSObject.Properties['startupProbe']
    )

    Add-Check 'Readiness probe configured' (
        $null -ne $Container.PSObject.Properties['readinessProbe']
    )

    Add-Check 'Liveness probe configured' (
        $null -ne $Container.PSObject.Properties['livenessProbe']
    )

    # ----------------------------------------------
    # 3. Application Pod verification
    # ----------------------------------------------

    $PodsRaw = Invoke-Kube -Arguments @(
        'get', 'pods', '-n', $Namespace,
        '-l', $Selector, '-o', 'json'
    )

    $PodData = $PodsRaw |
        Out-String | ConvertFrom-Json

    $Pods = @($PodData.items)

    Add-Check 'Application Pod count' (
        $Pods.Count -eq $ExpectedReplicas
    )

    $ReadyPods = @(
        $Pods | Where-Object {
            $_.status.phase -eq 'Running' -and
            $null -eq $_.metadata.PSObject.Properties[
                'deletionTimestamp'
            ] -and
            $null -ne $_.status.PSObject.Properties[
                'containerStatuses'
            ] -and
            $_.status.containerStatuses[0].ready -eq $true
        }
    )

    Add-Check 'Ready application Pods' (
        $ReadyPods.Count -eq $ExpectedReplicas
    )

    # ----------------------------------------------
    # 4. Service verification
    # ----------------------------------------------

    $ServiceRaw = Invoke-Kube -Arguments @(
        'get', 'service', $Service,
        '-n', $Namespace, '-o', 'json'
    )

    $ServiceData = $ServiceRaw |
        Out-String | ConvertFrom-Json

    $ServiceIP = $ServiceData.spec.clusterIP

    Add-Check 'Service type' (
        $ServiceData.spec.type -eq 'ClusterIP'
    )

    Add-Check 'Service port' (
        $ServiceData.spec.ports[0].port -eq 5000
    )

    # ----------------------------------------------
    # 5. EndpointSlice verification
    # ----------------------------------------------

    $EndpointRaw = Invoke-Kube -Arguments @(
        'get', 'endpointslices',
        '-n', $Namespace,
        '-l', "kubernetes.io/service-name=$Service",
        '-o', 'json'
    )

    $EndpointData = $EndpointRaw |
        Out-String | ConvertFrom-Json

    $ReadyEndpoints = @(
        $EndpointData.items |
            ForEach-Object { $_.endpoints } |
            Where-Object {
                $_.conditions.ready -eq $true
            }
    )

    Add-Check 'Ready Service endpoints' (
        $ReadyEndpoints.Count -eq $ExpectedReplicas
    )

    $ReadyPodUIDs = @(
        $ReadyPods | ForEach-Object {
            $_.metadata.uid
        } | Sort-Object -Unique
    )

    $EndpointPodUIDs = @(
        $ReadyEndpoints | ForEach-Object {
            $_.targetRef.uid
        } | Sort-Object -Unique
    )

    $EndpointsMatch = (
        $ReadyPodUIDs.Count -eq $ExpectedReplicas -and
        $EndpointPodUIDs.Count -eq $ExpectedReplicas -and
        ($ReadyPodUIDs -join ',') -eq
        ($EndpointPodUIDs -join ',')
    )

    Add-Check 'Endpoints match ready Pods' $EndpointsMatch

    # ----------------------------------------------
    # 6. ConfigMap verification
    # ----------------------------------------------

    $ConfigRaw = Invoke-Kube -Arguments @(
        'get', 'configmap', 'platform-config',
        '-n', $Namespace, '-o', 'json'
    )

    $Config = $ConfigRaw |
        Out-String | ConvertFrom-Json

    Add-Check 'ConfigMap APP_ENV' (
        $Config.data.APP_ENV -eq 'development'
    )

    Add-Check 'ConfigMap APP_PORT' (
        $Config.data.APP_PORT -eq '5000'
    )

    # ----------------------------------------------
    # 7. Functional verification of each ready Pod
    # ----------------------------------------------

    $LocalHealthTest = "import urllib.request,json; " +
        "r=urllib.request.urlopen('http://127.0.0.1:5000/health',timeout=5); " +
        "d=json.load(r); " +
        "assert r.status==200 and d['status']=='healthy' and d['environment']=='development'; " +
        "print('PASS')"

    $ServiceHealthTest = "import urllib.request,json; " +
        "r=urllib.request.urlopen('http://${ServiceDNS}:5000/health',timeout=5); " +
        "d=json.load(r); " +
        "assert r.status==200 and d['status']=='healthy' and d['environment']=='development'; " +
        "print('PASS')"

    $DnsTest = "import socket; " +
        "assert socket.gethostbyname('$ServiceDNS')=='$ServiceIP'; " +
        "print('PASS')"

    foreach ($Pod in $ReadyPods) {
        $PodName = $Pod.metadata.name
        $Runtime = $Pod.status.containerStatuses[0]

        Write-Host "`nTesting Pod: $PodName" `
            -ForegroundColor Cyan

        # Verify the requested application image.

        Add-Check "$PodName image" (
            $Pod.spec.containers[0].image -eq $ExpectedImage
        )

        # Verify runtime image identity availability.

        Add-Check "$PodName runtime image ID present" (
            -not [string]::IsNullOrWhiteSpace(
                $Runtime.imageID
            )
        )

        # Verify the individual Pod health endpoint.

        & kubectl "--context=$Context" exec `
            -n $Namespace $PodName -- `
            python -c $LocalHealthTest | Out-Host

        $HealthExit = $LASTEXITCODE

        Add-Check "$PodName local HTTP health" (
            $HealthExit -eq 0
        )

        # Verify internal Kubernetes DNS resolution.

        & kubectl "--context=$Context" exec `
            -n $Namespace $PodName -- `
            python -c $DnsTest | Out-Host

        $DnsExit = $LASTEXITCODE

        Add-Check "$PodName DNS resolution" (
            $DnsExit -eq 0
        )

        # Verify connectivity through the ClusterIP Service.

        & kubectl "--context=$Context" exec `
            -n $Namespace $PodName -- `
            python -c $ServiceHealthTest | Out-Host

        $ServiceExit = $LASTEXITCODE

        Add-Check "$PodName Service connectivity" (
            $ServiceExit -eq 0
        )

        # Verify ConfigMap values inside the container.

        $EnvValues = @(
            Invoke-Kube -Arguments @(
                'exec', '-n', $Namespace,
                $PodName, '--',
                'printenv', 'APP_ENV', 'APP_PORT'
            )
        )

        Add-Check "$PodName environment variables" (
            $EnvValues.Count -eq 2 -and
            $EnvValues[0] -eq 'development' -and
            $EnvValues[1] -eq '5000'
        )
    }

    # ----------------------------------------------
    # 8. Optional Windows host-access verification
    # ----------------------------------------------

    if ($CheckLocalAccess) {
        try {
            $Response = Invoke-RestMethod `
                -Uri "http://127.0.0.1:${LocalPort}/health" `
                -TimeoutSec 10

            Add-Check 'Windows local HTTP access' (
                $Response.status -eq 'healthy' -and
                $Response.environment -eq 'development'
            )
        }
        catch {
            Add-Check 'Windows local HTTP access' $false
        }
    }

    # ----------------------------------------------
    # 9. Consolidated verification results
    # ----------------------------------------------

    $PassedChecks = @(
        $Checks.Values |
            Where-Object { $_ -eq $true }
    ).Count

    $FailedChecks = $Checks.Count - $PassedChecks

    Write-Host "`n=== Verification Summary ===" `
        -ForegroundColor Cyan

    Write-Host "Total checks: $($Checks.Count)"
    Write-Host "Passed checks: $PassedChecks"
    Write-Host "Failed checks: $FailedChecks"

    $VerificationPassed = $FailedChecks -eq 0

    [PSCustomObject]@{
        Context            = $Context
        Namespace          = $Namespace
        Image              = $ExpectedImage
        ServiceIP          = $ServiceIP
        DesiredReplicas    = $Deploy.spec.replicas
        ReadyPods          = $ReadyPods.Count
        ReadyEndpoints     = $ReadyEndpoints.Count
        TotalChecks        = $Checks.Count
        PassedChecks       = $PassedChecks
        FailedChecks       = $FailedChecks
        VerificationPassed = $VerificationPassed
    }

    if (-not $VerificationPassed) {
        throw 'One or more verification checks failed.'
    }

    Write-Host "`nVERIFICATION SUCCESSFUL" `
        -ForegroundColor Green

    exit 0
}
catch {
    [Console]::Error.WriteLine(
        "VERIFICATION FAILED: $($_.Exception.Message)"
    )

    exit 1
}
