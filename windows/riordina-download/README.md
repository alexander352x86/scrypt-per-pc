# Riordina Download

## Cosa fa

Mette in ordine la cartella **Download**:

- sposta ogni file nella **sottocartella giusta per tipo**: Documenti, Fogli di calcolo, Presentazioni, Immagini, Video, Audio, Programmi, Archivi, Immagini disco, Firmware, Codice e script, Email e contatti, Font, Altro;
- manda nel **Cestino** i **doppioni**, cioe' i file scaricati piu' volte (`file.pdf`, `file (1).pdf`, `file (2).pdf`...). Tiene quello col nome piu' pulito.

Prima ti **mostra cosa farebbe** e non tocca niente finche' non scrivi **SI**. Tutto si puo' annullare.

## Cosa ti serve

- Windows 10 o 11. Non servono permessi di amministratore.

## Come si usa, passo per passo

1. Scarica la cartella `riordina-download` (puoi tenerla dove vuoi, non serve metterla dentro Download).
2. Chiudi i file aperti che stanno in Download (PDF, Excel...): quelli aperti non si possono spostare.
3. Doppio clic su **`1-AVVIA.bat`**.
4. Leggi il riepilogo: quanti file finiscono in ogni cartella e quali doppioni vanno nel Cestino.
5. Scrivi **SI** e premi Invio. Alla fine si apre la cartella Download riordinata.

**Hai cambiato idea?** Doppio clic su **`ANNULLA.bat`**: rimette ogni file dove stava. I doppioni li recuperi dal Cestino (tasto destro → Ripristina).

**Opzioni** (dal prompt nella cartella):
- `1-AVVIA.bat -Cartella "D:\Altra cartella"` riordina un'altra cartella invece di Download.
- `1-AVVIA.bat -SenzaDoppioni` salta la ricerca dei doppioni (piu' veloce se hai file enormi).
- `1-AVVIA.bat -SenzaConferma` riordina senza chiedere: utile per lanciarlo in automatico ogni settimana con l'Utilita' di pianificazione.

**Vuoi altre cartelle o altre estensioni?** Apri `Riordina-Download.ps1` con il Blocco note: in alto c'e' l'elenco CATEGORIE, si modifica facilmente.

## Attenzione

- **Non cancella niente**: i doppioni vanno nel Cestino, gli altri file vengono solo spostati.
- Un file e' doppione solo se ha **esattamente lo stesso contenuto** di un altro (impronta SHA-256), non basta lo stesso nome.
- Non tocca: le **sottocartelle** gia' presenti, i download non finiti (`.crdownload`, `.part`, `.tmp`), i file di Office aperti (`~$...`) e i file modificati negli ultimi 10 minuti.
- Se nella cartella di arrivo c'e' gia' un file con lo stesso nome, non lo sovrascrive: aggiunge `(2)`, `(3)`...

## Cosa trovi dopo

- Le sottocartelle dentro Download.
- `_registro-riordino\riordino_<data>.csv`: elenco di ogni file spostato o cestinato (serve ad `ANNULLA.bat`).
