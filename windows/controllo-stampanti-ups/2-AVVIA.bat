@echo off
rem =====================================================================
rem  STAMPANTI E UPS - passo 2
rem  Avvia Controllo-Stampanti-UPS.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Controllo-Stampanti-UPS.ps1" %*
pause
