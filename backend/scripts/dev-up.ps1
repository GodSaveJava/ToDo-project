Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Set-Location (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location ".."

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  throw "docker not found. Install Docker Desktop and make sure it is running."
}

Write-Host "==> Starting MySQL + Redis (docker compose)"
docker compose up -d
if ($LASTEXITCODE -ne 0) {
  throw "docker compose up failed"
}

Write-Host "==> Applying migration (migrations/001_init.sql)"
& "$PSScriptRoot/migrate.ps1"
if ($LASTEXITCODE -ne 0) {
  throw "migration failed"
}

Write-Host "==> Done. You can run: go run ./cmd/server"
