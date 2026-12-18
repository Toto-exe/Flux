<p align="center">
  <img src="docs/icona.png" width="128" alt="Icona di Flux">
</p>

<h1 align="center">Flux</h1>

<p align="center">App che ottimizza l'autonomia del MacBook in base alle necessità dell'utente.</p>

<p align="center">
  <a href="https://github.com/Toto-exe/Flux/releases/latest">Scarica l'ultima versione</a>
  · MacOS 26 o successivo · interfaccia in Italiano
</p>

Flux rimane in background e in un widget sulla scrivania. Suggerisce quando caricare, stima quanto può ancora durare la batteria e, quando serve, chiude o rallenta quello che non stai usando.

![Il widget di Flux in diversi stili e stati](docs/widget.png)

*Le immagini sottostanti sono state generate con dati di esempio.*

## Cosa fa

**Widget (piccolo e medio)**
- Percentuale, autonomia rimanente e un breve consiglio.
- In carica: «Carica lenta» sotto i 60 W, «Carica a N W» da 60 a 89 W, da 90 W in su «quanto dureresti se stacchi» con i watt.
- Un cerchietto gira accanto all'autonomia mentre viene ricalcolata.
- Tasti Casa, Esco, Gioco, Chat e l'ingranaggio per le impostazioni; un clic sul resto del widget apre l'app. Il widget medio mostra anche le app che consumano, con una ✕ per chiuderle.
- Personalizzabile: disegno (Impatto, Anello, Barra), sfondo (vetro, sfumato, colore pieno), colore, numero grande, spessore, barra e cosa mostrare.

**Modalità**
| Modalità | Cosa succede |
|---|---|
| **Casa** | Il risparmio energetico si accende solo dal 50% in giù. |
| **Esco** | Risparmio energetico rigido finché non lo togli tu; le app ferme si chiudono prima. |
| **Gioco** | Si somma a Casa o a Esco, dura 3 ore e non chiude i giochi. |

Sotto carica la modalità dipende dall'alimentatore: **prestazioni elevate** solo da 90 W in su con **Gioco** o **Casa**, altrimenti automatica. Con la carica lenta (sotto i 60 W) si attiva il risparmio con **Esco** o fino al 50%, mai mentre giochi.

**Statistiche e controllo:** la pagina Statistiche mostra consumo e ricariche di oggi, degli ultimi 7 giorni e da sempre (si azzerano con conferma). In Preferenze l'interruttore «Flux agisce sul Mac» lo trasforma in solo monitoraggio. Prestazioni elevate compaiono solo sui Mac che le hanno.

**Leggerezza:** il widget si ridisegna quando cambia qualcosa e comunque non più di una volta ogni 20 minuti da solo; le schede del browser e i processi vengono controllati più di rado quando non serve.

**Chiusura e rallentamento automatici**

| Situazione | Dopo quanto chiude un'app ferma | Si cambia in Preferenze |
|---|---|---|
| A batteria | 15 minuti | da 1 a 180 minuti |
| Con **Esco** | 10 minuti | da 1 a 180 minuti |
| In carica | 3 ore | da 1 a 4 ore |

- Chiude senza chiedere, ma solo mentre stai usando il Mac (tastiera o mouse negli ultimi 5 minuti).
- Tiene le app che lavorano con quella davanti: quelle tra cui sei passato almeno 3 volte nelle ultime 2 ore.
- Prima di chiudere, a batteria, rallenta le app che lavorano in sottofondo; tornano normali appena le riapri.
- Le app che riproducono, registrano o scaricano sono considerate in uso (i giochi no).
- I processi di Roblox, Steam, Minecraft ed Epic rimasti in sottofondo senza finestra vengono terminati.
- Una volta l'ora l'IA del Mac guarda le app ferme da almeno un'ora e decide se chiuderle. In carica può quindi chiuderne una prima delle ore scelte. Oltre a qui, l'IA lavora solo nella chat.

**Schede del browser**

In Safari, Chrome, Brave ed Edge, con gli stessi tempi, chiude le schede ferme che non c'entrano con quello che stai facendo. Restano aperte:
- la scheda attiva di ogni finestra e l'ultima rimasta in una finestra;
- quelle dello stesso sito, o con una parola in comune nel titolo, rispetto a ciò che hai guardato nell'ultima mezz'ora;
- documenti, posta, calendario, chiamate, pagamenti e pagine di modifica riconosciuti dall'indirizzo;
- tutto il browser, se sta riproducendo audio o è nella tua lista.

L'indirizzo di ogni scheda chiusa resta nel diario di Flux. La funzione si spegne in Preferenze.

**App da non chiudere mai**

La lista la scegli tu in Preferenze con «Aggiungi app…», anche per le app spente. La prima volta Flux ci mette quelle installate di musica, messaggi e chiamate, Claude, Terminale, iTerm, Xcode, Final Cut, Logic, FineTune e Stats: puoi toglierle.

> [!WARNING]
> La chiusura di app e schede è attiva fin dal primo avvio. Salva i tuoi lavori e aggiungi alla lista quello che è importante. Flux non vede se in una pagina hai scritto qualcosa senza inviarlo: quel testo, chiudendo la scheda, si perde.

**Processi di macOS bloccati**
A batteria (o con Esco), se uno di questi resta al massimo per almeno quattro minuti, Flux interviene senza chiedere, al massimo una volta l'ora:
- `siriactionsd` (Comandi Rapidi e Siri) viene riavviato; un comando rapido lungo in esecuzione in quel momento si interrompe.
- `mediaanalysisd`, `photoanalysisd`, `suggestd` e `corespotlightd` vengono solo spostati sui core a basso consumo.

