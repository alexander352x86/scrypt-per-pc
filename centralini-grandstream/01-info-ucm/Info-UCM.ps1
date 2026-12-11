# =====================================================================
#  INFO UCM
#  Per ogni centralino legge modello, nome e firmware. Non serve password, non modifica niente.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       metti gli IP in 1-INDIRIZZI-IP.txt, poi doppio clic su 2-AVVIA.bat
#  Repository:        https://github.com/alexander352x86/scrypt-per-pc
# =====================================================================

# Info-UCM.ps1
# Per ogni centralino in 1-INDIRIZZI-IP.txt legge modello, nome e versione firmware.
# Non serve password: usa la stessa richiesta che fa la pagina di login del UCM.

param(
    [string]$ListFile = "",
    [int]$WebPort = 8089
)

try {
    Add-Type @"
using System.Net; using System.Security.Cryptography.X509Certificates;
public class TrustAllInfo : ICertificatePolicy {
  public bool CheckValidationResult(ServicePoint s, X509Certificate c, WebRequest r, int p) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllInfo
} catch {}
[System.Net.ServicePointManager]::SecurityProtocol = 'Tls12, Tls11, Tls'

# --- la lista degli IP e' il file 1-INDIRIZZI-IP.txt nella stessa cartella dello script ---
if (-not $ListFile) {
    $root = Split-Path $PSScriptRoot -Parent
    $f = Get-ChildItem -Path $PSScriptRoot -Filter "1-INDIRIZZI-IP.txt" -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($f) { $ListFile = $f.FullName }
}
if (-not $ListFile -or -not (Test-Path $ListFile)) { Write-Host "Non trovo 1-INDIRIZZI-IP.txt" -ForegroundColor Red; exit 1 }
Write-Host "Uso la lista: $ListFile" -ForegroundColor DarkGray

$out = Join-Path $PSScriptRoot ("info_ucm_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".csv")
"IP,Nome,Modello,Firmware,Esito" | Out-File $out -Encoding utf8

foreach ($line in Get-Content $ListFile) {
    $line = $line.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { continue }
    $parts = @($line.Split(",") | ForEach-Object { $_.Trim() })
    $ip = ($parts[0].Split(".") | ForEach-Object { [string][int]$_ }) -join "."
    try {
        $r = Invoke-WebRequest -Uri "https://${ip}:$WebPort/cgi" -Method Post -Body "action=getInfo" `
             -ContentType "application/x-www-form-urlencoded; charset=UTF-8" `
             -Headers @{ "X-Requested-With" = "XMLHttpRequest" } -UseBasicParsing -TimeoutSec 15
        $j = $r.Content | ConvertFrom-Json
        $nome = $j.response.device_name
        $mod  = $j.response.model_name
        $fw   = $j.response.prog_version
        Write-Host ("{0,-16} {1,-12} {2,-12} {3}" -f $ip, $mod, $fw, $nome) -ForegroundColor Green
        ('{0},"{1}",{2},{3},OK' -f $ip, ($nome -replace '"', "'"), $mod, $fw) | Out-File $out -Append -Encoding utf8
    } catch {
        Write-Host ("{0,-16} non raggiungibile" -f $ip) -ForegroundColor Red
        ('{0},,,,"Non raggiungibile: {1}"' -f $ip, ($_.Exception.Message -replace '"', "'")) | Out-File $out -Append -Encoding utf8
    }
}

Write-Host ""
Write-Host "Finito. Risultati salvati in: $out" -ForegroundColor Cyan
