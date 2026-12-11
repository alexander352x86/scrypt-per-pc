# =====================================================================
#  DIAGNOSI PC CLIENTE
#  Un clic e crea un REPORT (pagina HTML da stampare o mandare al cliente) con:
#   PC e Windows, attivazione, processore e RAM, stato dei DISCHI (salute, ore di
#   accensione, temperatura, usura SSD), spazio libero, salute della BATTERIA,
#   temperature, antivirus, driver con problemi, errori gravi e schermate blu
#   degli ultimi 30 giorni, programmi all'avvio.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       doppio clic su 1-DIAGNOSI.bat (chiede i permessi di amministratore)
# =====================================================================
#
# NON modifica niente sul PC: legge e basta. Il report va nella cartella "report"
# accanto allo script (anche su chiavetta USB) e si apre da solo alla fine.

param(
    [int]$Giorni = 30,
    [string]$Cartella = (Join-Path $PSScriptRoot "report")
)
$ErrorActionPreference = "SilentlyContinue"
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { Write-Host "ATTENZIONE: senza amministratore alcune voci (dischi, temperature) saranno vuote. Usa 1-DIAGNOSI.bat." -ForegroundColor Yellow }

function H([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }
$sezioni = New-Object System.Collections.Generic.List[string]
$problemi = New-Object System.Collections.Generic.List[string]     # riassunto in cima al report
function Sezione($titolo, $righe) {
    $t = "<h2>$(H $titolo)</h2><table>"
    foreach ($r in $righe) {
        $cls = if ($r.Count -ge 3 -and $r[2]) { " class='$($r[2])'" } else { "" }
        $t += "<tr$cls><th>$(H $r[0])</th><td>$(H ([string]$r[1]))</td></tr>"
    }
    $sezioni.Add($t + "</table>")
}
function Tabella($titolo, $oggetti) {
    if (-not $oggetti -or @($oggetti).Count -eq 0) { $sezioni.Add("<h2>$(H $titolo)</h2><p class='ok'>Nessuno</p>"); return }
    $cols = @($oggetti)[0].PSObject.Properties.Name
    $t = "<h2>$(H $titolo)</h2><table><tr>" + (($cols | ForEach-Object { "<th>$(H $_)</th>" }) -join "") + "</tr>"
    foreach ($o in $oggetti) { $t += "<tr>" + (($cols | ForEach-Object { "<td>$(H ([string]$o.$_))</td>" }) -join "") + "</tr>" }
    $sezioni.Add($t + "</table>")
}
Write-Host "Raccolgo le informazioni..." -ForegroundColor Cyan

# ---------------- 1. PC e Windows ----------------
$cs = Get-CimInstance Win32_ComputerSystem; $os = Get-CimInstance Win32_OperatingSystem
$bios = Get-CimInstance Win32_BIOS; $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$dv = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion").DisplayVersion
$lic = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" | Select-Object -First 1
$attivo = if ($lic.LicenseStatus -eq 1) { "Attivato" } else { "NON attivato" }
if ($lic.LicenseStatus -ne 1) { $problemi.Add("Windows non risulta attivato") }
$uptime = (Get-Date) - $os.LastBootUpTime
Sezione "PC e Windows" @(
    ,@("Nome PC", $cs.Name)
    ,@("Marca / modello", "$($cs.Manufacturer) $($cs.Model)")
    ,@("Numero di serie", $bios.SerialNumber)
    ,@("Windows", "$($os.Caption) $dv (build $($os.BuildNumber)) $($os.OSArchitecture)")
    ,@("Attivazione", $attivo, $(if ($lic.LicenseStatus -ne 1) { "ko" }))
    ,@("Installato il", $os.InstallDate.ToString("dd/MM/yyyy"))
    ,@("Acceso da", ("{0} giorni {1} ore" -f $uptime.Days, $uptime.Hours))
    ,@("Processore", ($cpu.Name -replace '\s+', ' ').Trim())
    ,@("RAM", ("{0} GB (libera ora {1} GB)" -f [math]::Round($cs.TotalPhysicalMemory / 1GB, 1), [math]::Round($os.FreePhysicalMemory / 1MB, 1)))
)
if ($cs.TotalPhysicalMemory -lt 4GB) { $problemi.Add("RAM sotto i 4 GB: il PC sara' lento") }

# ---------------- 2. Dischi (salute SMART tramite Windows) ----------------
$dischi = @()
foreach ($pd in Get-PhysicalDisk) {
    $rc = $pd | Get-StorageReliabilityCounter
    $tipo = switch ([string]$pd.MediaType) { "SSD" { "SSD" } "HDD" { "HDD" } default { [string]$pd.MediaType } }
    $salute = [string]$pd.HealthStatus
    $ita = switch ($salute) { "Healthy" { "Buona" } "Warning" { "ATTENZIONE" } "Unhealthy" { "GUASTO" } default { $salute } }
    if ($salute -ne "Healthy") { $problemi.Add("Disco $($pd.FriendlyName): salute $ita") }
    if ($rc.Wear -ge 80) { $problemi.Add("SSD $($pd.FriendlyName) consumato al $($rc.Wear)%") }
    if ($rc.Temperature -ge 60) { $problemi.Add("Disco $($pd.FriendlyName) caldo: $($rc.Temperature) gradi") }
    if ($rc.ReadErrorsUncorrected -gt 0) { $problemi.Add("Disco $($pd.FriendlyName): $($rc.ReadErrorsUncorrected) errori di lettura non corretti") }
    $dischi += [pscustomobject]@{
        Disco = $pd.FriendlyName; Tipo = $tipo; Dimensione = ("{0} GB" -f [math]::Round($pd.Size / 1GB))
        Salute = $ita; Ore_accensione = $rc.PowerOnHours; Temperatura = $(if ($rc.Temperature) { "$($rc.Temperature) C" } else { "" })
        Usura_SSD = $(if ($rc.Wear -ne $null) { "$($rc.Wear)%" } else { "" }); Errori_lettura = $rc.ReadErrorsUncorrected
    }
}
Tabella "Dischi" $dischi

$vol = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
    $lib = [math]::Round($_.FreeSpace / 1GB, 1); $tot = [math]::Round($_.Size / 1GB)
    if ($tot -gt 0 -and ($lib / $tot) -lt 0.10) { $problemi.Add("Poco spazio su $($_.DeviceID): $lib GB liberi") }
    [pscustomobject]@{ Unita = $_.DeviceID; Nome = $_.VolumeName; Totale_GB = $tot; Libero_GB = $lib; Libero_percento = $(if ($tot) { [math]::Round(100 * $lib / $tot) } else { "" }) }
}
Tabella "Spazio sulle unita'" $vol

