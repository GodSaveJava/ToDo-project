param(
  [string]$Container = "chatflow-mysql",
  [string]$User = "root",
  [string]$Password = "chatflow",
  [string]$Database = "chatflow",
  [string]$MigrationPath = ".\\migrations\\001_init.sql"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Set-Location (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location ".."

if (-not (Test-Path $MigrationPath)) {
  throw "Migration file not found: $MigrationPath"
}

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  throw "docker not found. Install Docker Desktop and make sure it is running."
}

docker inspect $Container *> $null
if ($LASTEXITCODE -ne 0) {
  throw "container not found: $Container"
}

# Wait until MySQL inside container is ready.
$maxAttempts = 30
$ready = $false
for ($i = 1; $i -le $maxAttempts; $i++) {
  docker exec -e MYSQL_PWD="$Password" $Container mysqladmin ping -h127.0.0.1 -u$User --silent 2>$null
  if ($LASTEXITCODE -eq 0) {
    $ready = $true
    break
  }
  Start-Sleep -Seconds 2
}

if (-not $ready) {
  Write-Host "MySQL did not become ready in time. Recent container logs:" -ForegroundColor Yellow
  docker logs --tail 80 $Container
  throw "mysql not ready: $Container"
}

# PowerShell does not support '< file.sql' redirection into docker exec.
# Use a pipeline instead.
Get-Content $MigrationPath -Raw | docker exec -e MYSQL_PWD="$Password" -i $Container mysql -u$User $Database 2>$null
if ($LASTEXITCODE -ne 0) {
  Write-Host "Migration command failed. Recent container logs:" -ForegroundColor Yellow
  docker logs --tail 80 $Container
  throw "docker exec mysql migration failed"
}
