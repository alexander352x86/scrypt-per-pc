# =====================================================================
#  BUONGIORNO
#  All'accensione del PC apre una pagina con:
#   - il METEO di oggi e dei prossimi 3 giorni della tua citta'
#   - gli APPUNTAMENTI di oggi e domani dal tuo Google Calendar (o Outlook.com)
#   - le ultime NOTIZIE (ANSA o il giornale che preferisci)
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       compila 1-IMPOSTAZIONI.txt, prova con 2-PROVA.bat,
#                     poi 3-INSTALLA.bat per farlo partire a ogni accensione.
# =====================================================================
#
# Servizi usati (gratuiti, senza registrazione):
#   meteo:  open-meteo.com          appuntamenti: il link "indirizzo segreto in formato iCal" del calendario
#   notizie: un feed RSS qualsiasi
# Non salva niente in rete. La pagina viene creata nella cartella dello script.

param(
    [string]$FileImpostazioni = (Join-Path $PSScriptRoot "1-IMPOSTAZIONI.txt")
)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# --- impostazioni: righe CHIAVE = valore ---
$imp = @{ CITTA = "Roma"; NOME = ""; CALENDARIO = ""; NOTIZIE = "https://www.ansa.it/sito/notizie/topnews/topnews_rss.xml"; QUANTE_NOTIZIE = "8" }
if (Test-Path $FileImpostazioni) {
    foreach ($r in Get-Content $FileImpostazioni -Encoding UTF8) {
        if ($r.Trim().StartsWith("#") -or $r -notmatch "=") { continue }
        $k, $v = $r.Split("=", 2); $imp[$k.Trim().ToUpper()] = $v.Trim()
    }
}
function H([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }
$oggi = (Get-Date).Date
$giorni = "domenica", "lunedi'", "martedi'", "mercoledi'", "giovedi'", "venerdi'", "sabato"
$mesi = "", "gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"
function DataIt($d) { "{0} {1} {2}" -f $giorni[[int]$d.DayOfWeek], $d.Day, $mesi[$d.Month] }

# ======================= METEO =======================
$meteoHtml = "<p class='err'>Meteo non disponibile</p>"
try {
    $g = Invoke-RestMethod -Uri ("https://geocoding-api.open-meteo.com/v1/search?count=1&language=it&name=" + [uri]::EscapeDataString($imp.CITTA)) -TimeoutSec 15
    $loc = $g.results[0]
    $u = "https://api.open-meteo.com/v1/forecast?latitude=$($loc.latitude)&longitude=$($loc.longitude)" +
         "&current=temperature_2m,weather_code,wind_speed_10m&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max" +
         "&timezone=auto&forecast_days=4"
    $m = Invoke-RestMethod -Uri $u -TimeoutSec 15
    # codici meteo WMO -> descrizione e simbolo
    function Tempo([int]$c) {
        switch ($c) {
            0 { "&#9728;&#65039; Sereno" } { $_ -in 1, 2 } { "&#127780;&#65039; Poco nuvoloso" } 3 { "&#9729;&#65039; Nuvoloso" }
            { $_ -in 45, 48 } { "&#127787;&#65039; Nebbia" } { $_ -in 51..57 } { "&#127782;&#65039; Pioggerella" }
            { $_ -in 61..67 -or $_ -in 80..82 } { "&#127783;&#65039; Pioggia" } { $_ -in 71..77 -or $_ -in 85, 86 } { "&#10052;&#65039; Neve" }
            { $_ -ge 95 } { "&#9928;&#65039; Temporale" } default { "Codice $c" }
        }
    }
    $meteoHtml = "<div class='ora'><span class='big'>$([math]::Round($m.current.temperature_2m))&deg;</span> $(Tempo $m.current.weather_code) &middot; vento $([math]::Round($m.current.wind_speed_10m)) km/h</div><table>"
    for ($i = 0; $i -lt $m.daily.time.Count; $i++) {
        $d = [datetime]$m.daily.time[$i]
        $nome = if ($i -eq 0) { "Oggi" } elseif ($i -eq 1) { "Domani" } else { (DataIt $d) }
        $meteoHtml += "<tr><td><b>$nome</b></td><td>$(Tempo $m.daily.weather_code[$i])</td><td>$([math]::Round($m.daily.temperature_2m_min[$i]))&deg; / $([math]::Round($m.daily.temperature_2m_max[$i]))&deg;</td><td>pioggia $($m.daily.precipitation_probability_max[$i])%</td></tr>"
    }
    $meteoHtml += "</table><p class='piccolo'>$(H $loc.name), $(H $loc.admin1)</p>"
} catch {}

# ======================= APPUNTAMENTI (iCal) =======================
# Legge il file .ics e restituisce gli eventi di oggi e domani. Ripetizioni gestite:
# giornaliere, settimanali (anche con giorni scelti), mensili, annuali.
function Leggi-Ics([string]$testo) {
    $righe = New-Object System.Collections.Generic.List[string]
    foreach ($l in ($testo -split "`r?`n")) { if ($l -match '^[ \t]' -and $righe.Count) { $righe[$righe.Count - 1] += $l.Substring(1) } else { $righe.Add($l) } }
    $eventi = @(); $e = $null
    foreach ($l in $righe) {
        if ($l -eq "BEGIN:VEVENT") { $e = @{} ; continue }
        if ($l -eq "END:VEVENT") { if ($e) { $eventi += [pscustomobject]$e }; $e = $null; continue }
        if ($e -eq $null -or $l -notmatch ':') { continue }
        $i = $l.IndexOf(':'); $k = $l.Substring(0, $i); $v = $l.Substring($i + 1)
        $nomeK = $k.Split(';')[0]
        switch ($nomeK) {
            "SUMMARY"  { $e.Titolo = $v -replace '\\,', ',' -replace '\\n', ' ' -replace '\\;', ';' }
            "LOCATION" { $e.Luogo = $v -replace '\\,', ',' -replace '\\n', ' ' }
            "DTSTART"  { $e.Inizio = $v; $e.TuttoIlGiorno = ($k -match 'VALUE=DATE' -or $v -match '^\d{8}$'); $e.Utc = $v.EndsWith('Z') }
            "RRULE"    { $e.Regola = $v }
            "STATUS"   { $e.Stato = $v }
        }
    }
    return $eventi
}
function Data-Ics($v, $utc) {
    if ($v -match '^(\d{4})(\d{2})(\d{2})$') { return Get-Date -Year $Matches[1] -Month $Matches[2] -Day $Matches[3] -Hour 0 -Minute 0 -Second 0 }
    if ($v -match '^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})') {
        $d = New-Object DateTime ([int]$Matches[1]), ([int]$Matches[2]), ([int]$Matches[3]), ([int]$Matches[4]), ([int]$Matches[5]), ([int]$Matches[6])
        if ($utc) { return [DateTime]::SpecifyKind($d, 'Utc').ToLocalTime() } else { return $d }
    }
    return $null
}
function Capita($ev, [datetime]$giorno) {
    $ini = Data-Ics $ev.Inizio $ev.Utc
    if (-not $ini) { return $null }
    if (-not $ev.Regola) { if ($ini.Date -eq $giorno) { return $ini } else { return $null } }
    if ($giorno -lt $ini.Date) { return $null }
    $r = @{}; foreach ($p in $ev.Regola.Split(';')) { $a = $p.Split('='); $r[$a[0]] = $a[1] }
    if ($r.UNTIL) { $fine = Data-Ics $r.UNTIL ($r.UNTIL.EndsWith('Z')); if ($fine -and $giorno -gt $fine.Date) { return $null } }
    $int = if ($r.INTERVAL) { [int]$r.INTERVAL } else { 1 }
    $ok = $false
    switch ($r.FREQ) {
        "DAILY"   { $ok = ((($giorno - $ini.Date).Days % $int) -eq 0) }
        "WEEKLY"  {
            $sigle = @{ SU = 0; MO = 1; TU = 2; WE = 3; TH = 4; FR = 5; SA = 6 }
            $gg = if ($r.BYDAY) { $r.BYDAY.Split(',') | ForEach-Object { $sigle[$_] } } else { @([int]$ini.DayOfWeek) }
            $sett = [math]::Floor(($giorno.AddDays(-[int]$giorno.DayOfWeek) - $ini.Date.AddDays(-[int]$ini.DayOfWeek)).Days / 7)
            $ok = ($gg -contains [int]$giorno.DayOfWeek) -and (($sett % $int) -eq 0)
        }
        "MONTHLY" { $ok = ($giorno.Day -eq $ini.Day) -and (((($giorno.Year - $ini.Year) * 12 + $giorno.Month - $ini.Month) % $int) -eq 0) }
        "YEARLY"  { $ok = ($giorno.Day -eq $ini.Day -and $giorno.Month -eq $ini.Month) }
    }
    if ($ok) { return $giorno.Add($ini.TimeOfDay) } else { return $null }
}

$agendaHtml = "<p class='piccolo'>Calendario non collegato: incolla il link iCal in 1-IMPOSTAZIONI.txt (vedi README).</p>"
if ($imp.CALENDARIO) {
    $agendaHtml = "<p class='err'>Non riesco a leggere il calendario (link sbagliato o niente internet).</p>"
    try {
        # letto come UTF-8 (accenti corretti anche se il server non dichiara la codifica)
        $resp = Invoke-WebRequest -Uri $imp.CALENDARIO -UseBasicParsing -TimeoutSec 20
        $ics = [Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray())
        $eventi = @(Leggi-Ics $ics | Where-Object { $_.Stato -ne "CANCELLED" })
        $agendaHtml = ""
        foreach ($g in @($oggi, $oggi.AddDays(1))) {
            $titoloG = if ($g -eq $oggi) { "Oggi" } else { "Domani" }
            $lista = foreach ($ev in $eventi) { $q = Capita $ev $g; if ($q) { [pscustomobject]@{ Ora = $q; Ev = $ev } } }
            $agendaHtml += "<h3>$titoloG</h3>"
            if (-not $lista) { $agendaHtml += "<p class='piccolo'>Niente in programma</p>"; continue }
            $agendaHtml += "<ul>"
            foreach ($x in ($lista | Sort-Object { $_.Ev.TuttoIlGiorno -eq $false }, Ora)) {
                $ora = if ($x.Ev.TuttoIlGiorno) { "tutto il giorno" } else { $x.Ora.ToString("HH:mm") }
                $luogo = if ($x.Ev.Luogo) { " <span class='piccolo'>&middot; $(H $x.Ev.Luogo)</span>" } else { "" }
                $agendaHtml += "<li><b>$ora</b> $(H $x.Ev.Titolo)$luogo</li>"
            }
            $agendaHtml += "</ul>"
        }
    } catch {}
}

# ======================= NOTIZIE (RSS) =======================
$newsHtml = "<p class='err'>Notizie non disponibili</p>"
try {
    $resp = Invoke-WebRequest -Uri $imp.NOTIZIE -UseBasicParsing -TimeoutSec 15
    [xml]$rss = [Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray()).TrimStart([char]0xFEFF)
    $items = @($rss.rss.channel.item | Select-Object -First ([int]$imp.QUANTE_NOTIZIE))
    if ($items.Count) {
        $newsHtml = "<ul>" + (($items | ForEach-Object { "<li><a href='$(H $_.link)' target='_blank'>$(H $_.title)</a></li>" }) -join "") + "</ul>"
    }
} catch {}

# ======================= PAGINA =======================
$ora = (Get-Date).Hour
$saluto = if ($ora -lt 13) { "Buongiorno" } elseif ($ora -lt 18) { "Buon pomeriggio" } else { "Buonasera" }
if ($imp.NOME) { $saluto += ", $($imp.NOME)" }
$html = @"
<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><title>$saluto</title>
<style>
body{font-family:Segoe UI,Arial,sans-serif;margin:0;background:#f3f5f8;color:#1d2330}
header{padding:28px 40px 8px}h1{margin:0;font-size:32px}.data{color:#5b6475;font-size:18px;text-transform:capitalize}
main{display:grid;grid-template-columns:repeat(auto-fit,minmax(320px,1fr));gap:20px;padding:20px 40px 40px}
section{background:#fff;border-radius:12px;padding:18px 22px;box-shadow:0 1px 3px rgba(0,0,0,.08)}
h2{margin:0 0 10px;font-size:18px;color:#3a4256}h3{margin:12px 0 4px;font-size:15px}
.big{font-size:42px;font-weight:600;margin-right:8px}.ora{font-size:18px;margin-bottom:10px}
table{border-collapse:collapse;width:100%;font-size:14px}td{padding:5px 4px;border-top:1px solid #eee}
ul{padding-left:18px;margin:4px 0}li{margin:5px 0;font-size:14px}a{color:#1d4ed8;text-decoration:none}a:hover{text-decoration:underline}
.piccolo{color:#7a8294;font-size:13px}.err{color:#b42318}
</style></head><body>
<header><h1>$(H $saluto)</h1><div class="data">$(DataIt (Get-Date)) $(Get-Date -Format yyyy)</div></header>
<main>
<section><h2>Meteo</h2>$meteoHtml</section>
<section><h2>Appuntamenti</h2>$agendaHtml</section>
<section><h2>Notizie</h2>$newsHtml</section>
</main></body></html>
"@
$file = Join-Path $PSScriptRoot "buongiorno.html"
[IO.File]::WriteAllText($file, $html, (New-Object Text.UTF8Encoding $true))
Start-Process $file
