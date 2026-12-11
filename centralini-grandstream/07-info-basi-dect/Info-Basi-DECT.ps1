# =====================================================================
#  INFO BASI DECT
#  Trova le basi DECT dal centralino e legge modello, firmware e cordless registrati. Non modifica niente.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti gli IP dei CENTRALINI in 1-INDIRIZZI-IP.txt, poi doppio clic su 2-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Info-Basi-DECT.ps1
# Per ogni negozio in 1-INDIRIZZI-IP.txt:
#   1. entra nel centralino e legge Zero Config -> trova le basi DECT (DP750/DP752/DP755...)
#      se il centralino non ne elenca, prova comunque l'indirizzo della stessa rete che finisce con -FinaleBase (di default .229)
#   2. entra in ogni base e legge: modello, firmware base, firmware DECT (CMBS),
#      e per i 10 posti portatile: registrato si/no, nome, IPUI, firmware, in copertura
# Richieste registrate su una base di prova (DP755) il 25/11:
#   POST /cgi-bin/access   access=sha256(utente)              -> body = codice (challenge)
#   POST /cgi-bin/dologin  username=..&password=sha256(password+challenge) -> body.sid
#   POST /cgi-bin/api.values.get  request=68:phone_model:cmbs_version:handset1_fw:...&sid=..
# NON modifica niente: legge e basta.
#
# SICUREZZA: se il login fallisce sul PRIMO centralino o sulla PRIMA base lo script si FERMA
# (password sbagliata), cosi' non scattano captcha/blocco su tutti gli altri.

param(
    [string]$ListFile = "",
    [int]$UcmPort = 8089,
    # ultimo numero dell'IP della base DECT, se il centralino non la elenca
    # (es. centralino 192.168.1.219 -> base 192.168.1.229)
    [int]$FinaleBase = 229
)

try {
    Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAllBasi : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllBasi
} catch {}
[System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'

# --- la lista dei centralini e' il file 1-INDIRIZZI-IP.txt nella stessa cartella dello script ---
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
Write-Host "Uso la lista: $ListFile  ($($ips.Count) negozi)" -ForegroundColor DarkGray
if ($ips.Count -eq 0) { Write-Host "Lista vuota." -ForegroundColor Red; exit 1 }

function Plain($s) { [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)) }
$uUser = Read-Host "Utente CENTRALINI (invio = admin)"; if (-not $uUser) { $uUser = "admin" }
$uPass = Plain (Read-Host "Password CENTRALINI" -AsSecureString)
$uPass2 = Plain (Read-Host "Ripeti password CENTRALINI" -AsSecureString)
if ($uPass -ne $uPass2) { Write-Host "Le due password dei centralini non coincidono. Rilancia." -ForegroundColor Red; exit 1 }
$bUser = Read-Host "Utente BASI DECT (invio = admin)"; if (-not $bUser) { $bUser = "admin" }
$bPass = Plain (Read-Host "Password BASI DECT (invio = uguale a quella dei centralini)" -AsSecureString)
if (-not $bPass) { $bPass = $uPass } else {
    $bPass2 = Plain (Read-Host "Ripeti password BASI DECT" -AsSecureString)
    if ($bPass -ne $bPass2) { Write-Host "Le due password delle basi non coincidono. Rilancia." -ForegroundColor Red; exit 1 }
}

function Sha256Hex([string]$s) {
    $h = [System.Security.Cryptography.SHA256]::Create()
    -join ($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($s)) | ForEach-Object { $_.ToString("x2") })
}
function Md5Hex([string]$s) {
    $h = [System.Security.Cryptography.MD5]::Create()
    -join ($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($s)) | ForEach-Object { $_.ToString("x2") })
}
function Form([hashtable]$d) { ($d.GetEnumerator() | ForEach-Object { "$($_.Key)=$([uri]::EscapeDataString([string]$_.Value))" }) -join "&" }
function PostJson($url, $ws, [hashtable]$d, $extraHeaders) {
    $h = @{ "X-Requested-With" = "XMLHttpRequest" }
    if ($extraHeaders) { foreach ($k in $extraHeaders.Keys) { $h[$k] = $extraHeaders[$k] } }
    $r = Invoke-WebRequest -Uri $url -Method Post -Body (Form $d) -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
         -Headers $h -WebSession $ws -UseBasicParsing -TimeoutSec 20
    return ($r.Content | ConvertFrom-Json)
}

