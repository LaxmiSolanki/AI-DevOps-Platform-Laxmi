
[CmdletBinding()]
param(
    [string]$WslDistribution = 'Ubuntu',
    [switch]$PlanOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$InfrastructureDir = Split-Path -Parent $PSScriptRoot
$ProjectRoot = Split-Path -Parent $InfrastructureDir
$TerraformDir = Join-Path $InfrastructureDir 'terraform'
$EvidenceDir = Join-Path $InfrastructureDir 'evidence'

$ExportScript = Join-Path $PSScriptRoot 'export-ansible-vars.ps1'
$AnsibleScript = Join-Path $PSScriptRoot 'run-ansible.sh'
$VariablesFile = Join-Path $EvidenceDir 'm4-ansible-vars.json'

$PlanName = 'm4-deployment.tfplan'
$PlanFile = Join-Path $TerraformDir $PlanName

function Assert-ExitCode {
    param(
        [int]$ExitCode,
        [string]$Operation
    )

    if ($ExitCode -ne 0) {
        throw "$Operation failed with exit code $ExitCode."
    }
}

try {
    foreach ($Tool in @('terraform', 'docker', 'wsl.exe')) {
        $null = Get-Command $Tool -ErrorAction Stop
    }

    foreach ($File in @(
        $ExportScript,
        $AnsibleScript,
        (Join-Path $TerraformDir 'terraform.tfvars'),
        (Join-Path $TerraformDir '.terraform.lock.hcl'),
        (Join-Path $InfrastructureDir 'ansible/ansible.cfg'),
        (Join-Path $InfrastructureDir 'ansible/inventory.yml'),
        (Join-Path $InfrastructureDir 'ansible/playbook.yml')
    )) {
        if (-not (Test-Path $File -PathType Leaf)) {
            throw "Missing $File"
        }
    }

    $WindowsOS = docker info --format '{{.OSType}}'
    Assert-ExitCode $LASTEXITCODE 'Windows Docker'

    if ($WindowsOS.Trim() -ne 'linux') {
        throw 'Linux Docker required.'
    }

    $LinuxProjectRoot = wsl.exe -d $WslDistribution --exec wslpath -a -u "$ProjectRoot"
    Assert-ExitCode $LASTEXITCODE 'WSL path conversion'

    $LinuxProjectRoot = ($LinuxProjectRoot | Out-String).Trim()

    if (-not $LinuxProjectRoot) {
        throw 'Empty WSL project path.'
    }

    $LinuxAnsibleScript = "$LinuxProjectRoot/infrastructure/scripts/run-ansible.sh"

    $LinuxUID = wsl.exe -d $WslDistribution --exec id -u
    Assert-ExitCode $LASTEXITCODE 'WSL user check'

    if ($LinuxUID.Trim() -eq '0') {
        throw 'Use non-root WSL user.'
    }

    $LinuxOS = wsl.exe -d $WslDistribution --exec docker info --format '{{.OSType}}'
    Assert-ExitCode $LASTEXITCODE 'WSL Docker'

    if ($LinuxOS.Trim() -ne 'linux') {
        throw 'Linux Docker required in WSL.'
    }

    wsl.exe -d $WslDistribution --exec bash -n "$LinuxAnsibleScript"
    Assert-ExitCode $LASTEXITCODE 'Bash syntax'

    wsl.exe -d $WslDistribution --exec bash -c 'export PATH="$HOME/.local/bin:$PATH"; command -v ansible-playbook >/dev/null && command -v python3 >/dev/null'
    Assert-ExitCode $LASTEXITCODE 'WSL prerequisites'

    New-Item -ItemType Directory -Force -Path $EvidenceDir | Out-Null

    Write-Host '[1/7] Initializing Terraform...'

    terraform "-chdir=$TerraformDir" init -input=false -lockfile=readonly
    Assert-ExitCode $LASTEXITCODE 'Terraform init'

    Write-Host '[2/7] Validating Terraform configuration...'

    terraform "-chdir=$TerraformDir" fmt -check
    Assert-ExitCode $LASTEXITCODE 'Terraform fmt'

    terraform "-chdir=$TerraformDir" validate
    Assert-ExitCode $LASTEXITCODE 'Terraform validate'

    if (Test-Path $PlanFile) {
        Remove-Item -LiteralPath $PlanFile
    }

    Write-Host '[3/7] Generating Terraform plan...'

    terraform "-chdir=$TerraformDir" plan -input=false -detailed-exitcode "-out=$PlanName"

    $PlanExit = $LASTEXITCODE

    if ($PlanExit -notin @(0, 2)) {
        throw "Terraform plan failed: $PlanExit"
    }

    Write-Host "Terraform plan exit code: $PlanExit"

    if ($PlanExit -eq 2) {
        terraform "-chdir=$TerraformDir" show $PlanName
        Assert-ExitCode $LASTEXITCODE 'Terraform show'
    }

    if ($PlanOnly) {
        Write-Host 'Plan-only mode completed successfully.'
        Write-Host 'No infrastructure changes were applied.'
        exit 0
    }

    Write-Host '[4/7] Processing Terraform plan...'

    if ($PlanExit -eq 0) {
        Write-Host 'No infrastructure changes required. Skipping apply.'
    }
    else {
        Write-Host 'Review the Terraform plan carefully.'
        Write-Host 'Changes may include resource replacement or deletion.'

        $Approval = Read-Host 'Type APPLY to execute the reviewed plan'

        if ($Approval -cne 'APPLY') {
            Write-Host 'Deployment cancelled.'
            exit 3
        }

        terraform "-chdir=$TerraformDir" apply -input=false $PlanName
        Assert-ExitCode $LASTEXITCODE 'Terraform apply'
    }

    Write-Host '[5/7] Exporting Terraform variables...'

    & $ExportScript

    if (-not (Test-Path $VariablesFile -PathType Leaf)) {
        throw 'Exported variables not found.'
    }

    Write-Host '[6/7] Executing Ansible automation...'

    wsl.exe -d $WslDistribution --exec bash "$LinuxAnsibleScript"
    Assert-ExitCode $LASTEXITCODE 'Ansible automation'

    Write-Host '[7/7] Verifying final infrastructure state...'

    terraform "-chdir=$TerraformDir" plan -input=false -detailed-exitcode
    Assert-ExitCode $LASTEXITCODE 'Final Terraform plan'

    $Variables = Get-Content $VariablesFile -Raw | ConvertFrom-Json

    $Health = Invoke-RestMethod -Uri $Variables.platform_health_url -TimeoutSec 10

    if ($Health.status -ne 'healthy' -or
        $Health.environment -ne $Variables.platform_expected_environment) {
        throw 'Application health verification failed.'
    }

    Write-Host 'Unified deployment completed successfully.'
    Write-Host "Application URL: $($Variables.platform_base_url)"
    Write-Host "Environment: $($Health.environment)"
    Write-Host "Health: $($Health.status)"
    Write-Host 'Terraform final plan exit code: 0'
    Write-Host 'Deployment exit code: 0'

    exit 0
}
catch {
    Write-Host "DEPLOYMENT FAILED: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Deployment exit code: 1'

    exit 1
}