@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo Requesting administrator rights...
powershell -NoProfile -Command "Start-Process -FilePath 'powershell.exe' -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','\"%~dp0enable-sql-tcp.ps1\"' -Verb RunAs"
exit /b
