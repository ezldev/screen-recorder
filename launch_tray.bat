@echo off
REM Launch the recording tray application
powershell.exe -ExecutionPolicy Bypass -File "%~dp0tray.ps1"
pause