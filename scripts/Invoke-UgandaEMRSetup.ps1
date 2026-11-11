param(
  [ValidateSet('fresh','upgrade')][string]$Mode = 'fresh',
  [Parameter(Mandatory)][string]$InstallRoot,
  [string]$Version = '5.1.0'
)
. "$PSScriptRoot\Common.ps1"
try {
  Assert-Admin
  Write-Log "UgandaEMR $Version: $Mode workflow"
  if ($Mode -eq 'fresh') {
    & "$PSScriptRoot\Install-Fresh.ps1" -InstallRoot $InstallRoot -Version $Version
  } else {
    & "$PSScriptRoot\Upgrade-Managed.ps1" -InstallRoot $InstallRoot -Version $Version
  }
  if (-not $?) { throw 'Workflow returned failure.' }
  Write-Log "Workflow finished successfully"
  exit 0
} catch {
  Write-Log ("FAILED: " + $_.Exception.Message)
  Write-Error $_
  exit 1
}
