# =====================================================================
#  CONTROLLO IP
#  Controlla se una lista di indirizzi risponde a ping, HTTP e HTTPS.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti gli IP in 1-INDIRIZZI-IP.txt, poi doppio clic su 2-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# ============================================================
#  Controllo PING / HTTP / HTTPS di una lista di indirizzi IP
#  - Legge 1-INDIRIZZI-IP.txt (un IP per riga; puoi incollare anche righe
#    intere da Excel: lo script trova da solo l'IP e il nome)
#  Regole:
#   - niente ping          -> PING = X,      HTTP = X,      HTTPS = X
#   - ping ok, HTTP ok     -> PING = ACCESO, HTTP = ACCESO, HTTPS = (vuoto)
#   - ping ok, solo HTTPS  -> PING = ACCESO, HTTP = X,      HTTPS = ACCESO
#   - ping ok, nessuno dei due -> PING = ACCESO, HTTP = X,  HTTPS = X
#  - Salva il risultato in un CSV apribile con Excel
# ============================================================
param(
    [string]$FileIP        = (Join-Path $PSScriptRoot '1-INDIRIZZI-IP.txt'),
    [int]   $TimeoutSec    = 30,    # secondi di attesa per HTTP e HTTPS
    [int]   $PingTentativi = 3,     # quanti ping provare prima di dire X
    [int]   $PingTimeoutMs = 2000,  # attesa per ogni ping (millisecondi)
    [int]   $Paralleli     = 30     # quanti IP controllare contemporaneamente
)

# --- Accetta certificati autofirmati (UPS/ATS APC li usano) e TLS vecchi
if (-not ('TrustAll' -as [type])) {
    Add-Type @"
using System.Net;
using System.Net.Security;
using System.Security.Cryptography.X509Certificates;
public static class TrustAll {
    public static bool Ok(object s, X509Certificate c, X509Chain ch, SslPolicyErrors e) { return true; }
    public static RemoteCertificateValidationCallback Callback = Ok;
}
"@
}
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls11 -bor [Net.SecurityProtocolType]::Tls
} catch {}
[Net.ServicePointManager]::ServerCertificateValidationCallback = [TrustAll]::Callback
[Net.ServicePointManager]::DefaultConnectionLimit = 1000

# --- Lettura lista
if (-not (Test-Path $FileIP)) {
    Write-Host "File non trovato: $FileIP" -ForegroundColor Red
    Write-Host "Crea un file 1-INDIRIZZI-IP.txt nella stessa cartella dello script, con un IP per riga."
    exit 1
}

$dispositivi = @()
foreach ($riga in Get-Content $FileIP) {
    if ($riga.Trim().StartsWith('#')) { continue }   # le righe che iniziano con # sono commenti
    if ($riga -match '(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})') {
        $ip   = $Matches[1]
        $nome = ($riga.Trim() -split '[\s;,]+')[0]
        if ($nome -eq $ip) { $nome = '' }
        $dispositivi += [pscustomobject]@{ Nome = $nome; IP = $ip }
    }
}
if ($dispositivi.Count -eq 0) { Write-Host "Nessun IP trovato in $FileIP" -ForegroundColor Red; exit 1 }

Write-Host "Controllo $($dispositivi.Count) indirizzi (ping, poi HTTP/HTTPS con timeout $TimeoutSec s)..." -ForegroundColor Cyan

