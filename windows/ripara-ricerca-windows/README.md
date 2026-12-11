# Ripara la ricerca di Windows

## Cosa fa

Sistema la ricerca del menu Start quando gira a vuoto, non trova niente o si blocca. Di solito la colpa e' delle funzioni web (Bing, suggerimenti, "Search highlights"): gli script le spengono, ricostruiscono l'indice e, se vuoi, riparano i file di sistema.

## Cosa ti serve

- Windows 10 o 11.
- Per il passo 2: un account amministratore.

## Come si usa, passo per passo

1. Scarica la cartella `ripara-ricerca-windows`.
2. Doppio clic su **`1-RIPARA-RICERCA-UTENTE.bat`**. Non servono permessi: spegne Bing e i suggerimenti per il tuo utente e riavvia la ricerca. Lo schermo lampeggia un attimo, e' normale.
3. Doppio clic su **`2-RIPARA-RICERCA-ADMIN.bat`** e rispondi **Si** alla richiesta di Windows.
4. Quando chiede di riparare i file di sistema scrivi **SI** (ci vogliono 15-30 minuti) oppure premi Invio per saltare.
5. **Riavvia il PC.** L'indice di ricerca si ricostruisce da solo in 30-60 minuti.

**File in piu':**
- `EXTRA-SBLOCCA-RICERCA.bat`: quando la ricerca si blocca, la sblocca in 5 secondi senza riavviare.
- `EXTRA-RIPARA-FILE-DI-SISTEMA.bat`: solo DISM + SFC. Tasto destro → **Esegui come amministratore**. DISM puo' restare fermo al 20% o al 60% per minuti: e' normale.

## Cosa trovi dopo

Niente file: le modifiche sono nel registro di Windows (chiavi `Search`, `SearchSettings` e criteri `Windows Search`).