# --- centralino: login + lista Zero Config ---
function BasiDaUcm($ip) {
    $base = "https://${ip}:$UcmPort"
    $ws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $hdr = @{ "Referer" = "$base/"; "Origin" = $base }
    $ch = PostJson "$base/cgi" $ws @{ action = "challenge"; user = $uUser } $hdr
    $lg = PostJson "$base/cgi" $ws @{ action = "login"; user = $uUser; token = (Md5Hex ($ch.response.challenge + $uPass)) } $hdr
    if (-not $lg.response -or -not $lg.response.session_name) { throw ("LOGIN_UCM " + ($lg | ConvertTo-Json -Compress -Depth 4)) }
    $sid = $lg.response.session_name
    $ws.Cookies.Add((New-Object System.Net.Cookie("session-identify", $sid, "/", $ip)))
    $lz = PostJson "$base/cgi" $ws @{ action = "listZeroConfig"; session_name = $sid } $hdr
    return @($lz.response.zeroconfig | Where-Object { $_.model -match '^DP7' })
}

# --- base DECT: login + lettura valori ---
# DP755 (fw 1.0.3.x): solo HTTPS, login cifrato: access=sha256(utente) -> codice, password=sha256(password+codice)
# DP750 (fw 1.0.21.x): solo HTTP, login semplice: username + password in chiaro (registrato su una base di prova)
# Lo script si presenta come Chrome e manda Referer/Origin come la pagina (senza, la DP755 rispondeva 403).
$UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
function BasePost($url, $path, $ws, [hashtable]$d) {
    $h = @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$url/"; "Origin" = $url }
    $r = Invoke-WebRequest -Uri "$url/$path" -Method Post -Body (Form $d) -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
         -Headers $h -UserAgent $UA -WebSession $ws -UseBasicParsing -TimeoutSec 20
    return ($r.Content | ConvertFrom-Json)
}
function LeggiBase($bip) {
    $ws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    # 1. HTTPS o HTTP? (DP755 = https, DP750 = http)
    $url = $null; $errHttps = ""
    foreach ($u in @("https://$bip", "http://$bip")) {
        try { Invoke-WebRequest -Uri "$u/" -UserAgent $UA -WebSession $ws -UseBasicParsing -TimeoutSec 10 | Out-Null; $url = $u; break }
        catch { if ($_.Exception.Response) { $url = $u; break } else { $errHttps = $_.Exception.Message } }
    }
    if (-not $url) { throw ("Non raggiungibile ne' in https ne' in http: " + $errHttps) }
    # 2. login cifrato (access) se c'e', altrimenti login semplice
    $chal = $null
    try { $acc = BasePost $url "cgi-bin/access" $ws @{ access = (Sha256Hex $bUser) }; if ($acc.response -eq "success") { $chal = [string]$acc.body } }
    catch {
        # 404 = la base non usa il login cifrato (DP750) -> login semplice. Qualsiasi altro errore: mi fermo senza provare password.
        $code = 0; if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        if ($code -ne 404) { throw ("LOGIN_BASE ($url, passo access) " + $_.Exception.Message) }
        $chal = $null
    }
    if ($chal) { $pw = Sha256Hex ($bPass + $chal); $tipo = "cifrato" } else { $pw = $bPass; $tipo = "semplice" }
    try { $lg = BasePost $url "cgi-bin/dologin" $ws @{ username = $bUser; password = $pw } }
    catch { throw ("LOGIN_BASE ($url, login $tipo) " + $_.Exception.Message) }
    if ($lg.response -ne "success" -or -not $lg.body.sid) { throw ("LOGIN_BASE ($url, login $tipo) " + ($lg | ConvertTo-Json -Compress -Depth 4)) }
    $sid = $lg.body.sid
    $keys = @("68", "phone_model", "cmbs_version")
    foreach ($i in 1..10) { $keys += @("handset${i}_subscribe", "handset${i}_name", "handset${i}_ipui", "handset${i}_fw", "handset${i}_inrange", "handset${i}_fw_available") }
    $v = BasePost $url "cgi-bin/api.values.get" $ws @{ request = ($keys -join ":"); sid = $sid }
    if ($v.response -ne "success") { throw ("VALUES " + ($v | ConvertTo-Json -Compress -Depth 4)) }
    return $v.body
}

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$out   = Join-Path $PSScriptRoot ("basi_dect_$stamp.csv")
$righe = New-Object System.Collections.Generic.List[object]
function Riga($neg, $bip, $mod, $fw, $dect, $hs, $nome, $ipui, $hsfw, $cop, $agg, $esito) {
    $righe.Add([pscustomobject]@{ Negozio = $neg; BaseIP = $bip; BaseModello = $mod; BaseFirmware = $fw; FirmwareDECT = $dect
        Portatile = $hs; Nome = $nome; IPUI = $ipui; FirmwarePortatile = $hsfw; InCopertura = $cop; AggiornamentoDisponibile = $agg; Esito = $esito })
}

