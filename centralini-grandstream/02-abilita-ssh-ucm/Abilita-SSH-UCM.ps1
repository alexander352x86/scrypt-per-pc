# =====================================================================
#  ABILITA SSH UCM
#  Attiva (o con -Disattiva spegne) l'accesso SSH sui centralini UCM.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti gli IP in 1-INDIRIZZI-IP.txt, poi doppio clic su 2-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Abilita-SSH-UCM.ps1
# Per ogni centralino Grandstream UCM della lista: login web (porta 8089) e
# attivazione SSH (System Settings > Security Settings > SSH Access).
#
# Uso:
#   1. Metti gli IP in 1-INDIRIZZI-IP.txt (stessa cartella), uno per riga. Es: 192.168.1.1
#      Credenziali diverse per un centralino:  192.168.2.1,admin,password
#   2. Doppio clic su "2-AVVIA.bat".
#      Per DISATTIVARE l'SSH su tutti: 2-AVVIA.bat -Disattiva
#   Prova prima con un solo IP.

param(
    [string]$ListFile = (Join-Path $PSScriptRoot "1-INDIRIZZI-IP.txt"),
    [int]$WebPort = 8089,
    [int]$SshPort = 22,
    [switch]$Disattiva
)

try {
    Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAllUcm : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllUcm
} catch {}
[System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'

if (-not (Test-Path $ListFile)) { Write-Host "Non trovo $ListFile" -ForegroundColor Red; exit 1 }

$defUser = Read-Host "Nome utente (Invio = admin)"
if ([string]::IsNullOrWhiteSpace($defUser)) { $defUser = "admin" }
$sec = Read-Host "Password" -AsSecureString
$defPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

$log = Join-Path $PSScriptRoot ("risultati_ucm_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".csv")
"IP,Esito,Dettaglio" | Out-File $log -Encoding utf8

function Write-Result($ip, $ok, $msg) {
    $color = if ($ok) { "Green" } else { "Red" }
    Write-Host ("{0,-16} {1}" -f $ip, $msg) -ForegroundColor $color
    ('{0},{1},"{2}"' -f $ip, $(if ($ok) {"OK"} else {"ERRORE"}), ($msg -replace '"', "'")) | Out-File $log -Append -Encoding utf8
}

function Get-Md5($text) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    $bytes = $md5.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($text))
    -join ($bytes | ForEach-Object { $_.ToString("x2") })
}

function Invoke-Cgi($base, $session, [hashtable]$data) {
    $pairs = $data.GetEnumerator() | ForEach-Object { "$($_.Key)=$(([uri]::EscapeDataString([string]$_.Value)) -replace '%20', '+')" }
    $r = Invoke-WebRequest -Uri "$base/cgi" -Method Post -Body ($pairs -join "&") `
         -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
         -Headers @{ "X-Requested-With" = "XMLHttpRequest"; "Referer" = "$base/"; "Origin" = $base } `
         -UserAgent "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36" `
         -WebSession $session -UseBasicParsing -TimeoutSec 15
    try { return ($r.Content | ConvertFrom-Json) } catch { return [pscustomobject]@{ raw = $r.Content } }
}

function Short($obj) {
    $s = ($obj | ConvertTo-Json -Compress -Depth 5)
    if ($s.Length -gt 150) { $s = $s.Substring(0, 150) }
    return $s
}

foreach ($line in Get-Content $ListFile) {
    $line = $line.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { continue }
    $parts = @($line.Split(",") | ForEach-Object { $_.Trim() })
    $ip = ($parts[0].Split(".") | ForEach-Object { [string][int]$_ }) -join "."
    $user = if ($parts.Count -ge 2 -and $parts[1]) { $parts[1] } else { $defUser }
    $pass = if ($parts.Count -ge 3 -and $parts[2]) { $parts[2] } else { $defPass }
    $base = "https://${ip}:$WebPort"

    try {
        $ws = New-Object Microsoft.PowerShell.Commands.WebRequestSession

        # 1. Challenge
        $ch = Invoke-Cgi $base $ws @{ action = "challenge"; user = $user }
        $challenge = $ch.response.challenge
        if (-not $challenge) { Write-Result $ip $false ("Challenge non ricevuto: " + (Short $ch)); continue }

        # 2. Login: token = MD5(challenge + password)
        $lg = Invoke-Cgi $base $ws @{ action = "login"; user = $user; token = (Get-Md5 ($challenge + $pass)) }
        if (-not $lg.response -or -not $lg.response.user) {
            Write-Result $ip $false ("Login fallito (utente/password?): " + (Short $lg)); continue
        }
        # Cerca l'identificativo di sessione: nella risposta o nei cookie ricevuti
        $sid = $lg.response.session_name
        $raw = ($lg | ConvertTo-Json -Compress -Depth 10)
        if (-not $sid -and $raw -match '"(cookie|session_name|session|sid)"\s*:\s*"([^"]+)"') { $sid = $Matches[2] }
        $cookieList = $ws.Cookies.GetCookies("https://${ip}:$WebPort")
        if (-not $sid) {
            foreach ($c in $cookieList) { if ($c.Name -match 'session|sid') { $sid = $c.Value; break } }
        }
        # File di diagnostica (senza password) per capire il formato della sessione
        $diag = Join-Path $PSScriptRoot "diagnostica_login.txt"
        ("IP: $ip`r`nCookie ricevuti: " + (($cookieList | ForEach-Object { $_.Name }) -join ", ") +
         "`r`nChiavi risposta: " + (($lg.response.PSObject.Properties | ForEach-Object { $_.Name }) -join ", ") +
         "`r`nChiavi user: " + (($lg.response.user.PSObject.Properties | ForEach-Object { $_.Name }) -join ", ") +
         "`r`nSessione trovata: " + $(if ($sid) { "si" } else { "no" })) | Out-File $diag -Encoding utf8
        if ($sid -and -not ($cookieList | Where-Object { $_.Name -eq "session-identify" })) {
            $ws.Cookies.Add((New-Object System.Net.Cookie("session-identify", $sid, "/", $ip)))
        }

        # 3. Accende / spegne SSH (stessa richiesta della pagina SSH Access)
        $opt = if ($Disattiva) { "no" } else { "yes" }
        $res = Invoke-Cgi $base $ws @{ action = "sshControl"; port = "$SshPort"; option = "$opt $SshPort"; session_name = $sid }

        # 4. Verifica
        # Verifica: ricontrolla fino a 30 secondi (il servizio SSH puo' metterci un po')
        $atteso = -not $Disattiva
        for ($k = 0; $k -lt 6; $k++) {
            Start-Sleep -Seconds 5
            $st = Invoke-Cgi $base $ws @{ action = "getSshStatus"; session_name = $sid }
            $status = $st.response.status
            $attivo = ($status -ne $null -and "$status" -eq "0")   # sul UCM "0" = SSH attivo
            if ($attivo -eq $atteso) { break }
        }

        if ($status -ne $null -and $attivo -eq $atteso) {
            $txt = if ($atteso) { "SSH attivo (porta $SshPort)" } else { "SSH disattivato" }
            Write-Result $ip $true $txt
        } else {
            Write-Result $ip $false ("Non confermato. sshControl: " + (Short $res) + " | stato: " + (Short $st))
        }

    } catch {
        Write-Result $ip $false ("Non raggiungibile: " + $_.Exception.Message)
    }
}

Write-Host ""
Write-Host "Finito. Risultati salvati in: $log" -ForegroundColor Cyan
