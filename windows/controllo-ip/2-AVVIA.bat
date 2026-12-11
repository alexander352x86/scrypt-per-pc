@echo off
rem =====================================================================
rem  CONTROLLO IP - passo 2
rem  Avvia controlla_ip.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0controlla_ip.ps1"
echo.
pause
