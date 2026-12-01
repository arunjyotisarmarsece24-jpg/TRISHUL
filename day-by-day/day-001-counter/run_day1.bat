@echo off
title TRISHUL Day 001 - Parameterized Counter
cd /d "%~dp0"

echo === [1/2] TRISHUL Day 001 RTL Simulation (iverilog -g2012) ===
iverilog -g2012 -Wall -o sim_day1.vvp param_counter.sv tb_param_counter.sv
if errorlevel 1 (
    echo ERROR: iverilog compilation failed!
    pause
    exit /b 1
)

vvp sim_day1.vvp
if errorlevel 1 (
    echo ERROR: simulation failed!
    del /q sim_day1.vvp 2>nul
    pause
    exit /b 1
)
del /q sim_day1.vvp 2>nul

echo.
echo === [2/2] Day 001 Golden Model ^& GPU Latency Scorecard ===
python day1_golden_and_gpu_check.py
if errorlevel 1 (
    echo ERROR: Python/GPU check failed!
    pause
    exit /b 1
)

echo.
echo Waveform saved: "%~dp0tb_param_counter.vcd"
echo Tip: Double-click TRISHUL.bat and choose [5] to open in GTKWave, or [1] for browser view.
echo.
pause
