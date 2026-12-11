# =====================================================================
#  SALUTE DEL PORTATILE
#  Controlla batteria, dischi, spazio, temperature e RAM e SALVA OGNI CONTROLLO
#  in uno storico. Cosi' vedi se qualcosa PEGGIORA nel tempo (batteria che perde
#  capacita', disco che si riempie o si consuma) e vieni avvisato.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       doppio clic su 1-CONTROLLA.bat. Per farlo da solo ogni lunedi':
#                     2-INSTALLA-SETTIMANALE.bat
# =====================================================================
#
# Va lanciato come amministratore (lo fa 1-CONTROLLA.bat) per leggere dischi e temperature.
# NON modifica niente: legge e scrive solo lo storico in questa cartella.

param(
    # nessuna finestra a fine controllo: usato dal controllo automatico settimanale
    [switch]$Silenzioso
)
$ErrorActionPreference = "SilentlyContinue"
$storico = Join-Path $PSScriptRoot "storico_salute.csv"
$avvisi = New-Object System.Collections.Generic.List[string]
$oggi = Get-Date

# ---- batteria ----
$batSalute = ""; $batCicli = ""; $batCap = ""; $batProg = ""
if (Get-CimInstance Win32_Battery) {
    $xml = Join-Path $env:TEMP "salute_batteria.xml"
    powercfg /batteryreport /xml /output $xml | Out-Null
    if (Test-Path $xml) {
        [xml]$bx = Get-Content $xml
        $b = @($bx.BatteryReport.Batteries.Battery)[0]
        $batProg = [double]$b.DesignCapacity; $batCap = [double]$b.FullChargeCapacity; $batCicli = $b.CycleCount
        if ($batProg -gt 0) { $batSalute = [math]::Round(100 * $batCap / $batProg) }
        Remove-Item $xml -Force
    }
}

# ---- disco di sistema ----
$c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$cLibero = [math]::Round($c.FreeSpace / 1GB, 1); $cTot = [math]::Round($c.Size / 1GB)
$pd = Get-Partition -DriveLetter C | Get-Disk | Get-PhysicalDisk
$rc = $pd | Get-StorageReliabilityCounter
$discoSalute = [string]$pd.HealthStatus; $discoUsura = $rc.Wear; $discoTemp = $rc.Temperature; $discoOre = $rc.PowerOnHours

# ---- temperature (se il portatile le comunica) ----
$tMax = ""
$tz = Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature
if ($tz) { $vals = $tz | ForEach-Object { [math]::Round($_.CurrentTemperature / 10 - 273.15) } | Where-Object { $_ -gt 0 -and $_ -lt 130 }; if ($vals) { $tMax = ($vals | Measure-Object -Maximum).Maximum } }

# ---- RAM e avvio ----
$os = Get-CimInstance Win32_OperatingSystem
$ramTot = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
$ramUsata = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 1)
$avvio = @(Get-CimInstance Win32_StartupCommand).Count
$bsod = @(Get-WinEvent -FilterHashtable @{ LogName = "System"; Id = 1001; ProviderName = "Microsoft-Windows-WER-SystemErrorReporting"; StartTime = $oggi.AddDays(-30) }).Count

$riga = [pscustomobject]@{
    Data = $oggi.ToString("yyyy-MM-dd HH:mm"); Batteria_salute = $batSalute; Batteria_mWh = $batCap; Batteria_cicli = $batCicli
    C_libero_GB = $cLibero; C_totale_GB = $cTot; Disco_salute = $discoSalute; Disco_usura = $discoUsura; Disco_temp = $discoTemp; Disco_ore = $discoOre
    Temp_max = $tMax; RAM_usata_GB = $ramUsata; RAM_totale_GB = $ramTot; Programmi_avvio = $avvio; Schermate_blu_30gg = $bsod
}

# ---- confronto con lo storico ----
$prec = @(); if (Test-Path $storico) { $prec = @(Import-Csv $storico -Delimiter ";") }
$primo = $prec | Select-Object -First 1
$ultimo = $prec | Select-Object -Last 1

