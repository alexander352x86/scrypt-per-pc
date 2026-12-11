# Aggiorna il firmware dei centralini UCM

## Cosa fa

Aggiorna in automatico il firmware di piu' centralini Grandstream UCM, 3 alla volta. Per ogni centralino:

1. controlla la versione (se e' gia' aggiornato lo salta);
2. fa il login;
3. fa un **backup** sul centralino (configurazione + messaggi);
4. carica il file del firmware;
5. aspetta l'installazione e **riavvia**;
6. dopo il riavvio controlla che la versione sia quella nuova.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla **stessa rete** dei centralini (o in VPN).
- Gli indirizzi IP dei centralini.
- La pagina web del centralino deve rispondere su `https://IP:8089` (la porta standard dei Grandstream UCM).
- Utente e password di amministratore dei centralini (lo script te li chiede all'avvio, non li salva da nessuna parte).
- Il file del firmware (`.bin`) scaricato dal [sito Grandstream](https://www.grandstream.com/support/firmware):
  - **UCM6301 / UCM6302**: pacchetto `Release_UCM6301_6302_<versione>` → file `ucm6301_ucm6302fw.bin`
  - **UCM6300A / UCM6302A**: pacchetto `Release_UCM6300A_6302A_<versione>` → file `ucm6300A_ucm6302Afw.bin`

## Come si usa, passo per passo

1. Scarica la cartella `05-aggiorna-firmware-ucm`.
2. Lancia prima `01-info-ucm` per sapere modello e firmware di ogni centralino.
3. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP dei centralini da aggiornare. **La prima volta mettine uno solo.**
4. **Passo 2:** scarica il firmware e mettilo in questa cartella (leggi `2-METTI-QUI-IL-FIRMWARE.txt`).
5. Se la versione non e' `1.0.33.42`, apri un prompt nella cartella e lancia `3-AVVIA.bat -Versione 1.0.xx.yy` con la tua versione.
   Altrimenti fai doppio clic su **`3-AVVIA.bat`**.
6. Scrivi **SI** per confermare, poi utente (Invio = `admin`) e password.
7. Aspetta: ogni centralino ci mette da 5 a 30 minuti, dipende dal modello e dal firmware di partenza. Segui l'avanzamento a schermo.
8. Alla fine rilancia `01-info-ucm` per controllare.

**Opzioni:**
- `-InParallelo 5`: quanti centralini aggiornare insieme (di default 3).
- `-Online`: il centralino scarica il firmware da solo dal server Grandstream (non serve il `.bin`).
- `-SenzaRiavvio`: carica e installa ma non riavvia.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

**Ogni centralino si riavvia: per qualche minuto i telefoni non funzionano.** Lancialo fuori orario. Se la password e' sbagliata sul **primo** apparato, lo script si ferma subito: cosi' non fa scattare il captcha o il blocco su tutti gli altri. Rilancia e riscrivi la password.

## Cosa trovi dopo

Un file `risultati_aggiornamento_*.csv` (IP, versione prima, versione dopo, esito) e una cartella `log` con un file per centralino.