$n = 0; $ucmOk = $false; $baseOk = $false; $stop = $false
foreach ($ip in $ips) {
    if ($stop) { break }
    $n++
    $neg = $ip
    Write-Host ("[{0}/{1}] negozio {2}" -f $n, $ips.Count, $ip) -ForegroundColor Cyan

    # 1. basi dal centralino
    $basi = @()
    try {
        $basi = BasiDaUcm $ip
        $ucmOk = $true
    } catch {
        $m = $_.Exception.Message
        if ($m -like "LOGIN_UCM*") {
            Write-Host "   login centralino FALLITO" -ForegroundColor Red
            if (-not $ucmOk) { Write-Host "   Primo centralino: password probabilmente sbagliata. Mi fermo per non far scattare il captcha." -ForegroundColor Red; Riga $neg "" "" "" "" "" "" "" "" "" "" ("Login centralino fallito: " + $m); $stop = $true; break }
        } else { Write-Host ("   centralino non raggiungibile: " + $m) -ForegroundColor Yellow }
    }
    $listaIp = @($basi | ForEach-Object { $_.ip } | Where-Object { $_ } | Select-Object -Unique)
    if ($listaIp.Count -eq 0) {
        $p = $ip.Split("."); $guess = "$($p[0]).$($p[1]).$($p[2]).$FinaleBase"
        Write-Host "   nessuna base in Zero Config, provo $guess" -ForegroundColor DarkYellow
        $listaIp = @($guess)
    } else {
        Write-Host ("   basi in Zero Config: " + (($basi | ForEach-Object { "$($_.model) $($_.ip)" }) -join ", ")) -ForegroundColor DarkGray
    }

    # 2. lettura di ogni base
    foreach ($bip in $listaIp) {
        try {
            $b = LeggiBase $bip
            $baseOk = $true
            $mod = $b.phone_model; $fw = $b."68"; $dect = $b.cmbs_version
            $hsTot = 0
            foreach ($i in 1..10) {
                if ("$($b."handset${i}_subscribe")" -ne "1") { continue }
                $hsTot++
                Riga $neg $bip $mod $fw $dect "HS$i" $b."handset${i}_name" $b."handset${i}_ipui" $b."handset${i}_fw" `
                     $(if ("$($b."handset${i}_inrange")" -eq "1") { "si" } else { "no" }) $(if ("$($b."handset${i}_fw_available")" -eq "1") { "si" } else { "no" }) "OK"
            }
            if ($hsTot -eq 0) { Riga $neg $bip $mod $fw $dect "" "" "" "" "" "" "OK - nessun portatile registrato" }
            Write-Host ("   {0} {1}  firmware {2}  portatili registrati: {3}" -f $mod, $bip, $fw, $hsTot) -ForegroundColor Green
        } catch {
            $m = $_.Exception.Message
            if ($m -like "LOGIN_BASE*") {
                Write-Host ("   login base $bip FALLITO") -ForegroundColor Red
                Riga $neg $bip "" "" "" "" "" "" "" "" "" ("Login base fallito: " + $m)
                if (-not $baseOk) { Write-Host "   Prima base: password probabilmente sbagliata. Mi fermo per non bloccare le altre basi." -ForegroundColor Red; $stop = $true; break }
            } else {
                Write-Host ("   base $bip non raggiungibile: " + $m) -ForegroundColor Yellow
                Riga $neg $bip "" "" "" "" "" "" "" "" "" ("Non raggiungibile: " + $m)
            }
        }
    }
}

$righe | Export-Csv -Path $out -NoTypeInformation -Encoding UTF8 -Delimiter ";"

Write-Host ""
Write-Host "=== RIEPILOGO BASI (modello / firmware) ===" -ForegroundColor Cyan
$righe | Where-Object { $_.Esito -like "OK*" } | Select-Object BaseIP, BaseModello, BaseFirmware -Unique |
    Group-Object BaseModello, BaseFirmware | Sort-Object Name | ForEach-Object { Write-Host ("{0,-28} {1,4} basi" -f $_.Name, $_.Count) }
Write-Host ""
Write-Host "=== RIEPILOGO PORTATILI (firmware) ===" -ForegroundColor Cyan
$righe | Where-Object { $_.Esito -eq "OK" -and $_.Portatile } | Group-Object FirmwarePortatile | Sort-Object Name |
    ForEach-Object { Write-Host ("{0,-28} {1,4} portatili" -f $_.Name, $_.Count) }
Write-Host ""
Write-Host "Risultati salvati in: $out" -ForegroundColor Cyan
