@echo off
rem =====================================================================
rem  BUONGIORNO - annulla
rem  Toglie il buongiorno dall'avvio del PC.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
del "%AppData%\Microsoft\Windows\Start Menu\Programs\Startup\Buongiorno.lnk" >nul 2>&1
echo  Fatto: il buongiorno non partira' piu' all'accensione.
pause
