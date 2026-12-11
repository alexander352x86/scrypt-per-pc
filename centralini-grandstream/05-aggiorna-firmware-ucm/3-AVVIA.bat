@echo off
rem =====================================================================
rem  AGGIORNA FIRMWARE UCM - passo 3
rem  Avvia Aggiorna-UCM.ps1. Prima: IP nel file 1 e firmware .bin nella cartella.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Aggiorna-UCM.ps1" %*
pause
