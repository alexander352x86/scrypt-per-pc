@echo off
rem =====================================================================
rem  CHI E' CONNESSO - sorveglianza
rem  Resta acceso e avvisa con un fumetto quando entra un dispositivo sconosciuto.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Dispositivi-Rete.ps1" -Sorveglia %*
pause