# --- Controllo di un singolo IP
$controllo = {
    param($nome, $ip, $timeoutMs, $pingTentativi, $pingTimeoutMs)

    # Ritorna $true se il dispositivo risponde sulla porta web (qualsiasi risposta HTTP conta)
    function Test-Web($url, $timeoutMs) {
        try {
            $req = [Net.HttpWebRequest]::Create($url)
            $req.Timeout           = $timeoutMs
            $req.ReadWriteTimeout  = $timeoutMs
            $req.AllowAutoRedirect = $false
            $req.ServerCertificateValidationCallback = [TrustAll]::Callback
            $resp = $req.GetResponse()
            $resp.Close()
            return $true
        } catch {
            $ex = $_.Exception
            while ($ex -and -not ($ex -is [Net.WebException])) { $ex = $ex.InnerException }
            if ($ex -and $ex.Response) { $ex.Response.Close(); return $true }  # es. 401/403/redirect = risponde
            return $false
        }
    }

    # 1) PING
    $pingOk = $false
    $pinger = New-Object Net.NetworkInformation.Ping
    for ($t = 0; $t -lt $pingTentativi -and -not $pingOk; $t++) {
        try {
            $r = $pinger.Send($ip, $pingTimeoutMs)
            if ($r.Status -eq 'Success') { $pingOk = $true }
        } catch {}
    }
    $pinger.Dispose()

    if (-not $pingOk) {
        return [pscustomobject]@{ Nome = $nome; IP = $ip; PING = 'X'; HTTP = 'X'; HTTPS = 'X' }
    }

    # 2) HTTP
    if (Test-Web "http://$ip/" $timeoutMs) {
        return [pscustomobject]@{ Nome = $nome; IP = $ip; PING = 'ACCESO'; HTTP = 'ACCESO'; HTTPS = '' }
    }

    # 3) HTTPS
    $https = if (Test-Web "https://$ip/" $timeoutMs) { 'ACCESO' } else { 'X' }
    [pscustomobject]@{ Nome = $nome; IP = $ip; PING = 'ACCESO'; HTTP = 'X'; HTTPS = $https }
}

# --- Esecuzione in parallelo
$pool = [runspacefactory]::CreateRunspacePool(1, $Paralleli)
$pool.Open()
$lavori = foreach ($d in $dispositivi) {
    $ps = [powershell]::Create()
    $ps.RunspacePool = $pool
    [void]$ps.AddScript($controllo).AddArgument($d.Nome).AddArgument($d.IP).AddArgument($TimeoutSec * 1000).AddArgument($PingTentativi).AddArgument($PingTimeoutMs)
    [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke() }
}

$risultati = @()
$i = 0
foreach ($l in $lavori) {
    $risultati += $l.PS.EndInvoke($l.Handle)
    $l.PS.Dispose()
    $i++
    Write-Progress -Activity "Controllo dispositivi" -Status "$i di $($lavori.Count)" -PercentComplete ($i * 100 / $lavori.Count)
}
$pool.Close()
Write-Progress -Activity "Controllo dispositivi" -Completed

# --- Stampa a video
Write-Host ("{0,-20} {1,-16} {2,-7} {3,-7} {4}" -f 'NOME', 'IP', 'PING', 'HTTP', 'HTTPS') -ForegroundColor Cyan
foreach ($r in $risultati) {
    $colore = if ($r.PING -eq 'X') { 'Red' } elseif ($r.HTTP -eq 'X' -and $r.HTTPS -eq 'X') { 'Yellow' } else { 'Green' }
    Write-Host ("{0,-20} {1,-16} {2,-7} {3,-7} {4}" -f $r.Nome, $r.IP, $r.PING, $r.HTTP, $r.HTTPS) -ForegroundColor $colore
}
$noPing   = ($risultati | Where-Object PING -eq 'X').Count
$httpOk   = ($risultati | Where-Object HTTP -eq 'ACCESO').Count
$httpsOk  = ($risultati | Where-Object HTTPS -eq 'ACCESO').Count
$noWeb    = ($risultati | Where-Object { $_.PING -eq 'ACCESO' -and $_.HTTP -eq 'X' -and $_.HTTPS -eq 'X' }).Count
Write-Host ""
Write-Host "TOTALE: $($risultati.Count)   SENZA PING: $noPing   HTTP: $httpOk   SOLO HTTPS: $httpsOk   PING OK MA WEB NO: $noWeb" -ForegroundColor Cyan

# --- Salvataggio CSV per Excel (IP scritto come ="..." cosi' Excel non lo trasforma in numero)
$fileOut = Join-Path $PSScriptRoot ("risultato_{0}.csv" -f (Get-Date -Format 'yyyyMMdd_HHmm'))
$righe = @('Nome;IP;PING;HTTP;HTTPS')
foreach ($r in $risultati) { $righe += "$($r.Nome);=""$($r.IP)"";$($r.PING);$($r.HTTP);$($r.HTTPS)" }
[IO.File]::WriteAllLines($fileOut, $righe, (New-Object Text.UTF8Encoding $true))
Write-Host "Risultato salvato in: $fileOut" -ForegroundColor Cyan
