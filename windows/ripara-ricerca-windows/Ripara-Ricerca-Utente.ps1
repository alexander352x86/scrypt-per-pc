# =====================================================================
#  RIPARA RICERCA WINDOWS - parte 1 (utente)
#  Spegne Bing e i suggerimenti web nella ricerca e la riavvia.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       doppio clic su 1-RIPARA-RICERCA-UTENTE.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Ripara-Ricerca-Utente.ps1
# Parte 1 (NON serve amministratore): toglie dalla ricerca di Windows le funzioni web
# (Bing, suggerimenti, "Search highlights") che sono la causa piu' comune della ricerca
# che gira a vuoto, poi riavvia i processi della ricerca.
$ErrorActionPreference = 'Continue'
function Set-Val($path, $name, $value) {
    try {
        if (-not (Test-Path $path)) { New-Item -Path $path -Force -ErrorAction Stop | Out-Null }
        New-ItemProperty -Path $path -Name $name -Value $value -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        Write-Host ("  OK  {0}\{1} = {2}" -f $path, $name, $value)
    } catch {
        Write-Host ("  --  {0}\{1}: serve amministratore, lo fa lo script ADMIN" -f $path, $name) -ForegroundColor Yellow
    }
}
Write-Host "== Disattivo ricerca web / Bing / suggerimenti (utente corrente) =="
Set-Val 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 0
Set-Val 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'CortanaConsent' 0
Set-Val 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'AllowSearchToUseLocation' 0
Set-Val 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDynamicSearchBoxEnabled' 0
Set-Val 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsAADCloudSearchEnabled' 0
Set-Val 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsMSACloudSearchEnabled' 0
Set-Val 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1

Write-Host ""
Write-Host "== Riavvio i processi della ricerca =="
foreach ($p in 'SearchHost','SearchApp','SearchUI','StartMenuExperienceHost') {
    Get-Process -Name $p -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
Write-Host "  OK  ricerca e barra delle applicazioni riavviate"
Write-Host ""
Write-Host "Fatto. Ora lancia anche '2-RIPARA-RICERCA-ADMIN.bat' (serve amministratore)"
Write-Host "per ricostruire l'indice e riparare i file di sistema."