# ---------------- 3. Batteria (solo portatili) ----------------
$bat = Get-CimInstance Win32_Battery
if ($bat) {
    $xml = Join-Path $env:TEMP "batteria_diagnosi.xml"
    powercfg /batteryreport /xml /output $xml | Out-Null
    $righeB = @(,@("Carica attuale", "$($bat.EstimatedChargeRemaining)%"))
    if (Test-Path $xml) {
        [xml]$bx = Get-Content $xml
        foreach ($b in $bx.BatteryReport.Batteries.Battery) {
            $prog = [double]$b.DesignCapacity; $ora = [double]$b.FullChargeCapacity
            $sal = if ($prog -gt 0) { [math]::Round(100 * $ora / $prog) } else { 0 }
            $cls = if ($sal -lt 60) { "ko" } elseif ($sal -lt 80) { "warn" } else { "" }
            if ($sal -lt 60) { $problemi.Add("Batteria al $sal% della capacita' originale: da sostituire") }
            $righeB += ,@("Batteria $($b.Id)", "$($b.Manufacturer) - cicli: $($b.CycleCount)")
            $righeB += ,@("Salute batteria", ("{0}% (oggi {1} mWh su {2} mWh di fabbrica)" -f $sal, $ora, $prog), $cls)
        }
        Remove-Item $xml -Force
    }
    Sezione "Batteria" $righeB
}

# ---------------- 4. Temperature (non tutti i PC le danno) ----------------
$tz = Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature
if ($tz) {
    $righeT = @()
    foreach ($z in $tz) {
        $c = [math]::Round($z.CurrentTemperature / 10 - 273.15)
        if ($c -gt 0 -and $c -lt 130) {
            $righeT += ,@($z.InstanceName, "$c gradi", $(if ($c -ge 85) { "ko" } elseif ($c -ge 70) { "warn" }))
            if ($c -ge 85) { $problemi.Add("Temperatura alta: $c gradi (pulire ventole e pasta termica)") }
        }
    }
    if ($righeT.Count) { Sezione "Temperature" $righeT }
}

# ---------------- 5. Antivirus ----------------
$av = Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct | ForEach-Object {
    $hex = '{0:X6}' -f $_.productState
    [pscustomobject]@{ Antivirus = $_.displayName; Attivo = $(if ($hex.Substring(2, 2) -in @("10", "11")) { "SI" } else { "NO" }); Aggiornato = $(if ($hex.Substring(4, 2) -eq "00") { "SI" } else { "NO" }) }
}
if (-not ($av | Where-Object { $_.Attivo -eq "SI" })) { $problemi.Add("Nessun antivirus attivo") }
Tabella "Antivirus" $av

# ---------------- 6. Driver / periferiche con problemi ----------------
$drv = Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 } | ForEach-Object {
    [pscustomobject]@{ Periferica = $(if ($_.Name) { $_.Name } else { $_.DeviceID }); Codice_errore = $_.ConfigManagerErrorCode
                       Significato = $(switch ($_.ConfigManagerErrorCode) { 28 { "driver non installato" } 22 { "disattivata" } 10 { "non si avvia" } 43 { "fermata da Windows (guasto?)" } default { "vedi codice in Gestione dispositivi" } }) }
}
if ($drv) { $problemi.Add("$(@($drv).Count) periferiche con problemi di driver") }
Tabella "Periferiche con problemi" $drv

