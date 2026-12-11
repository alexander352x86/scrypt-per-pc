# Info UCM: modello, nome e firmware dei centralini

## Cosa fa

Per ogni centralino Grandstream UCM della lista legge **modello, nome e versione del firmware**. Usa la stessa richiesta che fa la pagina di login, quindi **non serve la password** e non modifica niente. E' il primo script da usare: ti dice cosa c'e' in rete e cosa va aggiornato.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla **stessa rete** dei centralini (o in VPN).
- Gli indirizzi IP dei centralini.
- La pagina web del centralino deve rispondere su `https://IP:8089` (la porta standard dei Grandstream UCM).

## Come si usa, passo per passo

1. Scarica la cartella `01-info-ucm`.
2. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP dei centralini, uno per riga. Salva.
3. Doppio clic su **`2-AVVIA.bat`**.
4. Aspetta: per ogni centralino vedi modello, firmware e nome (in verde) oppure "non raggiungibile" (in rosso).

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Cosa trovi dopo

Un file `info_ucm_AAAAMMGG_HHMMSS.csv` nella cartella.
