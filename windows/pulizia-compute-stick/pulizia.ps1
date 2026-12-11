# =====================================================================
#  PULIZIA COMPUTE STICK / PC LENTI
#  Toglie app preinstallate, telemetria, servizi inutili. Crea prima un punto di ripristino.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       doppio clic su 1-PULIZIA.bat, rispondi Si, poi scrivi S
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# ==========================================================
#  Pulizia Intel Compute Stick STK1A32SC (Windows 10)
#  Mantiene: Esplora risorse, Chrome, Edge, rete cablata, RustDesk,
#            Microsoft Store e componenti di sistema.
# ==========================================================
$ErrorActionPreference = 'SilentlyContinue'
$log = Join-Path $PSScriptRoot ("log_pulizia_{0:yyyyMMdd_HHmm}.txt" -f (Get-Date))
Start-Transcript -Path $log | Out-Null

function Titolo($t){ Write-Host "`n=== $t ===" -ForegroundColor Cyan }
function Reg($path,$name,$value,$type='DWord'){
  if(!(Test-Path $path)){ New-Item -Path $path -Force | Out-Null }
  Set-ItemProperty -Path $path -Name $name -Value $value -Type $type -Force
}

Write-Host "Pulizia Compute Stick - questo script modifica Windows." -ForegroundColor Yellow
$ok = Read-Host "Procedo con la pulizia? (S/N)"
if($ok -notmatch '^[sS]'){ Write-Host "Annullato."; Stop-Transcript | Out-Null; exit }

# ---------- 1. Punto di ripristino ----------
Titolo "Punto di ripristino"
Enable-ComputerRestore -Drive "C:\"
Reg "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" "SystemRestorePointCreationFrequency" 0
Checkpoint-Computer -Description "Prima della pulizia" -RestorePointType MODIFY_SETTINGS
Write-Host "Fatto (se Windows lo consente)."

# ---------- 2. App preinstallate inutili ----------
Titolo "Rimozione app inutili"
$app = @(
 'Microsoft.3DBuilder','Microsoft.Microsoft3DViewer','Microsoft.BingNews','Microsoft.BingWeather',
 'Microsoft.BingFinance','Microsoft.BingSports','Microsoft.GetHelp','Microsoft.Getstarted',
 'Microsoft.Messaging','Microsoft.MicrosoftOfficeHub','Microsoft.MicrosoftSolitaireCollection',
 'Microsoft.MicrosoftStickyNotes','Microsoft.MixedReality.Portal','Microsoft.MSPaint',
 'Microsoft.Office.OneNote','Microsoft.OneConnect','Microsoft.People','Microsoft.Print3D',
 'Microsoft.SkypeApp','Microsoft.Wallet','Microsoft.WindowsAlarms','Microsoft.WindowsCamera',
 'microsoft.windowscommunicationsapps','Microsoft.WindowsFeedbackHub','Microsoft.WindowsMaps',
 'Microsoft.WindowsSoundRecorder','Microsoft.Xbox.TCUI','Microsoft.XboxApp',
 'Microsoft.XboxGameOverlay','Microsoft.XboxGamingOverlay','Microsoft.XboxIdentityProvider',
 'Microsoft.XboxSpeechToTextOverlay','Microsoft.YourPhone','Microsoft.ZuneMusic',
 'Microsoft.ZuneVideo','Microsoft.Windows.Photos','Microsoft.ScreenSketch','Microsoft.549981C3F5F10',
 'Microsoft.PowerAutomateDesktop','Microsoft.Todos','Clipchamp.Clipchamp','MicrosoftTeams',
 'Microsoft.GamingApp','Microsoft.WindowsMaps','Microsoft.Advertising.Xaml',
 '*CandyCrush*','*Disney*','*Spotify*','*Netflix*','*Facebook*','*Twitter*','*TikTok*',
 '*king.com*','*Dolby*','*Flipboard*','*Duolingo*','*EclipseManager*','*PandoraMedia*',
 '*Minecraft*','*HiddenCity*','*MarchofEmpires*','*BubbleWitch*','*Asphalt*'
)
foreach($a in $app){
  Get-AppxPackage -AllUsers -Name $a | ForEach-Object { Write-Host " - $($_.Name)"; Remove-AppxPackage -Package $_.PackageFullName -AllUsers }
  Get-AppxProvisionedPackage -Online | Where-Object DisplayName -like $a | ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName | Out-Null }
}

# ---------- 3. OneDrive ----------
Titolo "Disinstallazione OneDrive"
Stop-Process -Name OneDrive -Force
foreach($p in "$env:SystemRoot\SysWOW64\OneDriveSetup.exe","$env:SystemRoot\System32\OneDriveSetup.exe"){
  if(Test-Path $p){ Start-Process $p "/uninstall" -Wait }
}
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive" "DisableFileSyncNGSC" 1

