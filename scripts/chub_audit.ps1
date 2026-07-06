$ErrorActionPreference = 'Stop'

Set-Location (Split-Path -Parent $PSCommandPath)
Set-Location ..

$stamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$outDir = Join-Path $PWD "docs\\.audit"
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
$outFile = Join-Path $outDir "context_hub_audit_$stamp.txt"

function Write-Log([string]$line) {
  $line | Tee-Object -FilePath $outFile -Append
}

Write-Log "== Context Hub Audit =="
Write-Log ("Time: " + (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"))
Write-Log ("CWD: " + $PWD.Path)
Write-Log ""

Write-Log "== chub version =="
try {
  Write-Log (chub --cli-version)
} catch {
  Write-Log "chub not found. Install: npm install -g @aisuite/chub"
  exit 1
}
Write-Log ""

Write-Log "== chub update =="
chub update | ForEach-Object { Write-Log $_ }
Write-Log ""

$queries = @(
  "flutter record",
  "dio formdata",
  "gin multipart",
  "tencent asr",
  "speech-to-text"
)

foreach ($q in $queries) {
  Write-Log ("== search: " + $q + " ==")
  chub search $q --limit 20 | ForEach-Object { Write-Log $_ }
  Write-Log ""
}

Write-Log ("Saved: " + $outFile)
