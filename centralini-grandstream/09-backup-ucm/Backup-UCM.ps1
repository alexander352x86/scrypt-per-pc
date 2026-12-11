# =====================================================================
#  BACKUP UCM
#  Per ogni centralino della lista crea un backup della configurazione
#  sul centralino e lo scarica sul PC, in una cartella per data.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti gli IP in 1-INDIRIZZI-IP.txt, poi doppio clic su 2-AVVIA.bat
# =====================================================================
#
# Usa le stesse richieste della pagina Manutenzione > Backup del centralino:
#   updateBackupSettings  -> backup locale di configurazione + IM (niente registrazioni, niente voicemail)
#   backupUCMConfig       -> crea il file
#   listFile type=backup  -> controlla che il file sia comparso
#   downloadFile          -> lo scarica sul PC
# NON riavvia e NON cambia la configurazione dei telefoni.
#
# SICUREZZA: se il login fallisce sul PRIMO centralino lo script si ferma,
# cosi' una password sbagliata non fa scattare il captcha su tutti.

param(
    [string]$ListFile = (Join-Path $PSScriptRoot "1-INDIRIZZI-IP.txt"),
    [int]$WebPort = 8089,
    # cartella dove salvare i backup (dentro viene creata una sottocartella con la data)
    [string]$Cartella = (Join-Path $PSScriptRoot "backup")
)

# --- certificati autofirmati dei centralini e TLS (PowerShell 5.1) ---
try {
    Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAllBk : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllBk
} catch {}
[System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'

# --- lettura della lista: una riga per centralino, "IP" oppure "IP,utente,password" ---
if (-not (Test-Path $ListFile)) { Write-Host "Non trovo $ListFile" -ForegroundColor Red; exit 1 }
$lista = @()
foreach ($line in Get-Content $ListFile) {
    $line = $line.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { continue }
    $p = @($line.Split(",") | ForEach-Object { $_.Trim() })
    $ip = ($p[0].Split(".") | ForEach-Object { [string][int]$_ }) -join "."   # toglie gli zeri iniziali
    $lista += ,@($ip, $(if ($p.Count -ge 2) { $p[1] } else { "" }), $(if ($p.Count -ge 3) { $p[2] } else { "" }))
}
if ($lista.Count -eq 0) { Write-Host "Nessun IP in $ListFile (le righe con # sono ignorate)" -ForegroundColor Red; exit 1 }

# --- credenziali: chieste ora, restano solo in memoria ---
$defUser = Read-Host "Utente centralini (Invio = admin)"
if ([string]::IsNullOrWhiteSpace($defUser)) { $defUser = "admin" }
$sec = Read-Host "Password" -AsSecureString
$defPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

$stampGiro = Get-Date -Format "yyyy-MM-dd_HHmm"
$dest = Join-Path $Cartella $stampGiro
New-Item -ItemType Directory -Force -Path $dest | Out-Null
$csv = Join-Path $dest "risultati_backup.csv"
"IP;Nome;Modello;Firmware;File;KB;Esito" | Out-File $csv -Encoding utf8

function Md5Hex([string]$s) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    -join ($md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($s)) | ForEach-Object { $_.ToString("x2") })
}

# Controlla che il file scaricato sia davvero un backup (gzip o tar) e non una pagina d'errore
function E-Backup([string]$path) {
    if (-not (Test-Path $path)) { return $false }
    $fi = Get-Item $path
    if ($fi.Length -lt 4096) { return $false }
    $b = [System.IO.File]::ReadAllBytes($path)
    if ($b[0] -eq 0x1F -and $b[1] -eq 0x8B) { return $true }                      # gzip (.tgz)
    if ($b.Length -gt 262 -and [Text.Encoding]::ASCII.GetString($b, 257, 5) -eq "ustar") { return $true }   # tar
    return $false
}

