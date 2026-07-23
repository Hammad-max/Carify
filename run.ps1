# Carify one-shot launcher.
#
# Stops any existing MongoDB / backend / cloudflared, then starts a clean set
# in the background and runs the Cloudflare quick tunnel in the foreground so
# the public URL is right in front of you. Ctrl+C kills everything.
#
# Run with the wrapper:   .\run.cmd
# Or directly:            powershell -ExecutionPolicy Bypass -File .\run.ps1

$ErrorActionPreference = 'Stop'

# ---- paths ----------------------------------------------------------------
$ROOT        = Split-Path -Parent $MyInvocation.MyCommand.Definition
$MONGO_EXE   = 'C:\Users\Vuka\dev\mongodb\bin\mongod.exe'
$CLOUDFLARED = 'C:\Users\Vuka\dev\cloudflared.exe'
$DBPATH      = 'C:\Users\Vuka\dev\mongodb-data'
$LOGS        = Join-Path $ROOT '.run-logs'

New-Item -ItemType Directory -Force -Path $DBPATH | Out-Null
New-Item -ItemType Directory -Force -Path $LOGS   | Out-Null

# ---- stop anything from a previous run -----------------------------------
Write-Host 'Stopping existing carify processes (if any)...' -ForegroundColor Yellow
foreach ($port in 27017, 3000) {
  try {
    Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue |
      ForEach-Object { Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue }
  } catch {}
}
Get-Process cloudflared -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 600

# ---- MongoDB --------------------------------------------------------------
Write-Host 'Starting MongoDB...' -ForegroundColor Cyan
$mongo = Start-Process -FilePath $MONGO_EXE -ArgumentList @(
  '--dbpath',   $DBPATH,
  '--logpath',  (Join-Path $LOGS 'mongod.log'),
  '--bind_ip',  '127.0.0.1',
  '--port',     '27017'
) -PassThru -WindowStyle Hidden

$deadline = (Get-Date).AddSeconds(30)
while (-not (Test-NetConnection -ComputerName 127.0.0.1 -Port 27017 -InformationLevel Quiet -WarningAction SilentlyContinue)) {
  if ((Get-Date) -gt $deadline) { throw 'MongoDB did not come up within 30s' }
  Start-Sleep -Milliseconds 300
}
Write-Host "  MongoDB ready  (PID $($mongo.Id), logs: $LOGS\mongod.log)" -ForegroundColor Green

# ---- Node backend ---------------------------------------------------------
Write-Host 'Starting Node backend...' -ForegroundColor Cyan
$env:MONGO_URL = 'mongodb://127.0.0.1:27017/carify'
$node = Start-Process -FilePath 'node' -ArgumentList @('index.js') `
  -WorkingDirectory       (Join-Path $ROOT 'server apis') `
  -RedirectStandardOutput (Join-Path $LOGS 'backend.out.log') `
  -RedirectStandardError  (Join-Path $LOGS 'backend.err.log') `
  -PassThru -WindowStyle Hidden

$deadline = (Get-Date).AddSeconds(30)
while ($true) {
  try {
    $r = Invoke-WebRequest -Uri 'http://localhost:3000/healthz' -UseBasicParsing -TimeoutSec 1 -ErrorAction Stop
    if ($r.StatusCode -eq 200) { break }
  } catch {}
  if ((Get-Date) -gt $deadline) { throw 'Backend did not respond on /healthz within 30s' }
  Start-Sleep -Milliseconds 300
}
Write-Host "  Backend ready  (PID $($node.Id), logs: $LOGS\backend.*.log)" -ForegroundColor Green

# ---- cleanup --------------------------------------------------------------
$script:cleanedUp = $false
function Stop-All {
  if ($script:cleanedUp) { return }
  $script:cleanedUp = $true
  Write-Host "`nShutting down carify..." -ForegroundColor Yellow
  Stop-Process -Id $node.Id  -Force -ErrorAction SilentlyContinue
  Stop-Process -Id $mongo.Id -Force -ErrorAction SilentlyContinue
  Get-Process cloudflared -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Write-Host '  stopped MongoDB + backend + cloudflared' -ForegroundColor Yellow
}
Register-EngineEvent -SourceIdentifier ([System.Management.Automation.PsEngineEvent]::Exiting) -Action { Stop-All } | Out-Null

# ---- cloudflared in foreground -------------------------------------------
Write-Host ''
Write-Host 'Starting Cloudflare quick tunnel — the public URL prints below.' -ForegroundColor Cyan
Write-Host 'Press Ctrl+C to stop MongoDB + backend + tunnel together.'        -ForegroundColor DarkGray
Write-Host ''
try {
  & $CLOUDFLARED tunnel --url http://localhost:3000
} finally {
  Stop-All
}
