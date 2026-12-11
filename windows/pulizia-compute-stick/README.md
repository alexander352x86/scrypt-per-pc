# Pulizia e velocizza (Compute Stick e PC lenti)

## Cosa fa

Nato per i mini PC Intel Compute Stick (STK1A32SC) con poca RAM, va bene per qualsiasi PC Windows lento usato per un solo lavoro.

- **Pulizia**: toglie app preinstallate (Xbox, giochi, Meteo, Foto, Posta...), OneDrive, Cortana, telemetria, pubblicita', servizi inutili, stampa, ibernazione, file temporanei e vecchi aggiornamenti.
- **Velocizza**: toglie i programmi dall'avvio automatico (tranne RustDesk e sicurezza), spegne effetti grafici e sfondo, mette Chrome/Edge in risparmio memoria, alleggerisce Defender (resta attivo), imposta il file di paging a 2-4 GB.

Restano: Esplora risorse, Chrome, Edge, Microsoft Store, rete (cavo e Wi-Fi), RustDesk, Windows Update.

## Cosa ti serve

- Windows 10 o 11 e un account amministratore.
- **Google Chrome gia' installato** (installalo prima di iniziare).
- Una chiavetta USB per portare la cartella sul PC.

## Come si usa, passo per passo

1. Installa Chrome sul PC.
2. Copia l'intera cartella `pulizia-compute-stick` sulla chiavetta e poi sul PC.
3. Doppio clic su **`1-PULIZIA.bat`** → rispondi **Si** → scrivi **S** per confermare.
4. Aspetta la fine e **riavvia**.
5. Doppio clic su **`2-VELOCIZZA.bat`** → **Si** → **S**.
6. **Riavvia** di nuovo.
7. Doppio clic su **`3-CONTROLLA-RAM.bat`** per vedere quanta RAM e' usata e quali programmi la occupano.

## Attenzione

- La pulizia **rimuove app**: usala su PC dedicati a un lavoro, non sul PC personale.
- Prima di iniziare crea un punto di ripristino "Prima della pulizia". Se qualcosa non va: Pannello di controllo → Ripristino → Apri Ripristino configurazione di sistema → scegli quel punto.
- La stampa viene disattivata. Per riattivarla (PowerShell come amministratore): `Set-Service Spooler -StartupType Automatic; Start-Service Spooler`
- I programmi tolti dall'avvio si riattivano da Gestione attivita' → Avvio.

## Cosa trovi dopo

Un log `log_pulizia_*.txt` / `log_velocizza_*.txt` nella cartella. I collegamenti tolti dall'avvio automatico finiscono nella sottocartella `disattivati`.
