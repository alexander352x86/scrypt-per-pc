# =====================================================================
#  DEBLOAT TV (Google TV / Android TV) VIA ADB
#  Disattiva le app preinstallate che non usi su TV Google TV / Android TV
#  (TCL, Xiaomi Mi TV Stick, Chromecast, Philips, Sony...). Si puo' sempre annullare.
#
#  PRIMA DI INIZIARE: leggi il file README.md in questa cartella.
#  COME SI USA:       1-INDIRIZZO-TV.txt (IP della TV), 2-APP-DA-DISATTIVARE.txt (lista),
#                     poi doppio clic su 3-AVVIA.bat
# =====================================================================
#
# Cosa fa:
#   1. si collega alla TV con ADB in rete (la prima volta sulla TV compare "Consentire debug USB?": Consenti)
#   2. confronta la lista 2-APP-DA-DISATTIVARE.txt con le app che ci sono davvero sulla TV
#   3. ti mostra cosa disattivera' e aspetta che scrivi SI
#   4. per ogni app: "pm disable-user --user 0"  (DISATTIVA, non disinstalla: si riattiva quando vuoi)
#   5. salva l'elenco di cosa ha disattivato in "disattivate_<data>.txt"
#
# Altri modi di lanciarlo (dal prompt nella cartella):
#   3-AVVIA.bat -Elenco      -> salva in app_sulla_tv.txt tutte le app della TV (per scegliere cosa disattivare)
#   3-AVVIA.bat -Ripristina  -> riattiva tutte le app dell'ultimo file disattivate_*.txt
#
# NON tocca mai le app installate da te dal Play Store: disattiva solo quelle scritte nella lista.

param(
    [switch]$Elenco,
    [switch]$Ripristina,
    [string]$FileIP = (Join-Path $PSScriptRoot "1-INDIRIZZO-TV.txt"),
    [string]$FileApp = (Join-Path $PSScriptRoot "2-APP-DA-DISATTIVARE.txt")
)

# --- adb.exe: nella cartella dello script (o sottocartella platform-tools) oppure installato nel PC ---
$adb = Get-ChildItem -Path $PSScriptRoot -Filter "adb.exe" -File -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
if (-not $adb) { $c = Get-Command adb.exe -ErrorAction SilentlyContinue; if ($c) { $adb = $c.Source } }
if (-not $adb) {
    Write-Host "Non trovo adb.exe." -ForegroundColor Red
    Write-Host "Scarica 'SDK Platform-Tools per Windows' da https://developer.android.com/tools/releases/platform-tools"
    Write-Host "ed estrai la cartella platform-tools qui dentro, poi rilancia."
    exit 1
}

# --- IP della TV ---
$ip = $null
if (Test-Path $FileIP) {
    $ip = Get-Content $FileIP | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith("#") } | Select-Object -First 1
}
if (-not $ip) { $ip = Read-Host "IP della TV (lo trovi in Impostazioni > Rete e Internet sulla TV)" }
if ($ip -notmatch ':\d+$') { $ip = "${ip}:5555" }

function Adb([string[]]$a) { & $adb @a 2>&1 | ForEach-Object { "$_" } }

Write-Host "Mi collego a $ip ..." -ForegroundColor Cyan
Adb @("disconnect", $ip) | Out-Null
$c = (Adb @("connect", $ip)) -join " "
if ($c -notmatch "connected") {
    Write-Host "Collegamento non riuscito: $c" -ForegroundColor Red
    Write-Host "Controlla: TV accesa, stesso Wi-Fi/rete, Opzioni sviluppatore > Debug USB (o Debug di rete) attivo."
    exit 1
}
# aspetta che sulla TV venga premuto "Consenti"
for ($i = 0; $i -lt 30; $i++) {
    $st = (Adb @("-s", $ip, "get-state")) -join " "
    if ($st -match "^device") { break }
    if ($i -eq 0) { Write-Host "Guarda la TV: se chiede 'Consentire il debug?' scegli SEMPRE CONSENTI da questo computer." -ForegroundColor Yellow }
    Start-Sleep -Seconds 2
}
if (((Adb @("-s", $ip, "get-state")) -join " ") -notmatch "^device") { Write-Host "La TV non ha autorizzato il collegamento." -ForegroundColor Red; exit 1 }
$modello = (Adb @("-s", $ip, "shell", "getprop", "ro.product.model")) -join ""
Write-Host "Collegato: $modello" -ForegroundColor Green

