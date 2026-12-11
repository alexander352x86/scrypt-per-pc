@echo off
rem =====================================================================
rem  TASTO BLOCCO - annulla
rem  Rimette Win+L come prima (blocca il PC).
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\System" /v DisableLockWorkstation /f >nul 2>&1
del "%AppData%\Microsoft\Windows\Start Menu\Programs\Startup\Tasto blocco.lnk" >nul 2>&1
taskkill /f /im AutoHotkey64.exe >nul 2>&1
echo.
echo  Fatto: il tasto di blocco torna a bloccare il PC come prima.
echo.
pause
