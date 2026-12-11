@echo off
rem =====================================================================
rem  SBLOCCA RICERCA (rapido)
rem  Quando la ricerca si blocca: la sblocca in pochi secondi senza riavviare.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
rem Da usare quando la ricerca si blocca: la sblocca in 5 secondi senza riavviare il PC
taskkill /f /im SearchHost.exe >nul 2>&1
taskkill /f /im SearchApp.exe >nul 2>&1
taskkill /f /im StartMenuExperienceHost.exe >nul 2>&1
taskkill /f /im explorer.exe >nul 2>&1
timeout /t 2 >nul
start explorer.exe
echo Ricerca sbloccata.
timeout /t 3 >nul
