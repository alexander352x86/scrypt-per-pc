# Salute del portatile

## Cosa fa

Controlla **batteria** (capacita' rispetto a quando era nuova e cicli), **disco** (salute, usura SSD, temperatura), **spazio libero**, **temperature**, RAM, programmi all'avvio e schermate blu.

La differenza con una diagnosi normale: **salva ogni controllo in uno storico** e lo confronta con i precedenti, cosi' ti dice se qualcosa **sta peggiorando** (es. *batteria -6% dal 12/01, circa 1% al mese*, oppure *spazio calato di 25 GB dall'ultimo controllo*).

## Cosa ti serve

- Windows 10 o 11 e un account amministratore.

## Come si usa, passo per passo

1. Doppio clic su **`1-CONTROLLA.bat`** → **Si**. Vedi il risultato in pochi secondi.
2. Per farlo **in automatico ogni lunedi' alle 10**: doppio clic su **`2-INSTALLA-SETTIMANALE.bat`** → **Si**. Ti avvisa con un fumetto **solo se c'e' un problema**.
3. Per togliere il controllo automatico: `3-TOGLI-SETTIMANALE.bat`.

Piu' controlli fai, piu' lo storico e' utile: dopo qualche mese vedi bene come cala la batteria.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Cosa trovi dopo

`storico_salute.csv` nella cartella (si apre con Excel, puoi farci un grafico).
