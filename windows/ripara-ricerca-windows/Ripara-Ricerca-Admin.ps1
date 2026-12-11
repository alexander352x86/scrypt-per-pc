# =====================================================================
#  RIPARA RICERCA WINDOWS - parte 2 (amministratore)
#  Blocca la ricerca web per tutto il PC, ricostruisce l'indice, ripara i file di sistema.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       doppio clic su 2-RIPARA-RICERCA-ADMIN.bat e rispondi Si
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Ripara-Ricerca-Admin.ps1
# Parte 2 (SERVE amministratore): blocca la ricerca web per tutto il PC (criteri),
# ricostruisce da zero l'indice di ricerca e ripara i file di sistema (DISM + SFC).
$ErrorActionPreference = 'Continue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { Write-Host "ERRORE: questo script va avviato come amministratore." -ForegroundColor Red; Read-Host "Invio per chiudere"; exit 1 }

function Set-Val($path, $name, $value) {
    if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
    New-ItemProperty -Path $path -Name $name -Value $value -PropertyType DWord -Force | Out-Null
    Write-Host ("  OK  {0}\{1} = {2}" -f $path, $name, $value)
}
Write-Host "== 1/3 Criteri per tutto il PC: niente ricerca web =="
Set-Val 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableWebSearch' 1
Set-Val 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'ConnectedSearchUseWeb' 0
Set-Val 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCloudSearch' 0
Set-Val 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB' 0
Set-Val 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1

Write-Host ""
Write-Host "== 2/3 Ricostruisco l'indice di ricerca da zero =="
Stop-Service WSearch -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3
Set-Val 'HKLM:\SOFTWARE\Microsoft\Windows Search' 'SetupCompletedSuccessfully' 0
sc.exe config WSearch start= delayed-auto | Out-Null
Start-Service WSearch -ErrorAction SilentlyContinue
Write-Host ("  Servizio Windows Search: " + (Get-Service WSearch).Status)
Write-Host "  L'indice si ricostruisce da solo in background (anche 30-60 minuti)."

Write-Host ""
$r = Read-Host "== 3/3 Riparo i file di sistema (DISM + SFC, 15-30 minuti)? Scrivi SI per farlo"
if ($r -eq 'SI') {
    DISM /Online /Cleanup-Image /RestoreHealth
    sfc /scannow
} else { Write-Host "  Saltato." }
Write-Host ""
Write-Host "Fatto. RIAVVIA IL PC per completare."
Read-Host "Invio per chiudere"