# ---------------- 7. Errori gravi e schermate blu ----------------
$da = (Get-Date).AddDays(-$Giorni)
$bsod = @(Get-WinEvent -FilterHashtable @{ LogName = "System"; Id = 1001; ProviderName = "Microsoft-Windows-WER-SystemErrorReporting"; StartTime = $da })
$spegn = @(Get-WinEvent -FilterHashtable @{ LogName = "System"; Id = 41; ProviderName = "Microsoft-Windows-Kernel-Power"; StartTime = $da })
$dischiErr = @(Get-WinEvent -FilterHashtable @{ LogName = "System"; Id = 7, 51, 153; StartTime = $da })
if ($bsod.Count) { $problemi.Add("$($bsod.Count) schermate blu negli ultimi $Giorni giorni") }
if ($spegn.Count -ge 3) { $problemi.Add("$($spegn.Count) spegnimenti improvvisi negli ultimi $Giorni giorni (alimentazione/batteria/surriscaldamento?)") }
if ($dischiErr.Count) { $problemi.Add("$($dischiErr.Count) errori del disco nel registro eventi (blocchi danneggiati o cavo)") }
Sezione "Eventi negli ultimi $Giorni giorni" @(
    ,@("Schermate blu", $bsod.Count, $(if ($bsod.Count) { "ko" }))
    ,@("Spegnimenti improvvisi", $spegn.Count, $(if ($spegn.Count -ge 3) { "warn" }))
    ,@("Errori del disco", $dischiErr.Count, $(if ($dischiErr.Count) { "ko" }))
)
$err = Get-WinEvent -FilterHashtable @{ LogName = "System"; Level = 1, 2; StartTime = $da } -MaxEvents 2000 |
       Group-Object ProviderName, Id | Sort-Object Count -Descending | Select-Object -First 10 | ForEach-Object {
           $ev = $_.Group[0]
           [pscustomobject]@{ Volte = $_.Count; Ultima = $ev.TimeCreated.ToString("dd/MM HH:mm"); Origine = $ev.ProviderName; ID = $ev.Id
                              Messaggio = (($ev.Message -split "`n")[0]).Trim() }
       }
Tabella "Errori di sistema piu' frequenti" $err

# ---------------- 8. Programmi all'avvio ----------------
$avvio = Get-CimInstance Win32_StartupCommand | Select-Object @{ n = "Programma"; e = { $_.Name } }, @{ n = "Dove"; e = { $_.Location } }
if (@($avvio).Count -gt 15) { $problemi.Add("$(@($avvio).Count) programmi all'avvio: avvio lento") }
Tabella "Programmi all'avvio" $avvio

# ---------------- report HTML ----------------
New-Item -ItemType Directory -Force -Path $Cartella | Out-Null
$file = Join-Path $Cartella ("diagnosi_{0}_{1}.html" -f $cs.Name, (Get-Date -Format "yyyyMMdd_HHmm"))
$riass = if ($problemi.Count) { "<div class='box ko'><b>Problemi trovati ($($problemi.Count)):</b><ul>" + (($problemi | ForEach-Object { "<li>$(H $_)</li>" }) -join "") + "</ul></div>" }
         else { "<div class='box ok'><b>Nessun problema evidente trovato.</b></div>" }
$html = @"
<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><title>Diagnosi $(H $cs.Name)</title>
<style>
body{font-family:Segoe UI,Arial,sans-serif;margin:24px;color:#222;max-width:1000px}
h1{margin:0 0 4px}h2{margin-top:28px;border-bottom:2px solid #ddd;padding-bottom:4px;font-size:18px}
table{border-collapse:collapse;width:100%;font-size:13px}th,td{border:1px solid #ddd;padding:5px 8px;text-align:left;vertical-align:top}
th{background:#f4f4f4;width:220px}.box{padding:12px 16px;border-radius:6px;margin:16px 0}
.box.ko{background:#fdecea;border:1px solid #e0a19b}.box.ok,.ok{background:#eaf6ec;border:1px solid #9bd0a5}
tr.ko td{background:#fdecea;font-weight:bold}tr.warn td{background:#fff6e0}.sub{color:#666}
@media print{body{margin:0}}
</style></head><body>
<h1>Diagnosi PC</h1><div class="sub">$(H $cs.Manufacturer) $(H $cs.Model) &middot; seriale $(H $bios.SerialNumber) &middot; $(Get-Date -Format "dd/MM/yyyy HH:mm")</div>
$riass
$($sezioni -join "`n")
</body></html>
"@
[IO.File]::WriteAllText($file, $html, (New-Object Text.UTF8Encoding $true))
Write-Host ""
if ($problemi.Count) { Write-Host "Problemi trovati: $($problemi.Count)" -ForegroundColor Yellow; $problemi | ForEach-Object { Write-Host " - $_" -ForegroundColor Yellow } }
else { Write-Host "Nessun problema evidente." -ForegroundColor Green }
Write-Host "Report: $file" -ForegroundColor Cyan
Start-Process $file
