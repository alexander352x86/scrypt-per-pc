# =====================================================================
#  INVENTARIO PC
#  Per ogni PC della lista legge: seriale, marca, modello, processore, RAM,
#  disco (tipo, dimensione, spazio libero), Windows (versione e build),
#  data dell'ultimo aggiornamento, ultimo riavvio, IP, MAC e utente collegato.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti nomi PC o IP in 1-INDIRIZZI-IP.txt (vuoto = solo questo PC),
#                     poi doppio clic su 2-AVVIA.bat
# =====================================================================
#
# Per i PC in rete serve essere amministratore su quei PC (account di dominio
# o stesso utente/password) e che siano accesi. Prova prima WinRM, poi DCOM (WMI classico).
# NON modifica niente: legge e basta.

param(
    [string[]]$Computer,
    [string]$ListFile = (Join-Path $PSScriptRoot "1-INDIRIZZI-IP.txt")
)

if (-not $Computer) {
    if (Test-Path $ListFile) {
        $Computer = @(Get-Content $ListFile | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith("#") })
    }
    if (-not $Computer -or $Computer.Count -eq 0) { $Computer = @($env:COMPUTERNAME) }
}
Write-Host "PC da leggere: $($Computer.Count)" -ForegroundColor Cyan

function Leggi-PC([string]$Nome) {
    $locale = ($Nome -eq $env:COMPUTERNAME -or $Nome -eq "localhost" -or $Nome -eq ".")
    $s = $null
    try {
        if ($locale) { $s = New-CimSession }
        else {
            if (-not (Test-Connection -ComputerName $Nome -Count 1 -Quiet)) { throw "non risponde al ping (spento o non raggiungibile)" }
            try { $s = New-CimSession -ComputerName $Nome -ErrorAction Stop }
            catch { $s = New-CimSession -ComputerName $Nome -SessionOption (New-CimSessionOption -Protocol Dcom) -ErrorAction Stop }
        }
        $q = { param($cls, $filter) if ($filter) { Get-CimInstance -CimSession $s -ClassName $cls -Filter $filter -ErrorAction SilentlyContinue } else { Get-CimInstance -CimSession $s -ClassName $cls -ErrorAction SilentlyContinue } }

        $bios = & $q Win32_BIOS
        $cs   = & $q Win32_ComputerSystem
        $os   = & $q Win32_OperatingSystem
        $cpu  = & $q Win32_Processor | Select-Object -First 1
        $c    = & $q Win32_LogicalDisk "DeviceID='C:'"
        $net  = & $q Win32_NetworkAdapterConfiguration "IPEnabled=True" | Where-Object { $_.DefaultIPGateway } | Select-Object -First 1
        $hf   = & $q Win32_QuickFixEngineering | Where-Object { $_.InstalledOn } |
                Sort-Object { try { [datetime]$_.InstalledOn } catch { [datetime]::MinValue } } -Descending | Select-Object -First 1

        # tipo di disco (SSD/HDD): la classe MSFT_PhysicalDisk c'e' da Windows 8 in poi
        $disco = ""
        try {
            $pd = Get-CimInstance -CimSession $s -Namespace root/Microsoft/Windows/Storage -ClassName MSFT_PhysicalDisk -ErrorAction Stop
            $disco = ($pd | ForEach-Object {
                $t = switch ([int]$_.MediaType) { 3 { "HDD" } 4 { "SSD" } 5 { "SCM" } default { "?" } }
                "{0} {1} GB" -f $t, [math]::Round($_.Size / 1GB)
            }) -join " + "
        } catch {}

        [pscustomobject]@{
            PC              = $cs.Name
            Seriale         = $bios.SerialNumber
            Marca           = $cs.Manufacturer
            Modello         = $cs.Model
            Processore      = ($cpu.Name -replace '\s+', ' ').Trim()
            RAM_GB          = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
            Dischi          = $disco
            C_Totale_GB     = if ($c) { [math]::Round($c.Size / 1GB) } else { "" }
            C_Libero_GB     = if ($c) { [math]::Round($c.FreeSpace / 1GB, 1) } else { "" }
            Windows         = $os.Caption
            Build           = $os.BuildNumber
            Architettura    = $os.OSArchitecture
            Installato_il   = if ($os.InstallDate) { $os.InstallDate.ToString("yyyy-MM-dd") } else { "" }
            Ultimo_riavvio  = if ($os.LastBootUpTime) { $os.LastBootUpTime.ToString("yyyy-MM-dd HH:mm") } else { "" }
            Ultimo_aggiornamento = if ($hf) { "{0} ({1})" -f ([datetime]$hf.InstalledOn).ToString("yyyy-MM-dd"), $hf.HotFixID } else { "" }
            IP              = if ($net) { ($net.IPAddress | Where-Object { $_ -match '^\d+\.' }) -join ", " } else { "" }
            MAC             = if ($net) { $net.MACAddress } else { "" }
            Utente          = $cs.UserName
            Esito           = "OK"
        }
    } catch {
        [pscustomobject]@{ PC = $Nome; Seriale = ""; Marca = ""; Modello = ""; Processore = ""; RAM_GB = ""; Dischi = ""; C_Totale_GB = ""; C_Libero_GB = ""
                           Windows = ""; Build = ""; Architettura = ""; Installato_il = ""; Ultimo_riavvio = ""; Ultimo_aggiornamento = ""; IP = ""; MAC = ""; Utente = ""
                           Esito = "ERRORE: $($_.Exception.Message)" }
    } finally {
        if ($s) { Remove-CimSession $s }
    }
}

$ris = foreach ($pc in $Computer) {
    Write-Host "Leggo $pc ..." -NoNewline
    $r = Leggi-PC $pc
    if ($r.Esito -eq "OK") {
        $avviso = ""
        if ($r.C_Libero_GB -ne "" -and [double]$r.C_Libero_GB -lt 10) { $avviso += "  [POCO SPAZIO SU C:]" }
        if ($r.RAM_GB -ne "" -and [double]$r.RAM_GB -lt 4) { $avviso += "  [POCA RAM]" }
        Write-Host (" {0} {1} - {2} GB RAM - C: {3} GB liberi{4}" -f $r.Marca, $r.Modello, $r.RAM_GB, $r.C_Libero_GB, $avviso) -ForegroundColor $(if ($avviso) { "Yellow" } else { "Green" })
    } else { Write-Host " $($r.Esito)" -ForegroundColor Red }
    $r
}

$csv = Join-Path $PSScriptRoot ("inventario_" + (Get-Date -Format "yyyy-MM-dd_HH-mm") + ".csv")
$ris | Export-Csv -Path $csv -NoTypeInformation -Delimiter ";" -Encoding UTF8
Write-Host ""
Write-Host "Salvato in: $csv" -ForegroundColor Cyan
