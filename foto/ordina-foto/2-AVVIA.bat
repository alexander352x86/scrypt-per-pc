@echo off
rem =====================================================================
rem  ORDINA FOTO
rem  Copia foto e video nell'archivio per anno/mese, rinominati con la data dello scatto.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Ordina-Foto.ps1" %*
pause
