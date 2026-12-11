# =====================================================================
#  ABILITA SSH BASI DECT
#  Attiva l'SSH sulle basi Grandstream DP750/DP752/DP755 (P276 = 0).
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti gli IP delle basi in 1-INDIRIZZI-IP.txt, poi doppio clic su 2-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Abilita-SSH-Grandstream.ps1
# Si collega a ogni base Grandstream (DP750/DP752/DP755) della lista,
# fa il login nella pagina web e abilita l'SSH (P276 = 0, cioe' "Disable SSH = No").
#
# Uso:
#   1. Metti gli IP in 1-INDIRIZZI-IP.txt (stessa cartella), uno per riga.
#      Se un apparato ha credenziali diverse:  192.168.1.20,admin,password
#   2. Avvia "2-AVVIA.bat" (doppio clic).
#   Prova prima con un solo IP nel file.

param(
    [string]$ListFile = (Join-Path $PSScriptRoot "1-INDIRIZZI-IP.txt"),
    [switch]$Reboot
)

# --- certificati self-signed e TLS (PowerShell 5.1) ---
try {
    Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAll : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAll
} catch {}
[System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'

if (-not (Test-Path $ListFile)) { Write-Host "Non trovo $ListFile" -ForegroundColor Red; exit 1 }

$defUser = Read-Host "Nome utente (Invio = admin)"
if ([string]::IsNullOrWhiteSpace($defUser)) { $defUser = "admin" }
$sec = Read-Host "Password" -AsSecureString
$defPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

$log = Join-Path $PSScriptRoot ("risultati_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".csv")
"IP,Esito,Dettaglio" | Out-File $log -Encoding utf8

function Write-Result($ip, $ok, $msg) {
    $color = if ($ok) { "Green" } else { "Red" }
    Write-Host ("{0,-16} {1}" -f $ip, $msg) -ForegroundColor $color
    ('{0},{1},"{2}"' -f $ip, $(if ($ok) {"OK"} else {"ERRORE"}), ($msg -replace '"', "'")) | Out-File $log -Append -Encoding utf8
}

function Get-Sid($base, $user, $pass) {
    $body = "username=$([uri]::EscapeDataString($user))&password=$([uri]::EscapeDataString($pass))"
    $r = Invoke-WebRequest -Uri "$base/cgi-bin/dologin" -Method Post -Body $body `
         -ContentType "application/x-www-form-urlencoded" -UseBasicParsing -TimeoutSec 10 -SessionVariable s
    $json = $null; try { $json = $r.Content | ConvertFrom-Json } catch {}
    $sid = $null
    if ($json -and $json.body -and $json.body.sid) { $sid = $json.body.sid }
    elseif ($r.Content -match '"sid"\s*:\s*"([^"]+)"') { $sid = $Matches[1] }
    return @{ sid = $sid; session = $s; raw = $r.Content }
}

foreach ($line in Get-Content $ListFile) {
    $line = $line.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { continue }
    $parts = @($line.Split(",") | ForEach-Object { $_.Trim() })
    # Toglie gli zeri iniziali (192.168.001.020 -> 192.168.1.20), che alcuni programmi leggono in modo sbagliato
    $ip = ($parts[0].Split(".") | ForEach-Object { [string][int]$_ }) -join "."
    $user = if ($parts.Count -ge 2 -and $parts[1]) { $parts[1] } else { $defUser }
    $pass = if ($parts.Count -ge 3 -and $parts[2]) { $parts[2] } else { $defPass }

    $done = $false
    foreach ($proto in @("https", "http")) {
        if ($done) { break }
        $base = "${proto}://$ip"
        try {
            $login = Get-Sid $base $user $pass
            if (-not $login.sid) {
                $short = ($login.raw -replace '\s+', ' ')
                if ($short.Length -gt 120) { $short = $short.Substring(0, 120) }
                Write-Result $ip $false "Login fallito ($proto). Risposta: $short"
                $done = $true; break
            }
            $sid = $login.sid; $ws = $login.session

            # Imposta "Disable SSH" = No  -> SSH abilitato
            $set = Invoke-WebRequest -Uri "$base/cgi-bin/api.values.post" -Method Post `
                   -Body "P276=0&sid=$sid" -ContentType "application/x-www-form-urlencoded" `
                   -WebSession $ws -UseBasicParsing -TimeoutSec 10

            # Rilegge il valore per verifica
            $chk = Invoke-WebRequest -Uri "$base/cgi-bin/api.values.get?request=P276&sid=$sid" `
                   -WebSession $ws -UseBasicParsing -TimeoutSec 10
            $val = $null
            if ($chk.Content -match '"P276"\s*:\s*"?(\d)') { $val = $Matches[1] }

            if ($val -eq "0") {
                $msg = "SSH abilitato ($proto)"
                if ($Reboot) {
                    try {
                        Invoke-WebRequest -Uri "$base/cgi-bin/api-sys_operation?request=REBOOT&sid=$sid" `
                            -WebSession $ws -UseBasicParsing -TimeoutSec 10 | Out-Null
                        $msg += ", riavvio inviato"
                    } catch { $msg += ", riavvio NON riuscito" }
                }
                Write-Result $ip $true $msg
            } else {
                $short = ($set.Content -replace '\s+', ' ')
                if ($short.Length -gt 120) { $short = $short.Substring(0, 120) }
                Write-Result $ip $false "Valore non confermato (P276=$val). Risposta: $short"
            }
            $done = $true
        } catch {
            if ($proto -eq "http") { Write-Result $ip $false ("Non raggiungibile: " + $_.Exception.Message) }
        }
    }
}

Write-Host ""
Write-Host "Finito. Risultati salvati in: $log" -ForegroundColor Cyan
