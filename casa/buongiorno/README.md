# Buongiorno

## Cosa fa

All'accensione del PC apre una pagina con:

- il **meteo** di oggi e dei prossimi 3 giorni della tua citta';
- i tuoi **appuntamenti di oggi e domani** dal calendario Google (o Outlook.com, iCloud);
- le **ultime notizie** (ANSA o il giornale che preferisci).

## Cosa ti serve

- Windows 10 o 11 con internet.
- Per gli appuntamenti: il link iCal segreto del tuo calendario (vedi sotto).

## Come si usa, passo per passo

1. Apri **`1-IMPOSTAZIONI.txt`** e scrivi la tua citta' (e il tuo nome, se vuoi).
2. **Appuntamenti da Google Calendar** (facoltativo): apri calendar.google.com dal PC → ingranaggio **Impostazioni** → a sinistra clicca il tuo calendario →
   scorri fino a **"Indirizzo segreto in formato iCal"** → copia il link e incollalo dopo `CALENDARIO =`.
   Quel link e' come una password: chi ce l'ha vede il tuo calendario. Non condividerlo.
3. Doppio clic su **`2-PROVA.bat`**: si apre la pagina. Controlla che sia tutto giusto.
4. Doppio clic su **`3-INSTALLA.bat`**: da adesso si apre da sola a ogni accensione.

**Per toglierlo dall'avvio:** `ANNULLA.bat`.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

Gli eventi ripetuti del calendario (ogni giorno, settimana, mese, anno) vengono mostrati; le singole eccezioni di una ripetizione (un giorno spostato) potrebbero non esserlo.

## Cosa trovi dopo

La pagina `buongiorno.html` nella cartella, rifatta a ogni accensione.
