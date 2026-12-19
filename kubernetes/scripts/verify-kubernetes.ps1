
#Requires -Version 5.1

<#
.SYNOPSIS
    Verifies the AI-DevOps Platform Kubernetes deployment.

.DESCRIPTION
    Performs independent infrastructure, workload, image,
    configuration, application and networking verification.

    Does not apply, delete, scale or restart resources.
    Does not print Secret values or generate evidence files.
#>

[CmdletBinding()]
param(
    [ValidateSet('docker-desktop')]
    [string]$Context = 'docker-desktop',

    [string]$ImageTag = '',

    [ValidateRange(1, 3)]
    [int]$ExpectedReplicas = 2,

    [ValidateSet('development', 'staging')]
    [string]$ExpectedEnvironment = 'development',

    [ValidateRange(0, 100)]
    [int]$MaxRestartCount = 0,

    [switch]$CheckLocalAccess,

    [ValidateRange(1024, 65535)]
    [int]$LocalPort = 5002
)

$ErrorActionPreference = 'Stop'

$Namespace = 'ai-devops'
$Deployment = 'ai-devops-platform'
$Service = 'ai-devops-platform-service'
$ConfigMap = 'ai-devops-platform-config'
$SecretName = 'ai-devops-platform-secret'

$Selector = 'app.kubernetes.io/name=ai-devops-platform,app.kubernetes.io/component=application'

$ProjectRoot = (
    Resolve-Path (Join-Path $PSScriptRoot '../..')
).Path

$SecretPath = Join-Path $ProjectRoot `
    'kubernetes/overlays/local-runtime/secret.yaml'

$TerraformDirectory = Join-Path $ProjectRoot `
    'infrastructure/terraform'

$Checks = New-Object System.Collections.Generic.List[object]

$Stage = 'Initialization'
$ExitCode = 1
$LocationPushed = $false

$OriginalPath = $env:Path
$OriginalExternalDiff = $env:KUBECTL_EXTERNAL_DIFF


function Write-Stage {
    param([string]$Message)

    Write-Host "`n[INFO] $Message" -ForegroundColor Cyan
}


function Assert-NativeSuccess {
    param(
        [int]$Code,
        [string]$Operation
    )

    if ($Code -ne 0) {
        throw "$Operation failed (exit code $Code)."
    }
}


function Add-VerificationCheck {
    param(
        [string]$Name,
        [bool]$Passed
    )

    $Checks.Add(
        [PSCustomObject]@{
            Check = $Name
            Passed = $Passed
        }
    )

    if ($Passed) {
        Write-Host "[PASS] $Name" -ForegroundColor Green
    }
    else {
        Write-Host "[FAIL] $Name" -ForegroundColor Red
    }
}


function Assert-VerificationCheck {
    param(
        [string]$Name,
        [bool]$Passed
    )

    Add-VerificationCheck -Name $Name -Passed $Passed

    if (-not $Passed) {
        throw "Required verification failed: $Name"
    }
}


