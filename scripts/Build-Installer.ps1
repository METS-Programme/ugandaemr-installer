param([string]$Version='5.1.0',[string]$Makensis='makensis.exe')
$ErrorActionPreference='Stop'
$root = Split-Path $PSScriptRoot -Parent
$payload = Join-Path $root 'payload'
$required = @('java/jdk.zip','mysql/mysql.zip','tomcat/tomcat.zip','ugandaemr/openmrs.war')
foreach($r in $required) {
  $path=Join-Path $payload $r
  if(-not (Test-Path -LiteralPath $path -PathType Leaf)) {throw "Offline payload missing: $r"}
  if((Get-Item $path).Length -lt 1024) {throw "Payload appears incomplete: $r"}
}
$manifestPath = Join-Path $payload 'manifest.json'
$manifest = [ordered]@{version=$Version; files=@()}
foreach($r in $required){$path=Join-Path $payload $r; $manifest.files+= [ordered]@{path=$r;sha256=(Get-FileHash $path -Algorithm SHA256).Hash;size=(Get-Item $path).Length}}
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$output=Join-Path $dist "UgandaEMR-$Version-Setup-x64.exe"
Push-Location (Join-Path $root 'installer')
try {
  & $Makensis "/DAPP_VERSION=$Version" "/DOUTPUT_FILE=$output" 'ugandaemr.nsi'
  if($LASTEXITCODE -ne 0) {throw "makensis failed: $LASTEXITCODE"}
} finally {Pop-Location}
if(-not (Test-Path $output)){throw 'Compiler did not produce an executable.'}
Get-FileHash -Algorithm SHA256 -LiteralPath $output | Format-List
Write-Output "Built $output"
