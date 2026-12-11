# Aggiorna le basi DECT passando dal centralino

## Cosa fa

Aggiorna il firmware delle basi **DP750 / DP752 / DP755** usando il centralino come server (Zero Config), 4 negozi alla volta:

1. carica il firmware sul centralino (se non c'e' gia');
2. dice al centralino quale versione installare;
3. entra nella base, la punta al centralino e avvia l'aggiornamento;
4. controlla ogni 30 secondi fino a 30 minuti che la base abbia la nuova versione.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla **stessa rete** dei centralini (o in VPN).
- Gli indirizzi IP dei centralini.
- La pagina web del centralino deve rispondere su `https://IP:8089` (la porta standard dei Grandstream UCM).
- Utente e password dei centralini **e** delle basi (chiesti all'avvio).
- I firmware dal [sito Grandstream](https://www.grandstream.com/support/firmware):
  - **DP750 / DP752**: pacchetto `Release_DP75x_<versione>` → file `dp75xfw.bin`
  - **DP755**: pacchetto `Release_DP755_<versione>` → file `dp755fw.bin`

## Come si usa, passo per passo

1. Lancia prima `07-info-basi-dect` per sapere modello e firmware delle basi.
2. Scarica la cartella `08-aggiorna-basi-dect`.
3. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP dei **centralini** dei negozi da aggiornare. **La prima volta mettine uno solo.**
4. **Passo 2:** scarica i firmware e mettili in questa cartella (leggi `2-METTI-QUI-IL-FIRMWARE.txt`).
5. Se le versioni non sono DP750 `1.0.21.33` e DP755 `1.0.3.27`, lancia da prompt:
   `3-AVVIA.bat -VersioneDP750 1.0.xx.yy -VersioneDP755 1.0.x.yy`.
   Altrimenti doppio clic su **`3-AVVIA.bat`**.
6. Scrivi **SI**, poi utente e password di centralini e basi.
7. Aspetta: lo script controlla ogni base fino a 30 minuti.
8. Alla fine rilancia `07-info-basi-dect` per controllare.

**Opzioni:** `-InParallelo 4` (negozi insieme), `-AttesaMaxMin 30` (minuti di attesa massima per base).

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

**Le basi si riavviano: i cordless restano muti per qualche minuto.** Lancialo fuori orario. Se la password e' sbagliata sul **primo** apparato, lo script si ferma subito: cosi' non fa scattare il captcha o il blocco su tutti gli altri. Rilancia e riscrivi la password.

## Cosa trovi dopo

Un file `risultati_basi_*.csv` e una cartella `log_basi` con un file per centralino.
