param([Parameter(Mandatory)][string]$InstallRoot,[string]$Version='5.1.0')
. "$PSScriptRoot\Common.ps1"
$statePath = Join-Path $script:DataRoot 'installation.json'
Assert-File $statePath
$state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
if (-not $state.managed -or $state.installRoot -ne $InstallRoot) { throw 'Legacy or unknown installation: migration blocked. No changes performed.' }
if ($state.version -ne $Version) { throw "Source version $($state.version) is not yet approved for migration to $Version. No changes performed." }
$war = Join-Path $InstallRoot 'runtime/tomcat/webapps/openmrs.war'
$newWar = Join-Path $InstallRoot 'payload/ugandaemr/openmrs.war'
Assert-File $war
Assert-File $newWar
$service = Get-Service -Name $state.tomcatService -ErrorAction Stop
if ($service.Status -ne 'Running') { throw 'Tomcat not running; investigate before upgrade.' }
Assert-FreeSpace $InstallRoot 4294967296
$backupDir = Join-Path $script:DataRoot ('backups\preupgrade-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
& "$PSScriptRoot\Backup-UgandaEMR.ps1" -InstallRoot $InstallRoot -Destination $backupDir
if (-not $?) { throw 'Backup failed; upgrade blocked.' }
$warBackup = Join-Path $backupDir 'openmrs.war'
Copy-Item -LiteralPath $war -Destination $warBackup
$hash = (Get-FileHash -LiteralPath $warBackup -Algorithm SHA256).Hash
Write-Protected (Join-Path $backupDir 'war.sha256') $hash
$properties = Join-Path $script:DataRoot 'openmrs/openmrs-runtime.properties'
if (Test-Path $properties) { Copy-Item -LiteralPath $properties -Destination (Join-Path $backupDir 'openmrs-runtime.properties') }
Write-Log 'Stopping application service after successful backup.'
Stop-Service -Name $state.tomcatService -ErrorAction Stop
try {
  Copy-Item -LiteralPath $newWar -Destination $war -Force
  Start-Service -Name $state.tomcatService -ErrorAction Stop
  (Get-Service $state.tomcatService).WaitForStatus('Running',[TimeSpan]::FromSeconds(60))
  & "$PSScriptRoot\Test-UgandaEMR.ps1" -Port ([int]$state.tomcatPort)
  if (-not $?) { throw 'Readiness check failed after upgrade.' }
  Write-Log 'Managed same-version application update completed. Database untouched except application-controlled startup behavior.'
} catch {
  Write-Log 'Upgrade failed. Stopping service and restoring previous WAR only; database is NOT automatically restored.'
  Stop-Service -Name $state.tomcatService -ErrorAction SilentlyContinue
  Copy-Item -LiteralPath $warBackup -Destination $war -Force
  Start-Service -Name $state.tomcatService -ErrorAction SilentlyContinue
  throw
}
