@echo off
rem =====================================================================
rem  ABILITA SSH BASI DECT - passo 2
rem  Avvia Abilita-SSH-Grandstream.ps1 (prima riempi 1-INDIRIZZI-IP.txt).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Abilita-SSH-Grandstream.ps1" %*
pause
