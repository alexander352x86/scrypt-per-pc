@echo off
rem =====================================================================
rem  CONTROLLA RAM - passo 3
rem  Mostra quanta RAM e' usata e i 15 programmi che ne usano di piu'.
rem  Leggi README.md in questa cartella prima di usarlo.
rem =====================================================================
powershell -NoProfile -Command "$os=Get-CimInstance Win32_OperatingSystem; $t=[math]::Round($os.TotalVisibleMemorySize/1MB,2); $u=[math]::Round(($os.TotalVisibleMemorySize-$os.FreePhysicalMemory)/1MB,2); Write-Host \"RAM usata: $u GB su $t GB`n\"; Get-Process | Group-Object ProcessName | %% { [pscustomobject]@{Programma=$_.Name; MB=[math]::Round(($_.Group|Measure-Object WorkingSet64 -Sum).Sum/1MB)} } | Sort-Object MB -Descending | Select-Object -First 15 | Format-Table -AutoSize"
pause
