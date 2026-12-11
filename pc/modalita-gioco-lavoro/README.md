# Modalita' gioco / lavoro

## Cosa fa

Due clic per due modalita' del portatile:

**GIOCO** → piano energetico *Prestazioni elevate*, chiude i programmi che rubano risorse (OneDrive, Teams, Outlook...), attiva la *Modalita' gioco* di Windows, **spegne le notifiche** e fa usare la **scheda NVIDIA** ai giochi che scegli.

**LAVORO** → piano *Bilanciato* (batteria che dura di piu'), notifiche riaccese e **riapre** i programmi chiusi prima.

## Cosa ti serve

- Un portatile Windows 10 o 11 (pensato per i portatili da gioco con scheda NVIDIA, come gli ASUS TUF).
- Non servono permessi di amministratore.

## Come si usa, passo per passo

1. Apri **`1-PROGRAMMI-DA-CHIUDERE.txt`** e scrivi i programmi da chiudere quando giochi (ce ne sono gia' alcuni).
2. (Facoltativo) In **`2-GIOCHI.txt`** scrivi il percorso dei .exe dei tuoi giochi: useranno sempre la NVIDIA.
3. Per comodita' crea due collegamenti sul desktop: tasto destro su `GIOCO.bat` → *Invia a* → *Desktop*. Stessa cosa per `LAVORO.bat`.
4. Prima di giocare: doppio clic su **GIOCO**. Finito: doppio clic su **LAVORO**.

Se Windows mostra "Windows ha protetto il PC", clicca **Ulteriori informazioni → Esegui comunque**. I file `.bat` lanciano PowerShell con `-ExecutionPolicy Bypass` solo per questo script: non cambiano le impostazioni del PC.

## Attenzione

La modalita' della ventola e i profili di *Armoury Crate* (Silenzioso / Prestazioni / Turbo) non si possono cambiare da script: per il massimo usa anche **Fn+F5** fino a *Turbo*, sempre con il caricatore attaccato.

## Cosa trovi dopo

Il file `programmi-chiusi.txt` (temporaneo) con i programmi da riaprire.
