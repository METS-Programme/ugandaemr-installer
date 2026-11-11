param([int]$Port=8080,[int]$Attempts=24,[int]$DelaySeconds=5)
. "$PSScriptRoot\Common.ps1"
$uri = "http://127.0.0.1:$Port/openmrs/"
for ($n=1; $n -le $Attempts; $n++) {
  try {
    $response = Invoke-WebRequest -Uri $uri -UseBasicParsing -TimeoutSec 8 -MaximumRedirection 5
    if ([int]$response.StatusCode -ge 200 -and [int]$response.StatusCode -lt 400) {
      Write-Log "HTTP readiness response $($response.StatusCode) from $uri"
      return
    }
  } catch { Write-Log "Readiness probe $n/$Attempts not ready" }
  Start-Sleep -Seconds $DelaySeconds
}
throw "UgandaEMR did not return successful HTTP response at $uri. Inspect Tomcat logs."
