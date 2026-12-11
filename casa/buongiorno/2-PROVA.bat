@echo off
rem =====================================================================
rem  BUONGIORNO - prova
rem  Crea e apre subito la pagina del buongiorno.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Buongiorno.ps1" %*
