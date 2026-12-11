@echo off
rem =====================================================================
rem  CAMBIO PASSWORD BASI DECT - passo 2
rem  Avvia Cambio-Password-Basi-DECT.ps1 (prima compila 1-TABELLA-PASSWORD.csv).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Cambio-Password-Basi-DECT.ps1" %*
pause
