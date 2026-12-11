# =====================================================================
#  AGGIORNA FIRMWARE UCM
#  Backup, caricamento firmware, riavvio e verifica su piu' centralini. ATTENZIONE: li riavvia.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       1-INDIRIZZI-IP.txt, poi metti il firmware .bin nella cartella (passo 2), poi 3-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Aggiorna-UCM.ps1
# Aggiorna il firmware dei centralini Grandstream UCM elencati in 1-INDIRIZZI-IP.txt
# (stessa cartella), con la stessa procedura provata a mano su un centralino di prova:
#   1. controlla la versione attuale (se e' gia' aggiornato, lo salta)
#   2. login
#   3. backup locale sul centralino (configurazione + IM)
#   4. carica sul centralino il file .bin che sta in questa cartella (o sottocartelle)
#      - UCM6301/6302: ucm6301_ucm6302fw.bin
#      - UCM6300A/6302A: il .bin del pacchetto 6300A_6302A
#      (con -Online invece lo fa scaricare al centralino dal server Grandstream)
#   5. aspetta che il centralino abbia installato, poi riavvia
#   6. dopo il riavvio verifica la nuova versione
#
# Lavora su piu' centralini in parallelo (di default 3 alla volta).
# ATTENZIONE: ogni centralino si riavvia -> negozio senza telefoni per qualche minuto.
# Lanciarlo fuori orario. Log dettagliati nella cartella "log".

param(
    [string]$ListFile = (Join-Path $PSScriptRoot "1-INDIRIZZI-IP.txt"),
    [string]$Versione = "1.0.33.42",
    [int]$InParallelo = 3,
    [switch]$Online,
    [int]$AttesaInstallazioneMin = 10,
    [switch]$SenzaRiavvio
)

if (-not (Test-Path $ListFile)) { Write-Host "Non trovo $ListFile" -ForegroundColor Red; exit 1 }

$ips = @()
foreach ($line in Get-Content $ListFile) {
    $line = ($line -split '#')[0].Trim()
    if ($line -eq "") { continue }
    $p = @($line.Split(",") | ForEach-Object { $_.Trim() })
    $ip = ($p[0].Split(".") | ForEach-Object { [string][int]$_ }) -join "."
    $ips += ,@($ip, $(if ($p.Count -ge 2) { $p[1] } else { "" }), $(if ($p.Count -ge 3) { $p[2] } else { "" }))
}
if ($ips.Count -eq 0) { Write-Host "Nessun IP in 1-INDIRIZZI-IP.txt" -ForegroundColor Red; exit 1 }

Write-Host ""
Write-Host ("Centralini da aggiornare alla {0}: {1}" -f $Versione, $ips.Count) -ForegroundColor Yellow
$ips | ForEach-Object { Write-Host ("  " + $_[0]) }
Write-Host ""
Write-Host "Ogni centralino verra' riavviato. Scrivi SI per continuare:" -ForegroundColor Yellow
if ((Read-Host) -ne "SI") { Write-Host "Annullato."; exit 0 }

$defUser = Read-Host "Nome utente (Invio = admin)"
if ([string]::IsNullOrWhiteSpace($defUser)) { $defUser = "admin" }
$sec = Read-Host "Password" -AsSecureString
$defPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

# --- file firmware (.bin) nella cartella dello script ---
$binStd = $null; $binA = $null
if (-not $Online) {
    $bins = Get-ChildItem -Path $PSScriptRoot -Filter "*.bin" -File -Recurse -ErrorAction SilentlyContinue
    $binStd = $bins | Where-Object { $_.Name -match '6301' -and $_.Name -match '6302' -and $_.Name -notmatch '6302a' } | Select-Object -First 1
    $binA   = $bins | Where-Object { $_.Name -match '6300a|6302a' } | Select-Object -First 1
    Write-Host ("File per UCM6301/6302 : " + $(if ($binStd) { "$($binStd.FullName) ($([math]::Round($binStd.Length/1MB)) MB)" } else { "NON TROVATO" })) -ForegroundColor DarkGray
    Write-Host ("File per UCM6300A/6302A: " + $(if ($binA) { $binA.FullName } else { "non trovato (quei modelli verranno saltati)" })) -ForegroundColor DarkGray
    if (-not $binStd -and -not $binA) { Write-Host "Nessun file .bin nella cartella dello script." -ForegroundColor Red; exit 1 }
}

