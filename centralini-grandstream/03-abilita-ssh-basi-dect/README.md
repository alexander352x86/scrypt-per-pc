# Abilita SSH sulle basi DECT Grandstream

## Cosa fa

Entra nella pagina web di ogni base cordless Grandstream **DP750 / DP752 / DP755** e attiva l'SSH (parametro P276 = 0, cioe' "Disable SSH = No"). Con `-Reboot` riavvia anche la base dopo la modifica.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla stessa rete delle basi.
- Gli IP delle **basi** (non dei centralini).
- Utente e password delle basi (chiesti all'avvio, non salvati).

## Come si usa, passo per passo

1. Scarica la cartella `03-abilita-ssh-basi-dect`.
2. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP delle basi. **La prima volta mettine una sola** per provare.
3. Doppio clic su **`2-AVVIA.bat`**.
4. Scrivi utente (Invio = `admin`) e password.
5. Se va bene, aggiungi le altre basi e rilancia.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Cosa trovi dopo

Un file `risultati_*.csv` nella cartella.
