@echo off
title TRISHUL Daily Verify and GitHub Push
cd /d "%~dp0.."

echo [1/3] Regenerating RV32I firmware hex...
python sw\riscv_programs\gen_trishul_firmware.py
if errorlevel 1 (
    echo ERROR: Firmware generation failed!
    pause
    exit /b 1
)

echo [2/3] Running full RTL + Python verification suite (pytest -v)...
pytest -v
if errorlevel 1 (
    echo ERROR: Tests failed! Push aborted.
    pause
    exit /b 1
)

echo [3/3] Checking git status and pushing to origin/main...
git status -s
set /p commit_msg="Enter commit message (leave blank for auto daily message): "
if "%commit_msg%"=="" (
    for /f "tokens=1-4 delims=/ " %%a in ("%date%") do set today=%%d-%%b-%%c
    set commit_msg=chore(daily): verified TRISHUL RTL + GPU update
)

git add -A
git commit -m "%commit_msg%"
git push origin main
if errorlevel 1 (
    echo ERROR: git push failed!
    pause
    exit /b 1
)

echo.
echo SUCCESS: Verified and pushed to GitHub!
pause