$logDir = Join-Path $PSScriptRoot "log"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$out = Join-Path $PSScriptRoot ("risultati_aggiornamento_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".csv")
"IP,Prima,Dopo,Esito" | Out-File $out -Encoding utf8

$worker = {
    param($ip, $user, $pass, $target, $attesaMin, $senzaRiavvio, $logDir, $online, $binStdPath, $binAPath)

    $log = Join-Path $logDir ("$ip.log")
    function L($m) { ("{0}  {1}" -f (Get-Date -Format "HH:mm:ss"), $m) | Out-File $log -Append -Encoding utf8 }

    try {
        Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAllUpg : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
        [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllUpg
    } catch {}
    [System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'

    $base = "https://${ip}:8089"
    $script:ws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $script:sid = ""

    function Cgi([hashtable]$data, [int]$timeout = 20) {
        $act = $data["action"]
        $t0c = Get-Date
        if ($act -ne "getAutoUpgradeTaskStatus" -and $act -ne "checkUpdateFirmwareStatus") { L ("   -> richiesta '$act' (attesa massima $timeout s)") }
        if ($script:sid) { $data["session_name"] = $script:sid }
        $pairs = $data.GetEnumerator() | ForEach-Object { "$($_.Key)=$(([uri]::EscapeDataString([string]$_.Value)) -replace '%20', '+')" }
        $r = Invoke-WebRequest -Uri "$base/cgi" -Method Post -Body ($pairs -join "&") `
             -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
             -Headers @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$base/"; "Origin" = $base } `
             -WebSession $script:ws -UseBasicParsing -TimeoutSec $timeout
        $ms = [int]((Get-Date) - $t0c).TotalMilliseconds
        $o = $null; try { $o = ($r.Content | ConvertFrom-Json) } catch { $o = [pscustomobject]@{ raw = $r.Content } }
        if ($act -ne "getAutoUpgradeTaskStatus" -and $act -ne "checkUpdateFirmwareStatus" -and $act -ne "login" -and $act -ne "challenge") { L ("   <- '$act' risposta in $ms ms, status " + $o.status) }
        return $o
    }
    function J($o) { $s = ($o | ConvertTo-Json -Compress -Depth 6); if ($s.Length -gt 400) { $s.Substring(0, 400) } else { $s } }
    # getInfo senza sessione: risponde anche prima del login e dopo il riavvio
    function Info() {
        try {
            $r = Invoke-WebRequest -Uri "$base/cgi" -Method Post -Body "action=getInfo" -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
                 -Headers @{ "X-Requested-With" = "XMLHttpRequest" } -UseBasicParsing -TimeoutSec 10
            return ($r.Content | ConvertFrom-Json).response
        } catch { return $null }
    }
    function Ver() { $i = Info; if ($i) { $i.prog_version } else { $null } }
    function Modello() { $i = Info; if ($i) { $i.model_name } else { "" } }
    # risultato del centralino, sempre nello stesso formato
    function Res($a, $b, $c, $d) { return [pscustomobject]@{ IP = $a; Prima = $b; Dopo = $c; Esito = $d } }
    function VerNum($v) { try { [version]$v } catch { [version]"0.0" } }

    $prima = ""
    try {
        L "=== Inizio ==="
        $prima = Ver
        L "Versione attuale: $prima"
        if (-not $prima) { return (Res $ip "" "" "Non raggiungibile") }
        if ((VerNum $prima) -ge (VerNum $target)) { return (Res $ip $prima $prima "Gia' aggiornato") }

        # Login (riutilizzabile: se la sessione scade, lo script rientra da solo)
        $script:sid = ""
        function Login() {
            $script:sid = ""
            $script:ws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
            $ch = Cgi @{ action = "challenge"; user = $user }
            $md5 = [System.Security.Cryptography.MD5]::Create()
            $tok = -join ($md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($ch.response.challenge + $pass)) | ForEach-Object { $_.ToString("x2") })
            $lg = Cgi @{ action = "login"; user = $user; token = $tok }
            if (-not $lg.response -or -not $lg.response.user) { L ("Login fallito: " + (J $lg)); return $false }
            $script:sid = $lg.response.session_name
            if ($script:sid) { $script:ws.Cookies.Add((New-Object System.Net.Cookie("session-identify", $script:sid, "/", $ip))) }
            L "Login OK"
            return $true
        }
        $script:rientroFallito = $false
        function Stato() {
            $s = Cgi @{ action = "getAutoUpgradeTaskStatus" } 15
            if ($s.status -eq -6) {
                if ($script:rientroFallito) { throw "RIENTRO_FALLITO" }
                L "Sessione scaduta, rientro"
                if (Login) { $s = Cgi @{ action = "getAutoUpgradeTaskStatus" } 15 }
                else { $script:rientroFallito = $true; throw "RIENTRO_FALLITO" }
            }
            return $s
        }
        if (-not (Login)) { return (Res $ip $prima "" "Login fallito (password o captcha)") }

        # Solo per il registro: "finish" qui e' lo stato del task precedente, NON vuol dire che il firmware nuovo sia pronto
        $giaPronto = $false
        try { $s0 = Stato; L ("stato iniziale (solo informativo): " + (J $s0)) } catch {}

        if (-not $giaPronto) {
            # Backup locale (configurazione + IM), come la pagina Backup.
            # Registrato su un apparato di prova (1.0.33.42): updateBackupSettings vuole anche backup_id = backup_id-0
            # (senza, i firmware 1.0.31/1.0.33 rispondono -9 "Abnormal system error").
            # Su un centralino di prova (1.0.29) funzionava il formato senza backup_id e con type = realtime.
            # Il backup si considera fatto SOLO se il file compare nell'elenco dei backup del centralino.
            # Senza backup confermato l'aggiornamento NON viene fatto.
            try {
                function ElencoBackup() {
                    # firmware nuovi: file .tgz (filtro tar+tgz, visto su un apparato di prova); firmware vecchi: .tar (filtro solo tar, visto su un apparato di prova con 1.0.9.10)
                    $nomi = @()
                    foreach ($flt in @('{"list_dir":0,"list_file":1,"file_suffix":["tar","tgz"]}', '{"list_dir":0,"list_file":1,"file_suffix":["tar"]}')) {
                        try {
                            $lf = Cgi @{ action = "listFile"; type = "backup"; filter = $flt; item_num = "10"; page = "1"; sidx = "d"; sord = "desc" } 30
                            if ($lf.response -and $lf.response.backup) { $nomi += @($lf.response.backup | ForEach-Object { $_.n }) }
                        } catch {}
                    }
                    return $nomi
                }
                $comuni = @{ location = "local"; username = ""; password = ""; server = ""; backup_dir = ""; config = "yes"; im = "yes"; im_file = "no";
                             cdr = "no"; voice_record = "no"; vfax = "no"; voicemail_file = "no"; voice_file = "no"; queue_log = "no"; storage = "no"; conference_report = "no" }
                $f1 = $comuni.Clone(); $f1["action"] = "updateBackupSettings"; $f1["backup_id"] = "backup_id-0"
                $b1 = Cgi $f1
                L ("updateBackupSettings (formato nuovo, con backup_id): " + (J $b1))
                if ($b1.status -ne $null -and [int]$b1.status -ne 0) {
                    $f2 = $comuni.Clone(); $f2["action"] = "updateBackupSettings"; $f2["type"] = "realtime"
                    $b1 = Cgi $f2
                    L ("updateBackupSettings (formato 1.0.29, senza backup_id): " + (J $b1))
                }
                if ($b1.status -ne $null -and [int]$b1.status -ne 0) {
                    # esattamente i campi registrati su un apparato di prova (firmware 1.0.9.10)
                    $f3 = @{ action = "updateBackupSettings"; type = "realtime"; location = "local"; config = "yes"; cdr = "no"; voice_record = "no"; vfax = "no";
                             voicemail_file = "no"; voice_file = "no"; queue_log = "no"; storage = "no"; conference_report = "no"; im = "no" }
                    $b1 = Cgi $f3
                    L ("updateBackupSettings (formato 1.0.9, come su un apparato di prova): " + (J $b1))
                }
                if ($b1.status -ne $null -and [int]$b1.status -ne 0) { L "ERRORE: il centralino rifiuta le impostazioni di backup in entrambi i formati"; return (Res $ip $prima "" "Backup non riuscito (impostazioni rifiutate): aggiornamento NON fatto") }

                $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
                $b2 = Cgi @{ action = "backupUCMConfig"; "file-backup" = "backup_$stamp.tar realtime" } 120
                L ("backupUCMConfig: " + (J $b2))
                if ($b2.status -ne $null -and [int]$b2.status -ne 0) { return (Res $ip $prima "" "Backup non avviato (status $($b2.status)): aggiornamento NON fatto") }

                # attesa: avanzamento (firmware nuovi) e comparsa del file nell'elenco (tutti)
                $trovato = $false
                for ($k = 0; $k -lt 36 -and -not $trovato; $k++) {
                    Start-Sleep -Seconds 5
                    try { $bs = Cgi @{ action = "getBackupStatus" } 15; if ($bs.status -eq 0 -and $bs.response.backup_percent) { L ("   backup: " + $bs.response.backup_percent + "%") } } catch {}
                    if ($k % 2 -eq 1) {
                        $el = ElencoBackup
                        if ($el | Where-Object { $_ -like "backup_$stamp*" }) { $trovato = $true }
                    }
                }
                if (-not $trovato) { L "ERRORE: il file backup_$stamp non e' comparso nell'elenco dei backup entro 3 minuti"; return (Res $ip $prima "" "Backup non confermato: aggiornamento NON fatto") }
                L "Backup confermato: backup_$stamp presente sul centralino"
            } catch { L ("Backup errore: " + $_.Exception.Message); return (Res $ip $prima "" "Backup non riuscito: aggiornamento NON fatto") }

            $comandoAppeso = $false
            $installato = $false
            if (-not $online) {
                # Carica il file .bin (come "System Firmware (.bin) -> Choose File to Upload" della pagina)
                $mod = Modello
                $bin = if ($mod -match '630\dA') { $binAPath } else { $binStdPath }
                if (-not $bin) { return (Res $ip $prima "" "Nessun file .bin per il modello $mod - saltato") }
                L ("Modello $mod, carico " + (Split-Path $bin -Leaf) + " (" + [math]::Round((Get-Item $bin).Length/1MB) + " MB)")
                try {
                    Add-Type -AssemblyName System.Net.Http
                    [System.Net.ServicePointManager]::Expect100Continue = $false
                    $h = New-Object System.Net.Http.HttpClientHandler
                    # Stessi cookie della sessione di login (TRACKID ecc.): su un apparato di prova senza di questi
                    # il centralino ha rifiutato il file con status -6 (sessione non valida)
                    $h.CookieContainer = $script:ws.Cookies
                    $h.UseCookies = $true
                    L ("Cookie usati per il caricamento: " + (($script:ws.Cookies.GetCookies((New-Object System.Uri $base)) | ForEach-Object { $_.Name }) -join ", "))
                    # Prima di caricare, controllo che la sessione sia ancora valida
                    $chk = Cgi @{ action = "checkUpdateFirmwareStatus" } 15
                    if ($chk.status -eq -6) { L "Sessione scaduta prima del caricamento, rientro"; if (-not (Login)) { return (Res $ip $prima "" "Nuovo login rifiutato prima del caricamento - NON aggiornato") }; $h.CookieContainer = $script:ws.Cookies }
                    $hc = New-Object System.Net.Http.HttpClient($h)
                    $hc.Timeout = [TimeSpan]::FromMinutes(40)
                    $hc.DefaultRequestHeaders.Add("X-Requested-With", "XMLHttpRequest")
                    $hc.DefaultRequestHeaders.Add("Referer", "$base/")
                    $fs = [System.IO.File]::OpenRead($bin)
                    # Formato identico a quello di Chrome (su un apparato di prova il formato standard di .NET e' stato rifiutato con result 1):
                    #   Content-Type: multipart/form-data; boundary=----WebKitFormBoundary...   (senza virgolette)
                    #   Content-Disposition: form-data; name="file"; filename="ucm6301_ucm6302fw.bin"
                    #   Content-Type: application/octet-stream
                    $boundary = "----WebKitFormBoundary" + ([guid]::NewGuid().ToString("N").Substring(0, 16))
                    $mp = New-Object System.Net.Http.MultipartFormDataContent($boundary)
                    [void]$mp.Headers.Remove("Content-Type")
                    [void]$mp.Headers.TryAddWithoutValidation("Content-Type", "multipart/form-data; boundary=$boundary")
                    $sc = New-Object System.Net.Http.StreamContent($fs)
                    [void]$sc.Headers.TryAddWithoutValidation("Content-Disposition", ('form-data; name="file"; filename="' + (Split-Path $bin -Leaf) + '"'))
                    [void]$sc.Headers.TryAddWithoutValidation("Content-Type", "application/octet-stream")
                    $mp.Add($sc)
                    L ("Formato invio: multipart/form-data; boundary=$boundary, campo file = " + (Split-Path $bin -Leaf) + ", " + $fs.Length + " byte")
                    $t0 = Get-Date
                    $task = $hc.PostAsync("$base/cgi?action=uploadfile&type=firmware&session_name=$($script:sid)", $mp)
                    while (-not $task.Wait(10000)) {
                        try { $pos = $fs.Position } catch { $pos = 0 }
                        $pct = [math]::Round(100 * $pos / $fs.Length, 1)
                        $sec = [int]((Get-Date) - $t0).TotalSeconds
                        $vel = if ($sec -gt 0) { [math]::Round($pos / 1MB / $sec, 1) } else { 0 }
                        L ("   caricamento: $pct% (" + [math]::Round($pos/1MB) + " di " + [math]::Round($fs.Length/1MB) + " MB, $vel MB/s, $sec s)")
                    }
                    $resp = $task.GetAwaiter().GetResult()
                    $body = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult()
                    try { $fs.Dispose() } catch {}; $hc.Dispose()
                    L ("Caricamento finito in " + [int]((Get-Date) - $t0).TotalSeconds + " s, HTTP " + [int]$resp.StatusCode + ": " + $body.Substring(0, [math]::Min(300, $body.Length)))
                    if (-not $resp.IsSuccessStatusCode) { return (Res $ip $prima "" "Caricamento rifiutato (HTTP $([int]$resp.StatusCode)) - vedi log") }
                    $bj = $null; try { $bj = $body | ConvertFrom-Json } catch {}
                    if ($bj -and $bj.status -ne $null -and [int]$bj.status -ne 0) { return (Res $ip $prima "" "Caricamento rifiutato (status $($bj.status)) - NON aggiornato, vedi log") }
                    if (-not $bj -or "$($bj.response.result)" -ne "0") { L "Risposta al caricamento diversa da quella vista su un apparato di prova (result 0)"; return (Res $ip $prima "" "Caricamento non confermato dal centralino - NON aggiornato, vedi log") }
                } catch {
                    try { $fs.Dispose() } catch {}
                    L ("Caricamento errore: " + $_.Exception.Message + " " + $_.Exception.InnerException)
                    return (Res $ip $prima "" "Caricamento del file non riuscito - vedi log")
                }
                # Due comportamenti registrati:
                #  - firmware vecchi (es. 1.0.9.10): il caricamento risponde solo a installazione finita,
                #    con result 0 e need_apply = yes -> si passa direttamente al riavvio
                #  - firmware nuovi (es. 1.0.33.x): il caricamento risponde subito con need_apply = no e poi
                #    la pagina manda "upgradeFirmwareHandler" (circa 4 minuti) -> need_apply = yes
                $installato = $false
                if ("$($bj.response.need_apply)" -eq "yes") {
                    $installato = $true
                    L "Il centralino ha gia' installato durante il caricamento (need_apply = yes, come su un apparato di prova): niente upgradeFirmwareHandler"
                } else {
                try {
                    L "Avvio installazione (upgradeFirmwareHandler), puo' durare diversi minuti"
                    $t1 = Get-Date
                    L "   (durante l'installazione il centralino non risponde finche' non ha finito: su un apparato di prova circa 4 minuti)"
                    $uh = Cgi @{ action = "upgradeFirmwareHandler"; type = "firmware" } 900
                    L ("upgradeFirmwareHandler dopo " + [int]((Get-Date) - $t1).TotalSeconds + " s: " + (J $uh))
                    if ($uh.status -ne $null -and [int]$uh.status -ne 0) { return (Res $ip $prima "" "Installazione rifiutata (status $($uh.status)) - vedi log") }
                    if ($uh.response.need_apply -eq "yes") { $installato = $true; L "Installazione finita (need_apply = yes)" }
                } catch {
                    L ("upgradeFirmwareHandler: nessuna risposta (" + $_.Exception.Message + "), controllo lo stato")
                }
                }
                $comandoAppeso = $true
            } else {
                # Cerca la nuova versione
                try { L ("getFirmwareUpgradeCheck: " + (J (Cgi @{ action = "getFirmwareUpgradeCheck" } 60))) } catch { L ("Detect errore: " + $_.Exception.Message) }
                Start-Sleep -Seconds 10
                try { L ("getAutoUpgradeLatestRes: " + (J (Cgi @{ action = "getAutoUpgradeLatestRes" } 30))) } catch {}

                # Lancia l'aggiornamento
                $comandoAppeso = $false
                # Il centralino puo' metterci molto a rispondere: se non risponde in tempo,
                # si va avanti e si controlla lo stato (su un apparato di prova il comando e' andato in timeout)
                try {
                    $u = Cgi @{ action = "updateAutoUpgradeTask"; task_type = "firmware_upgrade" } 180
                    L ("updateAutoUpgradeTask: " + (J $u))
                    if ($u.status -ne $null -and [int]$u.status -ne 0) { return (Res $ip $prima "" "Aggiornamento non accettato (status $($u.status)) - vedi log") }
                } catch {
                    L ("updateAutoUpgradeTask: nessuna risposta (" + $_.Exception.Message + "), controllo lo stato")
                    $comandoAppeso = $true   # su un apparato di prova e' successo proprio mentre scaricava
                }
            }

            # Segue l'aggiornamento. Visto su un apparato di prova:
            #  - mentre scarica/installa, lo stato passa da "downloading" oppure il centralino
            #    smette di rispondere per qualche minuto;
            #  - quando ha finito torna a rispondere con "finish" (e need_apply = yes).
            # Si considera pronto solo se c'e' stato uno di quei segnali di lavoro E poi
            # il centralino risponde di nuovo "finish" per 3 controlli di fila.
            $fine = $false; $lavoro = $comandoAppeso; $ok = 0
            if ($installato) { $fine = $true }
            # Per sicurezza non si riavvia mai prima di $attesaMin minuti dall'inizio dell'installazione
            # (su un apparato di prova l'installazione e' durata circa 5 minuti): riavviare a meta' potrebbe rovinarlo.
            $inizio = Get-Date
            if ($lavoro -and -not $fine) { L "Il centralino sta lavorando, controllo lo stato" }
            for ($i = 0; $i -lt 100 -and -not $fine; $i++) {
                Start-Sleep -Seconds 15
                try {
                    $s = Stato
                    $st = $s.response.upgrade_status
                    $na = ""
                    try { $na = (Cgi @{ action = "checkUpdateFirmwareStatus" } 15).response.need_apply } catch {}
                    L ("stato: " + (J $s.response) + "  need_apply: " + $na)
                    if ($st -and $st -ne "finish") { if (-not $lavoro) { L "Segnale di lavoro: $st"; $inizio = Get-Date }; $lavoro = $true; $ok = 0 }
                    if ($st -match "fail|error") { return (Res $ip $prima "" "Aggiornamento fallito: $st") }
                    if ($lavoro -and ($st -eq "finish" -or $na -eq "yes")) { $ok++ } else { $ok = 0 }
                    if ($ok -ge 3 -and ((Get-Date) - $inizio).TotalMinutes -ge $attesaMin) { $fine = $true; L "Firmware nuovo pronto"; break }
                    if (-not $lavoro -and $i -ge 12) { L "Nessun segnale di download in 3 minuti"; return (Res $ip $prima "" "L'aggiornamento non e' partito - nessun riavvio fatto") }
                } catch {
                    if ($_.Exception.Message -match "RIENTRO_FALLITO") { return (Res $ip $prima "" "Sessione persa e nuovo login rifiutato: controllare a mano (NON riavviato)") }
                    if (-not $lavoro) { L "Segnale di lavoro: il centralino non risponde (sta scaricando/installando?)"; $inizio = Get-Date }; $lavoro = $true; $ok = 0; L ("nessuna risposta (" + $_.Exception.Message + ")") }
            }
            if (-not $fine) { return (Res $ip $prima "" "Firmware nuovo non pronto dopo 25 minuti - nessun riavvio fatto") }
        }

        if ($senzaRiavvio) { return (Res $ip $prima "" "Installato, riavvio da fare a mano") }

        # Riavvio: GET /cgi?action=rebootSystem&_=...&session_name=... (registrato su un apparato di prova col pulsante "Riavvia").
        # Su un centralino di prova la mia prova senza session_name non aveva riavviato. Se non si spegne si prova anche in POST.
        $giu = $false
        foreach ($modo in @("get", "post")) {
            try {
                if ($modo -eq "post") { $r = Cgi @{ action = "rebootSystem" } 20; L ("rebootSystem (POST): " + (J $r)) }
                else {
                    $ts = [DateTimeOffset]::Now.ToUnixTimeMilliseconds()
                    $r = Invoke-WebRequest -Uri "$base/cgi?action=rebootSystem&_=$ts&session_name=$($script:sid)" -Method Get -WebSession $script:ws `
                        -Headers @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$base/" } -UseBasicParsing -TimeoutSec 20
                    L ("rebootSystem (GET): " + $r.Content)
                }
            } catch { L ("rebootSystem ($modo): " + $_.Exception.Message) }
            for ($k = 0; $k -lt 12; $k++) { Start-Sleep -Seconds 10; if (-not (Ver)) { $giu = $true; break }; L ("   ancora acceso dopo " + (($k + 1) * 10) + " s") }
            if ($giu) { L "Il centralino si e' spento: riavvio in corso"; break }
            L "Dopo il comando ($modo) il centralino e' ancora acceso"
        }
        if (-not $giu) { return (Res $ip $prima "" "Firmware pronto ma riavvio NON partito: riavviare a mano") }

        # Verifica dopo il riavvio (fino a 30 minuti)
        Start-Sleep -Seconds 90
        $dopo = $null
        # su un apparato di prova (da 1.0.9.10) dopo 16 minuti il sistema era su ma la pagina web non ancora: attesa fino a 30 minuti
        L "Attendo che torni su (controllo ogni 30 s, massimo 30 minuti)"
        for ($i = 0; $i -lt 57; $i++) {
            $dopo = Ver
            if ($dopo) { break }
            L ("   non ancora raggiungibile (" + [int](90 + $i * 30) + " s dal riavvio)")
            Start-Sleep -Seconds 30
        }
        L "Versione dopo: $dopo"
        if (-not $dopo) { return (Res $ip $prima "" "Dopo 30 minuti la pagina web non risponde: controllare con ping/SSH (status)") }
        if ($dopo -eq $prima) { return (Res $ip $prima $dopo "Riavviato ma versione invariata - riavvio mancato o installazione non finita") }
        return (Res $ip $prima $dopo "OK")
    } catch {
        $em = $_.Exception.Message
        L ("Errore: " + $em)
        return (Res $ip $prima "" ("Errore: " + ($em -replace "[\r\n]+", " ")))
    }
}

# --- mostra in diretta, colorate, le righe che ogni centralino scrive nel suo registro ---
$letti = @{}
foreach ($e in $ips) { $f = Join-Path $logDir ($e[0] + ".log"); $letti[$e[0]] = $(if (Test-Path $f) { @(Get-Content $f -Encoding UTF8).Count } else { 0 }) }
function Mostra() {
    foreach ($e in $ips) {
        $f = Join-Path $logDir ($e[0] + ".log")
        if (-not (Test-Path $f)) { continue }
        $righe = @(Get-Content $f -Encoding UTF8 -ErrorAction SilentlyContinue)
        if ($righe.Count -lt $letti[$e[0]]) { continue }   # file momentaneamente occupato: riprovo al giro dopo
        for ($n = $letti[$e[0]]; $n -lt $righe.Count; $n++) {
            $t = $righe[$n]
            $col = "Gray"
            if ($t -match "ERRORE|rifiut|fallit|NON |non risponde|Errore") { $col = "Red" }
            elseif ($t -match "ATTENZIONE|ancora acceso|non ancora") { $col = "Yellow" }
            elseif ($t -match "Login OK|confermato|finita|spento|Versione dopo|Inizio|accettato|result.: 0") { $col = "Green" }
            elseif ($t -match "caricamento:") { $col = "Cyan" }
            Write-Host ("[{0,-14}] {1}" -f $e[0], $t) -ForegroundColor $col
        }
        $letti[$e[0]] = $righe.Count
    }
}

$jobs = @()
foreach ($e in $ips) {
    while ((@($jobs | Where-Object { $_.State -eq "Running" })).Count -ge $InParallelo) { Mostra; Start-Sleep -Seconds 3 }
    $u = if ($e[1]) { $e[1] } else { $defUser }
    $p = if ($e[2]) { $e[2] } else { $defPass }
    Write-Host ("Avvio {0}" -f $e[0]) -ForegroundColor Cyan
    $jobs += Start-Job -ScriptBlock $worker -ArgumentList $e[0], $u, $p, $Versione, $AttesaInstallazioneMin, ([bool]$SenzaRiavvio), $logDir, ([bool]$Online), $(if ($binStd) { $binStd.FullName } else { "" }), $(if ($binA) { $binA.FullName } else { "" })
}

Write-Host ""
Write-Host "Tutti avviati, seguo i registri in diretta..." -ForegroundColor Yellow
while (@($jobs | Where-Object { $_.State -eq "Running" }).Count -gt 0) { Mostra; Start-Sleep -Seconds 3 }
Mostra
Write-Host ""
Write-Host "===== RIEPILOGO =====" -ForegroundColor Yellow

foreach ($j in $jobs) {
    $r = Receive-Job $j -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties["Esito"] } | Select-Object -Last 1
    if (-not $r) { $r = [pscustomobject]@{ IP = "?"; Prima = ""; Dopo = ""; Esito = "Nessun risultato dal processo: vedi log" } }
    $ok = ($r.Esito -eq "OK" -or $r.Esito -like "Gia*")
    Write-Host ("{0,-16} {1,-10} -> {2,-10} {3}" -f $r.IP, $r.Prima, $r.Dopo, $r.Esito) -ForegroundColor $(if ($ok) { "Green" } else { "Red" })
    ('{0},{1},{2},"{3}"' -f $r.IP, $r.Prima, $r.Dopo, ([string]$r.Esito -replace '"', "'")) | Out-File $out -Append -Encoding utf8
    Remove-Job $j
}

Write-Host ""
Write-Host "Finito. Risultati in: $out" -ForegroundColor Cyan
Write-Host "Dettagli per ogni centralino nella cartella: $logDir" -ForegroundColor Cyan
