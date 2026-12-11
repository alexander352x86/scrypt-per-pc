@echo off
rem =====================================================================
rem  INVENTARIO PC - passo 2
rem  Avvia Inventario-PC.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Inventario-PC.ps1" %*
pause
