# =====================================================================
#  CAMBIO PASSWORD ADMIN BASI DECT
#  Legge una TABELLA con IP, utente e password ATTUALE di ogni base
#  Grandstream DP750 / DP752 / DP755 e le cambia tutte con la password NUOVA.
#  Su ogni base controlla subito che la password nuova funzioni.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       compila 1-TABELLA-PASSWORD.csv (si apre con Excel),
#                     poi doppio clic su 2-AVVIA.bat
# =====================================================================
#
# La tabella (separatore ;) ha queste colonne:
#   IP              indirizzo della base
#   Utente          di solito admin (vuoto = admin)
#   PasswordAttuale la password che la base ha OGGI
#   PasswordNuova   facoltativa: se vuota si usa quella scritta all'avvio dello script
# Le righe che iniziano con # sono esempi e vengono saltate.
#
# Come funziona, per ogni base:
#   1. login con la password attuale (DP755: login cifrato, DP750: login semplice)
#   2. salva il parametro P2 (= password amministratore) con la password nuova
#   3. rifa' il login con la password nuova: solo se riesce la base e' "OK"
#
# SICUREZZA:
#   - Cambia PRIMA UNA SOLA BASE e si ferma: se e' andata bene chiede SI per fare le altre.
#   - Se una base non accetta la password nuova lo script si ferma subito.
#   - Alla fine propone di CANCELLARE le password dalla tabella (consigliato).
#   - Nel file dei risultati non viene scritta nessuna password.

param(
    [string]$Tabella = (Join-Path $PSScriptRoot "1-TABELLA-PASSWORD.csv")
)

try {
    Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAllPw : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllPw
} catch {}
[System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'
$UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

# --- lettura della tabella ---
if (-not (Test-Path $Tabella)) { Write-Host "Non trovo $Tabella" -ForegroundColor Red; exit 1 }
$righe = @(Get-Content $Tabella | Where-Object { $_.Trim() -ne "" -and -not $_.Trim().StartsWith("#") })
if ($righe.Count -lt 2) { Write-Host "La tabella e' vuota: aggiungi una riga per ogni base (le righe con # sono solo esempi)." -ForegroundColor Red; exit 1 }
$sep = if ($righe[0] -like "*;*") { ";" } else { "," }     # Excel italiano salva con ; , quello inglese con ,
$basi = @($righe | ConvertFrom-Csv -Delimiter $sep | Where-Object { $_.IP -and $_.IP.Trim() })
foreach ($b in $basi) {
    $b.IP = (($b.IP.Trim()).Split(".") | ForEach-Object { [string][int]$_ }) -join "."
    if (-not $b.Utente) { $b.Utente = "admin" }
    if (-not $b.PasswordAttuale) { Write-Host "Manca la password attuale per $($b.IP)." -ForegroundColor Red; exit 1 }
}
Write-Host "Basi nella tabella: $($basi.Count)" -ForegroundColor Cyan

# --- password nuova (usata per le righe che non hanno PasswordNuova) ---
function Plain($s) { [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)) }
$serveComune = @($basi | Where-Object { -not $_.PasswordNuova }).Count -gt 0
$comune = ""
if ($serveComune) {
    $comune  = Plain (Read-Host "Password NUOVA (per le basi senza PasswordNuova nella tabella)" -AsSecureString)
    $comune2 = Plain (Read-Host "Ripeti la password NUOVA" -AsSecureString)
    if ($comune -ne $comune2) { Write-Host "Le due password nuove non coincidono." -ForegroundColor Red; exit 1 }
}
foreach ($b in $basi) {
    $n = if ($b.PasswordNuova) { $b.PasswordNuova } else { $comune }
    if ($n.Length -lt 8) { Write-Host "La password nuova per $($b.IP) e' troppo corta (minimo 8 caratteri)." -ForegroundColor Red; exit 1 }
    if ($n -eq $b.PasswordAttuale) { Write-Host "Per $($b.IP) la password nuova e' uguale a quella attuale." -ForegroundColor Red; exit 1 }
}

function Hex($algo, [string]$s) { -join ($algo.ComputeHash([Text.Encoding]::UTF8.GetBytes($s)) | ForEach-Object { $_.ToString("x2") }) }
function Form([hashtable]$d) { ($d.GetEnumerator() | ForEach-Object { "$($_.Key)=$([uri]::EscapeDataString([string]$_.Value))" }) -join "&" }
function BasePost($url, $path, $bws, [hashtable]$d) {
    $r = Invoke-WebRequest -Uri "$url/$path" -Method Post -Body (Form $d) -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
         -Headers @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$url/"; "Origin" = $url } -UserAgent $UA `
         -WebSession $bws -UseBasicParsing -TimeoutSec 20
    return ($r.Content | ConvertFrom-Json)
}

