param(
    [Parameter(Mandatory = $true)]
    [string]$SshKey,

    [string]$Host = '47.95.242.29',
    [string]$User = 'root',
    [string]$RemoteDir = '/opt/chatflow/backend'
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$backendDir = Join-Path $repoRoot 'backend'

if (-not (Test-Path $SshKey)) {
    throw "SSH key not found: $SshKey"
}

$sshTarget = "${User}@${Host}"
$sshArgs = @('-i', $SshKey, '-o', 'StrictHostKeyChecking=accept-new')

Write-Host "==> Sync backend to $sshTarget:$RemoteDir"
ssh @sshArgs $sshTarget "mkdir -p '$RemoteDir'"
scp @sshArgs -r `
    (Join-Path $backendDir 'cmd') `
    (Join-Path $backendDir 'internal') `
    (Join-Path $backendDir 'migrations') `
    (Join-Path $backendDir 'go.mod') `
    (Join-Path $backendDir 'go.sum') `
    (Join-Path $backendDir 'Dockerfile') `
    (Join-Path $backendDir 'docker-compose.prod.yml') `
    (Join-Path $backendDir '.dockerignore') `
    "${sshTarget}:${RemoteDir}/"

Write-Host '==> Rebuild and restart backend container'
ssh @sshArgs $sshTarget @"
set -e
cd '$RemoteDir'
if [ ! -f .env.production ]; then
  echo 'Missing .env.production on server. Copy from .env.production.example and fill secrets first.'
  exit 1
fi
docker compose --env-file .env.production -f docker-compose.prod.yml up -d --build
curl -fsS http://127.0.0.1:8080/healthz
"@

Write-Host '==> Remote health check'
try {
    $health = Invoke-RestMethod -Uri "http://${Host}:8080/healthz" -TimeoutSec 10
    Write-Host "Public healthz: $($health | ConvertTo-Json -Compress)"
} catch {
    Write-Warning "Public health check failed: $($_.Exception.Message)"
}

Write-Host 'Done. Verify panelHint with a logged-in analyze call.'
