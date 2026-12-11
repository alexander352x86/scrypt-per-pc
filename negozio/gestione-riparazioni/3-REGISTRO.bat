@echo off
rem =====================================================================
rem  RIPARAZIONI - registro
rem  Elenco riparazioni, cambio stato, avviso WhatsApp, ristampa.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
start "" powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0Riparazioni.ps1" -Modo Registro
