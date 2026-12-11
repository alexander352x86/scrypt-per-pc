@echo off
rem =====================================================================
rem  SALUTE DEL PORTATILE - controllo automatico
rem  Lo fa ogni lunedi' alle 10 e ti avvisa solo se c'e' un problema.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
rem Si riavvia da solo come amministratore
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
cd /d "%~dp0"
schtasks /Create /TN "Salute portatile" /TR "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File \"%~dp0Salute-Portatile.ps1\" -Silenzioso" /SC WEEKLY /D MON /ST 10:00 /RL HIGHEST /IT /F
echo.
echo  Fatto: controllo automatico ogni lunedi' alle 10. Per toglierlo: 3-TOGLI-SETTIMANALE.bat
pause
