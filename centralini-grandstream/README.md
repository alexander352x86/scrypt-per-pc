# Script per centralini Grandstream UCM e basi DECT

Script PowerShell per gestire **tanti centralini Grandstream UCM** (UCM6301, UCM6302, UCM6300A, UCM6302A) e le **basi cordless DECT** (DP750, DP752, DP755) collegate, tutti insieme invece che uno alla volta dalla pagina web.

| Cartella | Cosa fa | Password? | Modifica qualcosa? |
|---|---|---|---|
| [01-info-ucm](01-info-ucm) | Modello, nome e firmware di ogni centralino | No | No |
| [02-abilita-ssh-ucm](02-abilita-ssh-ucm) | Attiva o spegne l'SSH sui centralini | Si | Si |
| [03-abilita-ssh-basi-dect](03-abilita-ssh-basi-dect) | Attiva l'SSH sulle basi DECT | Si | Si |
| [04-status-ucm](04-status-ucm) | Stato completo via SSH (MAC, rete, uptime...) | Si | No |
| [05-aggiorna-firmware-ucm](05-aggiorna-firmware-ucm) | Aggiorna il firmware dei centralini | Si | **Si, li riavvia** |
| [06-info-dispositivi-ucm](06-info-dispositivi-ucm) | Elenco telefoni, basi e citofoni di ogni centralino | Si | No |
| [07-info-basi-dect](07-info-basi-dect) | Basi DECT e cordless registrati | Si | No |
| [08-aggiorna-basi-dect](08-aggiorna-basi-dect) | Aggiorna il firmware delle basi DECT | Si | **Si, le riavvia** |
| [09-backup-ucm](09-backup-ucm) | Backup della configurazione di ogni centralino, scaricato sul PC | Si | Solo le impostazioni di backup |
| [10-interni-offline-ucm](10-interni-offline-ucm) | Quali telefoni e cordless non sono registrati | Si | No |
| [11-cambio-password-basi-dect](11-cambio-password-basi-dect) | Cambia la password admin delle basi da una tabella | Si | **Si** |

## Da dove iniziare

1. Usa sempre prima **01-info-ucm**: non serve password e ti dice cosa hai in rete.
2. Ogni cartella funziona da sola. Dentro trovi un `README.md` con la guida passo passo.
3. I file sono numerati nell'ordine in cui usarli: **`1-INDIRIZZI-IP.txt`** (scrivi gli IP), poi **`2-AVVIA.bat`** (o `3-AVVIA.bat` se prima c'e' da mettere il firmware).
4. La prima volta prova sempre con **un solo IP**.

## Come sono pensati

- Le password **non sono scritte negli script**: vengono chieste all'avvio e restano solo in memoria.
- Se il login fallisce sul primo apparato, lo script si ferma, per non far scattare il captcha o il blocco su tutti.
- I certificati dei centralini sono autofirmati: gli script li accettano senza controllarli. Usali solo nella tua rete.
- I risultati vengono salvati in file `.csv` nella cartella dello script, da aprire con Excel.
