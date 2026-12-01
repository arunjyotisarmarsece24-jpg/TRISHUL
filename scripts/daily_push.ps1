<#
.SYNOPSIS
    Verify all TRISHUL RTL + Python/GPU tests, commit daily progress, and push to GitHub.
.EXAMPLE
    .\scripts\daily_push.ps1 -Message "feat(day-003): add Kyber polynomial multiplier"
#>
param(
    [string]$Message = "",
    [switch]$SkipGpuBench
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $RepoRoot

Write-Host "[1/4] Regenerating RV32I firmware hex..." -ForegroundColor Cyan
python sw/riscv_programs/gen_trishul_firmware.py

Write-Host "[2/4] Running full RTL (iverilog) + Python verification suite..." -ForegroundColor Cyan
pytest -v

if (-not $SkipGpuBench) {
    Write-Host "[3/4] Running GPU CUDA benchmark snapshot..." -ForegroundColor Cyan
    python -m gpu.run_benchmarks
}

Write-Host "[4/4] Staging, committing, and pushing to origin/main..." -ForegroundColor Cyan
git status -s
$Changes = git status --porcelain
if (-not $Changes) {
    Write-Host "Working tree clean. Nothing new to commit." -ForegroundColor Yellow
    exit 0
}

if ([string]::IsNullOrWhiteSpace($Message)) {
    $Today = Get-Date -Format "yyyy-MM-dd"
    $Message = "chore(daily): verified RTL + GPU update ($Today)"
}

git add -A
git commit -m $Message
git push origin main
Write-Host "Successfully pushed to GitHub!" -ForegroundColor Green
