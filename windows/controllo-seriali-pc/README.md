# Trova seriali PC

## Cosa fa

Legge **numero di serie, marca, modello**, seriale della scheda madre, versione di Windows e utente collegato. Funziona sul PC dove lo lanci oppure su una lista di PC in rete.

## Cosa ti serve

- Windows 10 o 11.
- Per i PC in rete: essere amministratore su quei PC (account di dominio, oppure stesso utente e password) e che siano accesi.

## Come si usa, passo per passo

1. Scarica la cartella `controllo-seriali-pc`.
2. **Solo questo PC?** Salta al passo 4.
3. **Piu' PC?** Apri **`1-INDIRIZZI-IP.txt`** e scrivi i nomi dei PC o i loro IP, uno per riga. Salva.
4. Fai doppio clic su **`2-AVVIA.bat`**.
5. Leggi il risultato a schermo e premi un tasto per chiudere.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

Puoi anche passare i PC direttamente: `Trova-Seriali-PC.ps1 -Computer PC1,PC2,192.168.1.1`

## Cosa trovi dopo

Un file `seriali_AAAA-MM-GG_HH-MM.csv` nella stessa cartella (separatore `;`, si apre con Excel).
