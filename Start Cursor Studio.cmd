@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0CursorStudio.ps1"
if errorlevel 1 (echo Cursor Studio could not complete the request. & pause)
