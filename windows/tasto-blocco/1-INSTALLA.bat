@echo off
rem =====================================================================
rem  TASTO BLOCCO - installa
rem  Win+L spegne solo lo schermo invece di bloccare il PC. Installa AutoHotkey se manca.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
echo.
echo  1) Disattivo il blocco di Windows sul tasto Win+L...
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\System" /v DisableLockWorkstation /t REG_DWORD /d 1 /f >nul

echo  2) Controllo AutoHotkey...
set "AHK="
if exist "%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe" set "AHK=%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe"
if not defined AHK if exist "%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey64.exe" set "AHK=%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey64.exe"
if not defined AHK (
  echo     Non installato: lo installo ora, serve internet...
  winget install --id AutoHotkey.AutoHotkey -e --silent --accept-package-agreements --accept-source-agreements
  if exist "%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe" set "AHK=%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe"
  if exist "%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey64.exe" set "AHK=%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey64.exe"
)
if not defined AHK (
  echo.
  echo  AutoHotkey non si e' installato. Scaricalo da https://www.autohotkey.com
  echo  versione v2, installalo e rilancia questo file.
  pause
  exit /b
)

echo  3) Lo faccio partire a ogni accensione...
set "DEST=%AppData%\TastoBlocco"
mkdir "%DEST%" 2>nul
copy /y "tasto_blocco.ahk" "%DEST%\tasto_blocco.ahk" >nul
powershell -NoProfile -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Startup')+'\Tasto blocco.lnk'); $s.TargetPath='%AHK%'; $s.Arguments='\"%DEST%\tasto_blocco.ahk\"'; $s.Save()"

echo  4) Lo avvio subito...
start "" "%AHK%" "%DEST%\tasto_blocco.ahk"

echo.
echo  FATTO. Ora il tasto di blocco spegne solo lo schermo.
echo  Per tornare come prima: ANNULLA.bat
echo.
pause
