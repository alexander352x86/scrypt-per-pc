@echo off
rem =====================================================================
rem  TROVA SERIALI PC - passo 2
rem  Avvia Trova-Seriali-PC.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
rem Avvia Trova-Seriali-PC.ps1 senza problemi di ExecutionPolicy
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Trova-Seriali-PC.ps1" %*
echo.
pause
