@echo off
rem =====================================================================
rem  AGGIORNA BASI DECT - passo 3
rem  Avvia Aggiorna-Basi-DECT.ps1. Prima: IP nel file 1 e firmware .bin nella cartella.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Aggiorna-Basi-DECT.ps1" %*
pause
