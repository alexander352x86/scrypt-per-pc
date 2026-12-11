@echo off
rem =====================================================================
rem  RIPARA RICERCA - passo 2
rem  Chiede i permessi di amministratore e lancia Ripara-Ricerca-Admin.ps1.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
powershell -NoProfile -Command "Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File ""%~dp0Ripara-Ricerca-Admin.ps1""'"
