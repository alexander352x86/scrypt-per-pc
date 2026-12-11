@echo off
rem =====================================================================
rem  MODALITA' LAVORO
rem  Torna normale: piano bilanciato, notifiche, riapre i programmi.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Modalita.ps1" -Modo Lavoro %*
