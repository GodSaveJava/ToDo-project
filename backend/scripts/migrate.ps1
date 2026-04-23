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

# PowerShell does not support '< file.sql' redirection into docker exec.
# Use a pipeline instead.
Get-Content $MigrationPath -Raw | docker exec -i $Container mysql -u$User -p$Password $Database
if ($LASTEXITCODE -ne 0) {
  throw "docker exec mysql migration failed"
}
