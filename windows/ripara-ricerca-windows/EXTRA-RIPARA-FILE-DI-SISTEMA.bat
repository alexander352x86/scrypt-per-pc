@echo off
rem =====================================================================
rem  RIPARA FILE DI SISTEMA
rem  Solo DISM + SFC. Tasto destro > Esegui come amministratore.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
echo === Riparazione ricerca di Windows ===
net session >nul 2>&1
if errorlevel 1 (
  echo.
  echo Devi avviarlo come amministratore: tasto destro sul file - Esegui come amministratore.
  pause
  exit /b
)
echo.
echo [1/2] DISM: puo restare fermo al 20% o al 60% per minuti, e normale.
DISM /Online /Cleanup-Image /RestoreHealth
echo.
echo [2/2] Controllo file di sistema...
sfc /scannow
echo.
echo === Finito. Riavvia il PC (Start - Arresta - Riavvia) e prova la ricerca. ===
pause
