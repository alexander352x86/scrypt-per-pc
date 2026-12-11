@echo off
rem =====================================================================
rem  PULIZIA - passo 1
rem  Si riavvia da solo come amministratore e lancia pulizia.ps1.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
:: Si rilancia come amministratore se serve
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0pulizia.ps1"
pause
