@echo off
rem =====================================================================
rem  DIAGNOSI PC
rem  Si riavvia come amministratore e crea il report in 'report'.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
rem Si riavvia da solo come amministratore
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Diagnosi-PC.ps1" %*
pause
