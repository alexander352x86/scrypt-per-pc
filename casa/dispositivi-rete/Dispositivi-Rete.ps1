# =====================================================================
#  CHI E' CONNESSO ALLA RETE (Wi-Fi di casa)
#  Scansiona la rete a cui e' collegato il PC e mostra tutti i dispositivi
#  accesi: IP, MAC, nome. Quelli che non sono nell'elenco dei "conosciuti"
#  sono in ROSSO. Con -Sorveglia resta acceso e ti avvisa con un fumetto
#  quando entra un dispositivo sconosciuto.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       doppio clic su 2-SCANSIONA.bat. La prima volta dai un nome ai
#                     tuoi dispositivi: finiscono in 1-DISPOSITIVI-CONOSCIUTI.txt
# =====================================================================
#
# Come funziona: legge IP e maschera della scheda di rete attiva, manda un ping
# a tutti gli indirizzi della rete (tutti insieme, ci mette pochi secondi), poi
# legge la tabella ARP di Windows per avere il MAC di chi ha risposto.
# Alcuni dispositivi non rispondono al ping ma compaiono lo stesso grazie alla tabella ARP.
# NON modifica niente nella rete.

param(
    # resta acceso e ricontrolla ogni N minuti, avvisando dei nuovi dispositivi sconosciuti
    [switch]$Sorveglia,
    [int]$OgniMinuti = 5,
    [string]$FileConosciuti = (Join-Path $PSScriptRoot "1-DISPOSITIVI-CONOSCIUTI.txt")
)

# --- rete del PC: scheda con gateway, IPv4 ---
$cfg = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq "Up" } | Select-Object -First 1
if (-not $cfg) { Write-Host "Il PC non e' collegato a nessuna rete." -ForegroundColor Red; exit 1 }
$mioIp = $cfg.IPv4Address.IPAddress
$pref = $cfg.IPv4Address.PrefixLength
$gw = $cfg.IPv4DefaultGateway.NextHop
if ($pref -lt 22) { Write-Host "La rete e' molto grande (/$pref): controllo solo i 256 indirizzi intorno al PC." -ForegroundColor Yellow; $pref = 24 }

function IpToInt($ip) { $b = ([Net.IPAddress]$ip).GetAddressBytes(); [Array]::Reverse($b); [BitConverter]::ToUInt32($b, 0) }
function IntToIp([uint32]$n) { $b = [BitConverter]::GetBytes($n); [Array]::Reverse($b); ([Net.IPAddress]$b).ToString() }
$mask = [uint32]([math]::Pow(2, 32) - [math]::Pow(2, 32 - $pref))
$rete = (IpToInt $mioIp) -band $mask
$quanti = [math]::Pow(2, 32 - $pref) - 2
$indirizzi = 1..$quanti | ForEach-Object { IntToIp ([uint32]($rete + $_)) }

# --- elenco dei dispositivi conosciuti: MAC;nome ---
function Leggi-Conosciuti {
    $d = @{}
    if (Test-Path $FileConosciuti) {
        foreach ($r in Get-Content $FileConosciuti) {
            if ($r.Trim() -eq "" -or $r.Trim().StartsWith("#")) { continue }
            $p = $r.Split(";", 2)
            if ($p.Count -eq 2) { $d[$p[0].Trim().ToUpper().Replace(":", "-")] = $p[1].Trim() }
        }
    }
    return $d
}

function Scansiona {
    # ping a tutti insieme (asincrono)
    $task = foreach ($ip in $indirizzi) { [pscustomobject]@{ IP = $ip; T = (New-Object Net.NetworkInformation.Ping).SendPingAsync($ip, 800) } }
    try { [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]($task.T)) } catch {}
    $vivi = @($task | Where-Object { $_.T.Status -eq "RanToCompletion" -and $_.T.Result.Status -eq "Success" } | ForEach-Object { $_.IP })
    # tabella ARP: anche chi non risponde al ping
    $arp = Get-NetNeighbor -AddressFamily IPv4 -ErrorAction SilentlyContinue |
           Where-Object { $_.State -in "Reachable", "Stale", "Delay", "Probe", "Permanent" -and $_.LinkLayerAddress -and $_.LinkLayerAddress -ne "00-00-00-00-00-00" -and $_.LinkLayerAddress -notlike "FF-FF*" -and $_.LinkLayerAddress -notlike "01-00-5E*" }
    $tutti = @{}
    foreach ($a in $arp) { if ($indirizzi -contains $a.IPAddress) { $tutti[$a.IPAddress] = $a.LinkLayerAddress.ToUpper() } }
    foreach ($v in $vivi) { if (-not $tutti.ContainsKey($v)) { $tutti[$v] = "" } }
    $mioMac = (Get-NetAdapter -InterfaceIndex $cfg.InterfaceIndex).MacAddress.ToUpper()
    $tutti[$mioIp] = $mioMac
    $con = Leggi-Conosciuti
    $ris = foreach ($ip in ($tutti.Keys | Sort-Object { IpToInt $_ })) {
        $mac = $tutti[$ip]
        $nome = ""
        try { $nome = ([Net.Dns]::GetHostEntry($ip)).HostName } catch {}
        if ($nome -eq $ip) { $nome = "" }
        # i telefoni moderni usano un MAC "privato" casuale: il secondo carattere e' 2, 6, A o E
        $casuale = ($mac.Length -ge 2 -and "26AE".Contains($mac[1]))
        $chi = if ($ip -eq $mioIp) { "QUESTO PC" } elseif ($ip -eq $gw) { "Router" } elseif ($mac -and $con.ContainsKey($mac)) { $con[$mac] } else { "" }
        [pscustomobject]@{ IP = $ip; MAC = $mac; NomeRete = $nome; Conosciuto = $chi; MacCasuale = $casuale }
    }
    return $ris
}

