@echo off
title TRISHUL Verification Dashboard
cd /d "%~dp0"
echo Launching TRISHUL Verification ^& Waveform Dashboard...
python run_dashboard.py
pause
