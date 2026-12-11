# =====================================================================
#  INTERNI OFFLINE
#  Per ogni centralino elenca gli interni (telefoni e cordless) e dice quali
#  sono NON registrati in questo momento. Da lanciare la mattina: vedi subito
#  quali negozi hanno telefoni morti.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti gli IP in 1-INDIRIZZI-IP.txt, poi doppio clic su 2-AVVIA.bat
# =====================================================================
#
# Usa la richiesta "listAccount" (la stessa della pagina Interni), con i campi
# extension, fullname, status, addr. Stati possibili: Idle, InUse, Busy, Ringing = registrato;
# Unavailable = NON registrato. NON modifica niente: legge e basta.
#
# SICUREZZA: se il login fallisce sul PRIMO centralino lo script si ferma.

param(
    [string]$ListFile = (Join-Path $PSScriptRoot "1-INDIRIZZI-IP.txt"),
    [int]$WebPort = 8089,
    # interni da non considerare (es. interni virtuali senza telefono), separati da virgola: -Ignora 6000,6001
    [string[]]$Ignora = @()
)

try {
    Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAllInt : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllInt
} catch {}
[System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'

if (-not (Test-Path $ListFile)) { Write-Host "Non trovo $ListFile" -ForegroundColor Red; exit 1 }
$lista = @()
foreach ($line in Get-Content $ListFile) {
    $line = $line.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { continue }
    $p = @($line.Split(",") | ForEach-Object { $_.Trim() })
    $ip = ($p[0].Split(".") | ForEach-Object { [string][int]$_ }) -join "."
    $lista += ,@($ip, $(if ($p.Count -ge 2) { $p[1] } else { "" }), $(if ($p.Count -ge 3) { $p[2] } else { "" }))
}
if ($lista.Count -eq 0) { Write-Host "Nessun IP in $ListFile (le righe con # sono ignorate)" -ForegroundColor Red; exit 1 }

$defUser = Read-Host "Utente centralini (Invio = admin)"
if ([string]::IsNullOrWhiteSpace($defUser)) { $defUser = "admin" }
$sec = Read-Host "Password" -AsSecureString
$defPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

function Md5Hex([string]$s) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    -join ($md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($s)) | ForEach-Object { $_.ToString("x2") })
}

$stamp = Get-Date -Format "yyyyMMdd_HHmm"
$tutti = New-Object System.Collections.Generic.List[object]     # tutti gli interni
$riepilogo = New-Object System.Collections.Generic.List[object] # una riga per centralino
$primo = $true

