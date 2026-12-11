@echo off
rem =====================================================================
rem  DEBLOAT TV - passo 3
rem  Avvia Debloat-TV.ps1. Opzioni: -Elenco, -Ripristina
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Debloat-TV.ps1" %*
pause
