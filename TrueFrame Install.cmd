@echo off
rem TrueFrame Overlay: double-click to install it into RivaTuner Statistics Server (RTSS)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0files\install.ps1" %*
if errorlevel 1 pause
