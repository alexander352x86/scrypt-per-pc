# Chi e' connesso alla rete

## Cosa fa

Scansiona la rete di casa (o del negozio) a cui e' collegato il PC e mostra **tutti i dispositivi accesi**: IP, MAC e nome. Quelli che conosci li vedi in **verde** col nome che gli hai dato, gli **sconosciuti in rosso**.

Con `3-SORVEGLIA.bat` resta acceso e ti avvisa con un **fumetto vicino all'orologio** appena entra un dispositivo sconosciuto.

## Cosa ti serve

- Windows 10 o 11 collegato alla rete da controllare (Wi-Fi o cavo).
- Non servono permessi di amministratore.

## Come si usa, passo per passo

1. Doppio clic su **`2-SCANSIONA.bat`**. In pochi secondi vedi l'elenco.
2. La prima volta sono tutti rossi: lo script ti chiede un **nome** per ognuno (es. *TV salotto*, *PS5*, *telefono di...*). Scrivilo e premi Invio, oppure Invio per saltare. I nomi finiscono in `1-DISPOSITIVI-CONOSCIUTI.txt`.
3. Le volte dopo, i tuoi dispositivi sono verdi: un rosso e' qualcuno che non conosci.
4. Per la sorveglianza continua: doppio clic su **`3-SORVEGLIA.bat`** e lascia la finestra aperta (anche ridotta a icona).

**Opzione:** `3-SORVEGLIA.bat -OgniMinuti 2` per controllare piu' spesso.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

- I telefoni moderni (iPhone e Android) usano un **MAC privato** diverso per ogni rete e a volte lo cambiano: lo script li segna come *"telefono?"*. Se un telefono di casa ricompare come sconosciuto, sul telefono disattiva *Indirizzo Wi-Fi privato* per la tua rete.
- Un dispositivo spento o in standby profondo non compare.
- Usalo solo su reti tue.

## Cosa trovi dopo

Un file `rete_*.csv` con l'elenco di ogni scansione.
