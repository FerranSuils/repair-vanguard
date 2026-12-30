@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Repair-Vanguard.ps1" %*
if errorlevel 1 pause
endlocal
