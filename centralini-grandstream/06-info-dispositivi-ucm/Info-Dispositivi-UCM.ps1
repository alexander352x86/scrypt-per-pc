# =====================================================================
#  INFO DISPOSITIVI UCM
#  Legge la lista Zero Config di ogni centralino (basi, telefoni, citofoni). Non modifica niente.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti gli IP in 1-INDIRIZZI-IP.txt, poi doppio clic su 2-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Info-Dispositivi-UCM.ps1
# Per ogni centralino in 1-INDIRIZZI-IP.txt fa il login e legge la lista di Zero Config
# (basi DP750/DP755, telefoni GRP, citofoni GDS, GXV...): modello, IP, MAC, firmware, interno, online.
# Usa la stessa richiesta della pagina Zero Config (action=listZeroConfig), registrata su un centralino di prova il 25/11.
# NON modifica niente: legge e basta.
#
# SICUREZZA: se il login fallisce sul PRIMO centralino (password sbagliata) lo script si FERMA,
# cosi' non si attiva il captcha su tutti come il 23/11.

param(
    [string]$ListFile = "",
    [int]$WebPort = 8089
)

try {
    Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAllDisp : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllDisp
} catch {}
[System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'

# --- la lista degli IP e' il file 1-INDIRIZZI-IP.txt nella stessa cartella dello script ---
if (-not $ListFile) {
    $root = Split-Path $PSScriptRoot -Parent
    $f = Get-ChildItem -Path $PSScriptRoot -Filter "1-INDIRIZZI-IP.txt" -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($f) { $ListFile = $f.FullName }
}
if (-not $ListFile -or -not (Test-Path $ListFile)) { Write-Host "Non trovo 1-INDIRIZZI-IP.txt" -ForegroundColor Red; exit 1 }

$ips = @()
foreach ($line in Get-Content $ListFile) {
    $line = ($line -split '#')[0].Trim()
    if ($line -eq "") { continue }
    $p = ($line.Split(",")[0].Trim()).Split(".")
    if ($p.Count -ne 4) { continue }
    $ips += (($p | ForEach-Object { [string][int]$_ }) -join ".")
}
Write-Host "Uso la lista: $ListFile  ($($ips.Count) centralini)" -ForegroundColor DarkGray
if ($ips.Count -eq 0) { Write-Host "Lista vuota." -ForegroundColor Red; exit 1 }

$user = Read-Host "Utente centralini (invio = admin)"
if (-not $user) { $user = "admin" }
$sec  = Read-Host "Password" -AsSecureString
$pass = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$out   = Join-Path $PSScriptRoot ("dispositivi_ucm_$stamp.csv")
$righe = New-Object System.Collections.Generic.List[object]

function Cgi($base, $ws, [hashtable]$data, [string]$sid) {
    if ($sid) { $data["session_name"] = $sid }
    $pairs = $data.GetEnumerator() | ForEach-Object { "$($_.Key)=$(([uri]::EscapeDataString([string]$_.Value)) -replace '%20', '+')" }
    $r = Invoke-WebRequest -Uri "$base/cgi" -Method Post -Body ($pairs -join "&") `
         -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
         -Headers @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$base/"; "Origin" = $base } `
         -WebSession $ws -UseBasicParsing -TimeoutSec 20
    return ($r.Content | ConvertFrom-Json)
}

$n = 0; $primoLoginOk = $false
foreach ($ip in $ips) {
    $n++
    $base = "https://${ip}:$WebPort"
    $ws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    Write-Host ("[{0}/{1}] {2} ..." -f $n, $ips.Count, $ip) -NoNewline
    try {
        $ch  = Cgi $base $ws @{ action = "challenge"; user = $user } ""
        $md5 = [System.Security.Cryptography.MD5]::Create()
        $tok = -join ($md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($ch.response.challenge + $pass)) | ForEach-Object { $_.ToString("x2") })
        $lg  = Cgi $base $ws @{ action = "login"; user = $user; token = $tok } ""
        if (-not $lg.response -or -not $lg.response.session_name) {
            $msg = ($lg | ConvertTo-Json -Compress -Depth 4)
            Write-Host " LOGIN FALLITO" -ForegroundColor Red
            $righe.Add([pscustomobject]@{ Centralino = $ip; Modello = ""; IP = ""; MAC = ""; Firmware = ""; Interno = ""; Online = ""; Esito = "Login fallito: $msg" })
            if (-not $primoLoginOk) {
                Write-Host ""
                Write-Host "Il login e' fallito sul primo centralino: probabilmente password sbagliata." -ForegroundColor Red
                Write-Host "Mi fermo qui per non far scattare il captcha sugli altri. Rilancia e riscrivi la password." -ForegroundColor Red
                break
            }
            continue
        }
        $primoLoginOk = $true
        $sid = $lg.response.session_name
        $ws.Cookies.Add((New-Object System.Net.Cookie("session-identify", $sid, "/", $ip)))

        $lz = Cgi $base $ws @{ action = "listZeroConfig" } $sid
        $lista = @($lz.response.zeroconfig)
        if ($lz.status -ne 0) {
            Write-Host " errore listZeroConfig (status $($lz.status))" -ForegroundColor Red
            $righe.Add([pscustomobject]@{ Centralino = $ip; Modello = ""; IP = ""; MAC = ""; Firmware = ""; Interno = ""; Online = ""; Esito = "listZeroConfig status $($lz.status)" })
        } elseif ($lista.Count -eq 0) {
            Write-Host " nessun dispositivo in Zero Config" -ForegroundColor Yellow
            $righe.Add([pscustomobject]@{ Centralino = $ip; Modello = ""; IP = ""; MAC = ""; Firmware = ""; Interno = ""; Online = ""; Esito = "Nessun dispositivo" })
        } else {
            $basi = @($lista | Where-Object { $_.model -match '^DP7' })
            Write-Host (" {0} dispositivi, basi: {1}" -f $lista.Count, (($basi | ForEach-Object { "$($_.model) $($_.version) ($($_.ip))" }) -join ", ")) -ForegroundColor Green
            foreach ($d in $lista) {
                $righe.Add([pscustomobject]@{
                    Centralino = $ip; Modello = $d.model; IP = $d.ip; MAC = $d.mac; Firmware = $d.version
                    Interno = $d.extensions; Online = $(if ("$($d.online_status)" -eq "1") { "si" } else { "no" }); Esito = "OK" })
            }
        }
    } catch {
        Write-Host (" non raggiungibile: " + $_.Exception.Message) -ForegroundColor Red
        $righe.Add([pscustomobject]@{ Centralino = $ip; Modello = ""; IP = ""; MAC = ""; Firmware = ""; Interno = ""; Online = ""; Esito = "Non raggiungibile: " + $_.Exception.Message })
    }
}

$righe | Export-Csv -Path $out -NoTypeInformation -Encoding UTF8 -Delimiter ";"

Write-Host ""
Write-Host "=== RIEPILOGO per modello e firmware ===" -ForegroundColor Cyan
$righe | Where-Object { $_.Esito -eq "OK" } | Group-Object Modello, Firmware | Sort-Object Name |
    ForEach-Object { Write-Host ("{0,-30} {1,4} pezzi" -f $_.Name, $_.Count) }
Write-Host ""
Write-Host "Risultati salvati in: $out" -ForegroundColor Cyan
