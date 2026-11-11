param([Parameter(Mandatory)][string]$InstallRoot,[string]$Version='5.1.0')
. "$PSScriptRoot\Common.ps1"
$stateFile = Join-Path $script:DataRoot 'installation.json'
$payload = Join-Path $InstallRoot 'payload'
$runtime = Join-Path $InstallRoot 'runtime'
$java = Join-Path $runtime 'java'
$mysql = Join-Path $runtime 'mysql'
$tomcat = Join-Path $runtime 'tomcat'
$mysqlData = Join-Path $script:DataRoot 'mysql-data'
$openmrsData = Join-Path $script:DataRoot 'openmrs'
$configDir = Join-Path $script:DataRoot 'config'
$mysqlService = 'UgandaEMR-MySQL'
$tomcatService = 'UgandaEMR-Tomcat'
$mysqlPort = 3336
$tomcatPort = 8080

if (Test-Path $stateFile) { throw 'Managed UgandaEMR already installed. Use Upgrade mode.' }
if (Test-Path $mysqlData) { throw 'Existing UgandaEMR MySQL data detected; refusing fresh database initialization.' }
foreach ($name in @($mysqlService,$tomcatService)) { if (Get-Service -Name $name -ErrorAction SilentlyContinue) { throw "Existing service $name found; refusing to overwrite." } }
Assert-FreeSpace $InstallRoot 8589934592
Assert-PortAvailable $mysqlPort
Assert-PortAvailable $tomcatPort
foreach ($name in @('java/jdk.zip','mysql/mysql.zip','tomcat/tomcat.zip','ugandaemr/openmrs.war')) { Assert-File (Join-Path $payload $name) }
if (Test-Path $runtime) { throw 'Runtime directory already exists; fresh install would overwrite data.' }

Write-Log 'Extracting bundled dependencies'
Expand-Payload (Join-Path $payload 'java/jdk.zip') $java
Expand-Payload (Join-Path $payload 'mysql/mysql.zip') $mysql
Expand-Payload (Join-Path $payload 'tomcat/tomcat.zip') $tomcat
$javaExe = Join-Path $java 'bin/java.exe'
$mysqld = Join-Path $mysql 'bin/mysqld.exe'
$mysqlExe = Join-Path $mysql 'bin/mysql.exe'
$serviceBat = Join-Path $tomcat 'bin/service.bat'
foreach ($f in @($javaExe,$mysqld,$mysqlExe,$serviceBat)) { Assert-File $f }

