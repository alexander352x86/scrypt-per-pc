@echo off
rem =====================================================================
rem  INFO DISPOSITIVI UCM - passo 2
rem  Avvia Info-Dispositivi-UCM.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Info-Dispositivi-UCM.ps1" %*
pause
