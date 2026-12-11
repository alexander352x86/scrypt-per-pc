# =====================================================================
#  MODALITA' GIOCO / LAVORO
#  Un clic per passare il portatile in modalita' GIOCO e uno per tornare a LAVORO.
#
#  GIOCO:  - piano energetico "Prestazioni elevate" (massima potenza)
#          - chiude i programmi scritti in 1-PROGRAMMI-DA-CHIUDERE.txt (e se li ricorda)
#          - attiva la Modalita' gioco di Windows
#          - spegne le notifiche (niente popup durante la partita)
#          - fa usare la scheda video NVIDIA ai giochi scritti in 2-GIOCHI.txt
#  LAVORO: - piano energetico "Bilanciato"
#          - riapre i programmi chiusi prima
#          - riaccende le notifiche
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       doppio clic su GIOCO.bat o LAVORO.bat (anche da collegamento sul desktop)
# =====================================================================
#
# Non servono permessi di amministratore. Tutto si annulla con LAVORO.bat.

param(
    [Parameter(Mandatory = $true)][ValidateSet("Gioco", "Lavoro")][string]$Modo
)
$fileChiudi = Join-Path $PSScriptRoot "1-PROGRAMMI-DA-CHIUDERE.txt"
$fileGiochi = Join-Path $PSScriptRoot "2-GIOCHI.txt"
$fileChiusi = Join-Path $PSScriptRoot "programmi-chiusi.txt"     # creato dallo script: cosa riaprire

function Righe($f) { if (Test-Path $f) { Get-Content $f | ForEach-Object { ($_ -split '#')[0].Trim() } | Where-Object { $_ } } }
function Reg($path, $name, $val) { if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }; Set-ItemProperty -Path $path -Name $name -Value $val -Type DWord }

# GUID dei piani energetici standard di Windows
$BILANCIATO = "381b4222-f694-41f0-9685-ff5bb260df2e"
$PRESTAZIONI = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"

function Piano($guid, $nome) {
    # se il piano "Prestazioni elevate" e' nascosto (succede su molti portatili) lo ricrea
    if (-not ((powercfg /list) -match $guid)) { powercfg -duplicatescheme $guid | Out-Null }
    $lista = powercfg /list
    $riga = $lista | Where-Object { $_ -match $guid } | Select-Object -First 1
    if (-not $riga) {
        # la copia ha un GUID nuovo: la cerco per nome
        $riga = $lista | Where-Object { $_ -match 'Prestazioni elevate|High performance' } | Select-Object -First 1
        if ($riga -match '([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})') { $guid = $Matches[1] }
    }
    powercfg /setactive $guid
    if ($LASTEXITCODE -eq 0) { Write-Host "  Piano energetico: $nome" -ForegroundColor Green } else { Write-Host "  Piano energetico non cambiato" -ForegroundColor Yellow }
}

if ($Modo -eq "Gioco") {
    Write-Host "=== MODALITA' GIOCO ===" -ForegroundColor Cyan
    Piano $PRESTAZIONI "Prestazioni elevate"

    # chiude i programmi (si ricorda il percorso per riaprirli)
    $chiusi = @()
    foreach ($nome in (Righe $fileChiudi)) {
        $n = [IO.Path]::GetFileNameWithoutExtension($nome)
        $proc = @(Get-Process -Name $n -ErrorAction SilentlyContinue)
        if ($proc.Count) {
            $percorso = ($proc | Where-Object { $_.Path } | Select-Object -First 1).Path
            $proc | ForEach-Object { $_.CloseMainWindow() | Out-Null }
            Start-Sleep -Milliseconds 1500
            Get-Process -Name $n -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            if ($percorso) { $chiusi += $percorso }
            Write-Host "  Chiuso: $n" -ForegroundColor Green
        }
    }
    $chiusi | Out-File $fileChiusi -Encoding utf8

    # Modalita' gioco di Windows e niente notifiche
    Reg "HKCU:\Software\Microsoft\GameBar" "AutoGameModeEnabled" 1
    Reg "HKCU:\Software\Microsoft\GameBar" "AllowAutoGameMode" 1
    Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications" "ToastEnabled" 0
    Write-Host "  Modalita' gioco attiva, notifiche spente" -ForegroundColor Green

    # giochi sulla scheda video NVIDIA (Impostazioni > Schermo > Grafica > Prestazioni elevate)
    foreach ($exe in (Righe $fileGiochi)) {
        if (Test-Path $exe) {
            if (-not (Test-Path "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences")) { New-Item "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences" -Force | Out-Null }
            Set-ItemProperty -Path "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences" -Name $exe -Value "GpuPreference=2;" -Type String
            Write-Host "  Scheda NVIDIA per: $(Split-Path $exe -Leaf)" -ForegroundColor Green
        } else { Write-Host "  Non trovo il gioco: $exe (controlla il percorso in 2-GIOCHI.txt)" -ForegroundColor Yellow }
    }
    Write-Host ""
    Write-Host "Pronto per giocare. Per tornare normale: LAVORO.bat" -ForegroundColor Cyan
    Write-Host "Consiglio: col portatile gioca sempre attaccato alla corrente." -ForegroundColor DarkGray
}
else {
    Write-Host "=== MODALITA' LAVORO ===" -ForegroundColor Cyan
    Piano $BILANCIATO "Bilanciato"
    Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications" "ToastEnabled" 1
    Write-Host "  Notifiche riaccese" -ForegroundColor Green
    foreach ($p in (Righe $fileChiusi)) {
        $n = [IO.Path]::GetFileNameWithoutExtension($p)
        if (-not (Get-Process -Name $n -ErrorAction SilentlyContinue) -and (Test-Path $p)) { Start-Process $p; Write-Host "  Riaperto: $n" -ForegroundColor Green }
    }
    if (Test-Path $fileChiusi) { Remove-Item $fileChiusi }
    Write-Host ""
    Write-Host "Tornato in modalita' lavoro." -ForegroundColor Cyan
}
Start-Sleep -Seconds 3
