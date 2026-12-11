# =====================================================================
#  RIORDINA DOWNLOAD
#  Mette in ordine la cartella Download: sposta ogni file nella sottocartella
#  giusta per tipo (Documenti, Immagini, Programmi, Archivi...) e manda nel
#  CESTINO i doppioni (file identici scaricati piu' volte, es. "file (1).pdf").
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       doppio clic su 1-AVVIA.bat: prima ti MOSTRA cosa farebbe,
#                     poi fa tutto solo se scrivi SI. Per tornare indietro: ANNULLA.bat
# =====================================================================
#
# Regole di sicurezza:
#  - NON cancella niente: i doppioni vanno nel Cestino di Windows (si recuperano da li').
#  - Un file e' "doppione" solo se ha ESATTAMENTE lo stesso contenuto di un altro
#    (stessa dimensione e stessa impronta SHA-256), non solo lo stesso nome.
#    Dei doppioni tiene quello col nome piu' pulito (senza "(1)", "(2)"...) e, a parita', il piu' vecchio.
#  - NON tocca le sottocartelle gia' presenti, i download non finiti (.crdownload, .part, .tmp),
#    i file di Office aperti (~$...), desktop.ini, e i file modificati negli ultimi 10 minuti.
#  - Se nella cartella di arrivo c'e' gia' un file con lo stesso nome, aggiunge " (2)", " (3)"...
#  - Salva un registro di ogni spostamento: ANNULLA.bat rimette tutto com'era.

param(
    # cartella da riordinare (di default i Download dell'utente)
    [string]$Cartella = "",
    # riordina senza chiedere conferma (per lanciarlo in automatico, es. ogni settimana)
    [switch]$SenzaConferma,
    # rimette i file al loro posto usando l'ultimo registro
    [switch]$Annulla,
    # non cerca i doppioni (piu' veloce con file molto grandi)
    [switch]$SenzaDoppioni,
    # file modificati da meno di questi minuti non vengono toccati
    [int]$MinutiRecenti = 10
)

# --- cartella Download vera (anche se e' stata spostata su un altro disco) ---
if (-not $Cartella) {
    try { $Cartella = (New-Object -ComObject Shell.Application).NameSpace("shell:Downloads").Self.Path } catch {}
    if (-not $Cartella) { $Cartella = Join-Path $env:USERPROFILE "Downloads" }
}
if (-not (Test-Path $Cartella)) { Write-Host "Non trovo la cartella $Cartella" -ForegroundColor Red; exit 1 }
$registri = Join-Path $Cartella "_registro-riordino"

# ======================= CATEGORIE (modificabili) =======================
# nome della sottocartella  ->  estensioni che ci vanno dentro
$categorie = [ordered]@{
    "Documenti"        = 'pdf','doc','docx','odt','rtf','txt','md','pages','epub','xps','oxps'
    "Fogli di calcolo" = 'xls','xlsx','xlsm','xlsb','csv','ods','slk','numbers'
    "Presentazioni"    = 'ppt','pptx','pps','ppsx','odp','key'
    "Immagini"         = 'jpg','jpeg','png','gif','bmp','webp','heic','heif','avif','svg','tif','tiff','ico','raw','dng','psd'
    "Video"            = 'mp4','mkv','avi','mov','wmv','webm','m4v','mpg','mpeg','3gp','flv'
    "Audio"            = 'mp3','wav','m4a','flac','ogg','aac','wma','opus'
    "Programmi"        = 'exe','msi','msix','msixbundle','appx','appxbundle','apk','dmg','pkg'
    "Archivi"          = 'zip','rar','7z','tar','gz','tgz','bz2','xz'
    "Immagini disco"   = 'iso','img','vhd','vhdx','wim'
    "Firmware"         = 'bin','fw','rcv','hex','dfu'
    "Codice e script"  = 'ps1','bat','cmd','py','js','ts','html','htm','css','json','xml','sql','sh','vbs','bas','cls','reg','ini','cfg','yaml','yml'
    "Email e contatti" = 'eml','msg','vcf','ics'
    "Font"             = 'ttf','otf','woff','woff2'
}
$estensioneCartella = @{}
foreach ($k in $categorie.Keys) { foreach ($e in $categorie[$k]) { $estensioneCartella[$e] = $k } }
$cartellaAltro = "Altro"
# file da non toccare mai
$ignora = 'crdownload','part','partial','tmp','download','opdownload'

