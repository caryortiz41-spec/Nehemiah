@echo off
powershell.exe -NoProfile -STA -File "%~dp0Nehemiah-GUI.ps1"
if errorlevel 1 pause
