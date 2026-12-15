@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"

if not exist ".venv\Scripts\python.exe" (
    py -3 -m venv .venv
    if errorlevel 1 python -m venv .venv
)

if not exist ".venv\Scripts\python.exe" (
    echo [ERROR] Python 3.11-3.13 was not found.
    echo Install Python from https://www.python.org/downloads/ and try again.
    pause
    exit /b 1
)

".venv\Scripts\python.exe" -c "import winrt.windows.media.control" >nul 2>nul
if errorlevel 1 (
    echo [setup] Installing SMTC dependency...
    ".venv\Scripts\python.exe" -m pip install -r requirements.txt
)

".venv\Scripts\python.exe" server.py %*
pause