if ($batSalute -ne "") {
    if ($batSalute -lt 60) { $avvisi.Add("Batteria al $batSalute% della capacita' originale: e' ora di cambiarla") }
    elseif ($batSalute -lt 80) { $avvisi.Add("Batteria al $batSalute%: si sta consumando") }
    if ($primo -and $primo.Batteria_salute) {
        $calo = [int]$primo.Batteria_salute - $batSalute
        $mesi = [math]::Max(1, ((Get-Date) - [datetime]$primo.Data).Days / 30)
        if ($calo -gt 0) { $avvisi.Add(("Batteria: -{0}% dal {1} (circa {2}% al mese)" -f $calo, ([datetime]$primo.Data).ToString("dd/MM/yyyy"), [math]::Round($calo / $mesi, 1))) }
    }
}
if ($cLibero / [math]::Max(1, $cTot) -lt 0.10) { $avvisi.Add("Spazio su C: quasi finito ($cLibero GB liberi)") }
if ($ultimo -and $ultimo.C_libero_GB) {
    $diff = [math]::Round([double]$ultimo.C_libero_GB - $cLibero, 1)
    if ($diff -ge 10) { $avvisi.Add("Lo spazio libero e' calato di $diff GB dall'ultimo controllo ($($ultimo.Data))") }
}
if ($discoSalute -and $discoSalute -ne "Healthy") { $avvisi.Add("Disco di sistema: stato $discoSalute. Fai subito un backup!") }
if ($discoUsura -ge 80) { $avvisi.Add("SSD consumato al $discoUsura%") }
if ($discoTemp -ge 60) { $avvisi.Add("Disco caldo: $discoTemp gradi") }
if ($tMax -ne "" -and $tMax -ge 85) { $avvisi.Add("Temperatura alta: $tMax gradi (pulisci le ventole)") }
if ($bsod -gt 0) { $avvisi.Add("$bsod schermate blu negli ultimi 30 giorni") }
if ($avvio -gt 15) { $avvisi.Add("$avvio programmi all'avvio: il PC parte lento") }

# ---- salva e mostra ----
@($prec) + $riga | Export-Csv $storico -NoTypeInformation -Delimiter ";" -Encoding UTF8

Write-Host "=== SALUTE DEL PORTATILE - $($riga.Data) ===" -ForegroundColor Cyan
Write-Host ("Batteria : {0}" -f $(if ($batSalute -ne "") { "$batSalute% della capacita' originale, $batCicli cicli" } else { "nessuna batteria" }))
Write-Host ("Disco C: : {0} GB liberi su {1} - salute {2}{3}{4}" -f $cLibero, $cTot, $discoSalute, $(if ($discoUsura -ne $null) { ", usura $discoUsura%" }), $(if ($discoTemp) { ", $discoTemp gradi" }))
Write-Host ("Temp. max: {0}" -f $(if ($tMax -ne "") { "$tMax gradi" } else { "non disponibile su questo PC" }))
Write-Host ("RAM      : {0} GB usati su {1}" -f $ramUsata, $ramTot)
Write-Host ("Storico  : {0} controlli salvati" -f ($prec.Count + 1))
Write-Host ""
if ($avvisi.Count) { Write-Host "ATTENZIONE:" -ForegroundColor Yellow; $avvisi | ForEach-Object { Write-Host " - $_" -ForegroundColor Yellow } }
else { Write-Host "Tutto a posto." -ForegroundColor Green }

# nel controllo automatico: fumetto solo se c'e' qualcosa che non va
if ($Silenzioso -and $avvisi.Count) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $n = New-Object System.Windows.Forms.NotifyIcon
    $n.Icon = [System.Drawing.SystemIcons]::Warning; $n.Visible = $true
    $n.ShowBalloonTip(15000, "Salute del portatile", ($avvisi -join "`n"), [System.Windows.Forms.ToolTipIcon]::Warning)
    Start-Sleep -Seconds 15; $n.Dispose()
}