# tutte le app presenti per l'utente 0
$tutte = @(Adb @("-s", $ip, "shell", "pm", "list", "packages") | Where-Object { $_ -like "package:*" } | ForEach-Object { $_.Substring(8).Trim() })
$disattive = @(Adb @("-s", $ip, "shell", "pm", "list", "packages", "-d") | Where-Object { $_ -like "package:*" } | ForEach-Object { $_.Substring(8).Trim() })

# ---------------- modalita' ELENCO ----------------
if ($Elenco) {
    $mie = @(Adb @("-s", $ip, "shell", "pm", "list", "packages", "-3") | Where-Object { $_ -like "package:*" } | ForEach-Object { $_.Substring(8).Trim() })
    $f = Join-Path $PSScriptRoot "app_sulla_tv.txt"
    $out = @("# App sulla TV $modello - $(Get-Date -Format 'dd/MM/yyyy HH:mm')",
             "# [scaricata] = non di sistema (installata da te o dal produttore)   [disattivata] = gia' spenta", "")
    foreach ($p in ($tutte | Sort-Object)) {
        $tag = @(); if ($mie -contains $p) { $tag += "[scaricata]" }; if ($disattive -contains $p) { $tag += "[disattivata]" }
        $out += ("{0}  {1}" -f $p, ($tag -join " ")).Trim()
    }
    $out | Out-File $f -Encoding utf8
    Write-Host "Elenco di $($tutte.Count) app salvato in: $f" -ForegroundColor Cyan
    Write-Host "Copia nella lista 2-APP-DA-DISATTIVARE.txt i nomi delle app che vuoi spegnere."
    exit 0
}

# ---------------- modalita' RIPRISTINA ----------------
if ($Ripristina) {
    $ultimo = Get-ChildItem -Path $PSScriptRoot -Filter "disattivate_*.txt" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $ultimo) { Write-Host "Non trovo nessun file disattivate_*.txt da ripristinare." -ForegroundColor Red; exit 1 }
    $pk = @(Get-Content $ultimo.FullName | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith("#") })
    Write-Host "Riattivo $($pk.Count) app da $($ultimo.Name)" -ForegroundColor Cyan
    foreach ($p in $pk) {
        $r = (Adb @("-s", $ip, "shell", "pm", "enable", $p)) -join " "
        Write-Host ("  {0,-55} {1}" -f $p, $r) -ForegroundColor $(if ($r -match "enabled") { "Green" } else { "Yellow" })
    }
    Write-Host "Fatto. Riavvia la TV." -ForegroundColor Cyan
    exit 0
}

# ---------------- modalita' normale: DISATTIVA ----------------
if (-not (Test-Path $FileApp)) { Write-Host "Non trovo $FileApp" -ForegroundColor Red; exit 1 }
$lista = @(Get-Content $FileApp | ForEach-Object { ($_ -split '#')[0].Trim() } | Where-Object { $_ })
$daFare = @($lista | Where-Object { $tutte -contains $_ -and $disattive -notcontains $_ })
$assenti = @($lista | Where-Object { $tutte -notcontains $_ })
$gia = @($lista | Where-Object { $disattive -contains $_ })

Write-Host ""
Write-Host "Nella lista: $($lista.Count)   sulla TV da disattivare: $($daFare.Count)   gia' disattivate: $($gia.Count)   non presenti: $($assenti.Count)" -ForegroundColor Cyan
if ($daFare.Count -eq 0) { Write-Host "Niente da fare."; exit 0 }
$daFare | ForEach-Object { Write-Host "  - $_" }
Write-Host ""
Write-Host "Scrivi SI per disattivarle (si possono riattivare con -Ripristina): " -NoNewline
if ((Read-Host) -ne "SI") { Write-Host "Annullato."; exit 0 }

$log = Join-Path $PSScriptRoot ("disattivate_" + (Get-Date -Format "yyyyMMdd_HHmm") + ".txt")
"# App disattivate sulla TV $modello ($ip) il $(Get-Date -Format 'dd/MM/yyyy HH:mm')" | Out-File $log -Encoding utf8
foreach ($p in $daFare) {
    $r = (Adb @("-s", $ip, "shell", "pm", "disable-user", "--user", "0", $p)) -join " "
    $ok = $r -match "disabled"
    Write-Host ("  {0,-55} {1}" -f $p, $(if ($ok) { "disattivata" } else { $r })) -ForegroundColor $(if ($ok) { "Green" } else { "Yellow" })
    if ($ok) { $p | Out-File $log -Append -Encoding utf8 }
}
Write-Host ""
Write-Host "Fatto. Elenco salvato in $log (serve per -Ripristina). Riavvia la TV." -ForegroundColor Cyan
