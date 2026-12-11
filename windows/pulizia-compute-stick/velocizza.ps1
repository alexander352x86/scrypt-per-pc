# =====================================================================
#  VELOCIZZA (dopo la pulizia)
#  Toglie programmi all'avvio, effetti grafici, alleggerisce browser e Defender.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       doppio clic su 2-VELOCIZZA.bat, rispondi Si, poi scrivi S
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# ==========================================================
#  Velocizza Intel Compute Stick STK1A32SC (2 GB RAM)
#  Da usare DOPO pulizia.ps1. Non tocca: Esplora risorse,
#  Chrome, Edge, rete, RustDesk, Windows Defender, Windows Update.
# ==========================================================
$ErrorActionPreference = 'SilentlyContinue'
$log = Join-Path $PSScriptRoot ("log_velocizza_{0:yyyyMMdd_HHmm}.txt" -f (Get-Date))
Start-Transcript -Path $log | Out-Null

function Titolo($t){ Write-Host "`n=== $t ===" -ForegroundColor Cyan }
function Reg($path,$name,$value,$type='DWord'){
  if(!(Test-Path $path)){ New-Item -Path $path -Force | Out-Null }
  Set-ItemProperty -Path $path -Name $name -Value $value -Type $type -Force
}
function StatoRAM($quando){
  $os = Get-CimInstance Win32_OperatingSystem
  $tot = [math]::Round($os.TotalVisibleMemorySize/1MB,2)
  $usata = [math]::Round(($os.TotalVisibleMemorySize-$os.FreePhysicalMemory)/1MB,2)
  Write-Host "`nRAM $quando : $usata GB usati su $tot GB" -ForegroundColor Yellow
  Write-Host "Programmi che usano piu memoria:"
  Get-Process | Group-Object ProcessName | ForEach-Object {
    [pscustomobject]@{ Programma=$_.Name; MB=[math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum/1MB) }
  } | Sort-Object MB -Descending | Select-Object -First 12 | Format-Table -AutoSize | Out-String | Write-Host
}

Write-Host "Velocizza Compute Stick - questo script modifica Windows." -ForegroundColor Yellow
$ok = Read-Host "Procedo? (S/N)"
if($ok -notmatch '^[sS]'){ Write-Host "Annullato."; Stop-Transcript | Out-Null; exit }

StatoRAM "PRIMA"

# ---------- 1. Punto di ripristino ----------
Titolo "Punto di ripristino"
Enable-ComputerRestore -Drive "C:\"
Reg "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" "SystemRestorePointCreationFrequency" 0
Checkpoint-Computer -Description "Prima di Velocizza" -RestorePointType MODIFY_SETTINGS

