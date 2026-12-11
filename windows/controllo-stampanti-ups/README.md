# Controllo stampanti e UPS (SNMP)

## Cosa fa

Per ogni indirizzo legge via **SNMP** e riconosce da solo cos'e':

- **Stampante**: modello, stato, contatore pagine, **livello di ogni toner** e consumabile (giallo sotto il 15%).
- **UPS** (standard e APC): carica %, minuti di autonomia, se sta andando **a batteria**, se la **batteria e' da sostituire**.

Il `controllo-ip` dice solo se un apparato risponde; questo dice **come sta**. Non modifica niente.

## Cosa ti serve

- Windows 10 o 11 (usa il componente SNMP gia' presente in Windows, non serve installare niente).
- Su stampanti e UPS deve essere attivo **SNMP v1/v2c** in lettura. Di solito lo e', con community `public`.

## Come si usa, passo per passo

1. Scarica la cartella `controllo-stampanti-ups`.
2. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP di stampanti e UPS. Salva.
3. Doppio clic su **`2-AVVIA.bat`**.
4. Leggi la tabella: verde = tutto ok, giallo = c'e' un avviso (toner basso, batteria...), rosso = non risponde.

**Opzioni:**
- `2-AVVIA.bat -Community altra` se la community SNMP non e' `public`.
- `2-AVVIA.bat -SogliaToner 20` per essere avvisato prima (di default sotto il 15%).

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Cosa trovi dopo

Un file `stampanti_ups_*.csv` con tipo, modello, stato, dettagli e avvisi di ogni apparato.
