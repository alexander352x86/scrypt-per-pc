# Interni offline: quali telefoni non sono registrati

## Cosa fa

Per ogni centralino legge l'elenco degli **interni** (telefoni fissi e cordless) e dice quali in questo momento **non sono registrati**. Lancialo la mattina: in un minuto sai quali negozi hanno telefoni morti, prima che ti chiamino loro.

Non modifica niente.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla **stessa rete** dei centralini (o in VPN).
- Gli indirizzi IP dei centralini Grandstream UCM.
- Utente e password di amministratore (chiesti all'avvio, non salvati da nessuna parte).

## Come si usa, passo per passo

1. Scarica la cartella `10-interni-offline-ucm`.
2. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP dei centralini. Salva.
3. Doppio clic su **`2-AVVIA.bat`**.
4. Scrivi utente (Invio = `admin`) e password.
5. Leggi la tabella: in **verde** i negozi con tutti i telefoni a posto, in **giallo** quelli con interni offline (con l'elenco).

**Interni senza telefono** (es. gruppi, interni virtuali) che risultano sempre offline? Escludili:
`2-AVVIA.bat -Ignora 6000,6001`

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

Se la password e' sbagliata sul **primo** centralino, lo script si ferma subito: cosi' non fa scattare il captcha o il blocco su tutti gli altri.

## Cosa trovi dopo

Due file per Excel nella cartella:
- `interni_riepilogo_*.csv`: una riga per negozio (interni totali, offline, quali);
- `interni_tutti_*.csv`: tutti gli interni con stato e indirizzo IP del telefono registrato.