# ======================= ANNULLA =======================
if ($Annulla) {
    $ultimo = Get-ChildItem $registri -Filter "riordino_*.csv" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $ultimo) { Write-Host "Non trovo nessun registro da annullare in $registri" -ForegroundColor Red; exit 1 }
    $mosse = @(Import-Csv $ultimo.FullName -Delimiter ";" | Where-Object { $_.Azione -eq "spostato" })
    Write-Host "Rimetto a posto $($mosse.Count) file dal registro $($ultimo.Name)" -ForegroundColor Cyan
    Write-Host "(i doppioni mandati nel Cestino si ripristinano dal Cestino: tasto destro > Ripristina)" -ForegroundColor DarkGray
    $ok = 0
    foreach ($m in $mosse) {
        if ((Test-Path -LiteralPath $m.Dopo) -and -not (Test-Path -LiteralPath $m.Prima)) {
            Move-Item -LiteralPath $m.Dopo -Destination $m.Prima; $ok++
        } else { Write-Host "  saltato: $($m.Dopo)" -ForegroundColor Yellow }
    }
    Rename-Item $ultimo.FullName ($ultimo.BaseName + "_ANNULLATO.csv")
    # toglie le sottocartelle rimaste vuote
    foreach ($k in @($categorie.Keys) + $cartellaAltro) {
        $d = Join-Path $Cartella $k
        if ((Test-Path $d) -and -not (Get-ChildItem $d -Force)) { Remove-Item $d }
    }
    Write-Host "Fatto: $ok file rimessi al loro posto." -ForegroundColor Green
    exit 0
}

# ======================= 1. ELENCO DEI FILE =======================
$limite = (Get-Date).AddMinutes(-$MinutiRecenti)
$file = @(Get-ChildItem -LiteralPath $Cartella -File -Force | Where-Object {
    $ext = $_.Extension.TrimStart('.').ToLower()
    -not ($ignora -contains $ext) -and
    -not $_.Name.StartsWith('~$') -and
    $_.Name -ne 'desktop.ini' -and
    -not ($_.Attributes -band [IO.FileAttributes]::System) -and
    $_.LastWriteTime -lt $limite
})
Write-Host "Cartella: $Cartella" -ForegroundColor Cyan
Write-Host "File da sistemare: $($file.Count)  ($([math]::Round(($file | Measure-Object Length -Sum).Sum / 1GB, 2)) GB)" -ForegroundColor Cyan
if ($file.Count -eq 0) { Write-Host "Niente da riordinare."; exit 0 }

# ======================= 2. DOPPIONI =======================
# "nome pulito": quanto e' "brutto" un nome (piu' basso = da tenere)
function Bruttezza($nome) {
    $p = 0
    if ($nome -match '\(\d+\)') { $p += 10 }          # file (1).pdf
    if ($nome -match ' - Copia| - Copy|Copia di') { $p += 10 }
    if ($nome -match '_\d+\.[^.]+$') { $p += 1 }       # file_1.pdf
    return $p
}
$doppioni = @()
if (-not $SenzaDoppioni) {
    $gruppi = @($file | Group-Object Length | Where-Object { $_.Count -gt 1 -and [long]$_.Name -gt 0 })
    $daCalcolare = ($gruppi | ForEach-Object { $_.Group }).Count
    if ($daCalcolare -gt 0) { Write-Host "Cerco i doppioni (confronto $daCalcolare file della stessa dimensione)..." -ForegroundColor Cyan }
    $n = 0
    foreach ($g in $gruppi) {
        $conHash = foreach ($f in $g.Group) {
            $n++; Write-Progress -Activity "Cerco i doppioni" -Status $f.Name -PercentComplete (100 * $n / [math]::Max(1, $daCalcolare))
            try { [pscustomobject]@{ F = $f; H = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash } } catch {}
        }
        foreach ($h in ($conHash | Group-Object H | Where-Object { $_.Count -gt 1 })) {
            $ordinati = $h.Group | Sort-Object @{ e = { Bruttezza $_.F.Name } }, @{ e = { $_.F.LastWriteTime } }
            $tieni = $ordinati[0].F
            foreach ($x in ($ordinati | Select-Object -Skip 1)) { $doppioni += [pscustomobject]@{ File = $x.F; Originale = $tieni } }
        }
    }
    Write-Progress -Activity "Cerco i doppioni" -Completed
}
$daCestinare = @($doppioni | ForEach-Object { $_.File.FullName })

