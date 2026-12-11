@echo off
rem =====================================================================
rem  INFO UCM - passo 2
rem  Avvia Info-UCM.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Info-UCM.ps1" %*
pause
