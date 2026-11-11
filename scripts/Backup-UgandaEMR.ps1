param([Parameter(Mandatory)][string]$InstallRoot,[Parameter(Mandatory)][string]$Destination)
. "$PSScriptRoot\Common.ps1"
$statePath = Join-Path $script:DataRoot 'installation.json'
Assert-File $statePath
$state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
if (-not $state.managed -or $state.installRoot -ne $InstallRoot) { throw 'Unrecognized managed installation.' }
$mysqlDump = Join-Path $InstallRoot 'runtime/mysql/bin/mysqldump.exe'
$cnf = Join-Path $script:DataRoot 'config/mysql-client.cnf'
Assert-File $mysqlDump
Assert-File $cnf
New-Item -ItemType Directory -Force -Path $Destination | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$sqlFile = Join-Path $Destination "openmrs-$stamp.sql"
$logError = Join-Path $script:LogDir "dump-error-$stamp.log"
# stdout redirection is handled by cmd.exe; password stays in ACL-protected defaults file.
$command = '""{0}" --defaults-extra-file="{1}" --single-transaction --routines --triggers --events --hex-blob --databases openmrs > "{2}" 2> "{3}""' -f $mysqlDump,$cnf,$sqlFile,$logError
$proc = Start-Process -FilePath $env:ComSpec -ArgumentList @('/d','/s','/c',$command) -Wait -PassThru -WindowStyle Hidden
if ($proc.ExitCode -ne 0) { throw "Database backup failed (exit $($proc.ExitCode)); see protected logs." }
if (-not (Test-Path $sqlFile) -or (Get-Item $sqlFile).Length -lt 512) { throw 'Backup empty or suspiciously small; blocking upgrade.' }
& icacls.exe $sqlFile /inheritance:r /grant:r '*S-1-5-18:F' '*S-1-5-32-544:F' | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Unable to secure backup permissions.' }
$hash = (Get-FileHash -LiteralPath $sqlFile -Algorithm SHA256).Hash
$metadata = [ordered]@{database='openmrs'; created=(Get-Date -Format o); bytes=(Get-Item $sqlFile).Length; sha256=$hash; file=[IO.Path]::GetFileName($sqlFile)}
Write-Protected ($sqlFile+'.json') ($metadata | ConvertTo-Json)
Write-Log "Database backup verified by file size and SHA256: $sqlFile"
Write-Output $sqlFile
