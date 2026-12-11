@echo off
rem =====================================================================
rem  VELOCIZZA - passo 2
rem  Da lanciare dopo la pulizia e un riavvio.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0velocizza.ps1"
pause
