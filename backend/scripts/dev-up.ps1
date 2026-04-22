Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Set-Location (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location ".."

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  throw "未找到 docker。请先安装并启动 Docker Desktop，然后重试。"
}

Write-Host "==> 启动 MySQL + Redis（docker compose）"
docker compose up -d

Write-Host "==> 初始化建表（migrations/001_init.sql）"
& "$PSScriptRoot/migrate.ps1"

Write-Host "==> 完成。你可以继续：go run ./cmd/server"

