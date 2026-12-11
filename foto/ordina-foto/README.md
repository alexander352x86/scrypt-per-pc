# Ordina foto (iPhone, Android, fotocamere)

## Cosa fa

Prende foto e video da una cartella e li mette in un **archivio ordinato per anno e mese**, rinominati con **data e ora dello scatto**:

```
Archivio foto\
  2026\
    11 - Novembre\
    12 - Dicembre\
      2026-12-11_14-30-05.heic
      2026-12-11_14-30-05.mov   <- la Live Photo resta abbinata
```

I **doppioni** (la stessa foto copiata due volte, anche con nomi diversi) vengono **saltati**. Di default **copia**: gli originali restano dove sono.

## Cosa ti serve

- Windows 10 o 11.
- Per le foto **.HEIC** dell'iPhone: *Estensioni immagine HEIF* dal Microsoft Store (gratis), altrimenti la data viene presa dal nome o dal file.

## Come si usa, passo per passo

1. Copia le foto dal telefono al PC come fai di solito (es. app Foto → Importa, o trascinandole).
2. Apri **`1-CARTELLE.txt`** e scrivi: `DA` = dove sono le foto copiate, `A` = dove vuoi l'archivio ordinato.
3. Doppio clic su **`2-AVVIA.bat`**.
4. Guarda il riepilogo (quante foto per anno) e scrivi **SI**.
5. Alla fine si apre l'archivio.

Le volte dopo usa sempre lo stesso archivio: le foto gia' presenti vengono riconosciute e saltate.

**Opzione:** `2-AVVIA.bat -Sposta` sposta invece di copiare (utile quando sei sicuro e vuoi liberare spazio).

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

Se una foto non ha la data dello scatto (es. foto ricevute su WhatsApp senza data nel nome) viene usata la data del file, che puo' essere quella della copia: il riepilogo te lo dice.

## Cosa trovi dopo

L'archivio ordinato e un registro `_registro_*.csv` con il vecchio e il nuovo nome di ogni file.
