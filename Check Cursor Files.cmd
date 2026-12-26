@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0CursorStudio.ps1" -DiagnoseOnly
pause
