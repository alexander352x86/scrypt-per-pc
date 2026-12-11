# =====================================================================
#  TROVA SERIALI PC
#  Legge numero di serie, marca e modello di uno o piu' PC Windows.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti nomi PC o IP in 1-INDIRIZZI-IP.txt (o lascialo vuoto), poi doppio clic su 2-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

<#
  Trova-Seriali-PC.ps1
  Legge numero di serie, marca e modello dei PC.

  Uso:
    - Senza niente: legge il PC su cui gira.
    - Con un file "1-INDIRIZZI-IP.txt" nella stessa cartella (un nome PC o IP per riga):
      legge tutti i PC della lista in rete.
    - Oppure: .\Trova-Seriali-PC.ps1 -Computer PC1,PC2,192.168.1.50

  Il risultato viene mostrato a schermo e salvato in "seriali_<data>.csv"
  nella stessa cartella dello script (si apre bene con Excel).

  Per i PC in rete serve essere amministratore su quei PC
  (account di dominio o stesso utente/password) e che il PC sia acceso.
#>

param(
    [string[]]$Computer
)

$cartella = Split-Path -Parent $MyInvocation.MyCommand.Path
$fileLista = Join-Path $cartella "1-INDIRIZZI-IP.txt"

if (-not $Computer) {
    if (Test-Path $fileLista) {
        $Computer = Get-Content $fileLista | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith("#") }
        Write-Host "Leggo $($Computer.Count) PC dalla lista 1-INDIRIZZI-IP.txt" -ForegroundColor Cyan
    } else {
        $Computer = @($env:COMPUTERNAME)
    }
}

function Leggi-PC {
    param([string]$Nome)

    $locale = ($Nome -eq $env:COMPUTERNAME -or $Nome -eq "localhost" -or $Nome -eq ".")
    $sessione = $null

    try {
        if ($locale) {
            $sessione = New-CimSession
        } else {
            if (-not (Test-Connection -ComputerName $Nome -Count 1 -Quiet)) {
                throw "non risponde al ping (spento o non raggiungibile)"
            }
            try {
                # Prima prova WinRM
                $sessione = New-CimSession -ComputerName $Nome -ErrorAction Stop
            } catch {
                # Se WinRM non e' attivo, prova con DCOM (WMI classico)
                $opz = New-CimSessionOption -Protocol Dcom
                $sessione = New-CimSession -ComputerName $Nome -SessionOption $opz -ErrorAction Stop
            }
        }

        $bios  = Get-CimInstance -CimSession $sessione -ClassName Win32_BIOS
        $cs    = Get-CimInstance -CimSession $sessione -ClassName Win32_ComputerSystem
        $board = Get-CimInstance -CimSession $sessione -ClassName Win32_BaseBoard
        $os    = Get-CimInstance -CimSession $sessione -ClassName Win32_OperatingSystem

        [PSCustomObject]@{
            PC             = $cs.Name
            Seriale        = $bios.SerialNumber
            Marca          = $cs.Manufacturer
            Modello        = $cs.Model
            SerialeScheda  = $board.SerialNumber
            Windows        = $os.Caption
            Utente         = $cs.UserName
            Esito          = "OK"
        }
    } catch {
        [PSCustomObject]@{
            PC             = $Nome
            Seriale        = ""
            Marca          = ""
            Modello        = ""
            SerialeScheda  = ""
            Windows        = ""
            Utente         = ""
            Esito          = "ERRORE: $($_.Exception.Message)"
        }
    } finally {
        if ($sessione) { Remove-CimSession $sessione }
    }
}

$risultati = foreach ($pc in $Computer) {
    Write-Host "Leggo $pc ..." -NoNewline
    $r = Leggi-PC -Nome $pc
    if ($r.Esito -eq "OK") { Write-Host " $($r.Seriale)" -ForegroundColor Green }
    else { Write-Host " $($r.Esito)" -ForegroundColor Red }
    $r
}

Write-Host ""
$risultati | Format-Table PC, Seriale, Marca, Modello, Esito -AutoSize

$csv = Join-Path $cartella ("seriali_" + (Get-Date -Format "yyyy-MM-dd_HH-mm") + ".csv")
$risultati | Export-Csv -Path $csv -NoTypeInformation -Delimiter ";" -Encoding UTF8
Write-Host "Salvato in: $csv" -ForegroundColor Cyan
