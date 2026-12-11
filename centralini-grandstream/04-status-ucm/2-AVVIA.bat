@echo off
rem =====================================================================
rem  STATUS UCM - passo 2
rem  Avvia Status-UCM.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Status-UCM.ps1" %*
pause
