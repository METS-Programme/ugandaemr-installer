Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:DataRoot = Join-Path $env:ProgramData 'UgandaEMR'
$script:LogDir = Join-Path $script:DataRoot 'logs'
$script:LogPath = Join-Path $script:LogDir ('setup-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
function Write-Log([string]$Message) {
    New-Item -ItemType Directory -Force -Path $script:LogDir | Out-Null
    $line = ('[{0}] {1}' -f (Get-Date -Format o), $Message)
    Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8
    Write-Output $line
}
function Assert-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Administrator privileges required.' }
}
function Assert-FreeSpace([string]$Path, [int64]$MinBytes) {
    $absolute = [IO.Path]::GetFullPath($Path)
    $drive = [IO.Path]::GetPathRoot($absolute)
    $info = New-Object IO.DriveInfo($drive)
    if ($info.AvailableFreeSpace -lt $MinBytes) { throw "Insufficient disk space on $drive" }
}
function Assert-PortAvailable([int]$Port) {
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, $Port)
    try { $listener.Start() } catch { throw "Port $Port is already in use; refusing to interfere with existing service." } finally { $listener.Stop() }
}
function Assert-File([string]$Path) { if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Missing required offline payload: $Path" } }
function Expand-Payload([string]$Zip, [string]$Destination) {
    Assert-File $Zip
    if (Test-Path $Destination) { throw "Destination already exists: $Destination" }
    New-Item -ItemType Directory -Force -Path $Destination | Out-Null
    Expand-Archive -LiteralPath $Zip -DestinationPath $Destination -Force
    $children = @(Get-ChildItem -LiteralPath $Destination -Force)
    if ($children.Count -eq 1 -and $children[0].PSIsContainer) {
        $nested = $children[0].FullName
        Get-ChildItem -LiteralPath $nested -Force | Move-Item -Destination $Destination
        Remove-Item -LiteralPath $nested -Force -Recurse
    }
}
function Invoke-Checked([string]$File, [string[]]$Arguments) {
    Write-Log "Running: $([IO.Path]::GetFileName($File)) [arguments redacted]"
    & $File @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Command failed: $([IO.Path]::GetFileName($File)), exit $LASTEXITCODE" }
}
function New-Secret([int]$Length = 32) {
    $alphabet = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-' 
    $bytes = [byte[]]::new($Length)
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    -join ($bytes | ForEach-Object { $alphabet[($_ % $alphabet.Length)] })
}
function Write-Protected([string]$File, [string]$Content) {
    $directory = Split-Path -Parent $File
    New-Item -ItemType Directory -Force -Path $directory | Out-Null
    [IO.File]::WriteAllText($File, $Content, [Text.UTF8Encoding]::new($false))
    & icacls.exe $File /inheritance:r /grant:r '*S-1-5-18:F' '*S-1-5-32-544:F' | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Could not secure $File with ACLs." }
}
