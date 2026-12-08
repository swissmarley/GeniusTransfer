# GeniusTransfer su Google Play: test interni

Tutto il materiale per caricare la prima release di **GeniusTransfer 1.0.1
(versionCode 3)** nei test interni della Play Console.

| Cosa | Dove |
|---|---|
| Bundle da caricare (AAB firmato) | `release/GeniusTransfer-1.0.1-3.aab` (non in git) |
| Chiave di upload e password | `signing/` e `../app/android/key.properties` (non in git) |
| Screenshot telefono, 1080×1920 | `screenshots/phone/` |
| Icona 512×512 e grafica in evidenza 1024×500 | `graphics/` |
| Testi della scheda (EN predefinito, IT) | `listing/en-US/`, `listing/it-IT/` |
| Informativa sulla privacy (URL richiesto) | `../docs/PRIVACY.md` |
| Rigenerare gli screenshot | `tools/make-screenshots.sh` |

## 1. Prima di tutto: salva la chiave di upload

L'AAB è firmato con una chiave di upload **nuova**, creata per questa
release (RSA 4096, valida fino al 2054). Con Play App Signing, Google
firma gli APK che arrivano agli utenti con una sua chiave; questa è solo la
chiave con cui Play riconosce i *tuoi* caricamenti.

- Copia `signing/geniustransfer-upload.jks` e la password (in
  `../app/android/key.properties`) in un posto sicuro, per esempio un
  password manager. Non metterli in git: sono già ignorati.
- Se la perdi non perdi l'app: dalla Play Console puoi chiedere il reset
  della chiave di upload, ma ci vogliono giorni.
- Se hai già una tua chiave di upload, sostituisci i quattro valori in
  `app/android/key.properties` e ricostruisci (vedi sotto).

Impronte, per confrontarle con quelle mostrate dalla Play Console:

```
SHA-1   BA:32:94:A8:44:73:44:D1:2F:F8:5E:45:D3:1B:0F:52:46:62:3E:34
SHA-256 18:AE:BB:88:3A:A1:0E:76:4D:62:36:69:70:C7:AA:FE:83:14:15:B7:A1:1F:4B:5F:BE:78:46:FC:87:15:24:4F
```

## 2. Crea l'app (una volta sola)

Play Console › **Crea app**: nome `GeniusTransfer`, lingua predefinita
**English (United States)**, App, Gratuita, accetta le dichiarazioni.
Poi aggiungi l'italiano in **Cresci › Presenza nello store › Schede
dello store personalizzate** (testi in `listing/it-IT/`).

## 3. Carica la release per i test interni

1. **Test e release › Test interni › Crea nuova release**.
2. Se richiesto, **Continua** con Play App Signing (consigliato).
3. Carica `release/GeniusTransfer-1.0.1-3.aab`.
4. Nome release: `1.0.1 (3)`. Note di rilascio: incolla i due blocchi di
   `listing/*/release-notes.txt` nel formato

   ```
   <en-US>
   …testo di listing/en-US/release-notes.txt…
   </en-US>
   <it-IT>
   …testo di listing/it-IT/release-notes.txt…
   </it-IT>
   ```
5. **Tester**: crea un elenco di indirizzi e-mail (fino a 100), poi copia il
   link di adesione e mandalo ai tester: devono aprirlo con lo stesso
   account Google e installare da Play Store.
6. Salva, controlla e **Avvia l'implementazione**. I test interni non
   passano da revisione: la disponibilità è di solito questione di minuti.

Ogni nuovo caricamento richiede un `versionCode` più alto: aumenta il numero
dopo il `+` in `app/pubspec.yaml` (ora `1.0.1+3`).

## 4. Scheda dello store e dichiarazioni

Non sono tutte obbligatorie per i test interni, ma la Play Console le chiede
prima di qualunque pubblicazione fuori dai test e le segnala fin d'ora.

**Scheda principale**

- Titolo: `listing/en-US/title.txt` (14/30). Breve: `short-description.txt`
  (74/80). Completa: `full-description.txt` (2289/4000).
