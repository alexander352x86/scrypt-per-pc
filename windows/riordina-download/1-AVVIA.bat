@echo off
rem =====================================================================
rem  RIORDINA DOWNLOAD
rem  Ti mostra cosa farebbe e lo fa solo se scrivi SI.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Riordina-Download.ps1" %*
pause
