@echo off
rem =====================================================================
rem  RIORDINA DOWNLOAD - ANNULLA
rem  Rimette i file dove stavano prima dell'ultimo riordino.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Riordina-Download.ps1" -Annulla %*
pause
