@echo off
rem =====================================================================
rem  MODALITA' GIOCO
rem  Massime prestazioni, chiude i programmi inutili, niente notifiche.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Modalita.ps1" -Modo Gioco %*
