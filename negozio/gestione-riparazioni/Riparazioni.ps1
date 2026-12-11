# =====================================================================
#  GESTIONE RIPARAZIONI (laboratorio / negozio)
#  Due finestre che usano lo stesso archivio (dati\riparazioni.csv, si apre con Excel):
#
#   -Modo Nuova     ACCETTAZIONE: scrivi cliente, dispositivo e difetto. Assegna il numero
#                   (es. R2026-0001), lo salva e prepara da stampare:
#                   ricevuta per il cliente + copia per il negozio con firma + ETICHETTA con QR
#                   da attaccare al dispositivo.
#   -Modo Registro  REGISTRO: elenco di tutte le riparazioni, ricerca, cambio stato
#                   (In lavorazione / Pronto / Ritirato / Non riparabile), ristampa e
#                   pulsante "Avvisa su WhatsApp" con il messaggio gia' scritto.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       compila 1-DATI-NEGOZIO.txt, poi 2-NUOVA-ACCETTAZIONE.bat o 3-REGISTRO.bat
# =====================================================================
#
# Non serve internet, tranne per disegnare il QR sull'etichetta (se manca, stampa il numero grande)
# e per WhatsApp. I dati restano sul PC, nella cartella "dati".

param(
    [ValidateSet("Nuova", "Registro")][string]$Modo = "Registro"
)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$cartDati = Join-Path $PSScriptRoot "dati"
$cartStampe = Join-Path $cartDati "stampe"
New-Item -ItemType Directory -Force -Path $cartStampe | Out-Null
$archivio = Join-Path $cartDati "riparazioni.csv"
$colonne = "Numero", "Data", "Cliente", "Telefono", "Dispositivo", "Modello", "Seriale", "Difetto", "Accessori", "Note", "Preventivo", "Acconto", "Stato", "DataPronto", "DataRitiro"
$stati = "In lavorazione", "In attesa ricambi", "Pronto", "Ritirato", "Non riparabile"

# --- dati del negozio (CHIAVE = valore) ---
$neg = @{ NOME = "Il mio negozio"; INDIRIZZO = ""; TELEFONO = ""; PREFISSO = "39"; CONDIZIONI = ""; PREFISSO_NUMERO = "R"
          ETICHETTA_MM_LARGHEZZA = "62"; ETICHETTA_MM_ALTEZZA = "29" }
$fileNeg = Join-Path $PSScriptRoot "1-DATI-NEGOZIO.txt"
if (Test-Path $fileNeg) {
    foreach ($r in Get-Content $fileNeg -Encoding UTF8) {
        if ($r.Trim().StartsWith("#") -or $r -notmatch "=") { continue }
        $k, $v = $r.Split("=", 2); $neg[$k.Trim().ToUpper()] = $v.Trim()
    }
}

