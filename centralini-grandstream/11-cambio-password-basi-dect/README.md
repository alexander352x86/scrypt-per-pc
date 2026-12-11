# Cambio password admin delle basi DECT

## Cosa fa

Cambia la **password di amministratore** di tante basi cordless Grandstream **DP750 / DP752 / DP755** in una volta.

Le password attuali possono essere **tutte diverse**: le scrivi in una tabella (una riga per base) e lo script le cambia tutte con la password nuova che gli dai. Su ogni base **controlla subito** che la password nuova funzioni.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla stessa rete delle basi.
- IP, utente e password **attuale** di ogni base.
- La password nuova (minimo 8 caratteri).

## Come si usa, passo per passo

1. Scarica la cartella `11-cambio-password-basi-dect`.
2. Apri **`1-TABELLA-PASSWORD.csv`** con Excel e scrivi una riga per ogni base:

   | IP | Utente | PasswordAttuale | PasswordNuova |
   |---|---|---|---|
   | 192.168.1.20 | admin | quella di oggi | *(vuota = quella chiesta all'avvio)* |

   Le righe che iniziano con `#` sono esempi: cancellale o lasciale, vengono saltate. Salva come **CSV**.
3. Doppio clic su **`2-AVVIA.bat`**.
4. Scrivi la password nuova (due volte).
5. Lo script cambia **solo la prima base** e si ferma: entra dal browser con la password nuova per controllare.
6. Se va bene scrivi **SI**: fa tutte le altre.
7. Alla fine scrivi **SI** per **cancellare le password dalla tabella**: non devono restare sul PC in chiaro.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

- Se una base ha la password attuale sbagliata nella tabella viene **saltata** (nessuna modifica) e lo script va avanti.
- Se una base **rifiuta** la password nuova, o dopo il cambio non entra, lo script **si ferma subito**.
- La tabella contiene password in chiaro: tienila solo il tempo necessario, non mandarla per email e non metterla su GitHub.
- Funziona solo sulle basi DECT. I centralini UCM non hanno un comando documentato per cambiare la password admin: cambiala dalla pagina web.

## Cosa trovi dopo

Un file `cambio_password_*.csv` con IP, firmware ed esito di ogni base. **Non contiene nessuna password.**
