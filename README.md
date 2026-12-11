# scrypt-per-pc

Raccolta di script **Windows (PowerShell e batch)** che uso per lavoro: assistenza sui PC e gestione di molti centralini telefonici Grandstream in rete. Tutto in italiano, con una guida passo passo per ogni script.

## Cosa c'e'

### [windows/](windows) — PC Windows

| Cartella | Cosa fa |
|---|---|
| [controllo-ip](windows/controllo-ip) | Controlla se una lista di IP risponde a ping, HTTP e HTTPS |
| [controllo-seriali-pc](windows/controllo-seriali-pc) | Legge numero di serie, marca e modello dei PC (anche in rete) |
| [ripara-ricerca-windows](windows/ripara-ricerca-windows) | Sistema la ricerca del menu Start che gira a vuoto |
| [pulizia-compute-stick](windows/pulizia-compute-stick) | Alleggerisce PC lenti / Intel Compute Stick |
| [tasto-blocco](windows/tasto-blocco) | Win+L spegne lo schermo invece di bloccare il PC |
| [inventario-pc](windows/inventario-pc) | Inventario completo dei PC: seriale, RAM, dischi, Windows, aggiornamenti, IP |
| [controllo-stampanti-ups](windows/controllo-stampanti-ups) | Toner delle stampanti e batteria degli UPS via SNMP |
| [diagnosi-pc-cliente](windows/diagnosi-pc-cliente) | Report di diagnosi: dischi, batteria, driver, schermate blu, antivirus |
| [riordina-download](windows/riordina-download) | Riordina la cartella Download per tipo e manda i doppioni nel Cestino (annullabile) |

### [centralini-grandstream/](centralini-grandstream) — Centralini UCM e basi DECT

Info, SSH, stato, **backup**, **interni offline**, cambio password delle basi e **aggiornamento firmware in massa** di centralini Grandstream UCM63xx e basi DECT DP75x. Vedi il [README della cartella](centralini-grandstream).

### [tv/](tv) — TV e chiavette

| Cartella | Cosa fa |
|---|---|
| [debloat-tv-adb](tv/debloat-tv-adb) | Disattiva le app inutili su Google TV / Android TV via ADB (reversibile) |

### [casa/](casa) — Casa

| Cartella | Cosa fa |
|---|---|
| [dispositivi-rete](casa/dispositivi-rete) | Chi e' connesso alla rete, con avviso quando entra un dispositivo sconosciuto |
| [buongiorno](casa/buongiorno) | All'accensione: meteo, appuntamenti del calendario e notizie |

### [pc/](pc) — Il tuo portatile

| Cartella | Cosa fa |
|---|---|
| [modalita-gioco-lavoro](pc/modalita-gioco-lavoro) | Un clic per massime prestazioni (gioco) o per tornare normale (lavoro) |
| [salute-portatile](pc/salute-portatile) | Batteria, disco e temperature con storico: ti avvisa se qualcosa peggiora |

### [foto/](foto) — Foto

| Cartella | Cosa fa |
|---|---|
| [ordina-foto](foto/ordina-foto) | Foto e video in archivio per anno/mese, rinominati con la data dello scatto, senza doppioni |

### [negozio/](negozio) — Laboratorio riparazioni

| Cartella | Cosa fa |
|---|---|
| [gestione-riparazioni](negozio/gestione-riparazioni) | Accettazione con ricevuta ed etichetta QR + registro con avviso al cliente su WhatsApp |

## Come si usa (vale per tutti)

1. Scarica il repository: pulsante verde **Code → Download ZIP**, poi estrai lo zip.
2. Entra nella cartella dello script che ti serve e **leggi il suo `README.md`**.
3. Segui i file **in ordine di numero**:
   - **`1-INDIRIZZI-IP.txt`** → aprilo con il Blocco note e scrivi i tuoi indirizzi IP (uno per riga). Gli IP gia' scritti sono solo esempi e sono commentati con `#`.
   - **`2-...bat`**, **`3-...bat`** → doppio clic, nell'ordine.
4. Se Windows mostra "Windows ha protetto il PC": **Ulteriori informazioni → Esegui comunque**.

## Requisiti

- Windows 10 o 11 con PowerShell 5.1 (gia' incluso in Windows).
- Per alcuni script: account amministratore (lo dice il README).

## Attenzione

Questi script cambiano impostazioni di Windows o di apparati di rete. **Provali prima su un solo PC o un solo apparato.** Li uso tutti i giorni, ma li usi a tuo rischio: vedi la [licenza](LICENSE).

I firmware Grandstream non sono inclusi: si scaricano dal sito ufficiale.
