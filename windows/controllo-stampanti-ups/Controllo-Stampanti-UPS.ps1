# =====================================================================
#  CONTROLLO STAMPANTI E UPS (SNMP)
#  Per ogni indirizzo della lista legge via SNMP:
#   - STAMPANTI: modello, stato, contatore pagine, livello di ogni toner/consumabile
#   - UPS:       stato batteria, carica %, minuti di autonomia, se va a batteria,
#                se la batteria e' da sostituire (UPS standard e APC)
#  Il tipo (stampante o UPS) lo riconosce da solo.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti gli IP in 1-INDIRIZZI-IP.txt, poi doppio clic su 2-AVVIA.bat
# =====================================================================
#
# Usa il componente SNMP gia' presente in Windows (olePrn.OleSNMP): non serve installare niente.
# Sugli apparati deve essere attivo SNMP v1/v2c in lettura (di solito community "public").
# NON modifica niente: legge e basta.

param(
    [string]$ListFile = (Join-Path $PSScriptRoot "1-INDIRIZZI-IP.txt"),
    [string]$Community = "public",
    [int]$TimeoutMs = 3000,
    # sotto questa percentuale il toner viene segnalato in giallo
    [int]$SogliaToner = 15
)

if (-not (Test-Path $ListFile)) { Write-Host "Non trovo $ListFile" -ForegroundColor Red; exit 1 }
$disp = @()
foreach ($riga in Get-Content $ListFile) {
    if ($riga.Trim().StartsWith("#")) { continue }
    if ($riga -match '(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})') {
        $ip = $Matches[1]
        $nome = ($riga.Trim() -split '[\s;,]+')[0]; if ($nome -eq $ip) { $nome = "" }
        $disp += [pscustomobject]@{ Nome = $nome; IP = $ip }
    }
}
if ($disp.Count -eq 0) { Write-Host "Nessun IP in $ListFile (le righe con # sono ignorate)" -ForegroundColor Red; exit 1 }

# --- funzioni SNMP ---
function Snmp-Get($s, [string]$oid) { try { $v = $s.Get($oid); if ($v -ne $null) { return [string]$v } } catch {}; return $null }
# legge una tabella: ritorna un dizionario indice -> valore
function Snmp-Tree($s, [string]$oid) {
    $d = [ordered]@{}
    try {
        $t = $s.GetTree($oid)
        for ($i = 0; $i -le $t.GetUpperBound(1); $i++) {
            $idx = ([string]$t[0, $i]).Split(".")[-1]
            $d[$idx] = [string]$t[1, $i]
        }
    } catch {}
    return $d
}

