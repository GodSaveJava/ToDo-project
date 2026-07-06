param(
    [Parameter(Mandatory = $true)]
    [string]$SshKey,

    [Parameter(Mandatory = $true)]
    [string]$EcsHost,

    [string]$User = 'admin',
    [string]$RemoteDir = '/home/admin/chatflow/backend',
    [string]$ServiceName = 'chatflow-backend',
    [string]$ComposeFile = 'docker-compose.prod.yml'
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$backendDir = Join-Path $repoRoot 'backend'

if (-not (Test-Path $SshKey)) {
    throw "SSH key not found: $SshKey"
}

function Invoke-Ssh([string[]]$RemoteCommand) {
    $target = "${User}@${EcsHost}"
    $args = @('-i', $SshKey, '-o', 'StrictHostKeyChecking=accept-new', $target, ($RemoteCommand -join ' '))
    & ssh @args
    if ($LASTEXITCODE -ne 0) { throw "ssh failed: $RemoteCommand" }
}

function Invoke-Scp([string]$LocalPath, [string]$RemotePath) {
    $target = "${User}@${EcsHost}:$RemotePath"
    $args = @('-i', $SshKey, '-o', 'StrictHostKeyChecking=accept-new', '-r', $LocalPath, $target)
    & scp @args
    if ($LASTEXITCODE -ne 0) { throw "scp failed: $LocalPath -> $RemotePath" }
}

Write-Host "==> Prepare SSH key format (OpenSSH)"
$keyForUse = Join-Path $env:TEMP 'chatflow-deploy-key.pem'
Copy-Item -Force $SshKey $keyForUse
icacls $keyForUse /inheritance:r /grant:r "${env:USERNAME}:(F)" | Out-Null
ssh-keygen -p -f $keyForUse -o -P '' -N '' | Out-Null
$SshKey = $keyForUse

Write-Host "==> Sync backend source to ${User}@${EcsHost}:${RemoteDir}"
Invoke-Ssh @("mkdir -p '$RemoteDir'")
foreach ($item in @('cmd', 'internal', 'migrations', 'go.mod', 'go.sum', 'Dockerfile', $ComposeFile, '.dockerignore')) {
    $local = Join-Path $backendDir $item
    if (-not (Test-Path $local)) { continue }
    Invoke-Scp $local "${RemoteDir}/"
}

Write-Host '==> Build linux binary on ECS and restart systemd service'
$remoteScript = @"
set -euo pipefail
cd '$RemoteDir'
export PATH=/usr/local/go/bin:/usr/bin:/bin:`$PATH
if [ -f .env.production ]; then set -a; . ./.env.production; set +a; fi
if [ -f docker-compose.yml ]; then
  docker compose -f docker-compose.yml up -d mysql redis
elif [ -f docker-compose.prod.yml ]; then
  docker compose -f docker-compose.prod.yml up -d mysql redis
fi
if command -v go >/dev/null 2>&1; then
  CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags '-s -w' -o chatflow-server ./cmd/server
else
  echo 'go not found on server'
  exit 1
fi
systemctl restart $ServiceName
sleep 2
systemctl is-active $ServiceName
curl -fsS http://127.0.0.1:8080/healthz
"@
$target = "${User}@${EcsHost}"
$remoteScript | & ssh -i $SshKey -o StrictHostKeyChecking=accept-new $target 'sudo bash -s'
if ($LASTEXITCODE -ne 0) { throw 'remote deploy failed' }

Write-Host '==> Public health check'
$health = Invoke-RestMethod -Uri "http://${EcsHost}:8080/healthz" -TimeoutSec 10
Write-Host "healthz: $($health | ConvertTo-Json -Compress)"
Write-Host 'Done.'
