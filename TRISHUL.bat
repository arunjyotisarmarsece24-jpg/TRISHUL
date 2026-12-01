@echo off
title TRISHUL - ECE/VLSI & GPU Control Center
cd /d "%~dp0"

:MENU
cls
echo ============================================================================
echo   TRISHUL - Trusted Reconfigurable Security Hardware (RISC-V + PQC + HFT)
echo ============================================================================
echo.
echo   [1] Launch Live Verification ^& VCD Waveform Dashboard (Browser)
echo   [2] Run Day 001 Standalone (Param Counter RTL + VCD + GPU Latency)
echo   [3] Run Full Verification Suite (pytest -v: all RTL + SoC + GPU tests)
echo   [4] Run GPU CUDA Benchmarks (PQC NTT + HFT Monte Carlo VaR)
echo   [5] Open Day 001 Waveform in GTKWave
echo   [6] Verify ^& Push Today's Changes to GitHub
echo   [0] Exit
echo.
set /p choice="Select an option [0-6]: "

if "%choice%"=="1" goto DASHBOARD
if "%choice%"=="2" goto DAY1
if "%choice%"=="3" goto PYTEST
if "%choice%"=="4" goto GPU
if "%choice%"=="5" goto GTKWAVE
if "%choice%"=="6" goto PUSH
if "%choice%"=="0" exit /b 0
goto MENU

:DASHBOARD
echo.
echo Starting TRISHUL Dashboard on http://127.0.0.1:8050 ...
python run_dashboard.py
pause
goto MENU

:DAY1
echo.
call "%~dp0day-by-day\day-001-counter\run_day1.bat"
goto MENU

:PYTEST
echo.
pytest -v
echo.
pause
goto MENU

:GPU
echo.
python -m gpu.run_benchmarks
echo.
pause
goto MENU

:GTKWAVE
if not exist "%~dp0day-by-day\day-001-counter\tb_param_counter.vcd" (
    echo Generating Day 001 VCD first...
    call "%~dp0day-by-day\day-001-counter\run_day1.bat"
)
start "" gtkwave "%~dp0day-by-day\day-001-counter\tb_param_counter.vcd"
goto MENU

:PUSH
call "%~dp0scripts\daily_push.bat"
goto MENU
