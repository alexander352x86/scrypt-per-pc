@echo off
rem =====================================================================
rem  INTERNI OFFLINE - passo 2
rem  Avvia Interni-Offline-UCM.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Interni-Offline-UCM.ps1" %*
pause
