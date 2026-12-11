# Info dispositivi collegati ai centralini

## Cosa fa

Per ogni centralino legge la lista **Zero Config**: basi DECT DP750/DP755, telefoni GRP, citofoni GDS, GXV... Per ognuno: modello, IP, MAC, firmware, interno e se e' online. Non modifica niente.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla **stessa rete** dei centralini (o in VPN).
- Gli indirizzi IP dei centralini.
- La pagina web del centralino deve rispondere su `https://IP:8089` (la porta standard dei Grandstream UCM).
- Utente e password di amministratore dei centralini (lo script te li chiede all'avvio, non li salva da nessuna parte).

## Come si usa, passo per passo

1. Scarica la cartella `06-info-dispositivi-ucm`.
2. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP dei centralini. Salva.
3. Doppio clic su **`2-AVVIA.bat`**.
4. Scrivi utente (Invio = `admin`) e password.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

Se la password e' sbagliata sul **primo** apparato, lo script si ferma subito: cosi' non fa scattare il captcha o il blocco su tutti gli altri. Rilancia e riscrivi la password.

## Cosa trovi dopo

Un file `dispositivi_ucm_*.csv` nella cartella, una riga per dispositivo.
