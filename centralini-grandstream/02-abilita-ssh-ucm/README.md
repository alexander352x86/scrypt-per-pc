# Abilita SSH sui centralini UCM

## Cosa fa

Entra nella pagina web di ogni centralino (porta 8089) e attiva l'accesso **SSH** (System Settings → Security Settings → SSH Access). Serve per lo script `04-status-ucm`. Puo' anche spegnerlo su tutti.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla **stessa rete** dei centralini (o in VPN).
- Gli indirizzi IP dei centralini.
- La pagina web del centralino deve rispondere su `https://IP:8089` (la porta standard dei Grandstream UCM).
- Utente e password di amministratore dei centralini (lo script te li chiede all'avvio, non li salva da nessuna parte).

## Come si usa, passo per passo

1. Scarica la cartella `02-abilita-ssh-ucm`.
2. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP dei centralini. **La prima volta mettine uno solo** per provare.
3. Doppio clic su **`2-AVVIA.bat`**.
4. Scrivi utente (Invio = `admin`) e password.
5. Controlla il risultato. Se va bene, aggiungi gli altri IP e rilancia.

**Per spegnere l'SSH su tutti:** apri un prompt nella cartella e scrivi `2-AVVIA.bat -Disattiva`.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

Se la password e' sbagliata sul **primo** apparato, lo script si ferma subito: cosi' non fa scattare il captcha o il blocco su tutti gli altri. Rilancia e riscrivi la password.

## Cosa trovi dopo

Un file `risultati_ucm_*.csv`. Se il login riesce ma l'attivazione no, trovi anche `diagnostica_login.txt` (senza password) per capire il problema.
