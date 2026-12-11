# =====================================================================
#  AGGIORNA BASI DECT
#  Aggiorna il firmware delle basi DP750/DP752/DP755 passando dal centralino. ATTENZIONE: le riavvia.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       1-INDIRIZZI-IP.txt, poi metti i firmware .bin nella cartella (passo 2), poi 3-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Aggiorna-Basi-DECT.ps1
# Aggiorna le basi DECT (DP750 / DP752 / DP755) dei negozi passando dal centralino (Zero Config).
# Procedura registrata su un centralino di prova il 25/11/2026:
#   CENTRALINO (porta 8089)
#     1. login (challenge + MD5)
#     2. listZeroConfig                              -> basi DP75x, versione, MAC, IP
#     3. listFile type=zc_firmware                   -> il firmware c'e' gia' sul centralino?
#        se no: uploadfile type=zc_firmware_header (primi 8192 byte, campo "files")
#               uploadfile type=zc_firmware        (file intero,    campo "files") -> id
#     4. updateZcFirmware enable=1 model=.. version=<VERSIONE> id=..
#        (IMPORTANTE: senza versione il centralino segna subito "Non riuscito")
#   BASE (DP755 = https, DP750 = http)
#     5. login (DP755 cifrato / DP750 semplice), poi api.values.post:
#          Pupgrade.https.verify_host=0   ("Verify host when using SSL" = No, altrimenti rifiuta il certificato del centralino)
#          P212=2 (aggiorna via HTTPS)  P192=<centralino>:8089/zccgi/firmware_dir  P232/P233 vuoti (prefisso/suffisso)
#     6. cgi-bin/upgrade_fw  (= pulsante "Start" della pagina Firmware Upgrade): la base scarica dal centralino e si riavvia
#        (l'invio "pushZCFw" dal centralino NON basta: su un apparato di prova la base non ha preso la configurazione -> provision_timeout)
#   CENTRALINO
#     7. controllo ogni 30 s (listZeroConfig: version) fino a 30 minuti
#
# Lista negozi: 1-INDIRIZZI-IP.txt (IP dei centralini, uno per riga, # = saltato)
# File firmware: nella cartella dello script o sottocartelle: dp75xfw.bin (DP750/DP752) e dp755fw.bin (DP755)
# Log: cartella log_basi\<IP centralino>.log    Risultati: risultati_basi_*.csv

param(
    [string]$ListFile = "",
    [int]$InParallelo = 4,
    [string]$VersioneDP750 = "1.0.21.33",
    [string]$VersioneDP755 = "1.0.3.27",
    [int]$AttesaMaxMin = 30
)

$ErrorActionPreference = "Continue"
if (-not $ListFile) { $ListFile = Join-Path $PSScriptRoot "1-INDIRIZZI-IP.txt" }
if (-not (Test-Path $ListFile)) { Write-Host "Non trovo $ListFile" -ForegroundColor Red; exit 1 }

$ips = @()
foreach ($line in Get-Content $ListFile) {
    $line = ($line -split '#')[0].Trim()
    if ($line -eq "") { continue }
    $p = ($line.Split(",")[0].Trim()).Split(".")
    if ($p.Count -ne 4) { continue }
    $ips += (($p | ForEach-Object { [string][int]$_ }) -join ".")
}
if ($ips.Count -eq 0) { Write-Host "Nessun negozio attivo in $ListFile" -ForegroundColor Red; exit 1 }

$bins = Get-ChildItem -Path $PSScriptRoot -Filter "*.bin" -File -Recurse -ErrorAction SilentlyContinue
$bin750 = $bins | Where-Object { $_.Name -ieq "dp75xfw.bin" } | Select-Object -First 1
$bin755 = $bins | Where-Object { $_.Name -ieq "dp755fw.bin" } | Select-Object -First 1
Write-Host ("File DP750/DP752: " + $(if ($bin750) { $bin750.FullName } else { "NON TROVATO (le DP750 verranno saltate)" })) -ForegroundColor DarkGray
Write-Host ("File DP755     : " + $(if ($bin755) { $bin755.FullName } else { "NON TROVATO (le DP755 verranno saltate)" })) -ForegroundColor DarkGray
if (-not $bin750 -and -not $bin755) { Write-Host "Nessun file firmware trovato." -ForegroundColor Red; exit 1 }

