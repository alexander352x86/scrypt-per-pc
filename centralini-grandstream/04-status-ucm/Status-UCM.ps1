# =====================================================================
#  STATUS UCM
#  Entra in SSH in ogni centralino e legge modello, MAC, rete, firmware, uptime.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       prima abilita l'SSH (cartella 02), metti gli IP in 1-INDIRIZZI-IP.txt, poi 2-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Status-UCM.ps1
# Entra in SSH in ogni centralino di 1-INDIRIZZI-IP.txt, lancia "status"
# e raccoglie: modello, MAC, IP, gateway, firmware, uptime.
#
# Usa il modulo PowerShell Posh-SSH. Se non c'e', lo installa per il solo utente
# (non servono diritti da amministratore). Se l'installazione non e' possibile,
# usa plink.exe (di PuTTY) se lo trova dentro "scrypt-per-pc", Download o Desktop.
#
# Sicurezza: se un login fallisce, lo script chiude subito la connessione
# senza riprovare, per non far scattare il captcha/blocco del centralino.

param(
    [string]$ListFile = "",
    [int]$SshPort = 22,
    [int]$TimeoutSec = 40
)

# --- la lista degli IP e' il file 1-INDIRIZZI-IP.txt nella stessa cartella dello script ---
if (-not $ListFile) {
    $root = Split-Path $PSScriptRoot -Parent
    $f = Get-ChildItem -Path $PSScriptRoot -Filter "1-INDIRIZZI-IP.txt" -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($f) { $ListFile = $f.FullName }
}
if (-not $ListFile -or -not (Test-Path $ListFile)) { Write-Host "Non trovo 1-INDIRIZZI-IP.txt" -ForegroundColor Red; exit 1 }
Write-Host "Uso la lista: $ListFile" -ForegroundColor DarkGray

# --- trova plink.exe ---
$plink = $null
# cerca plink.exe in tutta la cartella "scrypt-per-pc", poi in Download e Desktop
$top = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
foreach ($d in @($PSScriptRoot, $top, (Join-Path $env:USERPROFILE "Downloads"), (Join-Path $env:USERPROFILE "Desktop"))) {
    $f = Get-ChildItem -Path $d -Filter "plink.exe" -File -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($f) { $plink = $f.FullName; break }
}
if (-not $plink) { $cmd = Get-Command plink.exe -ErrorAction SilentlyContinue; if ($cmd) { $plink = $cmd.Source } }
# --- Posh-SSH ---
$usaPosh = $false
$modDir = Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) "moduli"
if (Test-Path (Join-Path $modDir "Posh-SSH")) { $env:PSModulePath = "$modDir;$env:PSModulePath" }
if (-not (Get-Module -ListAvailable -Name Posh-SSH)) {
    Write-Host "Posh-SSH non trovato: provo a installarlo per il tuo utente..." -ForegroundColor Yellow
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        if (-not (Get-PackageProvider -ListAvailable -Name NuGet -ErrorAction SilentlyContinue)) {
            Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Scope CurrentUser -Force | Out-Null
        }
        Install-Module -Name Posh-SSH -Scope CurrentUser -Force -AllowClobber -ErrorAction Stop
    } catch { Write-Host ("Installazione non riuscita: " + $_.Exception.Message) -ForegroundColor Yellow }
}
try { Import-Module Posh-SSH -ErrorAction Stop; $usaPosh = $true } catch {}

if ($usaPosh) {
    Write-Host ("Uso Posh-SSH " + (Get-Module Posh-SSH).Version) -ForegroundColor DarkGray
} elseif ($plink) {
    Write-Host "Uso plink: $plink" -ForegroundColor DarkGray
} else {
    Write-Host "Non ho ne' Posh-SSH ne' plink.exe. Metti plink.exe in 'scrypt per pc' oppure installa Posh-SSH." -ForegroundColor Red
    exit 1
}

$defUser = Read-Host "Nome utente (Invio = admin)"
if ([string]::IsNullOrWhiteSpace($defUser)) { $defUser = "admin" }
$sec = Read-Host "Password" -AsSecureString
$defPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

