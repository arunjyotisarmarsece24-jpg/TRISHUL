$ErrorActionPreference = "Stop"
$DayDir = $PSScriptRoot
Set-Location $DayDir

Write-Host "=== [1/2] TRISHUL Day 002 RTL Simulation (iverilog -g2012) ===" -ForegroundColor Cyan
iverilog -g2012 -Wall -o sim_day2.vvp q16_16_alu.sv tb_q16_16_alu.sv
vvp sim_day2.vvp
Remove-Item -Force sim_day2.vvp -ErrorAction SilentlyContinue

Write-Host "`n=== [2/2] Day 002 Golden Model & GPU Quantization Audit ===" -ForegroundColor Cyan
python day2_golden_and_gpu_check.py

Write-Host "`nWaveform saved: $DayDir\tb_q16_16_alu.vcd" -ForegroundColor Green