Write-Host ""
Write-Host ("Negozi in lista ({0}): {1}" -f $ips.Count, ($ips -join ", ")) -ForegroundColor Cyan
Write-Host ("Versioni obiettivo: DP750/DP752 {0}  -  DP755 {1}" -f $VersioneDP750, $VersioneDP755) -ForegroundColor Cyan
Write-Host "Le basi si RIAVVIANO durante l'aggiornamento (i cordless restano muti qualche minuto)." -ForegroundColor Yellow
Write-Host "Scrivi SI per continuare: " -NoNewline
if ((Read-Host) -ne "SI") { Write-Host "Annullato."; exit 0 }

function Plain($s) { [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)) }
$uUser = Read-Host "Utente CENTRALINI (invio = admin)"; if (-not $uUser) { $uUser = "admin" }
$uPass = Plain (Read-Host "Password CENTRALINI" -AsSecureString)
$uPass2 = Plain (Read-Host "Ripeti password CENTRALINI" -AsSecureString)
if ($uPass -ne $uPass2) { Write-Host "Le due password dei centralini non coincidono." -ForegroundColor Red; exit 1 }
$bUser = Read-Host "Utente BASI DECT (invio = admin)"; if (-not $bUser) { $bUser = "admin" }
$bPass = Plain (Read-Host "Password BASI DECT (invio = uguale ai centralini)" -AsSecureString)
if (-not $bPass) { $bPass = $uPass } else {
    $bPass2 = Plain (Read-Host "Ripeti password BASI DECT" -AsSecureString)
    if ($bPass -ne $bPass2) { Write-Host "Le due password delle basi non coincidono." -ForegroundColor Red; exit 1 }
}

$logDir = Join-Path $PSScriptRoot "log_basi"
New-Item -ItemType Directory -Path $logDir -Force | Out-Null

