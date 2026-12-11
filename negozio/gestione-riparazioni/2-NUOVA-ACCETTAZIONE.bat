@echo off
rem =====================================================================
rem  RIPARAZIONI - nuova accettazione
rem  Apre la finestra per registrare un dispositivo lasciato dal cliente.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
start "" powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0Riparazioni.ps1" -Modo Nuova