function Mostra($ris) {
    Write-Host ("{0,-16} {1,-18} {2,-24} {3}" -f "IP", "MAC", "CHI E'", "NOME IN RETE") -ForegroundColor Cyan
    foreach ($r in $ris) {
        $col = if ($r.Conosciuto) { "Green" } else { "Red" }
        $chi = if ($r.Conosciuto) { $r.Conosciuto } elseif ($r.MacCasuale) { "SCONOSCIUTO (telefono?)" } else { "SCONOSCIUTO" }
        Write-Host ("{0,-16} {1,-18} {2,-24} {3}" -f $r.IP, $r.MAC, $chi, $r.NomeRete) -ForegroundColor $col
    }
    $sc = @($ris | Where-Object { -not $_.Conosciuto })
    Write-Host ""
    Write-Host ("Dispositivi accesi: {0}   sconosciuti: {1}" -f @($ris).Count, $sc.Count) -ForegroundColor Cyan
    return $sc
}

# Fumetto di Windows (vicino all'orologio)
function Avviso($titolo, $testo) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $n = New-Object System.Windows.Forms.NotifyIcon
    $n.Icon = [System.Drawing.SystemIcons]::Warning; $n.Visible = $true
    $n.ShowBalloonTip(10000, $titolo, $testo, [System.Windows.Forms.ToolTipIcon]::Warning)
    Start-Sleep -Seconds 10; $n.Dispose()
}

Write-Host "Rete $((IntToIp $rete))/$pref  -  scansione in corso..." -ForegroundColor Cyan

if (-not $Sorveglia) {
    $ris = Scansiona
    $sc = Mostra $ris
    $csv = Join-Path $PSScriptRoot ("rete_" + (Get-Date -Format "yyyyMMdd_HHmm") + ".csv")
    $ris | Export-Csv $csv -NoTypeInformation -Delimiter ";" -Encoding UTF8
    # proposta: dai un nome ai nuovi, cosi' la prossima volta sono "conosciuti"
    $daNominare = @($sc | Where-Object { $_.MAC })
    if ($daNominare.Count) {
        Write-Host ""
        Write-Host "Vuoi dare un nome ai dispositivi sconosciuti? (Invio = salta quello, SALTA = salta tutti)" -ForegroundColor Yellow
        foreach ($s in $daNominare) {
            $n = Read-Host ("  {0} {1} {2} -> nome" -f $s.IP, $s.MAC, $s.NomeRete)
            if ($n -eq "SALTA") { break }
            if ($n) { "{0};{1}" -f $s.MAC, $n | Out-File $FileConosciuti -Append -Encoding utf8; Write-Host "     salvato" -ForegroundColor Green }
        }
    }
    Write-Host "Elenco salvato in $csv" -ForegroundColor DarkGray
    exit 0
}

# --- modalita' SORVEGLIA ---
Write-Host "Sorveglianza attiva: controllo ogni $OgniMinuti minuti. Chiudi questa finestra per fermarla." -ForegroundColor Cyan
$giaAvvisati = @{}
while ($true) {
    $ris = Scansiona
    $nuovi = @($ris | Where-Object { -not $_.Conosciuto -and $_.MAC -and -not $giaAvvisati.ContainsKey($_.MAC) })
    foreach ($x in $nuovi) {
        $giaAvvisati[$x.MAC] = $true
        $msg = "{0}  {1}  {2}" -f $x.IP, $x.MAC, $x.NomeRete
        Write-Host ("{0}  NUOVO DISPOSITIVO SCONOSCIUTO: {1}" -f (Get-Date -Format "HH:mm"), $msg) -ForegroundColor Red
        Avviso "Dispositivo sconosciuto in rete" $msg
    }
    if (-not $nuovi.Count) { Write-Host ("{0}  {1} dispositivi, nessun nuovo sconosciuto" -f (Get-Date -Format "HH:mm"), @($ris).Count) -ForegroundColor DarkGray }
    Start-Sleep -Seconds ($OgniMinuti * 60)
}