- Icona: `graphics/icon-512.png`. Grafica in evidenza:
  `graphics/feature-graphic-1024x500.png`.
- Screenshot telefono: tutti i file di `screenshots/phone/` (8, minimo 2).
- Categoria: **Strumenti**. E-mail di contatto: obbligatoria, scegli la tua.
- URL informativa sulla privacy: serve un indirizzo pubblico. Dopo il merge
  su `main`: `https://github.com/swissmarley/GeniusTransfer/blob/main/docs/PRIVACY.md`.

**Contenuti dell'app** (risposte suggerite, verificale tu: sei tu a
risponderne davanti a Google)

- *Accesso all'app*: nessun accesso richiesto, tutto è disponibile subito.
- *Annunci*: no.
- *Pubblico di destinazione*: 18 anni e oltre (non è rivolta ai bambini).
- *Classificazione dei contenuti*: categoria Utilità/Produttività; nessuna
  violenza, contenuti sessuali, gioco d'azzardo o linguaggio volgare.
  Sull'interazione tra utenti: l'app trasferisce file tra dispositivi
  dell'utente, non c'è chat né contenuto pubblico; leggi la domanda con
  attenzione quando la compili.
- *Sicurezza dei dati*: l'app non raccoglie né condivide dati verso
  sviluppatore o terzi (i file vanno solo tra i dispositivi dell'utente, in
  rete locale). Alla domanda "L'app raccoglie o condivide dati utente
  richiesti?" la risposta coerente con il codice è **No**; nessun SDK di
  analytics, pubblicità o crash reporting. Se decidi che il passaggio dei file
  all'altro dispositivo va dichiarato, il motivo è "funzionalità
  dell'app" e non è condiviso con terzi.
- *Autorizzazioni del servizio in primo piano* (`FOREGROUND_SERVICE_CONNECTED_DEVICE`):
  tipo **Dispositivo connesso**. Motivo: "Mentre l'utente invia o riceve
  file, l'app tiene attivo un server locale che l'altro dispositivo
  contatta via Wi-Fi. Se il servizio si fermasse quando l'utente cambia
  app o spegne lo schermo, il trasferimento si interromperebbe". La
  console può chiedere un breve video che mostri la funzione: registra
  l'invio di un file con l'app in primo piano e poi cambiando app (la
  notifica con il pulsante Stop resta visibile).
- *Autorizzazioni sensibili*: nessuna in background; posizione solo fino ad
  Android 12 e solo per creare l'hotspot (il manifest ha
  `neverForLocation` per Dispositivi Wi-Fi nelle vicinanze).

## 5. Cose da sapere prima di chiamarla finita

- **L'icona è il logo Flutter di default.** Sia l'icona dell'app sia
  `graphics/icon-512.png` sono il segnaposto del template (le icone di
  tutte le piattaforme lo sono). Per i test interni va bene; per la
  produzione sostituiscila con la tua e rigenera l'AAB.
- **L'app è solo in inglese.** I testi della scheda in italiano lo dicono.
- Gli screenshot sono generati dai widget reali dell'app con un server e un
  "ospite" veri, in una copia in cui i controlli di piattaforma sono fissati
  su Android; barra di stato e barra dei gesti sono disegnate. Non sono
  catture di un telefono fisico. Prima di una pubblicazione in produzione
  conviene sostituirli con catture reali (stesse schermate).
- La grafica in evidenza usa i colori del tema dell'app, non un marchio.

## 6. Ricostruire l'AAB

Serve Flutter 3.47.7, l'Android SDK (piattaforma 36) e `app/android/key.properties`
con `storeFile`, `storePassword`, `keyAlias`, `keyPassword`. Senza
`key.properties` la release è firmata con la chiave di debug e **Play la
rifiuta**.

```bash
cd app
flutter build appbundle --release
```

L'AAB è in `app/build/app/outputs/bundle/release/app-release.aab`.