**Monitoraggio**
Carica delle ultime 24 ore, consigli sulla ricarica, consumo stimato per app e quanto hai recuperato chiudendo quelle inutili.

<p align="center">
  <img src="docs/resoconto.png" width="420" alt="La pagina Monitoraggio di Flux">
</p>

**Chat**
Scrivi in italiano: «oggi sto a casa», «torno alle 19», «quanto mi dura?», «chiudi Roblox», «non chiudere Spotify» (la mette nella lista), «puoi richiudere Spotify». Alle domande libere risponde l'IA tenendo conto della conversazione, delle app aperte e delle impostazioni.

## Requisiti

- macOS 26 o successivo (Apple Silicon o Intel).
- Le funzioni di intelligenza artificiale richiedono Apple Intelligence attiva; senza, comandi e consigli di base restano disponibili.
- Provata su MacBook Pro 14" con M4 Pro e macOS 27. Su altri Mac non è stata verificata.

## Installazione

### Dalla release

> [!NOTE]
> Il pacchetto pronto è la versione 1.1. Il controllo orario dell'IA, la chiusura delle schede, i tempi personalizzabili, i limiti 85% e 95%, il clic sul widget, il menu rapido nella barra dei menu (solo icona, senza percentuale), «non chiudere…» in chat e le modalità in carica sono nella 1.2: per ora si ottengono compilando dai sorgenti.

1. Scarica `Flux-1.1.zip` dalla [pagina delle release](https://github.com/Toto-exe/Flux/releases/latest) e decomprimilo.
2. Sposta `Flux.app` in Applicazioni e aprila.
3. L'app non è notarizzata da Apple, quindi la prima volta macOS la blocca. Vai in **Impostazioni di Sistema → Privacy e sicurezza** e premi **Apri comunque**. Fallo solo se hai scaricato il file da questo repository.
4. Clic destro sulla scrivania → **Modifica widget** → **Flux**.

### Dai sorgenti

Serve Xcode 26 o successivo.

```bash
git clone https://github.com/Toto-exe/Flux.git
cd Flux
./installa.command
```

Lo script compila l'app, la installa in Applicazioni e la apre.

## Permessi e impostazioni che Flux modifica

- **Avvio al login:** al primo avvio si aggiunge da sola. Si disattiva in Preferenze → Apri all'avvio.
- **Controllo del browser:** per le schede macOS chiede il permesso di controllare ogni browser. Se non lo dai, Flux non le tocca. L'app è firmata in locale, quindi dopo un aggiornamento la richiesta può ripresentarsi.
- **Notifiche:** facoltative. L'app non è firmata con un certificato Apple e macOS può rifiutarle: in quel caso quello che Flux fa lo leggi in chat con «cosa hai fatto?».
- **Risparmio energia:** si attiva da **Preferenze → Attiva** e chiede la password del Mac una sola volta. Crea `/etc/sudoers.d/batteriasana`, che permette di eseguire senza password solo alcuni comandi `pmset`: modalità energia, spegnimento dello schermo e Power Nap. Non tocca la luminosità. In alternativa c'è `abilita-energia.command`, che non include Power Nap.
- **Limite di carica:** Flux non lo cambia direttamente. Lancia i comandi rapidi `Flux 80`, `Flux 85`, `Flux 90`, `Flux 95` o `Flux 100`, che devi creare tu in Comandi Rapidi. Senza, imposta il limite dalle impostazioni Batteria di macOS.

## Privacy

- Impostazioni, resoconto e abitudini d'uso delle app restano sul Mac.
- Per le schede Flux legge indirizzi e titoli sul Mac, senza inviarli. Nel diario scrive solo quelle che chiude.
- Le domande libere in chat usano il modello Apple sul dispositivo, con app aperte, abitudini d'uso e impostazioni come contesto. Se sul Mac è disponibile il comando `fm` di macOS e ne hai accettato le condizioni, vengono invece inviate a **Apple Private Cloud Compute** insieme alla conversazione recente e, se la domanda riguarda Flux o la batteria, a dati di batteria, app più pesanti e impostazioni (compresa la lista delle app).
- Il pulsante per cercare online apre Google nel browser con il testo della domanda.

## Comandi rapidi e Terminale

In Comandi Rapidi, Spotlight e Siri trovi **Esco**, **Sono a casa**, **Gioco** e **Togli risparmio**. Da Terminale, nella cartella del progetto:

```bash
./batteria esco      # oppure: casa, gioco, normale
```

## Disinstallazione

1. In Preferenze togli il risparmio di Esco, spegni «schermo dopo 3 minuti» e «ferma Power Nap», così tornano i valori di prima, e scegli la modalità energia che preferisci. Disattiva anche «Apri all'avvio».
2. Esci da Flux e sposta l'app nel Cestino.
3. Rimuovi il permesso con `./disattiva-energia.command`, oppure `sudo rm /etc/sudoers.d/batteriasana`.
4. Se vuoi cancellare anche i dati: `~/Library/Application Support/BatteriaSana`.

## Struttura del progetto

| Cartella | Contenuto |
|---|---|
| `App/` | Applicazione: impostazioni, chat, monitoraggio, statistiche, ottimizzazione |
| `Widget/` | Estensione widget |
| `Shared/` | Logica e disegno condivisi |
| `Test/` | Programmi di prova |
| `tools/` | Generatore del progetto Xcode e dell'icona |

Il progetto è nato come «Batteria Sana»: identificativo dell'app, cartella dati e schema `batteriasana://` mantengono quel nome, così impostazioni e widget restano al loro posto.
