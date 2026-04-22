Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

param(
  [string]$Container = "chatflow-mysql",
  [string]$User = "root",
  [string]$Password = "chatflow",
  [string]$Database = "chatflow",
  [string]$MigrationPath = ".\\migrations\\001_init.sql"
)

Set-Location (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location ".."

if (-not (Test-Path $MigrationPath)) {
  throw "找不到 migration 文件：$MigrationPath"
}

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  throw "未找到 docker。请先安装并启动 Docker Desktop，然后重试。"
}

# PowerShell 不支持 `< file.sql` 重定向到 docker exec，所以用 Get-Content 管道传入。
Get-Content $MigrationPath -Raw | docker exec -i $Container mysql -u$User -p$Password $Database

