# Diagnosi PC cliente

## Cosa fa

Un clic da chiavetta e ottieni un **report** (pagina da stampare o mandare al cliente) con:

- PC, Windows, **attivazione**, processore, RAM
- **Dischi**: salute, ore di accensione, temperatura, **usura SSD**, errori di lettura, spazio libero
- **Batteria** (portatili): percentuale di salute rispetto a quando era nuova e cicli
- Temperature, se il PC le comunica
- **Antivirus** attivo e aggiornato
- **Driver mancanti** o periferiche in errore
- **Schermate blu**, spegnimenti improvvisi ed errori del disco degli ultimi 30 giorni
- Programmi all'avvio

In cima al report c'e' il riassunto dei **problemi trovati**. Non modifica niente sul PC.

## Cosa ti serve

- Windows 10 o 11 e un account amministratore (senza, alcune voci restano vuote).
- Una chiavetta USB, se lo usi su piu' PC.

## Come si usa, passo per passo

1. Copia la cartella `diagnosi-pc-cliente` su una chiavetta.
2. Sul PC del cliente: doppio clic su **`1-DIAGNOSI.bat`** → **Si**.
3. Aspetta circa un minuto.
4. Si apre il report nel browser. Per stamparlo o farne un PDF: **Ctrl+P**.

Vuoi guardare piu' indietro nel tempo? `1-DIAGNOSI.bat` va bene cosi'; da PowerShell: `Diagnosi-PC.ps1 -Giorni 90`.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

La salute del disco viene da Windows (`Get-PhysicalDisk`): su alcuni dischi USB o vecchi controller le ore e la temperatura non ci sono. Per un'analisi SMART completa usa anche CrystalDiskInfo.

## Cosa trovi dopo

Il report `diagnosi_<NOMEPC>_<data>.html` nella cartella `report`, accanto allo script (resta sulla chiavetta).
