@echo off
rem TrueFrame Overlay: double-click to remove it and restore your previous RTSS settings
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0files\install.ps1" -Uninstall %*
if errorlevel 1 pause