Write-Log 'Initializing private MySQL instance'
New-Item -ItemType Directory -Force -Path $mysqlData,$openmrsData,$configDir | Out-Null
$mysqlIni = Join-Path $configDir 'my.ini'
$normalizedData = $mysqlData.Replace('\','/')
$normalizedBase = $mysql.Replace('\','/')
$myIniContent = "[mysqld]`r`nbasedir=$normalizedBase`r`ndatadir=$normalizedData`r`nport=$mysqlPort`r`nbind-address=127.0.0.1`r`nserver-id=51`r`ncharacter-set-server=utf8mb4`r`n"
Write-Protected $mysqlIni $myIniContent
Invoke-Checked $mysqld @("--defaults-file=$mysqlIni",'--initialize-insecure')
Invoke-Checked $mysqld @("--install",$mysqlService,"--defaults-file=$mysqlIni")
Start-Service -Name $mysqlService
(Get-Service $mysqlService).WaitForStatus('Running',[TimeSpan]::FromSeconds(60))

$rootPassword = New-Secret
$appPassword = New-Secret
# Passwords are written to protected, temporary SQL files rather than command-line arguments.
$sql = @"
ALTER USER 'root'@'localhost' IDENTIFIED BY '$rootPassword';
CREATE DATABASE openmrs CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'openmrs'@'localhost' IDENTIFIED BY '$appPassword';
CREATE USER 'openmrs'@'127.0.0.1' IDENTIFIED BY '$appPassword';
GRANT ALL PRIVILEGES ON openmrs.* TO 'openmrs'@'localhost';
GRANT ALL PRIVILEGES ON openmrs.* TO 'openmrs'@'127.0.0.1';
FLUSH PRIVILEGES;
"@
$sqlFile = Join-Path $configDir 'bootstrap.sql'
try {
  Write-Protected $sqlFile $sql
  $proc = Start-Process -FilePath $env:ComSpec -ArgumentList @('/d','/s','/c',('""{0}" --protocol=tcp -h 127.0.0.1 -P {1} -u root < "{2}""' -f $mysqlExe,$mysqlPort,$sqlFile)) -Wait -PassThru -WindowStyle Hidden
  if ($proc.ExitCode -ne 0) { throw 'MySQL account provisioning failed.' }
} finally { Remove-Item $sqlFile -Force -ErrorAction SilentlyContinue }

$mysqlClient = Join-Path $configDir 'mysql-client.cnf'
Write-Protected $mysqlClient "[client]`r`nuser=root`r`npassword=$rootPassword`r`nhost=127.0.0.1`r`nport=$mysqlPort`r`n"
# OpenMRS configuration is generated locally, with restricted ACLs.
Write-Protected (Join-Path $openmrsData 'openmrs-runtime.properties') @"
connection.url=jdbc:mysql://127.0.0.1:$mysqlPort/openmrs?useUnicode=true&characterEncoding=UTF-8
connection.username=openmrs
connection.password=$appPassword
auto_update_database=false
"@

Write-Log 'Configuring Tomcat service'
$serverXml = Join-Path $tomcat 'conf/server.xml'
[xml]$xml = Get-Content -LiteralPath $serverXml
$connector = @($xml.Server.Service.Connector | Where-Object { $_.protocol -like '*HTTP*' -or $_.protocol -eq 'HTTP/1.1' }) | Select-Object -First 1
if (-not $connector) { throw 'Could not find Tomcat HTTP connector.' }
$connector.port = [string]$tomcatPort
$xml.Save($serverXml)
Copy-Item -LiteralPath (Join-Path $payload 'ugandaemr/openmrs.war') -Destination (Join-Path $tomcat 'webapps/openmrs.war') -Force
$env:JAVA_HOME = $java
$env:JRE_HOME = $java
$env:CATALINA_HOME = $tomcat
$env:CATALINA_BASE = $tomcat
$env:OPENMRS_APPLICATION_DATA_DIRECTORY = $openmrsData
# Tomcat 9 service.bat wraps the native Windows service executable; avoid global JAVA_HOME changes.
$serviceProcess = Start-Process -FilePath $env:ComSpec -ArgumentList @('/d','/c',('""{0}" install {1}"' -f $serviceBat,$tomcatService)) -WorkingDirectory (Join-Path $tomcat 'bin') -Wait -PassThru -WindowStyle Hidden
if ($serviceProcess.ExitCode -ne 0) { throw 'Tomcat service installation failed.' }
$tomcatExe = Join-Path $tomcat 'bin/tomcat9.exe'
Assert-File $tomcatExe
Invoke-Checked $tomcatExe @('//US//'+$tomcatService,'--StartMode=jvm','--StopMode=jvm',('--JavaHome='+$java),('--Environment=OPENMRS_APPLICATION_DATA_DIRECTORY='+$openmrsData))
Start-Service -Name $tomcatService
(Get-Service $tomcatService).WaitForStatus('Running',[TimeSpan]::FromSeconds(60))

# Application readiness must be verified before marking installation complete.
& "$PSScriptRoot\Test-UgandaEMR.ps1" -Port $tomcatPort
if (-not $?) { throw 'UgandaEMR startup verification failed.' }
$state = [ordered]@{version=$Version;managed=$true;installRoot=$InstallRoot;mysqlService=$mysqlService;tomcatService=$tomcatService;mysqlPort=$mysqlPort;tomcatPort=$tomcatPort;installedAt=(Get-Date -Format o)}
Write-Protected $stateFile ($state | ConvertTo-Json)
Write-Log 'Fresh installation completed'
