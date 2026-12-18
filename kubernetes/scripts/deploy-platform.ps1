
<#
.SYNOPSIS
    Deploys the AI-DevOps Platform to local Kubernetes.

.DESCRIPTION
    Validates the local Docker image, generates the
    individual Kustomize overlay, validates Kubernetes
    manifests and applies the desired configuration.

.EXAMPLE
    .\deploy-platform.ps1 -ImageTag ci-18
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$')]
    [string]$ImageTag,

    [ValidateNotNullOrEmpty()]
    [string]$Context = 'docker-desktop',

    [ValidateRange(30, 900)]
    [int]$TimeoutSeconds = 180
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Namespace = 'ai-devops-platform'
$Deployment = 'ai-devops-platform'
$ImageRepository = 'ai-devops-platform'
$Image = "${ImageRepository}:${ImageTag}"

$KubernetesRoot = Split-Path -Parent $PSScriptRoot

$BasePath = Join-Path $KubernetesRoot 'base'

$CommonOverlay = Join-Path `
    $KubernetesRoot 'overlays\local'

$GeneratedOverlay = Join-Path `
    $KubernetesRoot 'overlays\local-generated'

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

try {
    Write-Host "`n=== AI-DevOps Platform Deployment ===" `
        -ForegroundColor Cyan

    Write-Host "Context: $Context"
    Write-Host "Namespace: $Namespace"
    Write-Host "Image: $Image"

    # 1. Validate prerequisites.

    Get-Command docker -ErrorAction Stop | Out-Null
    Get-Command kubectl -ErrorAction Stop | Out-Null

    if ($Context -ne 'docker-desktop') {
        throw 'This script supports the local docker-desktop context only.'
    }

    if ($ImageTag -in @('placeholder', 'm5-invalid-test')) {
        throw 'Reserved placeholder or experiment image tag.'
    }

    if (-not (Test-Path $BasePath)) {
        throw 'Kubernetes base directory is missing.'
    }

    if (-not (Test-Path `
        (Join-Path $CommonOverlay 'kustomization.yaml'))) {
        throw 'Common Kustomize overlay is missing.'
    }

    $ApiStatus = Invoke-Kube -Arguments @(
        'get', '--raw=/readyz'
    )

    if (($ApiStatus -join '').Trim() -ne 'ok') {
        throw 'Kubernetes API is not ready.'
    }

    Write-Host 'PASS: Kubernetes API readiness'

    # 2. Verify that the required local image exists.

    $DockerImageID = & docker image inspect `
        $Image --format '{{.Id}}'

    $ImageExit = $LASTEXITCODE

    if ($ImageExit -ne 0 -or -not $DockerImageID) {
        throw "Required local Docker image not found: $Image"
    }

    Write-Host "PASS: Local image exists"
    Write-Host "Image ID: $DockerImageID"

    # 3. Generate individual Kustomize overlay.

    New-Item -ItemType Directory -Force `
        -Path $GeneratedOverlay | Out-Null

    $OverlayContent = @"
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
  - ../local

images:
  - name: $ImageRepository
    newName: $ImageRepository
    newTag: $ImageTag
"@

    $GeneratedFile = Join-Path `
        $GeneratedOverlay 'kustomization.yaml'

    $OverlayContent | Set-Content `
        -Path $GeneratedFile -Encoding utf8

    Write-Host 'PASS: Individual overlay generated'

    # 4. Render and validate the desired configuration.

    $Rendered = @(
        Invoke-Kube -Arguments @(
            'kustomize', $GeneratedOverlay
        )
    )

    $RenderedText = $Rendered -join "`n"

    $ImagePattern = '(?m)^\s*image:\s*' +
        [regex]::Escape($Image) + '\s*$'

    if ($RenderedText -notmatch $ImagePattern) {
        throw 'Expected image missing from rendered configuration.'
    }

    if ($RenderedText.Contains(
        'ai-devops-platform:placeholder')) {
        throw 'Placeholder image detected.'
    }

    if ($RenderedText -match
        'ai-devops-platform:m5-invalid-test') {
        throw 'Invalid experiment image detected.'
    }

    foreach ($Kind in @(
        'Namespace', 'ConfigMap', 'Service', 'Deployment'
    )) {
        if ($RenderedText -notmatch
            "(?m)^kind: $Kind\s*$") {
            throw "Required resource missing: $Kind"
        }
    }

    Write-Host 'PASS: Rendered configuration'

    # 5. Client-side validation.

    Invoke-Kube -Arguments @(
        'apply', '-k', $GeneratedOverlay,
        '--dry-run=client', '--validate=strict'
    ) | ForEach-Object { Write-Host $_ }

    Write-Host 'PASS: Client-side dry run'

    # 6. Ensure the application namespace exists.

    $NamespaceFile = Join-Path `
        $BasePath 'namespace.yaml'

    Invoke-Kube -Arguments @(
        'apply', '-f', $NamespaceFile
    ) | ForEach-Object { Write-Host $_ }

    # 7. Server-side validation.

    Invoke-Kube -Arguments @(
        'apply', '-k', $GeneratedOverlay,
        '--dry-run=server', '--validate=strict'
    ) | ForEach-Object { Write-Host $_ }

    Write-Host 'PASS: Server-side dry run'

    # 8. Apply the declarative configuration.

    Invoke-Kube -Arguments @(
        'apply', '-k', $GeneratedOverlay
    ) | ForEach-Object { Write-Host $_ }

    Write-Host 'PASS: Kubernetes configuration applied'

    # 9. Wait for successful Deployment rollout.

    Invoke-Kube -Arguments @(
        'rollout', 'status',
        "deployment/$Deployment",
        '-n', $Namespace,
        "--timeout=${TimeoutSeconds}s"
    ) | ForEach-Object { Write-Host $_ }

    # 10. Verify final Deployment state.

    $LiveRaw = Invoke-Kube -Arguments @(
        'get', 'deployment', $Deployment,
        '-n', $Namespace, '-o', 'json'
    )

    $Live = $LiveRaw | Out-String | ConvertFrom-Json

    $PlatformContainer = @(
        $Live.spec.template.spec.containers |
            Where-Object { $_.name -eq 'platform' }
    )

    if ($PlatformContainer.Count -ne 1) {
        throw 'Expected application container not found.'
    }

    if ($PlatformContainer[0].image -ne $Image) {
        throw 'Live application image does not match requested image.'
    }

    if ($Live.spec.replicas -ne 2 -or
        $Live.status.availableReplicas -ne 2 -or
        $Live.status.updatedReplicas -ne 2) {
        throw 'Expected two available updated replicas.'
    }

    Write-Host "`nDEPLOYMENT SUCCESSFUL" `
        -ForegroundColor Green

    [PSCustomObject]@{
        Context           = $Context
        Namespace         = $Namespace
        Image             = $Image
        DockerImageID     = $DockerImageID
        DesiredReplicas   = $Live.spec.replicas
        AvailableReplicas = $Live.status.availableReplicas
        DeploymentPassed  = $true
    }

    exit 0
}
catch {
    [Console]::Error.WriteLine(
        "DEPLOYMENT FAILED: $($_.Exception.Message)"
    )

    exit 1
}
