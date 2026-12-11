# Backup della configurazione dei centralini UCM

## Cosa fa

Per ogni centralino della lista crea un **backup della configurazione** (configurazione + IM, senza registrazioni e voicemail) sul centralino e lo **scarica sul PC**, in una cartella con la data. Se un centralino si rompe o va resettato, ripristini il backup da Manutenzione → Backup in pochi minuti.

Non riavvia niente e non tocca i telefoni.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla **stessa rete** dei centralini (o in VPN).
- Gli indirizzi IP dei centralini Grandstream UCM.
- Utente e password di amministratore (chiesti all'avvio, non salvati da nessuna parte).

## Come si usa, passo per passo

1. Scarica la cartella `09-backup-ucm`.
2. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP dei centralini. **La prima volta mettine uno solo.**
3. Doppio clic su **`2-AVVIA.bat`**.
4. Scrivi utente (Invio = `admin`) e password.
5. Aspetta: ogni centralino ci mette circa un minuto.
6. Apri la cartella `backup\<data>`: c'e' un file per centralino e il riepilogo `risultati_backup.csv`.

Consiglio: lancialo una volta al mese e prima di ogni aggiornamento firmware.

**Opzioni:** `2-AVVIA.bat -Cartella D:\BackupCentralini` per salvare su un altro disco.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

Lo script imposta il backup su **locale** nella pagina Backup del centralino (come fa `05-aggiorna-firmware-ucm`). Se usavi un backup programmato su un server esterno, ricontrolla quelle impostazioni. Se la password e' sbagliata sul **primo** centralino, lo script si ferma subito: cosi' non fa scattare il captcha o il blocco su tutti gli altri.

## Cosa trovi dopo

Nella cartella `backup\AAAA-MM-GG_HHMM`: un file `.tgz` (o `.tar` sui firmware vecchi) per ogni centralino, con IP e nome nel nome del file, e `risultati_backup.csv`.

Se la riga dice *"Backup creato SUL CENTRALINO ma non scaricato"*, il backup c'e' sul centralino: scaricalo a mano da Manutenzione → Backup.
