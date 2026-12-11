@echo off
rem =====================================================================
rem  RIPARA RICERCA - passo 1
rem  Non serve amministratore. Dopo lancia 2-RIPARA-RICERCA-ADMIN.bat.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Ripara-Ricerca-Utente.ps1"
pause