$righe = New-Object System.Collections.Generic.List[object]
$n = 0
foreach ($d in $disp) {
    $n++
    Write-Progress -Activity "Controllo stampanti e UPS" -Status "$($d.IP) ($n di $($disp.Count))" -PercentComplete ($n * 100 / $disp.Count)
    $r = [ordered]@{ Nome = $d.Nome; IP = $d.IP; Tipo = ""; Modello = ""; Stato = ""; Dettagli = ""; Avvisi = "" }
    if (-not (Test-Connection -ComputerName $d.IP -Count 1 -Quiet)) {
        $r.Stato = "NON RISPONDE AL PING"; $righe.Add([pscustomobject]$r)
        Write-Host ("{0,-16} {1,-18} non risponde al ping" -f $d.IP, $d.Nome) -ForegroundColor Red; continue
    }
    $s = $null
    try {
        $s = New-Object -ComObject olePrn.OleSNMP
        $s.Open($d.IP, $Community, 1, $TimeoutMs)
        $sysDescr = Snmp-Get $s ".1.3.6.1.2.1.1.1.0"
        if (-not $sysDescr) { throw "SNMP non risponde (SNMP spento o community diversa da '$Community')" }
        $sysName = Snmp-Get $s ".1.3.6.1.2.1.1.5.0"
        if (-not $r.Nome) { $r.Nome = $sysName }
        $avvisi = @()

        # ---------- STAMPANTE (Printer-MIB) ----------
        $desc = Snmp-Tree $s ".1.3.6.1.2.1.43.11.1.1.6.1"     # nome del consumabile
        if ($desc.Count -gt 0) {
            $r.Tipo = "Stampante"
            $mod = Snmp-Get $s ".1.3.6.1.2.1.25.3.2.1.3.1"      # hrDeviceDescr = modello
            $r.Modello = if ($mod) { $mod } else { $sysDescr }
            $st = Snmp-Get $s ".1.3.6.1.2.1.25.3.5.1.1.1"       # hrPrinterStatus
            $r.Stato = switch ($st) { "3" { "Pronta" } "4" { "Sta stampando" } "5" { "Si sta scaldando" } "1" { "Altro" } default { "Sconosciuto" } }
            $pagine = Snmp-Get $s ".1.3.6.1.2.1.43.10.2.1.4.1.1"
            $max = Snmp-Tree $s ".1.3.6.1.2.1.43.11.1.1.8.1"
            $liv = Snmp-Tree $s ".1.3.6.1.2.1.43.11.1.1.9.1"
            $cons = @()
            foreach ($k in $desc.Keys) {
                $m = [int]$max[$k]; $l = [int]$liv[$k]
                # -3 = "c'e' ancora", -2 = sconosciuto, 0 = vuoto
                $pct = if ($m -gt 0 -and $l -ge 0) { [math]::Round(100 * $l / $m) } elseif ($l -eq -3) { "OK" } else { "?" }
                $nomeC = ($desc[$k] -replace '\s+', ' ').Trim()
                $cons += "{0}: {1}{2}" -f $nomeC, $pct, $(if ($pct -is [double] -or $pct -is [int]) { "%" } else { "" })
                if (($pct -is [double] -or $pct -is [int]) -and $pct -le $SogliaToner) { $avvisi += "$nomeC al $pct%" }
            }
            $r.Dettagli = ("Pagine: {0} | {1}" -f $pagine, ($cons -join " | "))
        }
        else {
            # ---------- UPS APC (PowerNet-MIB) ----------
            $apcCap = Snmp-Get $s ".1.3.6.1.4.1.318.1.1.1.2.2.1.0"
            if ($apcCap) {
                $r.Tipo = "UPS (APC)"
                $r.Modello = Snmp-Get $s ".1.3.6.1.4.1.318.1.1.1.1.1.1.0"
                $bst = Snmp-Get $s ".1.3.6.1.4.1.318.1.1.1.2.1.1.0"           # 2 normale, 3 bassa, 4 guasta
                $out = Snmp-Get $s ".1.3.6.1.4.1.318.1.1.1.4.1.1.0"           # 2 rete, 3 batteria
                $run = Snmp-Get $s ".1.3.6.1.4.1.318.1.1.1.2.2.3.0"           # autonomia in centesimi di secondo
                $rep = Snmp-Get $s ".1.3.6.1.4.1.318.1.1.1.2.2.4.0"           # 2 = batteria da sostituire
                $min = if ($run -match '^\d+$') { [math]::Round([double]$run / 6000) } else { "?" }
                $r.Stato = switch ($out) { "2" { "Corrente di rete" } "3" { "A BATTERIA" } default { "Uscita: $out" } }
                $r.Dettagli = "Carica: $apcCap% | Autonomia: $min min | Batteria: " + $(switch ($bst) { "2" { "normale" } "3" { "BASSA" } "4" { "GUASTA" } default { $bst } })
                if ($out -eq "3") { $avvisi += "sta andando a batteria" }
                if ($rep -eq "2") { $avvisi += "batteria da sostituire" }
                if ($bst -eq "3" -or $bst -eq "4") { $avvisi += "batteria bassa/guasta" }
                if ([int]$apcCap -lt 50) { $avvisi += "carica sotto il 50%" }
            }
            else {
                # ---------- UPS standard (UPS-MIB, RFC 1628) ----------
                $cap = Snmp-Get $s ".1.3.6.1.2.1.33.1.2.4.0"
                if ($cap) {
                    $r.Tipo = "UPS"
                    $r.Modello = Snmp-Get $s ".1.3.6.1.2.1.33.1.1.2.0"
                    $bst = Snmp-Get $s ".1.3.6.1.2.1.33.1.2.1.0"               # 2 normale, 3 bassa, 4 esaurita
                    $min = Snmp-Get $s ".1.3.6.1.2.1.33.1.2.3.0"
                    $src = Snmp-Get $s ".1.3.6.1.2.1.33.1.4.1.0"               # 3 normale, 5 batteria
                    $r.Stato = switch ($src) { "3" { "Corrente di rete" } "5" { "A BATTERIA" } "4" { "Bypass" } default { "Uscita: $src" } }
                    $r.Dettagli = "Carica: $cap% | Autonomia: $min min | Batteria: " + $(switch ($bst) { "2" { "normale" } "3" { "BASSA" } "4" { "ESAURITA" } default { $bst } })
                    if ($src -eq "5") { $avvisi += "sta andando a batteria" }
                    if ($bst -eq "3" -or $bst -eq "4") { $avvisi += "batteria bassa/esaurita" }
                    if ([int]$cap -lt 50) { $avvisi += "carica sotto il 50%" }
                } else {
                    $r.Tipo = "Altro"; $r.Modello = $sysDescr; $r.Stato = "Risponde a SNMP ma non e' ne' stampante ne' UPS"
                }
            }
        }
        $r.Avvisi = $avvisi -join "; "
        $col = if ($avvisi.Count -gt 0) { "Yellow" } else { "Green" }
        Write-Host ("{0,-16} {1,-18} {2,-10} {3} {4}" -f $d.IP, $r.Nome, $r.Tipo, $r.Stato, $(if ($r.Avvisi) { "-> " + $r.Avvisi } else { "" })) -ForegroundColor $col
    } catch {
        $r.Stato = "ERRORE: " + $_.Exception.Message
        Write-Host ("{0,-16} {1,-18} {2}" -f $d.IP, $d.Nome, $r.Stato) -ForegroundColor Red
    } finally {
        if ($s) { try { $s.Close() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($s) }
    }
    $righe.Add([pscustomobject]$r)
}
Write-Progress -Activity "Controllo stampanti e UPS" -Completed

$csv = Join-Path $PSScriptRoot ("stampanti_ups_" + (Get-Date -Format "yyyyMMdd_HHmm") + ".csv")
$righe | Export-Csv -Path $csv -NoTypeInformation -Delimiter ";" -Encoding UTF8
$conAvvisi = @($righe | Where-Object { $_.Avvisi }).Count
Write-Host ""
Write-Host "Apparati: $($righe.Count)   con avvisi: $conAvvisi" -ForegroundColor Cyan
Write-Host "Salvato in: $csv" -ForegroundColor Cyan
