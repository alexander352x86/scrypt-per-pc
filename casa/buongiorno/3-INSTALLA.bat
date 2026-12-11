@echo off
rem =====================================================================
rem  BUONGIORNO - installa
rem  Fa partire il buongiorno a ogni accensione del PC.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Startup')+'\Buongiorno.lnk'); $s.TargetPath='powershell.exe'; $s.Arguments='-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File \"%~dp0Buongiorno.ps1\"'; $s.WorkingDirectory='%~dp0'; $s.Save()"
echo.
echo  Fatto: il buongiorno si aprira' a ogni accensione. Per toglierlo: ANNULLA.bat
pause
