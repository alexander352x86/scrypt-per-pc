@echo off
rem =====================================================================
rem  INFO BASI DECT - passo 2
rem  Avvia Info-Basi-DECT.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Info-Basi-DECT.ps1" %*
pause