# Login su una base. Ritorna @{ url; ws; sid; ver } oppure una stringa con l'errore.
function LoginBase($bip, $user, $pw) {
    $bws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $url = $null
    foreach ($u in @("https://$bip", "http://$bip")) {     # DP755 = https, DP750 = http
        try { Invoke-WebRequest -Uri "$u/" -UserAgent $UA -WebSession $bws -UseBasicParsing -TimeoutSec 10 | Out-Null; $url = $u; break }
        catch { if ($_.Exception.Response) { $url = $u; break } }
    }
    if (-not $url) { return "non raggiungibile" }
    $chal = $null
    try { $acc = BasePost $url "cgi-bin/access" $bws @{ access = (Hex ([System.Security.Cryptography.SHA256]::Create()) $user) }; if ($acc.response -eq "success") { $chal = [string]$acc.body } }
    catch {
        $code = 0; if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        if ($code -ne 404) { return ("errore login (passo access): " + $_.Exception.Message) }   # 404 = DP750, login semplice
    }
    $pwHash = if ($chal) { Hex ([System.Security.Cryptography.SHA256]::Create()) ($pw + $chal) } else { $pw }
    $lg = BasePost $url "cgi-bin/dologin" $bws @{ username = $user; password = $pwHash }
    if ($lg.response -ne "success" -or -not $lg.body.sid) { return "login fallito (password attuale sbagliata?)" }
    $sid = $lg.body.sid
    $h = ([uri]$url).Host
    $bws.Cookies.Add((New-Object System.Net.Cookie("session-identity", $sid, "/", $h)))   # la DP755 lo vuole
    if ($lg.body.mac) { $bws.Cookies.Add((New-Object System.Net.Cookie("device", ([string]$lg.body.mac -replace ':', '%3A'), "/", $h))) }
    if ($lg.body.ver) { $bws.Cookies.Add((New-Object System.Net.Cookie("version", [string]$lg.body.ver, "/", $h))) }
    return @{ url = $url; ws = $bws; sid = $sid; ver = [string]$lg.body.ver }
}

$out = Join-Path $PSScriptRoot ("cambio_password_" + (Get-Date -Format "yyyyMMdd_HHmm") + ".csv")
"IP;Firmware;Esito" | Out-File $out -Encoding utf8
function Riga($ip, $ver, $esito, $col) {
    Write-Host ("{0,-16} {1}" -f $ip, $esito) -ForegroundColor $col
    ('{0};{1};"{2}"' -f $ip, $ver, ($esito -replace '"', "'")) | Out-File $out -Append -Encoding utf8
}

$fatte = 0
$okIp = @()
foreach ($b in $basi) {
    $ip = $b.IP
    $nuova = if ($b.PasswordNuova) { $b.PasswordNuova } else { $comune }

    # dopo la prima base andata bene: conferma prima di proseguire
    if ($fatte -eq 1) {
        Write-Host ""
        Write-Host "La prima base e' OK con la password nuova. Controllala anche tu dal browser." -ForegroundColor Cyan
        Write-Host "Scrivi SI per cambiare la password su tutte le altre: " -NoNewline
        if ((Read-Host) -ne "SI") { Write-Host "Fermato. Le altre basi non sono state toccate."; break }
    }

    try {
        $s = LoginBase $ip $b.Utente $b.PasswordAttuale
        if ($s -is [string]) {
            # password attuale sbagliata o base spenta: la salto, non e' stato cambiato niente
            Riga $ip "" "Saltata, nessuna modifica: $s" Red
            if ($fatte -eq 0 -and $s -like "login fallito*") { Write-Host "   (controlla la password attuale di questa base nella tabella)" -ForegroundColor DarkGray }
            continue
        }
        # P2 = password amministratore
        $r = BasePost $s.url "cgi-bin/api.values.post" $s.ws @{ "P2" = $nuova; sid = $s.sid }
        if ($r.response -ne "success") { Riga $ip $s.ver "La base ha rifiutato il cambio (nessuna modifica). Mi fermo." Red; break }
        Start-Sleep -Seconds 3

        # verifica: login con la password nuova
        $v = LoginBase $ip $b.Utente $nuova
        if ($v -is [string]) {
            $o = LoginBase $ip $b.Utente $b.PasswordAttuale
            if ($o -is [string]) { Riga $ip $s.ver "ATTENZIONE: non entra ne' con la nuova ne' con la vecchia. Controlla a mano!" Red }
            else { Riga $ip $s.ver "Cambio non applicato: funziona ancora la password vecchia" Yellow }
            Write-Host "Mi fermo qui per sicurezza." -ForegroundColor Red
            break
        }
        Riga $ip $s.ver "OK: password nuova verificata" Green
        $okIp += $ip
        $fatte++
    } catch {
        Riga $ip "" ("Errore: " + $_.Exception.Message) Red
        Write-Host "Mi fermo qui per sicurezza." -ForegroundColor Red
        break
    }
}

Write-Host ""
Write-Host "Basi cambiate: $fatte su $($basi.Count). Riepilogo (senza password): $out" -ForegroundColor Cyan

# --- pulizia della tabella: le password in chiaro non devono restare sul PC ---
if ($fatte -gt 0) {
    Write-Host ""
    Write-Host "La tabella contiene ancora le password in chiaro." -ForegroundColor Yellow
    Write-Host "Scrivi SI per cancellarle (restano IP e utente; le basi NON cambiate restano com'erano): " -NoNewline
    if ((Read-Host) -eq "SI") {
        $nuovaTab = foreach ($b in $basi) {
            if ($okIp -contains $b.IP) { [pscustomobject]@{ IP = $b.IP; Utente = $b.Utente; PasswordAttuale = ""; PasswordNuova = "" } }
            else { [pscustomobject]@{ IP = $b.IP; Utente = $b.Utente; PasswordAttuale = $b.PasswordAttuale; PasswordNuova = $b.PasswordNuova } }
        }
        $nuovaTab | Export-Csv -Path $Tabella -NoTypeInformation -Delimiter ";" -Encoding UTF8
        Write-Host "Password cancellate dalla tabella per le basi cambiate." -ForegroundColor Green
    }
}
