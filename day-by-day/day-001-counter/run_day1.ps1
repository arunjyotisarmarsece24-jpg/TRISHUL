$ErrorActionPreference = "Stop"
$DayDir = $PSScriptRoot
Set-Location $DayDir

Write-Host "=== [1/2] TRISHUL Day 001 RTL Simulation (iverilog -g2012) ===" -ForegroundColor Cyan
iverilog -g2012 -Wall -o sim_day1.vvp param_counter.sv tb_param_counter.sv
vvp sim_day1.vvp
Remove-Item -Force sim_day1.vvp -ErrorAction SilentlyContinue

Write-Host "`n=== [2/2] Day 001 Golden Model & GPU Latency Scorecard ===" -ForegroundColor Cyan
python day1_golden_and_gpu_check.py

Write-Host "`nWaveform saved: $DayDir\tb_param_counter.vcd" -ForegroundColor Green
Write-Host "Inspect visually anytime with: gtkwave `"$DayDir\tb_param_counter.vcd`"" -ForegroundColor Yellow
