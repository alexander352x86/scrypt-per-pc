# Gestione riparazioni (accettazione + registro)

## Cosa fa

Per chi ripara telefoni, PC e altro. Due finestre, un solo archivio:

**Nuova accettazione** → scrivi cliente, telefono, dispositivo, difetto, accessori, preventivo e acconto. Lo script assegna il **numero** (es. `R2026-0001`), lo salva e prepara da stampare: **ricevuta per il cliente**, **copia per il negozio con firma** ed **etichetta con QR** da attaccare al dispositivo.

**Registro** → tutte le riparazioni in una tabella colorata per stato, con ricerca. Un clic per segnare **Pronto / Ritirato / In attesa ricambi / Non riparabile**, e **"Avvisa su WhatsApp"** apre WhatsApp con il messaggio per il cliente **gia' scritto** (numero riparazione, importo da saldare...).

## Cosa ti serve

- Windows 10 o 11.
- WhatsApp Desktop o WhatsApp Web, per gli avvisi.
- Una stampante normale. Per le etichette anche una stampante di etichette (es. Brother QL), facoltativa.

## Come si usa, passo per passo

1. Apri **`1-DATI-NEGOZIO.txt`** e scrivi nome, indirizzo e telefono del negozio, la misura delle etichette e le condizioni da stampare sulla ricevuta.
2. Quando un cliente lascia un dispositivo: doppio clic su **`2-NUOVA-ACCETTAZIONE.bat`**, compila e premi **Salva e stampa**.
3. Si apre la pagina da stampare: **Ctrl+P**. Fai firmare la copia del negozio. L'etichetta e' l'ultima pagina.
4. Per vedere e aggiornare le riparazioni: doppio clic su **`3-REGISTRO.bat`**.
   - seleziona una riga → **Segna PRONTO** → alla domanda *Avviso il cliente su WhatsApp?* rispondi **Si** → si apre WhatsApp col messaggio pronto: premi Invio.
   - quando il cliente ritira → **Segna RITIRATO**.
   - **Cerca** trova per nome, telefono, numero, modello, IMEI...

Consiglio: crea i collegamenti sul desktop ai due .bat.

## Attenzione

- Il QR dell'etichetta si disegna con internet. Senza internet l'etichetta esce lo stesso, col numero grande.
- L'archivio contiene dati dei clienti (nomi e telefoni): tienilo sul PC del negozio, non pubblicarlo e fai ogni tanto una copia della cartella `dati`.
- Se apri `riparazioni.csv` con Excel, chiudilo prima di usare le finestre.

## Cosa trovi dopo

Nella cartella `dati`: `riparazioni.csv` (l'archivio, si apre con Excel), `riparazioni.csv.bak` (copia di sicurezza) e `stampe` con ricevuta ed etichetta di ogni riparazione.