foreach ($e in $lista) {
    $ip = $e[0]
    $user = if ($e[1]) { $e[1] } else { $defUser }
    $pass = if ($e[2]) { $e[2] } else { $defPass }
    $base = "https://${ip}:$WebPort"
    $script:ws = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $script:sid = ""
    $nome = ""

    function Cgi([hashtable]$d, [int]$to = 30) {
        if ($script:sid) { $d["session_name"] = $script:sid }
        $body = ($d.GetEnumerator() | ForEach-Object { "$($_.Key)=$([uri]::EscapeDataString([string]$_.Value))" }) -join "&"
        $r = Invoke-WebRequest -Uri "$base/cgi" -Method Post -Body $body -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
             -Headers @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$base/"; "Origin" = $base } `
             -WebSession $script:ws -UseBasicParsing -TimeoutSec $to
        return ($r.Content | ConvertFrom-Json)
    }

    try {
        # nome del negozio (senza login)
        try {
            $i = (Invoke-WebRequest -Uri "$base/cgi" -Method Post -Body "action=getInfo" -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
                  -Headers @{ "X-Requested-With" = "XMLHttpRequest" } -UseBasicParsing -TimeoutSec 15).Content | ConvertFrom-Json
            $nome = $i.response.device_name
        } catch {
            Write-Host ("{0,-16} non raggiungibile" -f $ip) -ForegroundColor Red
            $riepilogo.Add([pscustomobject]@{ IP = $ip; Nome = ""; Interni = ""; Offline = ""; ElencoOffline = ""; Esito = "Non raggiungibile" }); continue
        }

        # login
        $ch = Cgi @{ action = "challenge"; user = $user }
        $lg = Cgi @{ action = "login"; user = $user; token = (Md5Hex ($ch.response.challenge + $pass)) }
        if (-not $lg.response -or -not $lg.response.session_name) {
            Write-Host ("{0,-16} login fallito" -f $ip) -ForegroundColor Red
            $riepilogo.Add([pscustomobject]@{ IP = $ip; Nome = $nome; Interni = ""; Offline = ""; ElencoOffline = ""; Esito = "Login fallito" })
            if ($primo) { Write-Host "Login fallito sul primo centralino: mi fermo per non far scattare il captcha." -ForegroundColor Red; break }
            continue
        }
        $primo = $false
        $script:sid = $lg.response.session_name
        $script:ws.Cookies.Add((New-Object System.Net.Cookie("session-identify", $script:sid, "/", $ip)))

        # elenco interni (tutti in una pagina)
        $la = Cgi @{ action = "listAccount"; options = "extension,account_type,fullname,status,addr"; item_num = "1000"; page = "1"; sidx = "extension"; sord = "asc" }
        if ($la.status -ne 0 -or -not $la.response.account) { throw "listAccount non ha risposto (status $($la.status))" }

        $off = @()
        $n = 0
        foreach ($a in $la.response.account) {
            if ($Ignora -contains [string]$a.extension) { continue }
            $n++
            $registrato = ($a.status -and $a.status -ne "Unavailable")
            $tutti.Add([pscustomobject]@{ IP = $ip; Negozio = $nome; Interno = $a.extension; Nome = $a.fullname; Tipo = $a.account_type
                                          Stato = $a.status; Indirizzo = $a.addr; Registrato = $(if ($registrato) { "SI" } else { "NO" }) })
            if (-not $registrato) { $off += "$($a.extension) $($a.fullname)".Trim() }
        }
        $col = if ($off.Count -eq 0) { "Green" } else { "Yellow" }
        Write-Host ("{0,-16} {1,-28} interni {2,3}   offline {3,3}  {4}" -f $ip, $nome, $n, $off.Count, ($off -join ", ")) -ForegroundColor $col
        $riepilogo.Add([pscustomobject]@{ IP = $ip; Nome = $nome; Interni = $n; Offline = $off.Count; ElencoOffline = ($off -join ", "); Esito = "OK" })
    } catch {
        Write-Host ("{0,-16} errore: {1}" -f $ip, $_.Exception.Message) -ForegroundColor Red
        $riepilogo.Add([pscustomobject]@{ IP = $ip; Nome = $nome; Interni = ""; Offline = ""; ElencoOffline = ""; Esito = "Errore: " + $_.Exception.Message })
    }
}

# due file per Excel: il riepilogo per negozio e l'elenco completo degli interni
$f1 = Join-Path $PSScriptRoot "interni_riepilogo_$stamp.csv"
$f2 = Join-Path $PSScriptRoot "interni_tutti_$stamp.csv"
$riepilogo | Export-Csv -Path $f1 -NoTypeInformation -Delimiter ";" -Encoding UTF8
$tutti | Export-Csv -Path $f2 -NoTypeInformation -Delimiter ";" -Encoding UTF8

$totOff = ($riepilogo | Where-Object { $_.Offline -is [int] } | Measure-Object Offline -Sum).Sum
Write-Host ""
Write-Host ("TOTALE interni offline: {0}" -f $totOff) -ForegroundColor Cyan
Write-Host "Riepilogo per negozio: $f1" -ForegroundColor Cyan
Write-Host "Tutti gli interni:     $f2" -ForegroundColor Cyan
