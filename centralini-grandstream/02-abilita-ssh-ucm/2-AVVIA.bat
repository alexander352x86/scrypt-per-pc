@echo off
rem =====================================================================
rem  ABILITA SSH UCM - passo 2
rem  Avvia Abilita-SSH-UCM.ps1. Per spegnere l'SSH: 2-AVVIA.bat -Disattiva
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Abilita-SSH-UCM.ps1" %*
pause
