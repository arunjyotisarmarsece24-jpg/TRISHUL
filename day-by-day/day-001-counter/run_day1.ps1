$ErrorActionPreference = "Stop"
$DayDir = $PSScriptRoot
Set-Location $DayDir

Write-Host "=== TRISHUL Day 001: Parameterized Counter (HFT Timer + PQC Watchdog) ===" -ForegroundColor Cyan
iverilog -g2012 -Wall -o sim_day1.vvp param_counter.sv tb_param_counter.sv
vvp sim_day1.vvp
Remove-Item -Force sim_day1.vvp, tb_param_counter.vcd -ErrorAction SilentlyContinue

python day1_golden_and_gpu_check.py