# ---------- 2. Programmi in avvio automatico ----------
# Li disattiva come fa Gestione attivita (si riattivano da li, scheda Avvio).
Titolo "Programmi in avvio automatico"
$tieni = 'RustDesk','SecurityHealth','Windows Defender','WindowsDefender','Realtek','RtkAudio','IAStor','igfx','Intel'
$disab = [byte[]](3,0,0,0,0,0,0,0,0,0,0,0)
$sorgenti = @(
  @{Run='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run';             App='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'},
  @{Run='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run';             App='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'},
  @{Run='HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; App='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'}
)
foreach($s in $sorgenti){
  $k = Get-Item $s.Run
  if(!$k){ continue }
  foreach($n in $k.Property){
    $val = "$n $($k.GetValue($n))"
    if($tieni | Where-Object { $val -like "*$_*" }){ Write-Host " = tengo: $n" -ForegroundColor Green; continue }
    if(!(Test-Path $s.App)){ New-Item $s.App -Force | Out-Null }
    Set-ItemProperty -Path $s.App -Name $n -Value $disab -Type Binary -Force
    Write-Host " - disattivato: $n"
  }
}
# Collegamenti nella cartella Esecuzione automatica (tranne RustDesk)
foreach($cart in [Environment]::GetFolderPath('Startup'),[Environment]::GetFolderPath('CommonStartup')){
  Get-ChildItem $cart -File | Where-Object { $_.Name -notlike '*RustDesk*' -and $_.Name -ne 'desktop.ini' } | ForEach-Object {
    $bk = Join-Path $cart 'disattivati'; New-Item $bk -ItemType Directory -Force | Out-Null
    Move-Item $_.FullName $bk -Force; Write-Host " - spostato in 'disattivati': $($_.Name)"
  }
}

# ---------- 3. Altri servizi in background ----------
Titolo "Altri servizi in background"
$serv = 'TrkWks','stisvc','FrameServer','SensorService','SensrSvc','SensorDataService','AJRouter',
 'CscService','SSDPSRV','upnphost','WpcMonSvc','diagnosticshub.standardcollector.service','CDPSvc',
 'NetTcpPortSharing','SharedAccess','WalletService','MessagingService','lltdsvc','QWAVE','wercplsupport'
foreach($s in $serv){
  if(Get-Service $s){ Stop-Service $s -Force; Set-Service $s -StartupType Disabled; Write-Host " - $s" }
}
# Servizi "per utente" (sincronizzazione Posta/Contatti, dispositivi collegati)
foreach($s in 'OneSyncSvc','PimIndexMaintenanceSvc','CDPUserSvc','MessagingService'){
  $p = "HKLM:\SYSTEM\CurrentControlSet\Services\$s"
  if(Test-Path $p){ Set-ItemProperty $p -Name Start -Value 4; Write-Host " - $s (per utente)" }
}

# ---------- 4. Effetti grafici al minimo ----------
Titolo "Effetti grafici al minimo"
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" "VisualFXSetting" 3
Reg "HKCU:\Control Panel\Desktop" "UserPreferencesMask" ([byte[]](0x90,0x12,0x03,0x80,0x10,0,0,0)) 'Binary'
Reg "HKCU:\Control Panel\Desktop" "DragFullWindows" "0" 'String'
Reg "HKCU:\Control Panel\Desktop\WindowMetrics" "MinAnimate" "0" 'String'
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarAnimations" 0
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ListviewAlphaSelect" 0
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ListviewShadow" 0
Reg "HKCU:\Software\Microsoft\Windows\DWM" "EnableAeroPeek" 0
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" "EnableTransparency" 0
# Sfondo nero tinta unita (risparmia RAM e GPU)
Reg "HKCU:\Control Panel\Desktop" "Wallpaper" "" 'String'
Reg "HKCU:\Control Panel\Colors" "Background" "0 0 0" 'String'
# Niente notifiche "suggerimenti" e app in background
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" "GlobalUserDisabled" 1
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search" "BackgroundAppGlobalToggle" 0
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement" "ScoobeSystemSettingEnabled" 0

# ---------- 5. Chrome ed Edge leggeri ----------
Titolo "Chrome ed Edge in modalita risparmio memoria"
foreach($b in 'HKLM:\SOFTWARE\Policies\Google\Chrome','HKLM:\SOFTWARE\Policies\Microsoft\Edge'){
  Reg $b "HighEfficiencyModeEnabled" 1      # Risparmio memoria: scarica le schede inattive
  Reg $b "MemorySaverModeSavings" 2         # livello massimo
  Reg $b "BackgroundModeEnabled" 0          # si chiude davvero quando lo chiudi
  Reg $b "MetricsReportingEnabled" 0
  Reg $b "SpellcheckEnabled" 0
}
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "StartupBoostEnabled" 0
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "EfficiencyMode" 1
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "HubsSidebarEnabled" 0
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "ShowRecommendationsEnabled" 0
# Aggiornamenti di Chrome/Edge: restano attivi (sicurezza)

# ---------- 6. Windows Defender: protetto ma piu leggero ----------
Titolo "Windows Defender piu leggero"
Set-MpPreference -ScanAvgCPULoadFactor 20             # max 20% CPU durante le scansioni
Set-MpPreference -EnableLowCpuPriority $true
Set-MpPreference -ScanScheduleDay 1 -ScanScheduleTime 03:00:00   # scansione la domenica alle 3
Set-MpPreference -DisableCatchupQuickScan $true
Set-MpPreference -SubmitSamplesConsent 2

# ---------- 7. Memoria virtuale ----------
Titolo "Memoria virtuale (file di paging)"
$liberoGB = [math]::Floor((Get-PSDrive C).Free/1GB)
if($liberoGB -ge 6){
  $cs = Get-CimInstance Win32_ComputerSystem
  Set-CimInstance -InputObject $cs -Property @{AutomaticManagedPagefile=$false} | Out-Null
  Get-CimInstance Win32_PageFileSetting | Remove-CimInstance
  New-CimInstance -ClassName Win32_PageFileSetting -Property @{Name='C:\pagefile.sys'; InitialSize=[uint32]2048; MaximumSize=[uint32]4096} | Out-Null
  Write-Host "File di paging fisso: 2-4 GB (evita rallentamenti quando la RAM e piena)."
} else {
  Write-Host "Solo $liberoGB GB liberi: lascio il file di paging gestito da Windows." -ForegroundColor Yellow
}
# Compressione della memoria: utile con poca RAM, la lascio attiva
Enable-MMAgent -MemoryCompression

# ---------- 8. Rete e sistema ----------
Titolo "Ritocchi di sistema"
Reg "HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" 38   # priorita al programma in primo piano
Reg "HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters" "IRPStackSize" 20
Reg "HKCU:\Control Panel\Desktop" "AutoEndTasks" "1" 'String'
Reg "HKCU:\Control Panel\Desktop" "WaitToKillAppTimeout" "3000" 'String'
Reg "HKCU:\Control Panel\Desktop" "HungAppTimeout" "3000" 'String'
Reg "HKLM:\SYSTEM\CurrentControlSet\Control" "WaitToKillServiceTimeout" "3000" 'String'
Reg "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "DisableAutomaticRestartSignOn" 1
# Niente "Ultimo accesso" sui file (meno scritture sulla memoria eMMC)
fsutil behavior set disablelastaccess 1 | Out-Null
# Cancella file temporanei di nuovo
Remove-Item "$env:TEMP\*" -Recurse -Force
Remove-Item "$env:SystemRoot\Temp\*" -Recurse -Force
Remove-Item "$env:SystemRoot\Prefetch\*" -Force

Titolo "Finito"
StatoRAM "ADESSO (prima del riavvio)"
$free = [math]::Round((Get-PSDrive C).Free/1GB,1)
Write-Host "Spazio libero su C: $free GB. Log: $log" -ForegroundColor Green
Write-Host "RIAVVIA: il guadagno vero di RAM si vede dopo il riavvio." -ForegroundColor Green
Write-Host "Per vedere di nuovo la RAM dopo il riavvio: doppio clic su CONTROLLA_RAM.bat" -ForegroundColor Green
Stop-Transcript | Out-Null
