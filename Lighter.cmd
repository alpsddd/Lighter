@echo off
chcp 65001 >nul
if not exist "%~dp0Lighter.ps1" (
  echo Lighter.ps1 bulunamadi. Once zip dosyasinin tamamini bir klasore cikar.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Lighter.ps1"
if errorlevel 1 pause