# ======================= 3. PIANO =======================
$piano = foreach ($f in $file) {
    if ($daCestinare -contains $f.FullName) { continue }
    $ext = $f.Extension.TrimStart('.').ToLower()
    $sotto = if ($estensioneCartella.ContainsKey($ext)) { $estensioneCartella[$ext] } else { $cartellaAltro }
    [pscustomobject]@{ File = $f; Sottocartella = $sotto }
}

Write-Host ""
Write-Host "=== COSA FAREI ===" -ForegroundColor Yellow
$piano | Group-Object Sottocartella | Sort-Object Name | ForEach-Object {
    $gb = [math]::Round(($_.Group | ForEach-Object { $_.File.Length } | Measure-Object -Sum).Sum / 1MB)
    Write-Host ("  {0,-18} {1,5} file  {2,8} MB" -f $_.Name, $_.Count, $gb)
}
if ($doppioni.Count) {
    $mb = [math]::Round(($doppioni | ForEach-Object { $_.File.Length } | Measure-Object -Sum).Sum / 1MB)
    Write-Host ("  {0,-18} {1,5} file  {2,8} MB  -> nel CESTINO" -f "Doppioni", $doppioni.Count, $mb) -ForegroundColor Magenta
    $doppioni | Select-Object -First 15 | ForEach-Object { Write-Host ("      {0}   (uguale a {1})" -f $_.File.Name, $_.Originale.Name) -ForegroundColor DarkGray }
    if ($doppioni.Count -gt 15) { Write-Host "      ... e altri $($doppioni.Count - 15)" -ForegroundColor DarkGray }
}
Write-Host ""
if (-not $SenzaConferma) {
    Write-Host "Scrivi SI per farlo (si annulla con ANNULLA.bat): " -NoNewline
    if ((Read-Host) -ne "SI") { Write-Host "Non ho toccato niente."; exit 0 }
}

# ======================= 4. ESECUZIONE =======================
New-Item -ItemType Directory -Force -Path $registri | Out-Null
$reg = Join-Path $registri ("riordino_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".csv")
$righe = New-Object System.Collections.Generic.List[object]
Add-Type -AssemblyName Microsoft.VisualBasic

# doppioni -> Cestino
foreach ($d in $doppioni) {
    try {
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($d.File.FullName, 'OnlyErrorDialogs', 'SendToRecycleBin')
        $righe.Add([pscustomobject]@{ Azione = "cestino"; Prima = $d.File.FullName; Dopo = "Cestino (uguale a $($d.Originale.Name))" })
    } catch { $righe.Add([pscustomobject]@{ Azione = "errore"; Prima = $d.File.FullName; Dopo = $_.Exception.Message }) }
}

# spostamenti
$spostati = 0
foreach ($p in $piano) {
    $dir = Join-Path $Cartella $p.Sottocartella
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $dest = Join-Path $dir $p.File.Name
    $i = 2
    while (Test-Path -LiteralPath $dest) { $dest = Join-Path $dir ("{0} ({1}){2}" -f $p.File.BaseName, $i, $p.File.Extension); $i++ }
    try {
        Move-Item -LiteralPath $p.File.FullName -Destination $dest -ErrorAction Stop
        $righe.Add([pscustomobject]@{ Azione = "spostato"; Prima = $p.File.FullName; Dopo = $dest }); $spostati++
    } catch {
        # di solito: file aperto in un altro programma
        $righe.Add([pscustomobject]@{ Azione = "errore"; Prima = $p.File.FullName; Dopo = $_.Exception.Message })
    }
}
$righe | Export-Csv -Path $reg -NoTypeInformation -Delimiter ";" -Encoding UTF8

$err = @($righe | Where-Object Azione -eq "errore")
Write-Host ""
Write-Host ("Fatto: {0} file spostati, {1} doppioni nel Cestino." -f $spostati, @($righe | Where-Object Azione -eq "cestino").Count) -ForegroundColor Green
if ($err.Count) {
    Write-Host "$($err.Count) file non spostati (probabilmente aperti in un programma):" -ForegroundColor Yellow
    $err | Select-Object -First 10 | ForEach-Object { Write-Host "   $(Split-Path $_.Prima -Leaf)" -ForegroundColor Yellow }
}
Write-Host "Registro: $reg" -ForegroundColor DarkGray
if (-not $SenzaConferma) { Start-Process explorer.exe $Cartella }
