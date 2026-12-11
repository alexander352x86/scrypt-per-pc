# Tasto blocco: spegni lo schermo invece di bloccare

## Cosa fa

Cambia la scorciatoia **Win+L**: invece di bloccare il PC (e chiedere la password) **spegne solo lo schermo**. Il PC resta acceso e sbloccato, i programmi aperti continuano a funzionare. Basta muovere il mouse per riaccendere lo schermo. Utile su PC di cassa o di reparto dove il blocco da' fastidio.

## Cosa ti serve

- Windows 10 o 11.
- [AutoHotkey v2](https://www.autohotkey.com): se manca, `1-INSTALLA.bat` prova a installarlo da solo con winget (serve internet).

## Come si usa, passo per passo

1. Scarica la cartella `tasto-blocco`.
2. Doppio clic su **`1-INSTALLA.bat`**.
3. Aspetta il messaggio **FATTO**. Da adesso Win+L spegne lo schermo, anche dopo un riavvio.

**Per tornare come prima:** doppio clic su **`ANNULLA.bat`**.

**Vuoi la sospensione invece dello schermo spento?** Apri `tasto_blocco.ahk` con il Blocco note e segui il commento in fondo al file.

## Attenzione

Con questo script **Win+L non protegge piu' il PC**: chiunque passa puo' usarlo. Usalo solo dove va bene cosi'.

## Cosa trovi dopo

Il file viene copiato in `%AppData%\TastoBlocco` e parte a ogni accensione (collegamento "Tasto blocco" in Esecuzione automatica).