# ---------- 4. Telemetria, Cortana, pubblicita, suggerimenti ----------
Titolo "Telemetria, Cortana e suggerimenti"
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry" 0
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search" "AllowCortana" 0
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search" "DisableWebSearch" 1
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsConsumerFeatures" 1
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableSoftLanding" 1
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo" "DisabledByGroupPolicy" 1
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" "EnableActivityFeed" 0
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds" "EnableFeeds" 0
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR" "AllowGameDVR" 0
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy" "LetAppsRunInBackground" 2
$cdm = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
foreach($n in 'SilentInstalledAppsEnabled','SystemPaneSuggestionsEnabled','SubscribedContent-338388Enabled',
  'SubscribedContent-338389Enabled','SubscribedContent-353694Enabled','SubscribedContent-353696Enabled',
  'SoftLandingEnabled','PreInstalledAppsEnabled','OemPreInstalledAppsEnabled','ContentDeliveryAllowed'){ Reg $cdm $n 0 }
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search" "SearchboxTaskbarMode" 0
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ShowTaskViewButton" 0
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Feeds" "ShellFeedsTaskbarViewMode" 2
Reg "HKCU:\System\GameConfigStore" "GameDVR_Enabled" 0

# ---------- 5. Servizi superflui (rete e RustDesk NON toccati) ----------
Titolo "Servizi superflui"
$serv = 'DiagTrack','dmwappushservice','SysMain','WSearch','MapsBroker','lfsvc','RetailDemo',
 'XblAuthManager','XblGameSave','XboxNetApiSvc','XboxGipSvc','WMPNetworkSvc','Fax','PhoneSvc',
 'wisvc','WerSvc','RemoteRegistry','TabletInputService','PcaSvc','DPS','WbioSrvc','icssvc','SEMgrSvc'
foreach($s in $serv){
  if(Get-Service $s){ Stop-Service $s -Force; Set-Service $s -StartupType Disabled; Write-Host " - $s disattivato" }
}
# Stampa: disattivata (riattivare con: Set-Service Spooler -StartupType Automatic)
Stop-Service Spooler -Force; Set-Service Spooler -StartupType Disabled

# Attivita pianificate di telemetria
Get-ScheduledTask -TaskPath '\Microsoft\Windows\Customer Experience Improvement Program\' | Disable-ScheduledTask | Out-Null
foreach($t in '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
 '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
 '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
 '\Microsoft\Windows\Feedback\Siuf\DmClient','\Microsoft\Windows\Maps\MapsUpdateTask',
 '\Microsoft\Windows\Windows Error Reporting\QueueReporting'){
  Disable-ScheduledTask -TaskName $t | Out-Null
}

# ---------- 6. Prestazioni ed energia ----------
Titolo "Prestazioni ed energia"
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c   # Prestazioni elevate
powercfg /change standby-timeout-ac 0
powercfg /change monitor-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
powercfg /hibernate off                                      # libera ~1,5 GB sui 32 GB
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" "VisualFXSetting" 2
Reg "HKCU:\Control Panel\Desktop" "MenuShowDelay" "0" 'String'
Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" "EnableTransparency" 0
# Niente risparmio energia sulla scheda di rete (evita che si scolleghi)
Get-NetAdapter -Physical | ForEach-Object { Disable-NetAdapterPowerManagement -Name $_.Name -NoRestart }

# ---------- 7. Windows Update: niente riavvii a sorpresa ----------
Titolo "Windows Update (aggiornamenti si, riavvii automatici no)"
$wu = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
Reg $wu "NoAutoRebootWithLoggedOnUsers" 1
Reg $wu "AUOptions" 3      # scarica e notifica per l'installazione
Reg "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config" "DODownloadMode" 0

# ---------- 8. Pulizia disco ----------
Titolo "Pulizia disco (puo richiedere vari minuti)"
Remove-Item "$env:TEMP\*" -Recurse -Force
Remove-Item "$env:SystemRoot\Temp\*" -Recurse -Force
Stop-Service wuauserv -Force
Remove-Item "$env:SystemRoot\SoftwareDistribution\Download\*" -Recurse -Force
Start-Service wuauserv
Dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase
Clear-RecycleBin -Force

# ---------- 9. Browser: niente processi in background ----------
Titolo "Impostazioni browser"
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "HideFirstRunExperience" 1
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "StartupBoostEnabled" 0
Reg "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "BackgroundModeEnabled" 0
Reg "HKLM:\SOFTWARE\Policies\Google\Chrome" "BackgroundModeEnabled" 0
Reg "HKLM:\SOFTWARE\Policies\Google\Chrome" "PromotionalTabsEnabled" 0

# ---------- 10. Verifica RustDesk ----------
Titolo "Controllo RustDesk"
$rd = Get-Service -Name 'RustDesk*'
if($rd){ Set-Service $rd.Name -StartupType Automatic; Start-Service $rd.Name; Write-Host "Servizio RustDesk: automatico e attivo." -ForegroundColor Green }
else   { Write-Host "Servizio RustDesk non trovato: in RustDesk attiva 'Installa' / 'Avvia servizio' per l'accesso senza nessuno davanti." -ForegroundColor Yellow }

Titolo "Finito"
$free = [math]::Round((Get-PSDrive C).Free/1GB,1)
Write-Host "Spazio libero su C: $free GB. Log salvato in: $log" -ForegroundColor Green
Write-Host "Riavvia il computer per completare." -ForegroundColor Green
Stop-Transcript | Out-Null
