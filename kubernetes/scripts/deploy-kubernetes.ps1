
#Requires -Version 5.1

<#
.SYNOPSIS
    Deploys the AI-DevOps Platform to local Kubernetes.

.DESCRIPTION
    Resolves a verified local Docker image, validates Kubernetes
    manifests, preserves existing credentials, applies public
    resources and waits for Deployment rollout completion.

    No evidence files are generated automatically.
#>

[CmdletBinding()]
param(
    [ValidateSet('docker-desktop')]
    [string]$Context = 'docker-desktop',

    [string]$ImageTag = '',

    [ValidateRange(30, 900)]
    [int]$TimeoutSeconds = 240,

    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'

$Namespace = 'ai-devops'
$Deployment = 'ai-devops-platform'
$SecretName = 'ai-devops-platform-secret'

$ProjectRoot = (
    Resolve-Path (Join-Path $PSScriptRoot '../..')
).Path

$RuntimeRelative = 'kubernetes/overlays/local-runtime'

$RuntimeOverlay = Join-Path $ProjectRoot $RuntimeRelative

$SecretPath = Join-Path $RuntimeOverlay 'secret.yaml'

$RuntimeKustomization = Join-Path `
    $RuntimeOverlay 'kustomization.yaml'

$SecretExample = Join-Path `
    $ProjectRoot 'kubernetes/examples/secret.example.yaml'

$TerraformDirectory = Join-Path `
    $ProjectRoot 'infrastructure/terraform'

$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$Stage = 'Initialization'
$LocationPushed = $false
$ExitCode = 1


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


function Assert-LocalPathProtected {
    param([string]$RelativePath)

    git check-ignore -q -- $RelativePath

    if ($LASTEXITCODE -ne 0) {
        throw "Local path is not Git-ignored: $RelativePath"
    }

    $Tracked = @(git ls-files -- $RelativePath)

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Git tracking inspection'

    if ($Tracked.Count -ne 0) {
        throw "Protected local path is tracked: $RelativePath"
    }
}


function New-SecureSecretValue {

    $Bytes = New-Object byte[] 32

    $Generator = [System.Security.Cryptography.RandomNumberGenerator]::Create()

    try {
        $Generator.GetBytes($Bytes)

        return [Convert]::ToBase64String($Bytes)
    }
    finally {
        [Array]::Clear($Bytes, 0, $Bytes.Length)
        $Generator.Dispose()
    }
}


function Assert-SecretFormat {
    param([string]$Value)

    if ($Value -cnotmatch '^[A-Za-z0-9+/]{43}=$') {
        throw 'Secret format validation failed.'
    }

    $Decoded = $null

    try {
        $Decoded = [Convert]::FromBase64String($Value)

        if ($Decoded.Length -ne 32) {
            throw 'Secret length validation failed.'
        }
    }
    finally {
        if ($null -ne $Decoded) {
            [Array]::Clear($Decoded, 0, $Decoded.Length)
        }
    }
}


try {

    Push-Location $ProjectRoot
    $LocationPushed = $true

    # -------------------------------------------------------
    # 1. Tool and context validation
    # -------------------------------------------------------

    $Stage = 'Prerequisite validation'
    Write-Stage $Stage

    $RequiredTools = @('git', 'docker', 'kubectl')

    if ([string]::IsNullOrWhiteSpace($ImageTag)) {
        $RequiredTools += 'terraform'
    }

    foreach ($Tool in $RequiredTools) {

        $null = Get-Command `
            $Tool `
            -CommandType Application `
            -ErrorAction Stop
    }

    $CurrentContext = kubectl config current-context

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Context inspection'

    if ($CurrentContext -cne $Context) {
        throw 'Active Kubernetes context does not match the requested context.'
    }

    $DockerContext = docker context show

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Docker context inspection'

    if ($DockerContext -cne 'desktop-linux') {
        throw 'Expected the Docker Desktop Linux context.'
    }

    $DockerOS = docker info --format '{{.OSType}}'

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Docker connectivity'

    if ($DockerOS -cne 'linux') {
        throw 'Docker must use Linux containers.'
    }

    $NodesRaw = kubectl --context=$Context get nodes -o json

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Kubernetes node inspection'

    $Nodes = $NodesRaw | Out-String | ConvertFrom-Json

    if (@($Nodes.items).Count -ne 1) {
        throw 'This script requires the local single-node cluster.'
    }

    foreach ($Node in $Nodes.items) {

        $ReadyCondition = @(
            $Node.status.conditions |
                Where-Object {
                    $_.type -eq 'Ready' -and
                    $_.status -eq 'True'
                }
        )

        if ($ReadyCondition.Count -ne 1) {
            throw 'Kubernetes node is not Ready.'
        }

        foreach ($Pressure in @(
            'MemoryPressure',
            'DiskPressure',
            'PIDPressure'
        )) {

            $HealthyCondition = @(
                $Node.status.conditions |
                    Where-Object {
                        $_.type -eq $Pressure -and
                        $_.status -eq 'False'
                    }
            )

            if ($HealthyCondition.Count -ne 1) {
                throw "Node condition is unhealthy: $Pressure"
            }
        }

        if ($Node.status.nodeInfo.containerRuntimeVersion `
            -notlike 'docker://*') {

            throw 'Expected the verified Docker container runtime.'
        }
    }

    Write-Host '[PASS] Tools, context and node health'


    # -------------------------------------------------------
    # 2. Common files and Git protection
    # -------------------------------------------------------

    $Stage = 'Source file validation'
    Write-Stage $Stage

    $RequiredFiles = @(
        'kubernetes/base/namespace.yaml',
        'kubernetes/base/configmap.yaml',
        'kubernetes/base/deployment.yaml',
        'kubernetes/base/service.yaml',
        'kubernetes/base/kustomization.yaml',
        'kubernetes/overlays/local/kustomization.yaml',
        'kubernetes/examples/secret.example.yaml'
    )

    foreach ($File in $RequiredFiles) {

        if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
            throw "Required source file missing: $File"
        }
    }

    Assert-LocalPathProtected `
        "$RuntimeRelative/secret.yaml"

    Assert-LocalPathProtected `
        "$RuntimeRelative/kustomization.yaml"

    Write-Host '[PASS] Source files and Git protection'


    # -------------------------------------------------------
    # 3. Resolve and validate image
    # -------------------------------------------------------

    $Stage = 'Image resolution'
    Write-Stage $Stage

    $ExpectedImageID = $null
    $ImageSource = 'Explicit local image'

    if ([string]::IsNullOrWhiteSpace($ImageTag)) {

        $TerraformArgument = "-chdir=$TerraformDirectory"

        $ImageTag = terraform $TerraformArgument `
            output -raw application_image

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Terraform image tag output'

        $ExpectedImageID = terraform $TerraformArgument `
            output -raw application_image_id

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Terraform image ID output'

        $ImageSource = 'Terraform'
    }

    if ($ImageTag -cnotmatch `
        '^ai-devops-platform:[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$') {

        throw 'Invalid application image reference.'
    }

    if ($ImageTag -ceq 'ai-devops-platform:unconfigured') {
        throw 'The placeholder image cannot be deployed.'
    }

    $LocalImageID = docker image inspect `
        $ImageTag --format '{{.Id}}'

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Local image inspection'

    if ($LocalImageID -cnotmatch '^sha256:[a-f0-9]{64}$') {
        throw 'Invalid local image identity.'
    }

    if ($ImageSource -eq 'Terraform' -and
        $LocalImageID -cne $ExpectedImageID) {

        throw 'Local image does not match the Terraform image ID.'
    }

    $ImagePlatform = docker image inspect `
        $ImageTag --format '{{.Os}}/{{.Architecture}}'

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Image platform inspection'

    if ($ImagePlatform -cne 'linux/amd64') {
        throw 'Unsupported application image platform.'
    }

    $ResolvedTag = ($ImageTag -split ':', 2)[1]

    Write-Host "Image source: $ImageSource"
    Write-Host "Image tag: $ImageTag"
    Write-Host "Image ID: $LocalImageID"
    Write-Host '[PASS] Image validation'


    # -------------------------------------------------------
    # 4. Render public manifests
    # -------------------------------------------------------

    $Stage = 'Public manifest rendering'
    Write-Stage $Stage

    $PublicRaw = kubectl kustomize kubernetes/overlays/local

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Kustomize rendering'

    $PublicText = $PublicRaw | Out-String

    if ($PublicText -match '(?m)^\s*kind:\s*Secret\s*$') {
        throw 'Unexpected Secret in public manifests.'
    }

    $PublicText = $PublicText.Replace(
        'ai-devops-platform:unconfigured',
        $ImageTag
    )

    if ($PublicText -match 'ai-devops-platform:unconfigured') {
        throw 'Unconfigured image placeholder remains.'
    }

    $EscapedImage = [regex]::Escape($ImageTag)

    if ($PublicText -cnotmatch `
        "(?m)^[ \t]*(?:-[ \t]+)?image:[ \t]*$EscapedImage[ \t]*\r?$") {

        throw 'Selected image missing from rendered manifests.'
    }

    $PublicText |
        kubectl --context=$Context apply `
            --dry-run=client -f - -o name

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Public client dry-run'

    Write-Host '[PASS] Public manifest rendering'


    # -------------------------------------------------------
    # 5. Inspect namespace and Secret state
    # -------------------------------------------------------

    $Stage = 'Secret state inspection'
    Write-Stage $Stage

    $NamespaceResult = kubectl --context=$Context `
        get namespace $Namespace `
        --ignore-not-found -o name

    Assert-NativeSuccess `
        -Code $LASTEXITCODE `
        -Operation 'Namespace inspection'

    $NamespaceExists = (
        -not [string]::IsNullOrWhiteSpace(
            ($NamespaceResult | Out-String)
        )
    )

    $ClusterSecretExists = $false

    if ($NamespaceExists) {

        $SecretResult = kubectl --context=$Context `
            get secret $SecretName `
            -n $Namespace `
            --ignore-not-found -o name

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Secret existence inspection'

        $ClusterSecretExists = (
            -not [string]::IsNullOrWhiteSpace(
                ($SecretResult | Out-String)
            )
        )
    }

    $LocalSecretExists = Test-Path `
        -LiteralPath $SecretPath -PathType Leaf

    if ($ClusterSecretExists -and -not $LocalSecretExists) {
        throw 'Cluster Secret exists but local Secret is missing. Restore the correct local configuration.'
    }

    $SecretTemplate = [System.IO.File]::ReadAllText(
        $SecretExample
    )

    $Placeholder = 'REPLACE_WITH_LOCAL_SECRET'

    if (
        [regex]::Matches(
            $SecretTemplate,
            $Placeholder
        ).Count -ne 1
    ) {
        throw 'Secret example must contain exactly one placeholder.'
    }

    if ($LocalSecretExists) {

        $SecretManifest = [System.IO.File]::ReadAllText(
            $SecretPath
        )

        $SecretMatch = [regex]::Match(
            $SecretManifest,
            '(?m)^[ \t]*APP_SECRET_KEY:[ \t]*"([A-Za-z0-9+/]{43}=)"[ \t]*\r?$'
        )

        if (-not $SecretMatch.Success) {
            throw 'Local Secret does not use the expected format.'
        }

        $SecretValue = $SecretMatch.Groups[1].Value

        Assert-SecretFormat -Value $SecretValue

        # Accept formatting differences such as blank lines,
        # but reject unexpected Secret manifest content.

        $ExpectedSecretManifest = $SecretTemplate.Replace(
            $Placeholder,
            $SecretValue
        )

        $NormalizedActual = (
            $SecretManifest -split '\r?\n' |
                Where-Object { $_.Trim().Length -gt 0 } |
                ForEach-Object { $_.TrimEnd() }
        ) -join "`n"

        $NormalizedExpected = (
            $ExpectedSecretManifest -split '\r?\n' |
                Where-Object { $_.Trim().Length -gt 0 } |
                ForEach-Object { $_.TrimEnd() }
        ) -join "`n"

        if ($NormalizedActual -cne $NormalizedExpected) {
            throw 'Local Secret manifest differs from the approved template.'
        }

        Write-Host '[PASS] Existing local Secret validated'
    }
    else {

        $SecretValue = New-SecureSecretValue

        Assert-SecretFormat -Value $SecretValue

        $SecretManifest = $SecretTemplate.Replace(
            $Placeholder,
            $SecretValue
        )

        Write-Host '[PASS] New Secret prepared in memory'
    }

    if ($ClusterSecretExists) {

        $ClusterSecretType = kubectl --context=$Context `
            get secret $SecretName -n $Namespace `
            -o 'jsonpath={.type}'

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Secret type inspection'

        if ($ClusterSecretType -cne 'Opaque') {
            throw 'Unexpected cluster Secret type.'
        }

        $ClusterEncodedValue = kubectl --context=$Context `
            get secret $SecretName -n $Namespace `
            -o 'jsonpath={.data.APP_SECRET_KEY}'

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Secret consistency inspection'

        $LocalSecretBytes = [System.Text.Encoding]::UTF8.GetBytes($SecretValue)

        try {
            $ExpectedEncodedValue = [Convert]::ToBase64String($LocalSecretBytes)

            if ($ClusterEncodedValue -cne $ExpectedEncodedValue) {
                throw 'Local and cluster Secret values differ. Automatic rotation is prohibited.'
            }
        }
        finally {
            [Array]::Clear(
                $LocalSecretBytes,
                0,
                $LocalSecretBytes.Length
            )
        }

        Write-Host '[PASS] Local and cluster Secret values match'
    }


    # -------------------------------------------------------
    # 6. Validate against the Kubernetes API
    # -------------------------------------------------------

    $Stage = 'Server-side validation'
    Write-Stage $Stage

    if ($NamespaceExists) {

        $PublicText |
            kubectl --context=$Context apply `
                --dry-run=server -f - -o name

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Public server dry-run'

        if (-not $ClusterSecretExists) {

            $SecretManifest |
                kubectl --context=$Context create `
                    --dry-run=server -f - -o name 2>$null

            Assert-NativeSuccess `
                -Code $LASTEXITCODE `
                -Operation 'Sanitized Secret server dry-run'
        }

        Write-Host '[PASS] Server-side validation'
    }
    else {

        kubectl --context=$Context apply `
            --dry-run=server `
            -f kubernetes/base/namespace.yaml `
            -o name

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Namespace server dry-run'

        Write-Host '[INFO] Full namespaced server validation requires namespace creation.'
    }


    # -------------------------------------------------------
    # 7. Validate-only exit
    # -------------------------------------------------------

    if ($ValidateOnly) {

        Write-Host "`nVALIDATION: PASSED" `
            -ForegroundColor Green

        Write-Host 'No Kubernetes resources or local configuration files were changed.'

        if (-not $NamespaceExists) {
            Write-Host 'Namespaced server validation remains pending.'
        }

        $ExitCode = 0
    }
    else {

        # ---------------------------------------------------
        # 8. Prepare ignored local runtime configuration
        # ---------------------------------------------------

        $Stage = 'Local runtime configuration'
        Write-Stage $Stage

        New-Item `
            -ItemType Directory `
            -Path $RuntimeOverlay `
            -Force | Out-Null

        if (-not $LocalSecretExists) {

            # CreateNew refuses to overwrite an existing file.

            $SecretFileBytes = $Utf8NoBom.GetBytes(
                $SecretManifest
            )

            $SecretStream = $null

            try {
                $SecretStream = [System.IO.File]::Open(
                    $SecretPath,
                    [System.IO.FileMode]::CreateNew,
                    [System.IO.FileAccess]::Write,
                    [System.IO.FileShare]::None
                )

                $SecretStream.Write(
                    $SecretFileBytes,
                    0,
                    $SecretFileBytes.Length
                )
            }
            finally {
                if ($null -ne $SecretStream) {
                    $SecretStream.Dispose()
                }

                [Array]::Clear(
                    $SecretFileBytes,
                    0,
                    $SecretFileBytes.Length
                )
            }

            Write-Host '[PASS] Local Secret created'
        }
        else {
            Write-Host '[PASS] Local Secret preserved'
        }

        $RuntimeContent = @"
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - ../local
  - secret.yaml
images:
  - name: ai-devops-platform
    newName: ai-devops-platform
    newTag: "$ResolvedTag"
"@

        $RuntimeContent = $RuntimeContent + "`n"

        $WriteRuntime = $true

        if (Test-Path -LiteralPath $RuntimeKustomization) {

            $ExistingRuntime = [System.IO.File]::ReadAllText($RuntimeKustomization)

            if (
                ($ExistingRuntime -replace '\s', '') -ceq
                ($RuntimeContent -replace '\s', '')
            ) {
                $WriteRuntime = $false
            }
        }

        if ($WriteRuntime) {

            [System.IO.File]::WriteAllText(
                $RuntimeKustomization,
                $RuntimeContent,
                $Utf8NoBom
            )
        }

        Write-Host '[PASS] Runtime configuration prepared'


        # ---------------------------------------------------
        # 9. Create namespace if necessary
        # ---------------------------------------------------

        $Stage = 'Namespace reconciliation'
        Write-Stage $Stage

        if (-not $NamespaceExists) {

            kubectl --context=$Context apply `
                -f kubernetes/base/namespace.yaml

            Assert-NativeSuccess `
                -Code $LASTEXITCODE `
                -Operation 'Namespace creation'

            kubectl --context=$Context wait `
                "namespace/$Namespace" `
                --for=jsonpath='{.status.phase}'=Active `
                --timeout=60s

            Assert-NativeSuccess `
                -Code $LASTEXITCODE `
                -Operation 'Namespace activation'

            $PublicText |
                kubectl --context=$Context apply `
                    --dry-run=server -f - -o name

            Assert-NativeSuccess `
                -Code $LASTEXITCODE `
                -Operation 'Namespaced server validation'

            $SecretManifest |
                kubectl --context=$Context create `
                    --dry-run=server -f - -o name 2>$null

            Assert-NativeSuccess `
                -Code $LASTEXITCODE `
                -Operation 'Sanitized Secret server validation'
        }

        Write-Host '[PASS] Namespace available'


        # ---------------------------------------------------
        # 10. Create missing Secret only
        # ---------------------------------------------------

        $Stage = 'Secret reconciliation'
        Write-Stage $Stage

        if (-not $ClusterSecretExists) {

            $SecretManifest |
                kubectl --context=$Context create `
                    -f - -o name 2>$null

            Assert-NativeSuccess `
                -Code $LASTEXITCODE `
                -Operation 'Sanitized Secret creation'

            Write-Host '[PASS] Cluster Secret created'
        }
        else {
            Write-Host '[PASS] Existing cluster Secret preserved'
        }


        # ---------------------------------------------------
        # 11. Reconcile public application resources
        # ---------------------------------------------------

        $Stage = 'Public resource deployment'
        Write-Stage $Stage

        $CurrentLocalImageID = docker image inspect `
            $ImageTag --format '{{.Id}}'

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Pre-deployment image inspection'

        if ($CurrentLocalImageID -cne $LocalImageID) {
            throw 'Local image changed during deployment preparation.'
        }

        $PublicText |
            kubectl --context=$Context apply -f -

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Public resource deployment'


        # ---------------------------------------------------
        # 12. Wait for rollout
        # ---------------------------------------------------

        $Stage = 'Deployment rollout'
        Write-Stage $Stage

        kubectl --context=$Context rollout status `
            "deployment/$Deployment" `
            -n $Namespace `
            "--timeout=${TimeoutSeconds}s"

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Deployment rollout'


        # ---------------------------------------------------
        # 13. Verify final Deployment state
        # ---------------------------------------------------

        $Stage = 'Final Deployment verification'
        Write-Stage $Stage

        $ExpectedReplicas = 2

        $DeploymentJson = kubectl --context=$Context `
            get deployment $Deployment `
            -n $Namespace `
            -o json

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Retrieve final Deployment state'

        $DeploymentState = (
            $DeploymentJson -join "`n"
        ) | ConvertFrom-Json -ErrorAction Stop

        if ($null -eq $DeploymentState) {
            throw 'Final Deployment state is empty.'
        }

        $DesiredReplicas = [int]$DeploymentState.spec.replicas
        $TotalReplicas = [int]$DeploymentState.status.replicas
        $UpdatedReplicas = [int]$DeploymentState.status.updatedReplicas
        $ReadyReplicas = [int]$DeploymentState.status.readyReplicas
        $AvailableReplicas = [int]$DeploymentState.status.availableReplicas
        $StatusProperty = $DeploymentState.PSObject.Properties['status']

        if (
            $null -eq $StatusProperty -or
            $null -eq $StatusProperty.Value -or
            $StatusProperty.Value -isnot [PSCustomObject]
        ) {
            throw 'Deployment status object is missing or invalid.'
        }

        $UnavailableReplicasProperty = (
            $StatusProperty.Value.PSObject.Properties['unavailableReplicas']
        )

        $UnavailableReplicas = 0

        if ($null -ne $UnavailableReplicasProperty) {

            $UnavailableValue = $UnavailableReplicasProperty.Value

            if (
                ($UnavailableValue -isnot [int] -and
                 $UnavailableValue -isnot [long]) -or
                $UnavailableValue -lt 0 -or
                $UnavailableValue -gt [int]::MaxValue
            ) {
                throw 'Deployment unavailable replica count is invalid.'
            }

            $UnavailableReplicas = [int]$UnavailableValue
        }

        $CurrentGeneration = [long]$DeploymentState.metadata.generation
        $ObservedGeneration = [long]$DeploymentState.status.observedGeneration

        $FinalDeploymentChecks = [ordered]@{
            DesiredReplicasCorrect = (
                $DesiredReplicas -eq $ExpectedReplicas
            )

            TotalReplicasCorrect = (
                $TotalReplicas -eq $ExpectedReplicas
            )

            UpdatedReplicasCorrect = (
                $UpdatedReplicas -eq $ExpectedReplicas
            )

            ReadyReplicasCorrect = (
                $ReadyReplicas -eq $ExpectedReplicas
            )

            AvailableReplicasCorrect = (
                $AvailableReplicas -eq $ExpectedReplicas
            )

            NoUnavailableReplicas = (
                $UnavailableReplicas -eq 0
            )

            CurrentGenerationObserved = (
                $CurrentGeneration -gt 0 -and
                $ObservedGeneration -eq $CurrentGeneration
            )
        }

        Write-Host "`nFinal Deployment state:"
        Write-Host "Expected replicas:    $ExpectedReplicas"
        Write-Host "Desired replicas:     $DesiredReplicas"
        Write-Host "Total replicas:       $TotalReplicas"
        Write-Host "Updated replicas:     $UpdatedReplicas"
        Write-Host "Ready replicas:       $ReadyReplicas"
        Write-Host "Available replicas:   $AvailableReplicas"
        Write-Host "Unavailable replicas: $UnavailableReplicas"
        Write-Host "Current generation:   $CurrentGeneration"
        Write-Host "Observed generation:  $ObservedGeneration"

        Write-Host "`nFinal Deployment verification checks:"

        $FinalDeploymentChecks.GetEnumerator() |
            Format-Table Name, Value -AutoSize |
            Out-Host

        $PassedFinalChecks = @(
            $FinalDeploymentChecks.GetEnumerator() |
                Where-Object { $_.Value -eq $true }
        ).Count

        $TotalFinalChecks = $FinalDeploymentChecks.Count

        Write-Host "Final Deployment checks: $PassedFinalChecks/$TotalFinalChecks"

        if ($PassedFinalChecks -ne $TotalFinalChecks) {
            throw 'Final Deployment verification failed.'
        }

        kubectl --context=$Context get deployment `
            $Deployment -n $Namespace

        Assert-NativeSuccess `
            -Code $LASTEXITCODE `
            -Operation 'Final Deployment inspection'

        Write-Host "`nDEPLOYMENT: PASSED" `
            -ForegroundColor Green

        Write-Host "Context: $Context"
        Write-Host "Namespace: $Namespace"
        Write-Host "Image: $ImageTag"

        $ExitCode = 0
    }
}
catch {

    # Do not print raw exception details from sensitive
    # processing stages because they may contain credentials.

    Write-Host "`nDEPLOYMENT AUTOMATION: FAILED" `
        -ForegroundColor Red

    Write-Host "Failed stage: $Stage"

    if ($Stage -match 'Secret|Runtime configuration|Server-side validation|Namespace reconciliation|Local runtime configuration') {

        $ApprovedSafeMessages = @(
            'Cluster Secret exists but local Secret is missing. Restore the correct local configuration.'
            'Local and cluster Secret values differ. Automatic rotation is prohibited.'
        )

        $ApprovedDiagnostic = $null

        foreach ($SafeMessage in $ApprovedSafeMessages) {

            if ($_.Exception.Message -ceq $SafeMessage) {

                $ApprovedDiagnostic = $SafeMessage
                break
            }
        }

        if ($null -ne $ApprovedDiagnostic) {

            Write-Host $ApprovedDiagnostic
        }
        else {

            Write-Host 'Sensitive-stage details suppressed. Inspect the configuration locally without printing credentials.'
        }
    }
    else {
        Write-Host $_.Exception.Message
    }

    Write-Host 'No automatic rollback or destructive cleanup was attempted.'

    $ExitCode = 1
}
finally {

    # Remove sensitive variables from the script scope.
    # This is best-effort cleanup, not guaranteed memory erasure.

    Remove-Variable `
        -Name SecretValue,
              SecretManifest,
              SecretMatch,
              ExpectedSecretManifest,
              NormalizedActual,
              NormalizedExpected,
              ClusterEncodedValue,
              ExpectedEncodedValue,
              LocalSecretBytes,
              SecretFileBytes `
        -ErrorAction SilentlyContinue

    if ($LocationPushed) {
        Pop-Location
    }
}

exit $ExitCode