# ======================================================================
# Lavoro di un negozio (gira in un job separato)
# ======================================================================
$worker = {
    param($ip, $uUser, $uPass, $bUser, $bPass, $logDir, $bin750, $bin755, $v750, $v755, $attesaMax)

    $log = Join-Path $logDir ("$ip.log")
    function L($m) { ("{0}  {1}" -f (Get-Date -Format "HH:mm:ss"), $m) | Out-File $log -Append -Encoding utf8 }
    $out = New-Object System.Collections.Generic.List[object]
    function AddRes($bip, $mod, $prima, $dopo, $esito) { $out.Add([pscustomobject]@{ Negozio = $ip; Base = $bip; Modello = $mod; Prima = $prima; Dopo = $dopo; Esito = $esito }) }

    try {
        Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAllAB : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
        [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllAB
    } catch {}
    [System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'
    [System.Net.ServicePointManager]::Expect100Continue = $false
    $UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

    function Hex($algo, [string]$s) { -join ($algo.ComputeHash([Text.Encoding]::UTF8.GetBytes($s)) | ForEach-Object { $_.ToString("x2") }) }
    function Form([hashtable]$d) { ($d.GetEnumerator() | ForEach-Object { "$($_.Key)=$([uri]::EscapeDataString([string]$_.Value))" }) -join "&" }
    function VerNum($v) { try { [version]$v } catch { [version]"0.0" } }

    # ---------------- centralino ----------------
    $base = "https://${ip}:8089"
    $script:ws = $null; $script:sid = ""
    function Cgi([hashtable]$d, [int]$to = 30) {
        if ($script:sid) { $d["session_name"] = $script:sid }
        $r = Invoke-WebRequest -Uri "$base/cgi" -Method Post -Body (Form $d) -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
             -Headers @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$base/"; "Origin" = $base } -UserAgent $UA `
             -WebSession $script:ws -UseBasicParsing -TimeoutSec $to
        return ($r.Content | ConvertFrom-Json)
    }
    function LoginUcm() {
        $script:sid = ""; $script:ws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
        $ch = Cgi @{ action = "challenge"; user = $uUser }
        $lg = Cgi @{ action = "login"; user = $uUser; token = (Hex ([System.Security.Cryptography.MD5]::Create()) ($ch.response.challenge + $uPass)) }
        if (-not $lg.response -or -not $lg.response.session_name) { L ("Login centralino FALLITO: " + ($lg | ConvertTo-Json -Compress -Depth 4)); return $false }
        $script:sid = $lg.response.session_name
        $script:ws.Cookies.Add((New-Object System.Net.Cookie("session-identify", $script:sid, "/", $ip)))
        L "Login centralino OK"; return $true
    }
    function CgiS([hashtable]$d, [int]$to = 30) {   # con rientro automatico se la sessione scade
        $copy = @{}; foreach ($k in $d.Keys) { $copy[$k] = $d[$k] }
        $o = Cgi $d $to
        if ($o.status -eq -6) { L "Sessione centralino scaduta, rientro"; if (LoginUcm) { $o = Cgi $copy $to } }
        return $o
    }
    function Upload($type, $path, [int]$maxBytes) {
        Add-Type -AssemblyName System.Net.Http
        $h = New-Object System.Net.Http.HttpClientHandler
        $h.CookieContainer = $script:ws.Cookies; $h.UseCookies = $true
        $hc = New-Object System.Net.Http.HttpClient($h)
        $hc.Timeout = [TimeSpan]::FromMinutes(30)
        $hc.DefaultRequestHeaders.Add("X-Requested-With", "XMLHttpRequest")
        $hc.DefaultRequestHeaders.Add("Referer", "$base/")
        $name = Split-Path $path -Leaf
        $boundary = "----WebKitFormBoundary" + ([guid]::NewGuid().ToString("N").Substring(0, 16))
        $mp = New-Object System.Net.Http.MultipartFormDataContent($boundary)
        [void]$mp.Headers.Remove("Content-Type")
        [void]$mp.Headers.TryAddWithoutValidation("Content-Type", "multipart/form-data; boundary=$boundary")
        if ($maxBytes -gt 0) {
            $all = [System.IO.File]::ReadAllBytes($path)
            $n = [math]::Min($maxBytes, $all.Length)
            $part = New-Object byte[] $n; [Array]::Copy($all, $part, $n)
            $c = New-Object System.Net.Http.ByteArrayContent(,$part)
            $fs = $null
        } else {
            $fs = [System.IO.File]::OpenRead($path)
            $c = New-Object System.Net.Http.StreamContent($fs)
        }
        [void]$c.Headers.TryAddWithoutValidation("Content-Disposition", ('form-data; name="files"; filename="' + $name + '"'))
        [void]$c.Headers.TryAddWithoutValidation("Content-Type", "application/octet-stream")
        $mp.Add($c)
        $t0 = Get-Date
        $task = $hc.PostAsync("$base/cgi?action=uploadfile&type=$type&session_name=$($script:sid)", $mp)
        while (-not $task.Wait(10000)) {
            if ($fs) { try { $pos = $fs.Position } catch { $pos = 0 }; L ("   caricamento " + [math]::Round(100 * $pos / $fs.Length) + "% (" + [int]((Get-Date) - $t0).TotalSeconds + " s)") }
        }
        $resp = $task.GetAwaiter().GetResult()
        $body = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        if ($fs) { try { $fs.Dispose() } catch {} }
        $hc.Dispose()
        L ("   upload $type ($name) HTTP " + [int]$resp.StatusCode + " in " + [int]((Get-Date) - $t0).TotalSeconds + " s: " + $body.Substring(0, [math]::Min(250, $body.Length)))
        return ($body | ConvertFrom-Json)
    }

    # ---------------- base DECT ----------------
    function BasePost($url, $path, $bws, [hashtable]$d) {
        $r = Invoke-WebRequest -Uri "$url/$path" -Method Post -Body (Form $d) -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
             -Headers @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$url/"; "Origin" = $url } -UserAgent $UA `
             -WebSession $bws -UseBasicParsing -TimeoutSec 20
        return ($r.Content | ConvertFrom-Json)
    }
    function PreparaEAvviaBase($bip, $model) {
        # ritorna "0" se la base ha accettato l'avvio dell'aggiornamento, altrimenti un messaggio d'errore
        $bws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
        $url = $null
        foreach ($u in @("https://$bip", "http://$bip")) {
            try { Invoke-WebRequest -Uri "$u/" -UserAgent $UA -WebSession $bws -UseBasicParsing -TimeoutSec 10 | Out-Null; $url = $u; break }
            catch { if ($_.Exception.Response) { $url = $u; break } }
        }
        if (-not $url) { return "base non raggiungibile" }
        $chal = $null
        try { $acc = BasePost $url "cgi-bin/access" $bws @{ access = (Hex ([System.Security.Cryptography.SHA256]::Create()) $bUser) }; if ($acc.response -eq "success") { $chal = [string]$acc.body } }
        catch {
            $code = 0; if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
            if ($code -ne 404) { return ("login base: passo access errore " + $_.Exception.Message) }
        }
        $pw = if ($chal) { Hex ([System.Security.Cryptography.SHA256]::Create()) ($bPass + $chal) } else { $bPass }
        $lg = BasePost $url "cgi-bin/dologin" $bws @{ username = $bUser; password = $pw }
        if ($lg.response -ne "success" -or -not $lg.body.sid) { return ("login base FALLITO: " + ($lg | ConvertTo-Json -Compress -Depth 4)) }
        $sid = $lg.body.sid
        # La DP755 vuole anche il cookie "session-identity" = sid (la pagina lo mette da JavaScript):
        # senza, le letture tornano vuote e i salvataggi danno "session-expired". Alla DP750 non da' fastidio.
        $hostB = ([uri]$url).Host
        $bws.Cookies.Add((New-Object System.Net.Cookie("session-identity", $sid, "/", $hostB)))
        # come il browser: anche "device" (MAC codificato, es. ec%3A74%3Ad7...) e "version" (firmware)
        if ($lg.body.mac) { $bws.Cookies.Add((New-Object System.Net.Cookie("device", ([string]$lg.body.mac -replace ':', '%3A'), "/", $hostB))) }
        if ($lg.body.ver) { $bws.Cookies.Add((New-Object System.Net.Cookie("version", [string]$lg.body.ver, "/", $hostB))) }
        L ("   base ${bip}: cookie inviati: " + (($bws.Cookies.GetCookies([uri]"$url/") | ForEach-Object { $_.Name }) -join ", "))
        L ("   base ${bip}: login OK (" + $(if ($chal) { "cifrato" } else { "semplice" }) + "), risposta: " + (($lg | ConvertTo-Json -Compress -Depth 4) -replace '"sid":"[^"]*"', '"sid":"..."'))
        Start-Sleep -Seconds 2
        # nomi delle impostazioni (letti dalle pagine Firmware Upgrade delle basi):
        #   DP750 (1.0.17-1.0.21): "upgrade.https.verify_host" = Verify host when using SSL
        #   DP755 (1.0.3.x):       P22030 = Download host validation (stessa cosa)
        #   tutte: P6767 = firmware via (2 = HTTPS), P192 = server firmware, P232/P233 = prefisso/suffisso firmware,
        #          P238 = controllo firmware (0 = sempre; con "salta sempre" lo Start non fa niente)
        #   ATTENZIONE: sulla DP755 chiedere un nome che non conosce chiude la sessione ("session-expired")
        $isDP755 = ($model -match '755')
        $kVer = if ($isDP755) { "P22030" } else { "upgrade.https.verify_host" }
        $chiavi = "68:${kVer}:P6767:P192:P232:P233:P238:upgrade.override.dhcp.allow_common_options"
        $v = BasePost $url "cgi-bin/api.values.get" $bws @{ request = $chiavi; sid = $sid }
        L ("   base ${bip}: lettura -> " + ($v | ConvertTo-Json -Compress -Depth 4))
        if ($v.response -ne "success") { return ("lettura impostazioni rifiutata: " + ($v | ConvertTo-Json -Compress -Depth 4)) }
        $server = "${ip}:8089/zccgi/firmware_dir"
        # se la base punta gia' al centralino (Zero Config a volte mette un percorso con un codice, es. /zccgi/640827/firmware_dir) lo lascio com'e'
        if ("$($v.body.P192)" -like "${ip}:8089/zccgi*firmware_dir*") { $server = "$($v.body.P192)"; L "   base ${bip}: il server firmware punta gia' al centralino, lo lascio: $server" }
        $dati = @{ "P6767" = "2"; "P192" = $server; "P232" = ""; "P233" = ""; "P238" = "0"; "Pupgrade.override.dhcp.allow_common_options" = "0"; sid = $sid }
        # P238=0: "Always Check for New Firmware"; dhcp override=0: "Allow DHCP Options 43, 66 and 160 to override Server" = No
        # (su un apparato di prova era Si: la base ignorava il centralino e lo Start non faceva niente)
        $dati["P$kVer"] = "0"
        if ($isDP755) { $dati.Remove("PP22030"); $dati["P22030"] = "0" }
        $p = BasePost $url "cgi-bin/api.values.post" $bws $dati
        L ("   base ${bip}: salvo verifica certificato=No ($kVer), firmware via HTTPS, server=$server -> " + ($p | ConvertTo-Json -Compress -Depth 4))
        if ($p.response -ne "success") { return ("salvataggio rifiutato: " + ($p | ConvertTo-Json -Compress -Depth 4)) }
        $v2 = BasePost $url "cgi-bin/api.values.get" $bws @{ request = $chiavi; sid = $sid }
        L ("   base ${bip}: DOPO -> " + ($v2 | ConvertTo-Json -Compress -Depth 4))
        if ("$($v2.body.P192)" -ne $server) { return ("server firmware non salvato (vale '" + $v2.body.P192 + "')") }
        if ("$($v2.body.$kVer)" -eq "1") { return "verifica certificato rimasta su Yes" }
        if ("$($v2.body.'upgrade.override.dhcp.allow_common_options')" -eq "1") { return "override DHCP rimasto su Yes" }
        $st = BasePost $url "cgi-bin/upgrade_fw" $bws @{ sid = $sid }
        L ("   base ${bip}: avvio aggiornamento (Start / upgrade_fw) -> " + ($st | ConvertTo-Json -Compress -Depth 4))
        if ($st.response -ne "success") { return ("avvio aggiornamento rifiutato: " + ($st | ConvertTo-Json -Compress -Depth 4)) }
        return "0"
    }

    # ======================= lavoro =======================
    try {
        L "=== Inizio negozio $ip ==="
        if (-not (LoginUcm)) { AddRes "" "" "" "" "Login centralino fallito"; return $out }

        $lz = CgiS @{ action = "listZeroConfig" }
        $basi = @($lz.response.zeroconfig | Where-Object { $_.model -match '^DP75' } | Sort-Object ip -Unique)
        L ("Basi in Zero Config: " + (($basi | ForEach-Object { "$($_.model) $($_.ip) fw $($_.version) mac $($_.mac)" }) -join " | "))
        if ($basi.Count -eq 0) { AddRes "" "" "" "" "Nessuna base DP75x in Zero Config"; return $out }

        # gruppi per file firmware
        $gruppi = @(
            @{ nome = "DP755"; match = '^DP755'; target = $v755; bin = $bin755; push = "DP755" },
            @{ nome = "DP750"; match = '^DP75[02]$'; target = $v750; bin = $bin750; push = "DP750" }
        )
        foreach ($g in $gruppi) {
            $tutte = @($basi | Where-Object { $_.model -match $g.match })
            if ($tutte.Count -eq 0) { continue }
            $da = @($tutte | Where-Object { (VerNum $_.version) -lt (VerNum $g.target) })
            foreach ($b in ($tutte | Where-Object { (VerNum $_.version) -ge (VerNum $g.target) })) { AddRes $b.ip $b.model $b.version $b.version "Gia' aggiornata" }
            if ($da.Count -eq 0) { continue }
            if (-not $g.bin) { foreach ($b in $da) { AddRes $b.ip $b.model $b.version "" "Manca il file firmware per $($g.nome)" }; continue }

            # --- firmware sul centralino ---
            $name = Split-Path $g.bin -Leaf
            $lf = CgiS @{ action = "listFile"; path_select = "local"; type = "zc_firmware"; filter = '{"list_dir":1,"list_file":1}'; page = "1"; item_num = "50"; sord = "asc"; sidx = "model"; fuzzy = "" }
            # Un file con lo stesso nome e la stessa dimensione puo' essere una versione VECCHIA (es. DP755 1.0.3.25 = stessa dimensione
            # della 1.0.3.27): la base scarica quella e il centralino segna upgrade_fail_version. Quindi lo cancello sempre e ricarico.
            $fw = @($lf.response.zc_firmware | Where-Object { $_.n -ieq $name }) | Select-Object -First 1
            if ($fw) {
                L "Sul centralino c'e' gia' un $name (id $($fw.id), versione '$($fw.v)'): lo cancello e ricarico quello nuovo"
                $rm0 = CgiS @{ action = "removeFile"; type = "zc_firmware"; data = $name }
                L ("   removeFile: " + ($rm0 | ConvertTo-Json -Compress -Depth 4))
            }
            if ($true) {
                L "Carico $name sul centralino (Zero Config -> Firmware)"
                $hdr = Upload "zc_firmware_header" $g.bin 8192
                if ("$($hdr.response.result)" -ne "0") { foreach ($b in $da) { AddRes $b.ip $b.model $b.version "" "Centralino ha rifiutato il firmware (controllo)" }; continue }
                $fwModel = $hdr.response.model
                $up = Upload "zc_firmware" $g.bin 0
                if ("$($up.status)" -eq "-49") {
                    # "File already exists": sul centralino c'e' gia' un file con lo stesso nome (di solito una versione vecchia).
                    $lf2 = CgiS @{ action = "listFile"; path_select = "local"; type = "zc_firmware"; filter = '{"list_dir":1,"list_file":1}'; page = "1"; item_num = "50"; sord = "asc"; sidx = "model"; fuzzy = "" }
                    L ("   firmware gia' presenti sul centralino: " + (($lf2.response.zc_firmware | ForEach-Object { "id $($_.id) $($_.n) $($_.s) byte modelli $($_.m) versione '$($_.v)'" }) -join " | "))
                    $old = @($lf2.response.zc_firmware | Where-Object { $_.n -ieq $name }) | Select-Object -First 1
                    if ($false) {
                    } else {
                        L "   e' un file diverso con lo stesso nome: lo cancello (removeFile) e ricarico"
                        $rm = CgiS @{ action = "removeFile"; type = "zc_firmware"; data = $name }
                        L ("   removeFile: " + ($rm | ConvertTo-Json -Compress -Depth 4))
                        $hdr = Upload "zc_firmware_header" $g.bin 8192
                        $up = Upload "zc_firmware" $g.bin 0
                    }
                }
                if ("$($up.response.result)" -ne "0" -or -not $up.response.id) { foreach ($b in $da) { AddRes $b.ip $b.model $b.version "" "Caricamento firmware sul centralino non riuscito" }; continue }
                $fwId = $up.response.id
            }
            if (-not $fwModel) { $fwModel = $g.push }
            $u = CgiS @{ action = "updateZcFirmware"; enable = "1"; model = $fwModel; version = $g.target; comment = ""; id = "$fwId" }
            L ("updateZcFirmware id $fwId modelli $fwModel versione $($g.target): status " + $u.status)

            # --- DP755: le basi sono gia' configurate dal centralino (verifica certificato No, HTTPS, server = centralino):
            #     basta l'invio da Zero Config (pushZCFw). Entrare nella DP755 da script non funziona (session-expired).
            if ($g.nome -eq "DP755") {
                $p = CgiS @{ action = "pushZCFw"; id = "$fwId"; push_type = "model"; push_target = "DP755"; push_time_start = "0" }
                L ("pushZCFw id $fwId -> DP755: " + ($p | ConvertTo-Json -Compress -Depth 4))
                if ($p.status -ne 0) { foreach ($b in $da) { AddRes $b.ip $b.model $b.version "" "Invio dal centralino rifiutato (status $($p.status))" }; continue }
                $okBasi = @($da)
            } else {
            # --- DP750: impostazioni sulla base + Start ---
            $okBasi = @()
            foreach ($b in $da) {
                try { $vh = PreparaEAvviaBase $b.ip $b.model } catch { $vh = "errore base: " + $_.Exception.Message }
                if ($vh -eq "0") { $okBasi += $b } else { L ("   base $($b.ip): " + $vh); AddRes $b.ip $b.model $b.version "" ("Non aggiornata: " + $vh) }
            }
            }
            if ($okBasi.Count -eq 0) { continue }

            # --- attesa ---
            $t0 = Get-Date; $fatte = @{}; $ultimo = @{}
            while (((Get-Date) - $t0).TotalMinutes -lt $attesaMax -and $fatte.Count -lt $okBasi.Count) {
                Start-Sleep -Seconds 30
                try {
                    $lz2 = CgiS @{ action = "listZeroConfig" }
                    foreach ($b in $okBasi) {
                        if ($fatte.ContainsKey($b.mac)) { continue }
                        $d = @($lz2.response.zeroconfig | Where-Object { $_.mac -eq $b.mac }) | Select-Object -First 1
                        if (-not $d) { continue }
                        $stato = "$($d.fwup_state)"
                        if ($ultimo[$b.mac] -ne "$stato|$($d.version)") { L ("   base $($b.ip): stato '$stato', versione $($d.version)  (" + [int]((Get-Date) - $t0).TotalSeconds + " s)"); $ultimo[$b.mac] = "$stato|$($d.version)" }
                        if ((VerNum $d.version) -ge (VerNum $g.target)) {
                            $fatte[$b.mac] = $true; AddRes $b.ip $b.model $b.version $d.version "Aggiornata"
                        }
                    }
                } catch { L ("   controllo: " + $_.Exception.Message) }
            }
            foreach ($b in $okBasi) { if (-not $fatte.ContainsKey($b.mac)) { AddRes $b.ip $b.model $b.version "" ("Non finita entro $attesaMax min (ultimo stato: " + $ultimo[$b.mac] + ")") } }
        }
    } catch {
        L ("ERRORE: " + $_.Exception.Message)
        AddRes "" "" "" "" ("Errore: " + $_.Exception.Message)
    }
    L "=== Fine negozio $ip ==="
    return $out
}

# ======================================================================
# Avvio a gruppi di $InParallelo negozi
# ======================================================================
$risultati = New-Object System.Collections.Generic.List[object]
$coda = New-Object System.Collections.Queue; $ips | ForEach-Object { $coda.Enqueue($_) }
$jobs = @{}
$p750 = if ($bin750) { $bin750.FullName } else { "" }
$p755 = if ($bin755) { $bin755.FullName } else { "" }
$visti = @{}

while ($coda.Count -gt 0 -or $jobs.Count -gt 0) {
    while ($coda.Count -gt 0 -and $jobs.Count -lt $InParallelo) {
        $ip = $coda.Dequeue()
        Write-Host ("{0}  AVVIO negozio {1}" -f (Get-Date -Format "HH:mm:ss"), $ip) -ForegroundColor Cyan
        $jobs[$ip] = Start-Job -ScriptBlock $worker -ArgumentList $ip, $uUser, $uPass, $bUser, $bPass, $logDir, $p750, $p755, $VersioneDP750, $VersioneDP755, $AttesaMaxMin
    }
    Start-Sleep -Seconds 5
    # mostra le righe nuove dei log
    foreach ($ip in @($jobs.Keys)) {
        $lf = Join-Path $logDir "$ip.log"
        if (Test-Path $lf) {
            $righe = @(Get-Content $lf -Encoding UTF8)
            $da = if ($visti.ContainsKey($ip)) { $visti[$ip] } else { 0 }
            for ($i = $da; $i -lt $righe.Count; $i++) {
                $col = if ($righe[$i] -match 'FALLIT|ERRORE|rifiutat|non riuscit|fail') { "Red" } elseif ($righe[$i] -match 'Aggiornata|upgrade_success|OK') { "Green" } else { "Gray" }
                Write-Host ("[$ip] " + $righe[$i]) -ForegroundColor $col
            }
            $visti[$ip] = $righe.Count
        }
        $j = $jobs[$ip]
        if ($j.State -ne "Running") {
            $r = @(Receive-Job $j -ErrorAction SilentlyContinue | Where-Object { $_ -and $_.PSObject.Properties["Negozio"] })
            foreach ($x in $r) { $risultati.Add($x); Write-Host ("   RISULTATO {0} {1} {2}: {3} -> {4}  {5}" -f $x.Negozio, $x.Base, $x.Modello, $x.Prima, $x.Dopo, $x.Esito) -ForegroundColor $(if ($x.Esito -match "Aggiornata|Gia'") { "Green" } else { "Yellow" }) }
            Remove-Job $j -Force; $jobs.Remove($ip)
        }
    }
}

$csv = Join-Path $PSScriptRoot ("risultati_basi_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".csv")
$risultati | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8 -Delimiter ";"
Write-Host ""
Write-Host "=== RIEPILOGO ===" -ForegroundColor Cyan
$risultati | Group-Object Esito | Sort-Object Count -Descending | ForEach-Object { Write-Host ("{0,4}  {1}" -f $_.Count, $_.Name) }
Write-Host "Risultati in: $csv" -ForegroundColor Cyan
