@echo off
rem =====================================================================
rem  CHI E' CONNESSO - scansione
rem  Mostra tutti i dispositivi della rete e chiede un nome per i nuovi.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Dispositivi-Rete.ps1" %*
pause