$out = Join-Path $PSScriptRoot ("status_ucm_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".csv")
"IP,Modello,MAC,Gateway,Firmware,Acceso da,Esito" | Out-File $out -Encoding utf8

function Run-Status($ip, $user, $pass) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $plink
    $psi.Arguments = "-ssh -P $SshPort -l `"$user`" -pw `"$pass`" -no-antispoof $ip"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $p = [System.Diagnostics.Process]::Start($psi)

    $buf = New-Object System.Text.StringBuilder
    $outStream = $p.StandardOutput.BaseStream
    $errStream = $p.StandardError.BaseStream
    $b1 = New-Object byte[] 4096; $b2 = New-Object byte[] 4096
    $t1 = $outStream.ReadAsync($b1, 0, 4096); $t2 = $errStream.ReadAsync($b2, 0, 4096)

    $step = 0      # 0 = in attesa del prompt, 1 = status inviato, 2 = exit inviato
    $esito = $null
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $statusStart = 0

    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
        $got = $false
        if ($t1.IsCompleted) { $n = $t1.Result; if ($n -gt 0) { [void]$buf.Append([Text.Encoding]::UTF8.GetString($b1, 0, $n)); $t1 = $outStream.ReadAsync($b1, 0, 4096); $got = $true } }
        if ($t2.IsCompleted) { $n = $t2.Result; if ($n -gt 0) { [void]$buf.Append([Text.Encoding]::UTF8.GetString($b2, 0, $n)); $t2 = $errStream.ReadAsync($b2, 0, 4096); $got = $true } }
        $txt = $buf.ToString()

        # Chiave del server non ancora conosciuta: accetta e salva
        if ($txt -match 'Store key in cache\? \(y/n' -and $txt -notmatch '__KEYOK__') {
            $p.StandardInput.WriteLine("y"); $p.StandardInput.Flush(); [void]$buf.Append("__KEYOK__")
        }
        # Login fallito: chiudi subito, niente secondo tentativo
        if ($txt -match 'Access denied|[Pp]assword:|Authentication failed|FATAL ERROR|Connection refused|timed out|Network error') {
            $esito = "Login fallito o connessione rifiutata"; break
        }
        # Prompt del centralino ("UCM6300 >")
        if ($step -eq 0 -and $txt -match '>\s*$') {
            $statusStart = $txt.Length
            $p.StandardInput.WriteLine("status"); $p.StandardInput.Flush(); $step = 1
        } elseif ($step -eq 1 -and $txt.Length -gt $statusStart + 20 -and $txt.Substring($statusStart) -match 'System load[^\n]*\n[\s\S]*>\s*$') {
            $p.StandardInput.WriteLine("exit"); $p.StandardInput.Flush(); $step = 2
            $esito = "OK"
            Start-Sleep -Milliseconds 500
            break
        }
        if ($p.HasExited -and -not $got) { break }
        if (-not $got) { Start-Sleep -Milliseconds 150 }
    }
    if (-not $esito) { $esito = if ($step -ge 1) { "Risposta incompleta" } else { "Nessuna risposta (timeout)" } }
    try { if (-not $p.HasExited) { $p.Kill() } } catch {}
    return @{ esito = $esito; testo = $buf.ToString() }
}

function Run-StatusPosh($ip, $user, $pass) {
    $esito = $null; $testo = ""
    $cred = New-Object System.Management.Automation.PSCredential($user, (ConvertTo-SecureString $pass -AsPlainText -Force))
    $sess = $null
    try {
        # Un solo tentativo di login: se fallisce, nessun nuovo tentativo (captcha)
        $sess = New-SSHSession -ComputerName $ip -Port $SshPort -Credential $cred -AcceptKey -Force -ConnectionTimeout 15 -ErrorAction Stop -WarningAction SilentlyContinue
        $st = New-SSHShellStream -SessionId $sess.SessionId
        $sw = [Diagnostics.Stopwatch]::StartNew(); $buf = ""
        while ($sw.Elapsed.TotalSeconds -lt 10 -and $buf -notmatch '>\s*$') { Start-Sleep -Milliseconds 300; $buf += $st.Read() }
        $start = $buf.Length
        $st.WriteLine("status")
        while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
            Start-Sleep -Milliseconds 300; $buf += $st.Read()
            if ($buf.Length -gt $start + 20 -and $buf.Substring($start) -match 'System load[^\n]*\n[\s\S]*>\s*$') { $esito = "OK"; break }
        }
        try { $st.WriteLine("exit") } catch {}
        $testo = $buf
        if (-not $esito) { $esito = "Risposta incompleta" }
    } catch {
        $m = $_.Exception.Message
        if ($m -match 'denied|Permission|authentic') { $esito = "Login fallito" } else { $esito = "Non raggiungibile: " + $m }
    } finally {
        if ($sess) { Remove-SSHSession -SessionId $sess.SessionId | Out-Null }
    }
    return @{ esito = $esito; testo = $testo }
}

function Get-Val($txt, $pattern) { if ($txt -match $pattern) { return $Matches[1].Trim() } else { return "" } }

foreach ($line in Get-Content $ListFile) {
    $line = $line.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { continue }
    $parts = @($line.Split(",") | ForEach-Object { $_.Trim() })
    $ip = ($parts[0].Split(".") | ForEach-Object { [string][int]$_ }) -join "."
    $user = if ($parts.Count -ge 2 -and $parts[1]) { $parts[1] } else { $defUser }
    $pass = if ($parts.Count -ge 3 -and $parts[2]) { $parts[2] } else { $defPass }

    $r = if ($usaPosh) { Run-StatusPosh $ip $user $pass } else { Run-Status $ip $user $pass }
    $t = $r.testo
    $modello = Get-Val $t '(UCM\S+\s+V[\d\.A-Za-z]+)'
    $mac     = Get-Val $t 'MAC Address:\s*([0-9A-Fa-f:]{17})'
    $gw      = Get-Val $t 'Gateway:\s*(\S+)'
    $fw      = Get-Val $t 'Prog:\s*(\S+)'
    $up      = Get-Val $t 'System uptime:\s*([\d\.]+)'
    $acceso  = ""
    if ($up) { $s = [double]$up; $acceso = "{0}g {1}h {2}m" -f [int][math]::Floor($s/86400), [int][math]::Floor(($s%86400)/3600), [int][math]::Floor(($s%3600)/60) }

    $ok = ($r.esito -eq "OK" -and $fw)
    $color = if ($ok) { "Green" } else { "Red" }
    $msg = if ($ok) { "$modello  $mac  fw $fw  acceso da $acceso" } else { $r.esito }
    Write-Host ("{0,-16} {1}" -f $ip, $msg) -ForegroundColor $color
    ('{0},"{1}",{2},{3},{4},{5},"{6}"' -f $ip, $modello, $mac, $gw, $fw, $acceso, $(if ($ok) { "OK" } else { $r.esito })) | Out-File $out -Append -Encoding utf8
}

Write-Host ""
Write-Host "Finito. Risultati salvati in: $out" -ForegroundColor Cyan
