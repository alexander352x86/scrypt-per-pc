# Controllo IP (ping, HTTP, HTTPS)

## Cosa fa

Prende una lista di indirizzi IP e per ognuno controlla se risponde al **ping**, alla pagina web **HTTP** e alla pagina web **HTTPS**. Controlla 30 indirizzi alla volta, quindi anche liste lunghe finiscono in poco tempo. Utile per vedere al volo quali apparati (stampanti, UPS, centralini, telecamere...) sono accesi e raggiungibili.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla stessa rete degli apparati.
- La lista degli indirizzi IP.

## Come si usa, passo per passo

1. Scarica la cartella `controllo-ip` sul PC.
2. Apri **`1-INDIRIZZI-IP.txt`** con il Blocco note e scrivi gli IP, uno per riga. Puoi anche incollare righe da Excel.
3. Salva e chiudi il file.
4. Fai doppio clic su **`2-AVVIA.bat`**.
5. Aspetta la fine: vedi una tabella colorata (verde = risponde, giallo = risponde al ping ma non al web, rosso = non risponde).
6. Premi un tasto per chiudere.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

**Opzioni** (per chi usa PowerShell): `controlla_ip.ps1 -TimeoutSec 10 -Paralleli 50`

## Cosa trovi dopo

Un file `risultato_AAAAMMGG_HHMM.csv` nella stessa cartella, che si apre con Excel.