function Get-KubernetesJson {
    param(
        [string]$Kind,
        [string]$Name
    )

    if ($Kind -notin @(
        'deployment',
        'replicaset',
        'service',
        'configmap'
    )) {
        throw 'Unsupported resource inspection.'
    }

    $Raw = kubectl --context=$Context get `
        $Kind $Name -n $Namespace -o json

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation "$Kind inspection"

    return ($Raw | Out-String | ConvertFrom-Json)
}


function Test-ProbeDefinition {
    param(
        $Probe,
        [int]$Period,
        [int]$FailureThreshold
    )

    if ($null -eq $Probe) {
        return $false
    }

    return (
        $Probe.httpGet.path -ceq '/health' -and
        [string]$Probe.httpGet.port -ceq 'http' -and
        $Probe.httpGet.scheme -ceq 'HTTP' -and
        [int]$Probe.initialDelaySeconds -eq 0 -and
        $Probe.periodSeconds -eq $Period -and
        $Probe.timeoutSeconds -eq 3 -and
        $Probe.failureThreshold -eq $FailureThreshold -and
        $Probe.successThreshold -eq 1
    )
}


try {

    Push-Location $ProjectRoot
    $LocationPushed = $true

    # -------------------------------------------------------
    # 1. Tools and infrastructure
    # -------------------------------------------------------

    $Stage = 'Infrastructure verification'
    Write-Stage $Stage

    $RequiredTools = @('git', 'docker', 'kubectl')

    if ([string]::IsNullOrWhiteSpace($ImageTag)) {
        $RequiredTools += 'terraform'
    }

    foreach ($Tool in $RequiredTools) {
        $null = Get-Command $Tool `
            -CommandType Application `
            -ErrorAction Stop
    }

    Add-VerificationCheck 'Required tools available' $true

    $CurrentContext = kubectl config current-context

    Assert-NativeSuccess $LASTEXITCODE 'Context inspection'

    Assert-VerificationCheck `
        'Correct Kubernetes context' `
        ($CurrentContext -ceq $Context)

    $DockerContext = docker context show

    Assert-NativeSuccess $LASTEXITCODE 'Docker context inspection'

    $DockerOS = docker info --format '{{.OSType}}'

    Assert-NativeSuccess $LASTEXITCODE 'Docker connectivity'

    Assert-VerificationCheck `
        'Correct Docker Linux environment' `
        ($DockerContext -ceq 'desktop-linux' -and
         $DockerOS -ceq 'linux')

    $NodeRaw = kubectl --context=$Context get nodes -o json

    Assert-NativeSuccess $LASTEXITCODE 'Node inspection'

    $Nodes = $NodeRaw | Out-String | ConvertFrom-Json

    Assert-VerificationCheck `
        'Single-node cluster available' `
        (@($Nodes.items).Count -eq 1)

    $Node = $Nodes.items[0]

    $NodeHealthy = $true

    foreach ($ConditionName in @(
        'Ready',
        'MemoryPressure',
        'DiskPressure',
        'PIDPressure'
    )) {

        $ExpectedStatus = 'False'

        if ($ConditionName -eq 'Ready') {
            $ExpectedStatus = 'True'
        }

        $Matches = @(
            $Node.status.conditions |
                Where-Object {
                    $_.type -eq $ConditionName -and
                    $_.status -eq $ExpectedStatus
                }
        )

        if ($Matches.Count -ne 1) {
            $NodeHealthy = $false
        }
    }

    Assert-VerificationCheck 'Node healthy' $NodeHealthy

    Assert-VerificationCheck `
        'Expected Docker container runtime' `
        ($Node.status.nodeInfo.containerRuntimeVersion `
            -like 'docker://*')

    $NamespacePhase = kubectl --context=$Context `
        get namespace $Namespace `
        -o 'jsonpath={.status.phase}'

    Assert-NativeSuccess $LASTEXITCODE 'Namespace inspection'

    Assert-VerificationCheck `
        'Application namespace active' `
        ($NamespacePhase -ceq 'Active')


    # -------------------------------------------------------
    # 2. Expected image resolution
    # -------------------------------------------------------

    $Stage = 'Image verification'
    Write-Stage $Stage

    $TerraformImageID = $null
    $ImageSource = 'Explicit local image'

    if ([string]::IsNullOrWhiteSpace($ImageTag)) {

        $TerraformArgument = "-chdir=$TerraformDirectory"

        $ImageTag = terraform $TerraformArgument `
            output -raw application_image

        Assert-NativeSuccess `
            $LASTEXITCODE 'Terraform image resolution'

        $TerraformImageID = terraform $TerraformArgument `
            output -raw application_image_id

        Assert-NativeSuccess `
            $LASTEXITCODE 'Terraform image ID resolution'

        $ImageSource = 'Terraform'
    }

    Assert-VerificationCheck `
        'Valid application image reference' `
        ($ImageTag -cmatch `
            '^ai-devops-platform:[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$' -and
         $ImageTag -cne 'ai-devops-platform:unconfigured')

    $ExpectedImageID = docker image inspect `
        $ImageTag --format '{{.Id}}'

    Assert-NativeSuccess $LASTEXITCODE 'Local image inspection'

    $ImagePlatform = docker image inspect `
        $ImageTag --format '{{.Os}}/{{.Architecture}}'

    Assert-NativeSuccess $LASTEXITCODE 'Image platform inspection'

    Assert-VerificationCheck `
        'Local image identity and platform valid' `
        ($ExpectedImageID -cmatch '^sha256:[a-f0-9]{64}$' -and
         $ImagePlatform -ceq 'linux/amd64' -and
         ($ImageSource -ne 'Terraform' -or
          $ExpectedImageID -ceq $TerraformImageID))

    Write-Host "Image source: $ImageSource"
    Write-Host "Expected image: $ImageTag"
    Write-Host "Expected image ID: $ExpectedImageID"


    # -------------------------------------------------------
    # 3. Deployment verification
    # -------------------------------------------------------

    $Stage = 'Deployment verification'
    Write-Stage $Stage

    $D = Get-KubernetesJson `
        -Kind deployment -Name $Deployment

    Assert-VerificationCheck `
        'Deployment replica state correct' `
        ($D.spec.replicas -eq $ExpectedReplicas -and
         $D.status.replicas -eq $ExpectedReplicas -and
         $D.status.updatedReplicas -eq $ExpectedReplicas -and
         $D.status.readyReplicas -eq $ExpectedReplicas -and
         $D.status.availableReplicas -eq $ExpectedReplicas -and
         $D.metadata.generation -eq $D.status.observedGeneration)

    $AvailableCondition = @(
        $D.status.conditions |
            Where-Object {
                $_.type -eq 'Available' -and
                $_.status -eq 'True'
            }
    )

    Assert-VerificationCheck `
        'Deployment available' `
        ($AvailableCondition.Count -eq 1)

    Assert-VerificationCheck `
        'RollingUpdate strategy correct' `
        ($D.spec.strategy.type -ceq 'RollingUpdate' -and
         [string]$D.spec.strategy.rollingUpdate.maxSurge -eq '1' -and
         [string]$D.spec.strategy.rollingUpdate.maxUnavailable -eq '0')

    $Containers = @(
        $D.spec.template.spec.containers |
            Where-Object { $_.name -eq 'application' }
    )

    Assert-VerificationCheck `
        'Application container definition exists' `
        ($Containers.Count -eq 1)

    $Container = $Containers[0]

    Assert-VerificationCheck `
        'Deployment image configuration correct' `
        ($Container.image -ceq $ImageTag -and
         $Container.imagePullPolicy -ceq 'Never')

    Assert-VerificationCheck `
        'Service account token mounting disabled' `
        ($D.spec.template.spec.automountServiceAccountToken -eq $false)

    # Common container security verification

    $SecurityContext = $Container.securityContext

    Assert-VerificationCheck `
        'Container privilege escalation disabled' `
        ($null -ne $SecurityContext -and
         $SecurityContext.allowPrivilegeEscalation -eq $false)

    Assert-VerificationCheck `
        'All Linux capabilities dropped' `
        ($null -ne $SecurityContext -and
         $null -ne $SecurityContext.capabilities -and
         @($SecurityContext.capabilities.drop) -ccontains 'ALL')

    $NoAdditionalCapabilities = $false

    if ($SecurityContext -is [PSCustomObject]) {

        $CapabilitiesProperty = (
            $SecurityContext.PSObject.Properties['capabilities']
        )

        if (
            $null -ne $CapabilitiesProperty -and
            $CapabilitiesProperty.Value -is [PSCustomObject]
        ) {

            $Capabilities = $CapabilitiesProperty.Value

            $AddProperty = (
                $Capabilities.PSObject.Properties['add']
            )

            if ($null -eq $AddProperty) {

                $NoAdditionalCapabilities = $true
            }
            elseif ($null -eq $AddProperty.Value) {

                $NoAdditionalCapabilities = $true
            }
            elseif ($AddProperty.Value -is [System.Array]) {

                $NoAdditionalCapabilities = (
                    $AddProperty.Value.Count -eq 0
                )
            }
        }
    }

    Assert-VerificationCheck `
        'No additional Linux capabilities granted' `
        $NoAdditionalCapabilities

    Assert-VerificationCheck `
        'RuntimeDefault seccomp profile configured' `
        ($null -ne $SecurityContext -and
         $null -ne $SecurityContext.seccompProfile -and
         $SecurityContext.seccompProfile.type -ceq 'RuntimeDefault')

    Assert-VerificationCheck `
        'Startup probe definition correct' `
        (Test-ProbeDefinition $Container.startupProbe 5 12)

    Assert-VerificationCheck `
        'Readiness probe definition correct' `
        (Test-ProbeDefinition $Container.readinessProbe 5 3)

    Assert-VerificationCheck `
        'Liveness probe definition correct' `
        (Test-ProbeDefinition $Container.livenessProbe 10 3)

    Assert-VerificationCheck `
        'Resource requests and limits correct' `
        ($Container.resources.requests.cpu -ceq '100m' -and
         $Container.resources.requests.memory -ceq '64Mi' -and
         $Container.resources.limits.cpu -ceq '250m' -and
         $Container.resources.limits.memory -ceq '128Mi')


    # -------------------------------------------------------
    # 4. Configuration and Secret verification
    # -------------------------------------------------------

    $Stage = 'Sensitive configuration verification'
    Write-Stage $Stage

    $CM = Get-KubernetesJson `
        -Kind configmap -Name $ConfigMap

    Assert-VerificationCheck `
        'ConfigMap values correct' `
        ($CM.data.APP_ENV -ceq $ExpectedEnvironment -and
         [string]$CM.data.APP_PORT -ceq '5000')

    $ConfigMapReferences = @(
        $Container.envFrom |
            Where-Object {
                $_.configMapRef.name -ceq $ConfigMap -and
                $_.configMapRef.optional -ne $true
            }
    )

    Assert-VerificationCheck `
        'ConfigMap reference correct' `
        ($ConfigMapReferences.Count -eq 1)

    $SecretReferences = @(
        $Container.env |
            Where-Object {
                $_.name -ceq 'APP_SECRET_KEY' -and
                $_.valueFrom.secretKeyRef.name -ceq $SecretName -and
                $_.valueFrom.secretKeyRef.key -ceq 'APP_SECRET_KEY' -and
                $_.valueFrom.secretKeyRef.optional -ne $true
            }
    )

    Assert-VerificationCheck `
        'Secret reference correct' `
        ($SecretReferences.Count -eq 1)

    git check-ignore -q -- `
        'kubernetes/overlays/local-runtime/secret.yaml'

    $SecretIgnored = ($LASTEXITCODE -eq 0)

    $TrackedSecret = @(
        git ls-files -- `
            'kubernetes/overlays/local-runtime/secret.yaml'
    )

    Assert-NativeSuccess $LASTEXITCODE 'Secret Git inspection'

    Assert-VerificationCheck `
        'Local Secret protected from Git tracking' `
        ($SecretIgnored -and $TrackedSecret.Count -eq 0)

    Assert-VerificationCheck `
        'Local Secret file exists' `
        (Test-Path -LiteralPath $SecretPath -PathType Leaf)

    $SecretText = [System.IO.File]::ReadAllText($SecretPath)

    $SecretMatch = [regex]::Match(
        $SecretText,
        '(?m)^[ \t]*APP_SECRET_KEY:[ \t]*"([A-Za-z0-9+/]{43}=)"[ \t]*\r?$'
    )

    Assert-VerificationCheck `
        'Local Secret format valid' `
        $SecretMatch.Success

    $SecretValue = $SecretMatch.Groups[1].Value

    $DecodedBytes = [Convert]::FromBase64String($SecretValue)

    try {
        Assert-VerificationCheck `
            'Local Secret decoded length correct' `
            ($DecodedBytes.Length -eq 32)
    }
    finally {
        [Array]::Clear($DecodedBytes, 0, $DecodedBytes.Length)
    }

    $SecretType = kubectl --context=$Context `
        get secret $SecretName -n $Namespace `
        -o 'jsonpath={.type}' 2>$null

    Assert-NativeSuccess $LASTEXITCODE 'Secret type inspection'

    Assert-VerificationCheck `
        'Cluster Secret type correct' `
        ($SecretType -ceq 'Opaque')

    $ClusterEncoded = kubectl --context=$Context `
        get secret $SecretName -n $Namespace `
        -o 'jsonpath={.data.APP_SECRET_KEY}' 2>$null

    Assert-NativeSuccess $LASTEXITCODE 'Secret value inspection'

    $SecretBytes = [System.Text.Encoding]::UTF8.GetBytes(
        $SecretValue
    )

    try {
        $LocalEncoded = [Convert]::ToBase64String($SecretBytes)

        Assert-VerificationCheck `
            'Local and cluster Secret consistency' `
            ($LocalEncoded -ceq $ClusterEncoded)
    }
    finally {
        [Array]::Clear($SecretBytes, 0, $SecretBytes.Length)
    }


    # -------------------------------------------------------
    # 5. Pod and runtime image verification
    # -------------------------------------------------------

    $Stage = 'Pod verification'
    Write-Stage $Stage

    $PodRaw = kubectl --context=$Context get pods `
        -n $Namespace -l $Selector -o json

    Assert-NativeSuccess $LASTEXITCODE 'Pod inspection'

    $PodList = $PodRaw | Out-String | ConvertFrom-Json

    $Pods = @(
        $PodList.items |
            Where-Object {
                -not $_.metadata.deletionTimestamp
            }
    )

    Assert-VerificationCheck `
        'Expected Pod count without terminating Pods' `
        ($Pods.Count -eq $ExpectedReplicas -and
         @($PodList.items).Count -eq $ExpectedReplicas)

    foreach ($Pod in $Pods) {

        $PodName = $Pod.metadata.name

        $ReadyCondition = @(
            $Pod.status.conditions |
                Where-Object {
                    $_.type -eq 'Ready' -and
                    $_.status -eq 'True'
                }
        )

        $Statuses = @(
            $Pod.status.containerStatuses |
                Where-Object { $_.name -eq 'application' }
        )

        Assert-VerificationCheck `
            "$PodName container status available" `
            ($Statuses.Count -eq 1)

        $Status = $Statuses[0]

        Assert-VerificationCheck `
            "$PodName running and ready" `
            ($Pod.status.phase -eq 'Running' -and
             $ReadyCondition.Count -eq 1 -and
             $Status.started -eq $true -and
             $Status.ready -eq $true -and
             $null -ne $Status.state.running)

        Assert-VerificationCheck `
            "$PodName restart count acceptable" `
            ($Status.restartCount -le $MaxRestartCount)

        $Owner = @(
            $Pod.metadata.ownerReferences |
                Where-Object {
                    $_.kind -eq 'ReplicaSet' -and
                    $_.controller -eq $true
                }
        )

        Assert-VerificationCheck `
            "$PodName ReplicaSet ownership valid" `
            ($Owner.Count -eq 1)

        $RS = Get-KubernetesJson `
            -Kind replicaset -Name $Owner[0].name

        $DeploymentOwner = @(
            $RS.metadata.ownerReferences |
                Where-Object {
                    $_.kind -eq 'Deployment' -and
                    $_.controller -eq $true -and
                    $_.uid -ceq $D.metadata.uid
                }
        )

        Assert-VerificationCheck `
            "$PodName Deployment ownership valid" `
            ($RS.metadata.uid -ceq $Owner[0].uid -and
             $DeploymentOwner.Count -eq 1)

        Assert-VerificationCheck `
            "$PodName Docker container identity valid" `
            ($Status.containerID -cmatch '^docker://[a-f0-9]{64}$')

        $ContainerID = $Status.containerID -replace '^docker://', ''

        $ActualImageID = docker inspect `
            --type container `
            $ContainerID --format '{{.Image}}'

        Assert-NativeSuccess `
            $LASTEXITCODE 'Runtime image inspection'

        Assert-VerificationCheck `
            "$PodName exact runtime image match" `
            ($ActualImageID -ceq $ExpectedImageID -and
             $Status.image -ceq $ImageTag)
    }


    # -------------------------------------------------------
    # 6. Application HTTP and environment verification
    # -------------------------------------------------------

    $Stage = 'Application verification'
    Write-Stage $Stage

    $ApplicationTest = @'
import os
import sys
import json
import base64
import urllib.request

expected_environment = sys.argv[1]
checks = {}

try:
    with urllib.request.urlopen(
        "http://127.0.0.1:5000/", timeout=5
    ) as response:
        checks["RootHTTP200"] = response.status == 200
        checks["RootBodyCorrect"] = (
            response.read().decode().strip()
            == "AI DevOps Platform is running"
        )

    with urllib.request.urlopen(
        "http://127.0.0.1:5000/health", timeout=5
    ) as response:
        checks["HealthHTTP200"] = response.status == 200
        health = json.loads(response.read())

    checks["ApplicationHealthy"] = (
        health.get("status") == "healthy"
    )
    checks["HealthEnvironmentCorrect"] = (
        health.get("environment") == expected_environment
    )
    checks["ConfigMapEnvironmentCorrect"] = (
        os.environ.get("APP_ENV") == expected_environment
    )
    checks["ConfigMapPortCorrect"] = (
        os.environ.get("APP_PORT") == "5000"
    )

    secret = os.environ.get("APP_SECRET_KEY", "")
    checks["SecretPresent"] = bool(secret)

    try:
        checks["SecretFormatValid"] = (
            len(secret) == 44
            and len(base64.b64decode(secret, validate=True)) == 32
        )
    except Exception:
        checks["SecretFormatValid"] = False

except Exception:
    checks["ApplicationRequestCompleted"] = False

print(json.dumps(checks))
'@

    foreach ($Pod in $Pods) {

        $PodName = $Pod.metadata.name

        $ApplicationRaw = $ApplicationTest |
            kubectl --context=$Context exec -i `
                $PodName -n $Namespace `
                -c application -- `
                python - $ExpectedEnvironment

        Assert-NativeSuccess `
            $LASTEXITCODE 'Application HTTP verification'

        $ApplicationResult = $ApplicationRaw |
            Out-String |
            ConvertFrom-Json

        $ApplicationProperties = @(
            $ApplicationResult.PSObject.Properties
        )

        Assert-VerificationCheck `
            "$PodName application checks complete" `
            ($ApplicationProperties.Count -eq 9)

        foreach ($Property in $ApplicationProperties) {

            Add-VerificationCheck `
                "$PodName $($Property.Name)" `
                ($Property.Value -eq $true)
        }

        # Compare the running Pod's credential with the
        # cluster credential internally, without displaying it.

        $Stage = 'Sensitive runtime Secret verification'

        $RuntimeSecretTest = @'
import os
import base64

value = os.environ.get("APP_SECRET_KEY", "")
print(base64.b64encode(value.encode()).decode())
'@

        $RuntimeEncoded = $RuntimeSecretTest |
            kubectl --context=$Context exec -i `
                $PodName -n $Namespace `
                -c application -- python - 2>$null

        Assert-NativeSuccess `
            $LASTEXITCODE 'Runtime Secret consistency inspection'

        Assert-VerificationCheck `
            "$PodName runtime Secret consistency" `
            ($RuntimeEncoded -ceq $ClusterEncoded)

        Remove-Variable RuntimeEncoded `
            -ErrorAction SilentlyContinue

        $Stage = 'Application verification'
    }


    # -------------------------------------------------------
    # 7. Service and EndpointSlice verification
    # -------------------------------------------------------

    $Stage = 'Service verification'
    Write-Stage $Stage

    $S = Get-KubernetesJson `
        -Kind service -Name $Service

    Assert-VerificationCheck `
        'ClusterIP Service configuration correct' `
        ($S.spec.type -ceq 'ClusterIP' -and
         -not [string]::IsNullOrWhiteSpace($S.spec.clusterIP) -and
         $S.spec.clusterIP -cne 'None' -and
         $S.spec.selector.'app.kubernetes.io/name' -ceq $Deployment -and
         $S.spec.selector.'app.kubernetes.io/component' -ceq 'application' -and
         @($S.spec.selector.PSObject.Properties).Count -eq 2)

    $ServicePorts = @(
        $S.spec.ports |
            Where-Object {
                $_.name -ceq 'http' -and
                $_.protocol -ceq 'TCP' -and
                $_.port -eq 5000 -and
                [string]$_.targetPort -ceq 'http'
            }
    )

    Assert-VerificationCheck `
        'Service port mapping correct' `
        ($ServicePorts.Count -eq 1 -and
         @($S.spec.ports).Count -eq 1)

    $EndpointRaw = kubectl --context=$Context `
        get endpointslices -n $Namespace `
        -l "kubernetes.io/service-name=$Service" `
        -o json

    Assert-NativeSuccess `
        $LASTEXITCODE 'EndpointSlice inspection'

    $Slices = $EndpointRaw | Out-String | ConvertFrom-Json

    $EndpointRows = @(
        foreach ($Slice in $Slices.items) {

            $ServiceOwner = @(
                $Slice.metadata.ownerReferences |
                    Where-Object {
                        $_.kind -eq 'Service' -and
                        $_.uid -ceq $S.metadata.uid
                    }
            )

            $ValidPort = @(
                $Slice.ports |
                    Where-Object {
                        $_.name -ceq 'http' -and
                        $_.protocol -ceq 'TCP' -and
                        $_.port -eq 5000
                    }
            )

            foreach ($Endpoint in $Slice.endpoints) {

                [PSCustomObject]@{
                    Address = [string]$Endpoint.addresses[0]
                    TargetUID = $Endpoint.targetRef.uid
                    TargetKind = $Endpoint.targetRef.kind
                    Ready = $Endpoint.conditions.ready
                    Serving = $Endpoint.conditions.serving
                    Terminating = $Endpoint.conditions.terminating
                    OwnerValid = ($ServiceOwner.Count -eq 1)
                    PortValid = ($ValidPort.Count -eq 1)
                }
            }
        }
    )

    Assert-VerificationCheck `
        'Expected Service endpoint count' `
        ($EndpointRows.Count -eq $ExpectedReplicas)

    foreach ($Pod in $Pods) {

        $MatchingEndpoints = @(
            $EndpointRows |
                Where-Object {
                    $_.TargetUID -ceq $Pod.metadata.uid -and
                    $_.TargetKind -ceq 'Pod' -and
                    $_.Address -ceq $Pod.status.podIP -and
                    $_.Ready -eq $true -and
                    $_.Serving -eq $true -and
                    $_.Terminating -ne $true -and
                    $_.OwnerValid -eq $true -and
                    $_.PortValid -eq $true
                }
        )

        Assert-VerificationCheck `
            "$($Pod.metadata.name) Service endpoint valid" `
            ($MatchingEndpoints.Count -eq 1)
    }


    # -------------------------------------------------------
    # 8. In-cluster DNS and HTTP verification
    # -------------------------------------------------------

    $Stage = 'Network verification'
    Write-Stage $Stage

    $ServiceFQDN = "$Service.$Namespace.svc.cluster.local"

    $NetworkTest = @'
import sys
import json
import socket
import urllib.request

host = sys.argv[1]
expected_ip = sys.argv[2]
expected_environment = sys.argv[3]

checks = {}

try:
    resolved_ip = socket.gethostbyname(host)
    checks["DNSResolved"] = bool(resolved_ip)
    checks["ClusterIPMatches"] = resolved_ip == expected_ip

    url = "http://" + host + ":5000/health"

    with urllib.request.urlopen(url, timeout=5) as response:
        checks["ServiceHTTP200"] = response.status == 200
        health = json.loads(response.read())

    checks["ServiceHealthy"] = health.get("status") == "healthy"
    checks["EnvironmentCorrect"] = (
        health.get("environment") == expected_environment
    )

except Exception:
    checks["NetworkRequestCompleted"] = False

print(json.dumps(checks))
'@

    $NetworkRaw = $NetworkTest |
        kubectl --context=$Context exec -i `
            $Pods[0].metadata.name `
            -n $Namespace -c application -- `
            python - $ServiceFQDN `
            $S.spec.clusterIP $ExpectedEnvironment

    Assert-NativeSuccess `
        $LASTEXITCODE 'Service network verification'

    $NetworkResult = $NetworkRaw |
        Out-String |
        ConvertFrom-Json

    $NetworkProperties = @(
        $NetworkResult.PSObject.Properties
    )

    Assert-VerificationCheck `
        'Service network checks complete' `
        ($NetworkProperties.Count -eq 5)

    foreach ($Property in $NetworkProperties) {

        Add-VerificationCheck `
            $Property.Name `
            ($Property.Value -eq $true)
    }


    # -------------------------------------------------------
    # 9. Public configuration drift verification
    # -------------------------------------------------------

    $Stage = 'Public configuration drift verification'
    Write-Stage $Stage

    $DiffCommand = Get-Command diff.exe `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if (-not $DiffCommand) {

        $GitCommand = Get-Command git `
            -CommandType Application `
            -ErrorAction Stop

        $GitRoot = Split-Path (
            Split-Path $GitCommand.Source -Parent
        ) -Parent

        $GitDiffDirectory = Join-Path $GitRoot 'usr/bin'

        if (Test-Path "$GitDiffDirectory/diff.exe") {
            $env:Path = "$env:Path;$GitDiffDirectory"
        }
    }

    $null = Get-Command diff.exe `
        -CommandType Application `
        -ErrorAction Stop

    # Use the standard kubectl diff implementation.
    Remove-Item Env:KUBECTL_EXTERNAL_DIFF `
        -ErrorAction SilentlyContinue

    $PublicRaw = kubectl kustomize kubernetes/overlays/local

    Assert-NativeSuccess `
        $LASTEXITCODE 'Public manifest rendering'

    $PublicText = $PublicRaw | Out-String

    Assert-VerificationCheck `
        'Public manifests exclude Secret resources' `
        ($PublicText -notmatch '(?m)^\s*kind:\s*Secret\s*$')

    $PublicText = $PublicText.Replace(
        'ai-devops-platform:unconfigured',
        $ImageTag
    )

    $EscapedImage = [regex]::Escape($ImageTag)

    Assert-VerificationCheck `
        'Rendered public image correct' `
        ($PublicText -cnotmatch 'ai-devops-platform:unconfigured' -and
         $PublicText -cmatch "(?m)^[ \t]*(?:-[ \t]+)?image:[ \t]*$EscapedImage[ \t]*\r?$")

    # Compare against the committed baseline configuration.
    # A manually scaled or modified environment can be healthy
    # while still differing from this desired baseline.

    $PublicText |
        kubectl --context=$Context diff -f - |
        Out-Null

    $DiffExit = $LASTEXITCODE

    if ($DiffExit -gt 1 -or $DiffExit -lt 0) {
        throw "Public configuration diff failed: $DiffExit"
    }

    Add-VerificationCheck `
        'No public configuration drift' `
        ($DiffExit -eq 0)

    # -------------------------------------------------------
    # 10. Optional host-side application verification
    # -------------------------------------------------------

    if ($CheckLocalAccess) {

        $Stage = 'Host-side application verification'
        Write-Stage $Stage

        $LocalBaseUrl = "http://127.0.0.1:$LocalPort"

        Write-Host "Local application URL: $LocalBaseUrl"

        $RootResponse = $null
        $HealthResponse = $null
        $HealthData = $null

        try {

            $RootResponse = Invoke-WebRequest `
                -Uri "$LocalBaseUrl/" `
                -Method Get `
                -UseBasicParsing `
                -TimeoutSec 10 `
                -ErrorAction Stop

        }
        catch {

            Write-Host 'Host root endpoint request failed.' `
                -ForegroundColor Yellow

        }

        try {

            $HealthResponse = Invoke-WebRequest `
                -Uri "$LocalBaseUrl/health" `
                -Method Get `
                -UseBasicParsing `
                -TimeoutSec 10 `
                -ErrorAction Stop

            $HealthData = $HealthResponse.Content |
                ConvertFrom-Json -ErrorAction Stop

        }
        catch {

            Write-Host 'Host health endpoint request or JSON parsing failed.' `
                -ForegroundColor Yellow

        }

        Add-VerificationCheck `
            'Host root endpoint HTTP 200' `
            ($null -ne $RootResponse -and
             [int]$RootResponse.StatusCode -eq 200)

        Add-VerificationCheck `
            'Host root response body correct' `
            ($null -ne $RootResponse -and
             ([string]$RootResponse.Content).Trim() -ceq
             'AI DevOps Platform is running')

        Add-VerificationCheck `
            'Host health endpoint HTTP 200' `
            ($null -ne $HealthResponse -and
             [int]$HealthResponse.StatusCode -eq 200)

        $HostHealthStatusCorrect = $false
        $HostEnvironmentCorrect = $false

        if ($HealthData -is [PSCustomObject]) {

            $StatusProperty = (
                $HealthData.PSObject.Properties['status']
            )

            $EnvironmentProperty = (
                $HealthData.PSObject.Properties['environment']
            )

            if (
                $null -ne $StatusProperty -and
                $StatusProperty.Value -is [string]
            ) {
                $HostHealthStatusCorrect = (
                    $StatusProperty.Value -ceq 'healthy'
                )
            }

            if (
                $null -ne $EnvironmentProperty -and
                $EnvironmentProperty.Value -is [string]
            ) {
                $HostEnvironmentCorrect = (
                    $EnvironmentProperty.Value -ceq
                        $ExpectedEnvironment
                )
            }
        }

        Add-VerificationCheck `
            'Host application health status correct' `
            $HostHealthStatusCorrect

        Add-VerificationCheck `
            'Host application environment correct' `
            $HostEnvironmentCorrect

    }
    else {

        Write-Host "`nHost-side verification skipped."
        Write-Host 'Use -CheckLocalAccess to enable it.'

    }

    # -------------------------------------------------------
    # 11. Determine final verification result
    # -------------------------------------------------------

    $FailedChecks = @(
        $Checks |
            Where-Object { -not $_.Passed }
    )

    if ($Checks.Count -gt 0 -and $FailedChecks.Count -eq 0) {
        $ExitCode = 0
    }
    else {
        $ExitCode = 1
    }
}
catch {

    Write-Host "`nVerification stopped at: $Stage" `
        -ForegroundColor Red

    if ($Stage -match 'Sensitive') {
        Write-Host 'Sensitive error details suppressed.'
    }
    else {
        Write-Host $_.Exception.Message
    }

    $ExitCode = 1
}
finally {

    Remove-Variable `
        -Name SecretText,
              SecretMatch,
              SecretValue,
              DecodedBytes,
              SecretBytes,
              LocalEncoded,
              ClusterEncoded,
              RuntimeEncoded `
        -ErrorAction SilentlyContinue

    $env:Path = $OriginalPath

    if ($null -eq $OriginalExternalDiff) {

        Remove-Item Env:KUBECTL_EXTERNAL_DIFF `
            -ErrorAction SilentlyContinue
    }
    else {
        $env:KUBECTL_EXTERNAL_DIFF = $OriginalExternalDiff
    }

    if ($LocationPushed) {
        Pop-Location
    }
}

$PassedCount = @(
    $Checks | Where-Object { $_.Passed }
).Count

$FailedCount = @(
    $Checks | Where-Object { -not $_.Passed }
).Count

Write-Host "`n========== VERIFICATION SUMMARY =========="

Write-Host "Checks executed: $($Checks.Count)"
Write-Host "Passed checks: $PassedCount"
Write-Host "Failed checks: $FailedCount"

if ($ExitCode -eq 0) {
    Write-Host 'VERIFICATION: PASSED' -ForegroundColor Green
}
else {
    Write-Host 'VERIFICATION: FAILED' -ForegroundColor Red
}

Write-Host "Exit code: $ExitCode"

exit $ExitCode
