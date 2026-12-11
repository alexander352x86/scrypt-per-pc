# Info basi DECT e cordless

## Cosa fa

Per ogni centralino della lista:

1. entra nel centralino e cerca le **basi DECT** in Zero Config (DP750/DP752/DP755). Se non ne trova, prova l'indirizzo della rete del centralino che finisce con **.229** (si cambia con `-FinaleBase`);
2. entra in ogni base e legge modello, firmware della base, firmware DECT e, per i 10 posti cordless: registrato si/no, nome, IPUI, firmware, in copertura.

Non modifica niente.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla **stessa rete** dei centralini (o in VPN).
- Gli indirizzi IP dei centralini.
- La pagina web del centralino deve rispondere su `https://IP:8089` (la porta standard dei Grandstream UCM).
- Utente e password dei centralini **e** delle basi (chiesti all'avvio; se sono uguali premi Invio alla seconda).

## Come si usa, passo per passo

1. Scarica la cartella `07-info-basi-dect`.
2. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP dei **centralini** (non delle basi). Salva.
3. Doppio clic su **`2-AVVIA.bat`**.
4. Scrivi utente e password dei centralini (due volte), poi quelli delle basi.
5. Aspetta la fine.

Se le tue basi hanno un altro indirizzo fisso (es. `.50`), lancia `2-AVVIA.bat -FinaleBase 50`.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

Se la password e' sbagliata sul **primo** apparato, lo script si ferma subito: cosi' non fa scattare il captcha o il blocco su tutti gli altri. Rilancia e riscrivi la password. Vale sia per il primo centralino che per la prima base.

## Cosa trovi dopo

Un file `basi_dect_*.csv` nella cartella.
