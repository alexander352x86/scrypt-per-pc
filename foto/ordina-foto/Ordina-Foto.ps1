# =====================================================================
#  ORDINA FOTO (iPhone, Android, fotocamere)
#  Prende foto e video da una cartella (es. quella dove li hai copiati dall'iPhone)
#  e li mette in ARCHIVIO\Anno\Mese, rinominati con data e ora dello scatto:
#     2026\12 - Dicembre\2026-12-11_14-30-05.heic
#  I doppioni (stessa foto copiata due volte) vengono saltati.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       scrivi le due cartelle in 1-CARTELLE.txt, poi doppio clic su 2-AVVIA.bat
# =====================================================================
#
# Data dello scatto, in ordine di affidabilita':
#   1. la data salvata DENTRO la foto/video (EXIF), letta con le proprieta' di Windows
#   2. la data nel nome del file (IMG_20261211_143005.jpg, PXL_2026..., WhatsApp Image 2026-12-11 at ...)
#   3. la data di modifica del file
# Le foto "Live" dell'iPhone (IMG_1234.HEIC + IMG_1234.MOV) restano abbinate con lo stesso nome.
#
# Di default COPIA (gli originali restano dove sono). Con -Sposta li sposta.
# Per leggere le foto .HEIC serve "Estensioni immagine HEIF" dal Microsoft Store (gratis):
# senza, per le HEIC usa la data del nome o del file.

param(
    [string]$Sorgente = "",
    [string]$Archivio = "",
    [switch]$Sposta,
    [string]$FileCartelle = (Join-Path $PSScriptRoot "1-CARTELLE.txt")
)

# --- cartelle: parametri oppure 1-CARTELLE.txt (DA = ..., A = ...) ---
if (Test-Path $FileCartelle) {
    foreach ($r in Get-Content $FileCartelle -Encoding UTF8) {
        if ($r.Trim().StartsWith("#") -or $r -notmatch "=") { continue }
        $k, $v = $r.Split("=", 2); $k = $k.Trim().ToUpper(); $v = $v.Trim().Trim('"')
        if ($k -eq "DA" -and -not $Sorgente) { $Sorgente = $v }
        if ($k -eq "A" -and -not $Archivio) { $Archivio = $v }
    }
}
if (-not $Sorgente -or -not (Test-Path $Sorgente)) { Write-Host "Cartella di partenza non trovata: '$Sorgente'. Controlla 1-CARTELLE.txt" -ForegroundColor Red; exit 1 }
if (-not $Archivio) { Write-Host "Manca la cartella ARCHIVIO in 1-CARTELLE.txt" -ForegroundColor Red; exit 1 }
New-Item -ItemType Directory -Force -Path $Archivio | Out-Null

$estFoto = 'jpg','jpeg','heic','heif','png','dng','raw','cr2','nef','arw','gif','webp'
$estVideo = 'mov','mp4','m4v','3gp','avi','mkv'
$mesi = "", "Gennaio", "Febbraio", "Marzo", "Aprile", "Maggio", "Giugno", "Luglio", "Agosto", "Settembre", "Ottobre", "Novembre", "Dicembre"

$file = @(Get-ChildItem -LiteralPath $Sorgente -File -Recurse | Where-Object { ($estFoto + $estVideo) -contains $_.Extension.TrimStart('.').ToLower() })
Write-Host "Foto e video trovati in $Sorgente : $($file.Count)" -ForegroundColor Cyan
if ($file.Count -eq 0) { exit 0 }

# --- data dello scatto ---
$shell = New-Object -ComObject Shell.Application
function Data-Scatto($f) {
    try {
        $item = $shell.NameSpace($f.DirectoryName).ParseName($f.Name)
        foreach ($p in "System.Photo.DateTaken", "System.Media.DateEncoded", "System.ItemDate") {
            $v = $item.ExtendedProperty($p)
            if ($v -and $v -is [datetime] -and $v.Year -gt 1990) { return @{ D = $v.ToLocalTime(); Fonte = "dentro il file" } }
        }
    } catch {}
    $n = $f.BaseName
    if ($n -match '(20\d{2})[-_]?(\d{2})[-_]?(\d{2})[ _T-]?(?:at )?(\d{2})[.\-_:]?(\d{2})[.\-_:]?(\d{2})') {
        try { return @{ D = (New-Object DateTime ([int]$Matches[1]), ([int]$Matches[2]), ([int]$Matches[3]), ([int]$Matches[4]), ([int]$Matches[5]), ([int]$Matches[6])); Fonte = "nome del file" } } catch {}
    }
    if ($n -match '(20\d{2})[-_]?(\d{2})[-_]?(\d{2})') {
        try { return @{ D = (Get-Date -Year $Matches[1] -Month $Matches[2] -Day $Matches[3] -Hour 12 -Minute 0 -Second 0); Fonte = "nome del file" } } catch {}
    }
    return @{ D = $f.LastWriteTime; Fonte = "data del file" }
}

