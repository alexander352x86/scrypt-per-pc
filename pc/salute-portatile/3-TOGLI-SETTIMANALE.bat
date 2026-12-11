@echo off
rem =====================================================================
rem  SALUTE DEL PORTATILE - togli controllo automatico
rem  Toglie il controllo del lunedi'.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
rem Si riavvia da solo come amministratore
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
cd /d "%~dp0"
schtasks /Delete /TN "Salute portatile" /F
pause