$primo = $true
foreach ($e in $lista) {
    $ip = $e[0]
    $user = if ($e[1]) { $e[1] } else { $defUser }
    $pass = if ($e[2]) { $e[2] } else { $defPass }
    $base = "https://${ip}:$WebPort"
    $ws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $sid = ""
    $nome = ""; $mod = ""; $fw = ""

    # Richiesta alla pagina /cgi del centralino (come fa il browser)
    function Cgi([hashtable]$d, [int]$to = 30) {
        if ($script:sid) { $d["session_name"] = $script:sid }
        $body = ($d.GetEnumerator() | ForEach-Object { "$($_.Key)=$([uri]::EscapeDataString([string]$_.Value))" }) -join "&"
        $r = Invoke-WebRequest -Uri "$base/cgi" -Method Post -Body $body -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
             -Headers @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$base/"; "Origin" = $base } `
             -WebSession $script:ws -UseBasicParsing -TimeoutSec $to
        try { return ($r.Content | ConvertFrom-Json) } catch { return [pscustomobject]@{ status = -999; raw = $r.Content } }
    }
    function Riga($file, $kb, $esito, $colore) {
        Write-Host ("{0,-16} {1}" -f $ip, $esito) -ForegroundColor $colore
        ('{0};"{1}";{2};{3};{4};{5};"{6}"' -f $ip, ($nome -replace '"', "'"), $mod, $fw, $file, $kb, ($esito -replace '"', "'")) | Out-File $csv -Append -Encoding utf8
    }

    try {
        # 1) informazioni (non serve login)
        try {
            $i = (Invoke-WebRequest -Uri "$base/cgi" -Method Post -Body "action=getInfo" -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
                  -Headers @{ "X-Requested-With" = "XMLHttpRequest" } -UseBasicParsing -TimeoutSec 15).Content | ConvertFrom-Json
            $nome = $i.response.device_name; $mod = $i.response.model_name; $fw = $i.response.prog_version
        } catch { Riga "" "" "Non raggiungibile" Red; continue }

        # 2) login: token = MD5(challenge + password)
        $script:sid = ""; $script:ws = $ws
        $ch = Cgi @{ action = "challenge"; user = $user }
        $lg = Cgi @{ action = "login"; user = $user; token = (Md5Hex ($ch.response.challenge + $pass)) }
        if (-not $lg.response -or -not $lg.response.session_name) {
            Riga "" "" "Login fallito (utente/password o captcha)" Red
            if ($primo) { Write-Host "Il login e' fallito sul primo centralino: mi fermo per non far scattare il captcha sugli altri." -ForegroundColor Red; break }
            continue
        }
        $primo = $false
        $script:sid = $lg.response.session_name
        $script:ws.Cookies.Add((New-Object System.Net.Cookie("session-identify", $script:sid, "/", $ip)))

        # 3) impostazioni del backup: tre formati, a seconda del firmware (gli stessi di Aggiorna-UCM)
        $comuni = @{ location = "local"; username = ""; password = ""; server = ""; backup_dir = ""; config = "yes"; im = "yes"; im_file = "no";
                     cdr = "no"; voice_record = "no"; vfax = "no"; voicemail_file = "no"; voice_file = "no"; queue_log = "no"; storage = "no"; conference_report = "no" }
        $f1 = $comuni.Clone(); $f1["action"] = "updateBackupSettings"; $f1["backup_id"] = "backup_id-0"   # firmware 1.0.31 e successivi
        $b = Cgi $f1
        if ($b.status -ne 0) { $f2 = $comuni.Clone(); $f2["action"] = "updateBackupSettings"; $f2["type"] = "realtime"; $b = Cgi $f2 }   # firmware 1.0.29
        if ($b.status -ne 0) {                                                                                                        # firmware 1.0.9
            $b = Cgi @{ action = "updateBackupSettings"; type = "realtime"; location = "local"; config = "yes"; cdr = "no"; voice_record = "no"; vfax = "no";
                        voicemail_file = "no"; voice_file = "no"; queue_log = "no"; storage = "no"; conference_report = "no"; im = "no" }
        }
        if ($b.status -ne 0) { Riga "" "" "Impostazioni di backup rifiutate (status $($b.status))" Red; continue }

        # 4) crea il backup
        $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
        $nomeBk = "backup_$stamp"
        $c = Cgi @{ action = "backupUCMConfig"; "file-backup" = "$nomeBk.tar realtime" } 120
        if ($c.status -ne 0) { Riga "" "" "Backup non avviato (status $($c.status))" Red; continue }

        # 5) aspetta che il file compaia nell'elenco dei backup (massimo 3 minuti)
        $fileSul = $null
        for ($k = 0; $k -lt 36 -and -not $fileSul; $k++) {
            Start-Sleep -Seconds 5
            foreach ($flt in @('{"list_dir":0,"list_file":1,"file_suffix":["tar","tgz"]}', '{"list_dir":0,"list_file":1,"file_suffix":["tar"]}')) {
                try {
                    $lf = Cgi @{ action = "listFile"; type = "backup"; filter = $flt; item_num = "20"; page = "1"; sidx = "d"; sord = "desc" }
                    $hit = @($lf.response.backup | Where-Object { $_.n -like "$nomeBk*" }) | Select-Object -First 1
                    if ($hit) { $fileSul = $hit.n; break }
                } catch {}
            }
        }
        if (-not $fileSul) { Riga "" "" "Il backup non e' comparso sul centralino entro 3 minuti" Red; continue }

        # 6) scarica il file. Il nome locale contiene IP e nome del negozio.
        $pulito = ($nome -replace '[\\/:*?"<>|]', '_').Trim()
        $ext = if ($fileSul -like "*.tgz") { "tgz" } else { "tar" }
        $locale = Join-Path $dest ("{0}_{1}_{2}.{3}" -f $ip, $pulito, $stamp, $ext)
        $ok = $false
        $tentativi = @(
            @{ m = "Get";  u = "$base/cgi?action=downloadFile&type=backup&data=$([uri]::EscapeDataString($fileSul))&session_name=$($script:sid)" },
            @{ m = "Post"; u = "$base/cgi"; b = "action=downloadFile&type=backup&data=$([uri]::EscapeDataString($fileSul))&session_name=$($script:sid)" }
        )
        foreach ($t in $tentativi) {
            try {
                if ($t.m -eq "Get") { Invoke-WebRequest -Uri $t.u -WebSession $script:ws -UseBasicParsing -TimeoutSec 300 -OutFile $locale }
                else { Invoke-WebRequest -Uri $t.u -Method Post -Body $t.b -ContentType "application/x-www-form-urlencoded" -WebSession $script:ws -UseBasicParsing -TimeoutSec 300 -OutFile $locale }
                if (E-Backup $locale) { $ok = $true; break } else { Remove-Item $locale -Force -ErrorAction SilentlyContinue }
            } catch { Remove-Item $locale -Force -ErrorAction SilentlyContinue }
        }
        if ($ok) {
            $kb = [math]::Round((Get-Item $locale).Length / 1KB)
            Riga (Split-Path $locale -Leaf) $kb "OK" Green
        } else {
            Riga $fileSul "" "Backup creato SUL CENTRALINO ($fileSul) ma non scaricato: prendilo da Manutenzione > Backup" Yellow
        }
    } catch {
        Riga "" "" ("Errore: " + $_.Exception.Message) Red
    }
}

Write-Host ""
Write-Host "Finito. Backup e riepilogo in: $dest" -ForegroundColor Cyan
