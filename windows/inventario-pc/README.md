# Inventario PC

## Cosa fa

Per ogni PC legge in un colpo solo: **seriale, marca, modello, processore, RAM, dischi (SSD/HDD), spazio libero su C:, versione di Windows, data di installazione, ultimo aggiornamento, ultimo riavvio, IP, MAC e utente collegato**. Segnala in giallo i PC con meno di 10 GB liberi o meno di 4 GB di RAM.

E' la versione completa di `controllo-seriali-pc`. Non modifica niente.

## Cosa ti serve

- Windows 10 o 11.
- Per i PC in rete: essere amministratore su quei PC (account di dominio o stesso utente e password) e che siano accesi.

## Come si usa, passo per passo

1. Scarica la cartella `inventario-pc`.
2. **Solo questo PC?** Salta al passo 4.
3. **Piu' PC?** Apri **`1-INDIRIZZI-IP.txt`** e scrivi nomi o IP dei PC, uno per riga. Salva.
4. Doppio clic su **`2-AVVIA.bat`**.
5. Aspetta la fine e apri il CSV con Excel.

Se un PC in rete da' *"Server RPC non disponibile"*: sul PC remoto va attivato WinRM (`Enable-PSRemoting -Force` da amministratore) oppure la regola firewall "Strumentazione gestione Windows (WMI)".

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Cosa trovi dopo

Un file `inventario_AAAA-MM-GG_HH-MM.csv` (separatore `;`) con una riga per PC.
