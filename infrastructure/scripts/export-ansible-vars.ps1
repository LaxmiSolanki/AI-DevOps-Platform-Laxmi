
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$InfrastructureDir = Split-Path -Parent $PSScriptRoot
$TerraformDir = Join-Path $InfrastructureDir 'terraform'
$EvidenceDir = Join-Path $InfrastructureDir 'evidence'
$OutputFile = Join-Path $EvidenceDir 'm4-ansible-vars.json'

$null = Get-Command terraform -ErrorAction Stop

if (-not (Test-Path $TerraformDir -PathType Container)) {
    throw 'Terraform directory not found.'
}

$RawOutput = terraform "-chdir=$TerraformDir" output -json

if ($LASTEXITCODE -ne 0) {
    throw 'Terraform output failed.'
}

$TerraformOutputs = ($RawOutput | Out-String | ConvertFrom-Json)

function Get-RequiredTerraformOutput {
    param([string]$Name)

    $Property = $TerraformOutputs.PSObject.Properties[$Name]

    if ($null -eq $Property) {
        throw "Missing output: $Name"
    }

    $Entry = $Property.Value

    if ($Entry.sensitive -or $null -eq $Entry.value -or
        [string]::IsNullOrWhiteSpace([string]$Entry.value)) {
        throw "Invalid or sensitive output: $Name"
    }

    return $Entry.value
}

$Variables = [ordered]@{
    platform_container_name = (Get-RequiredTerraformOutput 'container_name')
    platform_network_name = (Get-RequiredTerraformOutput 'network_name')
    platform_host = (Get-RequiredTerraformOutput 'application_host')
    platform_host_port = [int](Get-RequiredTerraformOutput 'application_host_port')
    platform_container_port = [int](Get-RequiredTerraformOutput 'application_container_port')
    platform_expected_environment = (Get-RequiredTerraformOutput 'application_environment')
    platform_expected_restart_policy = (Get-RequiredTerraformOutput 'application_restart_policy')
    platform_base_url = (Get-RequiredTerraformOutput 'application_url')
    platform_health_url = (Get-RequiredTerraformOutput 'health_url')
    platform_expected_image_tag = (Get-RequiredTerraformOutput 'application_image')
    platform_expected_image_id = (Get-RequiredTerraformOutput 'application_image_id')
    platform_expected_container_id = (Get-RequiredTerraformOutput 'container_id')
    platform_expected_network_id = (Get-RequiredTerraformOutput 'network_id')
    platform_verify_terraform_identity = $true
}

if ($Variables.platform_host -ne '127.0.0.1' -or
    $Variables.platform_host_port -lt 1024 -or
    $Variables.platform_host_port -gt 65535 -or
    $Variables.platform_container_port -ne 5000 -or
    $Variables.platform_expected_environment -notin @('development','testing')) {
    throw 'Invalid platform settings.'
}

$ExpectedURL = 'http://127.0.0.1:' + $Variables.platform_host_port

if ($Variables.platform_base_url -ne $ExpectedURL -or
    $Variables.platform_health_url -ne "$ExpectedURL/health") {
    throw 'Inconsistent application URLs.'
}

New-Item -ItemType Directory -Force -Path $EvidenceDir | Out-Null

$Json = $Variables | ConvertTo-Json -Depth 5
$Utf8 = New-Object System.Text.UTF8Encoding($false)

[System.IO.File]::WriteAllText($OutputFile, $Json + "`n", $Utf8)

$null = Get-Content $OutputFile -Raw | ConvertFrom-Json

Write-Host 'Terraform-to-Ansible export completed successfully.'
Write-Host "Generated file: $OutputFile"
Write-Host "Exported variables: $($Variables.Count)"
