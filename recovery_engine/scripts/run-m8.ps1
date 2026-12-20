param([ValidateSet('baseline','outage','image','recover')][string]$Action='baseline',[switch]$Approve,[switch]$AI)
$ErrorActionPreference='Stop'
Push-Location (Join-Path $PSScriptRoot '../..')
try {
    $Arguments=@('-m','recovery_engine.cli',$Action)
    if ($Approve) {$Arguments+='--approve'}
    if ($AI) {$Arguments+='--ai'}
    & python @Arguments
    if ($LASTEXITCODE -ne 0) {throw "M8 command failed; inspect recovery_engine/evidence/active.json"}
} finally {Pop-Location}