# --- impronte delle foto gia' in archivio, per riconoscere i doppioni ---
Write-Host "Controllo cosa c'e' gia' nell'archivio..." -ForegroundColor Cyan
$giaPresenti = @{}
Get-ChildItem -LiteralPath $Archivio -File -Recurse -ErrorAction SilentlyContinue | Group-Object Length | ForEach-Object { $giaPresenti[[long]$_.Name] = $_.Group }
$hashCache = @{}
function Impronta($path) { if (-not $hashCache.ContainsKey($path)) { $hashCache[$path] = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash }; return $hashCache[$path] }
function E-Doppione($f) {
    if (-not $giaPresenti.ContainsKey($f.Length)) { return $false }
    $h = Impronta $f.FullName
    foreach ($a in $giaPresenti[$f.Length]) { if ((Impronta $a.FullName) -eq $h) { return $true } }
    return $false
}

# --- piano: le foto Live (stesso nome, foto + .mov) prendono la data della foto ---
$dataPerNome = @{}
$piano = New-Object System.Collections.Generic.List[object]
$i = 0
foreach ($f in ($file | Sort-Object { if ($estFoto -contains $_.Extension.TrimStart('.').ToLower()) { 0 } else { 1 } })) {
    $i++; Write-Progress -Activity "Leggo le date" -Status $f.Name -PercentComplete (100 * $i / $file.Count)
    $chiave = Join-Path $f.DirectoryName $f.BaseName
    if ($dataPerNome.ContainsKey($chiave)) { $d = $dataPerNome[$chiave] } else { $d = Data-Scatto $f; $dataPerNome[$chiave] = $d }
    $piano.Add([pscustomobject]@{ F = $f; D = $d.D; Fonte = $d.Fonte })
}
Write-Progress -Activity "Leggo le date" -Completed

$anni = $piano | Group-Object { $_.D.Year } | Sort-Object Name
Write-Host ""
Write-Host "=== COSA FAREI ($(if ($Sposta) { 'SPOSTA' } else { 'COPIA' })) ===" -ForegroundColor Yellow
foreach ($a in $anni) { Write-Host ("  {0}: {1} file" -f $a.Name, $a.Count) }
$daFile = @($piano | Where-Object Fonte -eq "data del file").Count
if ($daFile) { Write-Host "  ($daFile file senza data dello scatto: uso la data del file, potrebbe essere quella della copia)" -ForegroundColor DarkGray }
Write-Host "  Archivio: $Archivio"
Write-Host ""
Write-Host "Scrivi SI per procedere: " -NoNewline
if ((Read-Host) -ne "SI") { Write-Host "Non ho toccato niente."; exit 0 }

$fatti = 0; $doppi = 0; $err = 0
$log = Join-Path $Archivio ("_registro_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".csv")
$reg = New-Object System.Collections.Generic.List[object]
$nomiUsati = @{}     # per le foto Live: foto e video devono avere lo stesso nome nuovo
$i = 0
foreach ($p in $piano) {
    $i++; Write-Progress -Activity "Ordino le foto" -Status $p.F.Name -PercentComplete (100 * $i / $piano.Count)
    if (E-Doppione $p.F) { $doppi++; $reg.Add([pscustomobject]@{ Prima = $p.F.FullName; Dopo = ""; Esito = "doppione, saltato" }); continue }
    $dir = Join-Path $Archivio ("{0}\{1:00} - {2}" -f $p.D.Year, $p.D.Month, $mesi[$p.D.Month])
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $ext = $p.F.Extension.ToLower()
    $chiave = Join-Path $p.F.DirectoryName $p.F.BaseName
    if ($nomiUsati.ContainsKey($chiave)) { $base = $nomiUsati[$chiave] }
    else {
        $base = $p.D.ToString("yyyy-MM-dd_HH-mm-ss"); $k = 2
        while (Get-ChildItem -LiteralPath $dir -Filter "$base.*" -ErrorAction SilentlyContinue) { $base = "{0}_{1}" -f $p.D.ToString("yyyy-MM-dd_HH-mm-ss"), $k; $k++ }
        $nomiUsati[$chiave] = $base
    }
    $dest = Join-Path $dir ($base + $ext)
    $k = 2; while (Test-Path -LiteralPath $dest) { $dest = Join-Path $dir ("{0}_{1}{2}" -f $base, $k, $ext); $k++ }
    try {
        if ($Sposta) { Move-Item -LiteralPath $p.F.FullName -Destination $dest -ErrorAction Stop } else { Copy-Item -LiteralPath $p.F.FullName -Destination $dest -ErrorAction Stop }
        # la nuova foto entra nell'elenco: se la stessa foto ricompare piu' avanti, e' un doppione
        $n = Get-Item -LiteralPath $dest
        if (-not $giaPresenti.ContainsKey($n.Length)) { $giaPresenti[$n.Length] = @() }
        $giaPresenti[$n.Length] += $n
        $fatti++; $reg.Add([pscustomobject]@{ Prima = $p.F.FullName; Dopo = $dest; Esito = "ok (data da $($p.Fonte))" })
    } catch { $err++; $reg.Add([pscustomobject]@{ Prima = $p.F.FullName; Dopo = ""; Esito = "errore: $($_.Exception.Message)" }) }
}
Write-Progress -Activity "Ordino le foto" -Completed
$reg | Export-Csv $log -NoTypeInformation -Delimiter ";" -Encoding UTF8
Write-Host ""
Write-Host ("Fatto: {0} {1}, {2} doppioni saltati, {3} errori." -f $fatti, $(if ($Sposta) { "spostati" } else { "copiati" }), $doppi, $err) -ForegroundColor Green
Write-Host "Registro: $log" -ForegroundColor DarkGray
Start-Process explorer.exe $Archivio
