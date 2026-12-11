# Status UCM via SSH

## Cosa fa

Entra in **SSH** in ogni centralino, lancia il comando `status` e raccoglie **modello, MAC, IP, gateway, firmware e uptime** in un'unica tabella.

## Cosa ti serve

- Un PC Windows 10 o 11 sulla **stessa rete** dei centralini (o in VPN).
- Gli indirizzi IP dei centralini.
- La pagina web del centralino deve rispondere su `https://IP:8089` (la porta standard dei Grandstream UCM).
- Utente e password di amministratore dei centralini (lo script te li chiede all'avvio, non li salva da nessuna parte).
- L'**SSH attivo** sui centralini (usa prima la cartella `02-abilita-ssh-ucm`).
- Il modulo PowerShell **Posh-SSH**: se manca lo script lo installa da solo per il tuo utente (serve internet, non serve amministratore). Se non riesce, usa `plink.exe` di [PuTTY](https://www.chiark.greenend.org.uk/~sgtatham/putty/latest.html): scaricalo e mettilo in questa cartella.

## Come si usa, passo per passo

1. Attiva l'SSH sui centralini con `02-abilita-ssh-ucm`.
2. Scarica la cartella `04-status-ucm`.
3. Apri **`1-INDIRIZZI-IP.txt`** e scrivi gli IP dei centralini. Salva.
4. Doppio clic su **`2-AVVIA.bat`**.
5. Scrivi utente (Invio = `admin`) e password.
6. Aspetta la tabella finale.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

Se un login fallisce, lo script chiude subito la connessione senza riprovare, per non far scattare il blocco del centralino.

## Cosa trovi dopo

Un file `status_ucm_*.csv` nella cartella.
