# Debloat TV (Google TV / Android TV) via ADB

## Cosa fa

Disattiva le **app preinstallate** che non usi su TV e chiavette **Google TV / Android TV** (TCL, Xiaomi Mi TV Stick, Chromecast, Philips, Sony...). La TV diventa piu' leggera e veloce.

Le app vengono **disattivate, non cancellate**: con un comando tornano come prima. Lo script tocca **solo** le app scritte nella lista, mai quelle installate da te.

## Cosa ti serve

- Un PC Windows sulla **stessa rete** della TV.
- **ADB** di Google: scarica *SDK Platform-Tools for Windows* da https://developer.android.com/tools/releases/platform-tools ed estrai la cartella `platform-tools` dentro questa cartella.
- Sulla TV le **Opzioni sviluppatore** attive (vedi passo 1).

## Come si usa, passo per passo

1. **Sulla TV** attiva le opzioni sviluppatore: Impostazioni → Sistema → Info → clicca **7 volte** su *Build del sistema operativo Android TV*.
   Poi Impostazioni → Sistema → Opzioni sviluppatore → attiva **Debug USB** (su alcune TV si chiama *Debug ADB* o *Debug di rete*).
2. Scarica la cartella `debloat-tv-adb` e metti dentro `platform-tools` (vedi sopra).
3. Apri **`1-INDIRIZZO-TV.txt`** e scrivi l'IP della TV.
4. Apri **`2-APP-DA-DISATTIVARE.txt`**: le consigliate sono gia' attive, le altre hanno `#` davanti. Togli il `#` a quelle che vuoi spegnere.
5. Doppio clic su **`3-AVVIA.bat`**.
6. **Guarda la TV**: alla domanda *"Consentire il debug?"* spunta *Consenti sempre* e premi **OK**.
7. Lo script mostra cosa disattivera': scrivi **SI**.
8. Riavvia la TV.

**Vedere tutte le app della TV:** `3-AVVIA.bat -Elenco` → crea `app_sulla_tv.txt` (segna quali sono scaricate e quali gia' spente).

**Tornare come prima:** `3-AVVIA.bat -Ripristina` → riattiva tutte le app dell'ultimo giro.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

Disattivare app di sistema sbagliate puo' bloccare la schermata Home o il telecomando vocale. Usa solo i nomi che conosci; se qualcosa non va, `3-AVVIA.bat -Ripristina`. Dopo un ripristino di fabbrica della TV tutto torna come nuovo.

## Cosa trovi dopo

Un file `disattivate_AAAAMMGG_HHMM.txt` con le app spente: serve per `-Ripristina`, non cancellarlo.