# ======================= ARCHIVIO =======================
function Leggi-Archivio { if (Test-Path $archivio) { @(Import-Csv $archivio -Delimiter ";" -Encoding UTF8) } else { @() } }
function Salva-Archivio($righe) {
    # copia di sicurezza prima di ogni salvataggio
    if (Test-Path $archivio) { Copy-Item $archivio "$archivio.bak" -Force }
    @($righe) | Select-Object $colonne | Export-Csv $archivio -NoTypeInformation -Delimiter ";" -Encoding UTF8
}
function Nuovo-Numero($righe) {
    $anno = (Get-Date).Year
    $pref = "$($neg.PREFISSO_NUMERO)$anno-"
    $max = 0
    foreach ($r in $righe) { if ($r.Numero -like "$pref*") { $n = [int]($r.Numero.Substring($pref.Length)); if ($n -gt $max) { $max = $n } } }
    return "{0}{1:0000}" -f $pref, ($max + 1)
}
function Euro($s) { $s = "$s".Replace(",", ".").Trim(); if ($s -match '^\d+(\.\d+)?$') { [double]$s } else { 0 } }
function H([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }

# ======================= STAMPA (ricevuta + etichetta) =======================
function Stampa($r) {
    $saldo = (Euro $r.Preventivo) - (Euro $r.Acconto)
    $riga = { param($t, $v) if ($v) { "<tr><th>$t</th><td>$(H $v)</td></tr>" } }
    $dettagli = (& $riga "Cliente" $r.Cliente) + (& $riga "Telefono" $r.Telefono) + (& $riga "Dispositivo" "$($r.Dispositivo) $($r.Modello)") +
                (& $riga "Seriale / IMEI" $r.Seriale) + (& $riga "Difetto dichiarato" $r.Difetto) + (& $riga "Accessori lasciati" $r.Accessori) +
                (& $riga "Note" $r.Note) + (& $riga "Preventivo" $(if ($r.Preventivo) { "$($r.Preventivo) euro" })) +
                (& $riga "Acconto versato" $(if ($r.Acconto) { "$($r.Acconto) euro" })) + (& $riga "Da saldare" $(if ($r.Preventivo) { "{0:0.00} euro" -f $saldo }))
    $testa = "<div class='testa'><b>$(H $neg.NOME)</b><br>$(H $neg.INDIRIZZO)$(if ($neg.TELEFONO) { ' &middot; tel. ' + (H $neg.TELEFONO) })</div>"
    $copia = {
        param($titolo, $firma)
        "<div class='ricevuta'>$testa<h2>$titolo <span>N. $(H $r.Numero) &middot; $(H $r.Data)</span></h2><table>$dettagli</table>" +
        $(if ($neg.CONDIZIONI) { "<p class='cond'>$(H $neg.CONDIZIONI)</p>" }) +
        $(if ($firma) { "<div class='firma'>Firma del cliente per accettazione ____________________________</div>" }) + "</div>"
    }
    $w = $neg.ETICHETTA_MM_LARGHEZZA; $h = $neg.ETICHETTA_MM_ALTEZZA
    $html = @"
<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><title>Riparazione $(H $r.Numero)</title>
<script src="https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js"></script>
<style>
body{font-family:Arial,sans-serif;margin:0;color:#111}
.ricevuta{padding:10mm 12mm;border-bottom:1px dashed #999}.testa{font-size:12px;margin-bottom:6px}
h2{font-size:16px;margin:6px 0}h2 span{font-weight:normal;font-size:13px;margin-left:8px}
table{border-collapse:collapse;width:100%;font-size:12px}th{text-align:left;width:38mm;padding:3px;background:#f2f2f2}td{padding:3px;border-bottom:1px solid #eee}
.cond{font-size:9px;color:#444;margin-top:6px}.firma{margin-top:14mm;font-size:12px}
.etichetta{page-break-before:always;width:${w}mm;height:${h}mm;display:flex;align-items:center;gap:2mm;padding:1mm;box-sizing:border-box;overflow:hidden}
.etichetta .n{font-size:16px;font-weight:bold}.etichetta .t{font-size:9px;line-height:1.2}#qr img,#qr canvas{width:${h}mm !important;height:auto !important}
.nostampa{padding:10px;background:#fff7d6;font-size:14px}
@media print{.nostampa{display:none}@page{margin:0}}
</style></head><body>
<div class="nostampa">Premi <b>Ctrl+P</b> per stampare. Pagina 1 = ricevute (cliente + negozio). Ultima pagina = etichetta $w x $h mm: se hai una stampante di etichette, stampa solo quella pagina su quella stampante.</div>
$(& $copia "Ricevuta di consegna per riparazione" $false)
$(& $copia "Copia per il negozio" $true)
<div class="etichetta"><div id="qr"></div><div class="t"><div class="n">$(H $r.Numero)</div>$(H $r.Cliente)<br>$(H $r.Dispositivo) $(H $r.Modello)<br>$(H $r.Data)</div></div>
<script>try{new QRCode(document.getElementById("qr"),{text:"$(H $r.Numero)",width:96,height:96});}catch(e){}</script>
</body></html>
"@
    $f = Join-Path $cartStampe ("{0}.html" -f $r.Numero)
    [IO.File]::WriteAllText($f, $html, (New-Object Text.UTF8Encoding $true))
    Start-Process $f
}

# ======================= WHATSAPP =======================
function WhatsApp($r) {
    $tel = ($r.Telefono -replace '[^\d+]', '')
    if (-not $tel) { [System.Windows.Forms.MessageBox]::Show("Manca il numero di telefono del cliente.") | Out-Null; return }
    if ($tel.StartsWith("+")) { $tel = $tel.Substring(1) } elseif ($tel.StartsWith("00")) { $tel = $tel.Substring(2) } elseif (-not $tel.StartsWith($neg.PREFISSO) -or $tel.Length -le 10) { $tel = $neg.PREFISSO + $tel }
    $saldo = (Euro $r.Preventivo) - (Euro $r.Acconto)
    $disp = "$($r.Dispositivo) $($r.Modello)".Trim()
    $testo = switch ($r.Stato) {
        "Pronto"            { "Buongiorno $($r.Cliente), il suo $disp (riparazione n. $($r.Numero)) e' pronto e puo' passare a ritirarlo da $($neg.NOME)" + $(if ($neg.INDIRIZZO) { ", $($neg.INDIRIZZO)" }) + "." + $(if ($r.Preventivo) { " Importo da saldare: {0:0.00} euro." -f $saldo }) + " Grazie!" }
        "Non riparabile"    { "Buongiorno $($r.Cliente), purtroppo il suo $disp (riparazione n. $($r.Numero)) non e' riparabile. Puo' passare a ritirarlo da $($neg.NOME). Ci scusiamo." }
        "In attesa ricambi" { "Buongiorno $($r.Cliente), per il suo $disp (riparazione n. $($r.Numero)) stiamo aspettando il ricambio. La avvisiamo appena e' pronto." }
        default             { "Buongiorno $($r.Cliente), le scriviamo per il suo $disp (riparazione n. $($r.Numero))." }
    }
    Start-Process ("https://wa.me/{0}?text={1}" -f $tel, [uri]::EscapeDataString($testo))
}

# ======================= FINESTRA: NUOVA ACCETTAZIONE =======================
function Finestra-Nuova {
    $f = New-Object Windows.Forms.Form
    $f.Text = "Nuova accettazione - $($neg.NOME)"; $f.Size = New-Object Drawing.Size(560, 640); $f.StartPosition = "CenterScreen"; $f.Font = New-Object Drawing.Font("Segoe UI", 10)
    $campi = [ordered]@{ Cliente = "Cliente *"; Telefono = "Telefono (WhatsApp) *"; Dispositivo = "Dispositivo * (es. iPhone, notebook)"; Modello = "Marca e modello"
                         Seriale = "Seriale / IMEI"; Difetto = "Difetto dichiarato *"; Accessori = "Accessori lasciati (cover, caricatore...)"; Note = "Note"
                         Preventivo = "Preventivo (euro)"; Acconto = "Acconto versato (euro)" }
    $box = @{}; $y = 15
    foreach ($k in $campi.Keys) {
        $l = New-Object Windows.Forms.Label; $l.Text = $campi[$k]; $l.Location = New-Object Drawing.Point(15, $y); $l.AutoSize = $true; $f.Controls.Add($l)
        $t = New-Object Windows.Forms.TextBox; $t.Location = New-Object Drawing.Point(15, ($y + 22)); $t.Width = 510
        if ($k -in "Difetto", "Note") { $t.Multiline = $true; $t.Height = 50; $y += 28 }
        $f.Controls.Add($t); $box[$k] = $t; $y += 52
    }
    $b = New-Object Windows.Forms.Button; $b.Text = "Salva e stampa"; $b.Location = New-Object Drawing.Point(15, ($y + 5)); $b.Size = New-Object Drawing.Size(510, 40)
    $f.Controls.Add($b); $f.AcceptButton = $null; $f.Height = $y + 100
    $b.Add_Click({
        foreach ($k in "Cliente", "Telefono", "Dispositivo", "Difetto") { if (-not $box[$k].Text.Trim()) { [Windows.Forms.MessageBox]::Show("Compila il campo: $($campi[$k])") | Out-Null; return } }
        $righe = Leggi-Archivio
        $r = [ordered]@{}; foreach ($c in $colonne) { $r[$c] = "" }
        foreach ($k in $campi.Keys) { $r[$k] = $box[$k].Text.Trim() -replace "`r?`n", " " }
        $r.Numero = Nuovo-Numero $righe; $r.Data = (Get-Date).ToString("dd/MM/yyyy HH:mm"); $r.Stato = "In lavorazione"
        $obj = [pscustomobject]$r
        Salva-Archivio (@($righe) + $obj)
        Stampa $obj
        [Windows.Forms.MessageBox]::Show("Salvata la riparazione $($obj.Numero).") | Out-Null
        foreach ($t in $box.Values) { $t.Text = "" }
        $box.Cliente.Focus()
    })
    [void]$f.ShowDialog()
}

# ======================= FINESTRA: REGISTRO =======================
function Finestra-Registro {
    $f = New-Object Windows.Forms.Form
    $f.Text = "Registro riparazioni - $($neg.NOME)"; $f.Size = New-Object Drawing.Size(1200, 700); $f.StartPosition = "CenterScreen"; $f.Font = New-Object Drawing.Font("Segoe UI", 9.5)

    $pan = New-Object Windows.Forms.FlowLayoutPanel; $pan.Dock = "Top"; $pan.Height = 44; $pan.Padding = New-Object Windows.Forms.Padding(6)
    $cerca = New-Object Windows.Forms.TextBox; $cerca.Width = 200
    $filtro = New-Object Windows.Forms.ComboBox; $filtro.DropDownStyle = "DropDownList"; $filtro.Width = 150
    [void]$filtro.Items.Add("Da fare (non ritirati)"); [void]$filtro.Items.Add("Tutti"); foreach ($s in $stati) { [void]$filtro.Items.Add($s) }; $filtro.SelectedIndex = 0
    $lab = New-Object Windows.Forms.Label; $lab.Text = "Cerca:"; $lab.AutoSize = $true; $lab.Margin = New-Object Windows.Forms.Padding(3, 8, 3, 3)
    $pan.Controls.AddRange(@($lab, $cerca, $filtro))
    $pulsanti = [ordered]@{ Pronto = "Segna PRONTO"; Ritirato = "Segna RITIRATO"; Attesa = "In attesa ricambi"; NonRip = "Non riparabile"; WA = "Avvisa su WhatsApp"; Stampa = "Ristampa"; Excel = "Apri in Excel" }
    $btn = @{}
    foreach ($k in $pulsanti.Keys) { $x = New-Object Windows.Forms.Button; $x.Text = $pulsanti[$k]; $x.AutoSize = $true; $x.Height = 30; $pan.Controls.Add($x); $btn[$k] = $x }

    $grid = New-Object Windows.Forms.DataGridView; $grid.Dock = "Fill"; $grid.ReadOnly = $true; $grid.AllowUserToAddRows = $false
    $grid.SelectionMode = "FullRowSelect"; $grid.MultiSelect = $false; $grid.AutoSizeColumnsMode = "DisplayedCells"; $grid.RowHeadersVisible = $false
    $f.Controls.Add($grid); $f.Controls.Add($pan)
    $stato = New-Object Windows.Forms.StatusStrip; $info = New-Object Windows.Forms.ToolStripStatusLabel; [void]$stato.Items.Add($info); $f.Controls.Add($stato)

    $script:tutte = @()
    $aggiorna = {
        $script:tutte = Leggi-Archivio
        $q = $cerca.Text.Trim().ToLower(); $fl = $filtro.SelectedItem
        $vis = $script:tutte | Where-Object {
            ($fl -eq "Tutti" -or ($fl -eq "Da fare (non ritirati)" -and $_.Stato -ne "Ritirato") -or $_.Stato -eq $fl) -and
            (-not $q -or (($_.PSObject.Properties.Value -join " ").ToLower().Contains($q)))
        } | Sort-Object Numero -Descending
        $dt = New-Object Data.DataTable
        foreach ($c in $colonne) { [void]$dt.Columns.Add($c) }
        foreach ($r in $vis) { $row = $dt.NewRow(); foreach ($c in $colonne) { $row[$c] = $r.$c }; [void]$dt.Rows.Add($row) }
        $grid.DataSource = $dt
        foreach ($row in $grid.Rows) {
            $col = switch ($row.Cells["Stato"].Value) { "Pronto" { "Honeydew" } "Ritirato" { "Gainsboro" } "Non riparabile" { "MistyRose" } "In attesa ricambi" { "LightYellow" } default { "White" } }
            $row.DefaultCellStyle.BackColor = [Drawing.Color]::FromName($col)
        }
        $aperte = @($script:tutte | Where-Object { $_.Stato -notin "Ritirato" }).Count
        $pronte = @($script:tutte | Where-Object { $_.Stato -eq "Pronto" }).Count
        $info.Text = "Riparazioni: $(@($script:tutte).Count)   ancora in negozio: $aperte   pronte da ritirare: $pronte   (archivio: $archivio)"
    }
    $selezionata = {
        if ($grid.SelectedRows.Count -eq 0) { [Windows.Forms.MessageBox]::Show("Seleziona una riparazione.") | Out-Null; return $null }
        $n = $grid.SelectedRows[0].Cells["Numero"].Value
        return ($script:tutte | Where-Object { $_.Numero -eq $n } | Select-Object -First 1)
    }
    $cambia = {
        param($nuovo)
        $r = & $selezionata; if (-not $r) { return }
        $r.Stato = $nuovo
        if ($nuovo -eq "Pronto" -and -not $r.DataPronto) { $r.DataPronto = (Get-Date).ToString("dd/MM/yyyy HH:mm") }
        if ($nuovo -eq "Ritirato") { $r.DataRitiro = (Get-Date).ToString("dd/MM/yyyy HH:mm") }
        Salva-Archivio $script:tutte
        $num = $r.Numero
        & $aggiorna
        if ($nuovo -in "Pronto", "Non riparabile", "In attesa ricambi") {
            if ([Windows.Forms.MessageBox]::Show("Avviso il cliente su WhatsApp?", "WhatsApp", "YesNo") -eq "Yes") { WhatsApp $r }
        }
    }
    $btn.Pronto.Add_Click({ & $cambia "Pronto" })
    $btn.Ritirato.Add_Click({ & $cambia "Ritirato" })
    $btn.Attesa.Add_Click({ & $cambia "In attesa ricambi" })
    $btn.NonRip.Add_Click({ & $cambia "Non riparabile" })
    $btn.WA.Add_Click({ $r = & $selezionata; if ($r) { WhatsApp $r } })
    $btn.Stampa.Add_Click({ $r = & $selezionata; if ($r) { Stampa $r } })
    $btn.Excel.Add_Click({ if (Test-Path $archivio) { Start-Process $archivio } })
    $cerca.Add_TextChanged({ & $aggiorna })
    $filtro.Add_SelectedIndexChanged({ & $aggiorna })
    $f.Add_Shown({ & $aggiorna })
    [void]$f.ShowDialog()
}

if ($Modo -eq "Nuova") { Finestra-Nuova } else { Finestra-Registro }
