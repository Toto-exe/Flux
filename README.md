<p align="center">
  <img src="docs/icona.png" width="128" alt="Icona di Flux">
</p>
 
<h1 align="center">Flux</h1>
 
<p align="center">
  Un'app per macOS che fa durare di più la batteria del MacBook,<br>
  senza toccare la luminosità.
</p>
 
<p align="center">
  <a href="https://github.com/Toto-exe/Flux/releases/latest"><img alt="Ultima versione" src="https://img.shields.io/github/v/release/Toto-exe/Flux?label=versione&style=flat-square&color=2ea043"></a>
  <img alt="macOS 26 o successivo" src="https://img.shields.io/badge/macOS-26%2B-111111?style=flat-square">
  <img alt="Interfaccia in italiano" src="https://img.shields.io/badge/interfaccia-italiano-0a66c2?style=flat-square">
  <img alt="Dati solo sul Mac" src="https://img.shields.io/badge/dati-solo%20sul%20Mac-6e7781?style=flat-square">
</p>
 
<p align="center">
  <a href="https://github.com/Toto-exe/Flux/releases/latest"><b>Scarica</b></a> ·
  <a href="#installazione">Installazione</a> ·
  <a href="#widget">Widget</a> ·
  <a href="#modalità">Modalità</a> ·
  <a href="#privacy">Privacy</a>
</p>
 
<p align="center">
  <img src="docs/widget.png" alt="Il widget di Flux in diversi stili e stati">
</p>
 
<p align="center"><sub>Le immagini sono state generate con dati di esempio.</sub></p>
 
Flux vive in un widget sulla scrivania, in una finestra di impostazioni e, se vuoi, nella barra dei menu. Ti dice quando caricare e per quanto durerà la batteria; quando serve, chiude o rallenta ciò che non stai usando.
 
## In breve
 
| | |
|---|---|
| **Widget** | Piccolo e medio: percentuale, autonomia e un consiglio breve che cambia con l'uso. |
| **Tre modalità** | Casa, Esco, Gioco, a un tocco. |
| **Risparmio automatico** | Modalità energia scelta in base a batteria, alimentatore e modalità. |
| **Chiusura intelligente** | App e schede del browser che non usi. |
| **Monitoraggio e statistiche** | Consumi e ricariche, solo sul tuo Mac. |
| **Chat** | In italiano, con comandi rapidi e risposte libere dell'IA del Mac. |
| **Interruttore generale** | Se vuoi solo monitorare, Flux smette di agire sul Mac. |
 
## Indice
 
- [Installazione](#installazione)
- [Widget](#widget)
- [Modalità](#modalità)
- [Autonomia](#autonomia)
- [Chiusura e rallentamento automatici](#chiusura-e-rallentamento-automatici)
- [Monitoraggio e Statistiche](#monitoraggio-e-statistiche)
- [Chat](#chat)
- [Requisiti](#requisiti)
- [Permessi e impostazioni che Flux modifica](#permessi-e-impostazioni-che-flux-modifica)
- [Privacy](#privacy)
- [Comandi rapidi e Terminale](#comandi-rapidi-e-terminale)
- [Disinstallazione](#disinstallazione)
- [Struttura del progetto](#struttura-del-progetto)
 
## Installazione
 
### Dalla release
 
1. Scarica `Flux-1.3.1.zip` (oppure il `.dmg`) dalla [pagina delle release](https://github.com/Toto-exe/Flux/releases/latest) e aprilo.
2. Sposta `Flux.app` in Applicazioni e aprila.
3. L'app non è notarizzata da Apple, quindi la prima volta macOS la blocca: vai in **Impostazioni di Sistema → Privacy e sicurezza** e premi **Apri comunque**. Fallo solo se hai scaricato il file da questo repository.
4. Aggiungi il widget: clic destro sulla scrivania → **Modifica widget** → **Flux**.
 
> [!NOTE]
> Se aggiorni da una versione precedente, esci prima da Flux. Se il widget mostra il vecchio aspetto, toglilo e aggiungilo di nuovo.
 
### Dai sorgenti
 
Serve Xcode 26 o successivo.
 
```bash
git clone https://github.com/Toto-exe/Flux.git
cd Flux
./installa.command
```
 
Lo script compila l'app, la installa in Applicazioni e la apre.
 
## Widget
 
- Percentuale, autonomia rimanente (con un cerchietto che gira mentre si ricalcola) e un consiglio.
- Modalità clean (solo monitoraggio) e piccolo grafico della carica delle ultime 24 ore, da attivare in Widget.
- Tasti Casa, Esco, Gioco, Chat e l'ingranaggio per le impostazioni. Un clic sul resto del widget apre l'app. Il widget medio mostra anche le app che consumano, con una ✕ per chiuderle.
- Sopra l'80% in carica dice **«Puoi staccare»**: l'ultima parte della carica è quella che stanca di più la batteria.
- Personalizzabile: disegno (Impatto, Anello, Barra), sfondo (vetro, sfumato, colore pieno), colore (automatico, di sistema o a scelta), numero grande, spessore, barra e cosa mostrare.
 
Cosa dice quando sei in carica:
 
| Alimentatore | Messaggio |
|---|---|
| Sotto i 60 W | «Carica lenta» |
| Da 60 a 89 W | «Carica a N W» |
| Da 90 W | Quanto durerebbe la batteria se stacchi, con i watt |
 
## Modalità
 
| Modalità | Cosa succede |
|---|---|
| **Casa** | Il risparmio energetico si accende solo dal 50% in giù. |
| **Esco** | Risparmio energetico rigido finché non lo togli tu; le app ferme si chiudono prima. |
| **Gioco** | Si somma a Casa o a Esco, dura 3 ore e non chiude i giochi. Opzionale: sopra una soglia di batteria a tua scelta toglie il risparmio energetico. |
 
### Modalità energia sotto carica
 
La scelta la fa Flux in base all'alimentatore:
 
| Alimentatore | Modalità |
|---|---|
| 90 W o più, con **Gioco** o **Casa** | Prestazioni elevate (solo sui Mac che le hanno) |
| Sotto i 60 W (carica lenta) | Risparmio con **Esco** o fino al 50%, mai mentre giochi |
| Tutti gli altri casi | Automatica |
 
A batteria usi la modalità scelta in Preferenze; con **Esco** il risparmio è sempre attivo.
 
## Autonomia
 
La stima è la carica attuale divisa per il consumo orario: la tua media imparata nel tempo, corretta da quello che consumi adesso e ancorata alla stima di macOS, così un picco di poco fa non fa crollare il numero. A parità di consumo, al 70% dà quindi meno che al 90%. È una stima, arrotondata a 5 minuti. È lo stesso numero nel widget, nell'app, nella chat e nella barra dei menu.
 
## Chiusura e rallentamento automatici
 
| Situazione | Dopo quanto chiude un'app ferma | Si cambia in Preferenze |
|---|---|---|
| A batteria | 15 minuti | da 1 a 180 minuti |
| Con **Esco** | 10 minuti | da 1 a 180 minuti |
| In carica | 3 ore | da 1 a 4 ore |
 
- Chiude senza chiedere, ma solo mentre stai usando il Mac (tastiera o mouse negli ultimi 5 minuti).
- Tiene le app che lavorano insieme a quella davanti (quelle tra cui sei passato almeno 3 volte nelle ultime 2 ore).
- Prima di chiudere, a batteria, rallenta le app che lavorano in sottofondo; tornano normali appena le riapri.
- Considera in uso quelle che riproducono, registrano o scaricano (i giochi no).
- Termina i processi di Roblox, Steam, Minecraft ed Epic rimasti in sottofondo senza finestra.
- Una volta l'ora l'IA del Mac guarda le app ferme da almeno un'ora e decide se chiuderle. Oltre a questo, l'IA lavora solo nella chat.
 
> [!WARNING]
> La chiusura di app e schede è attiva fin dal primo avvio. Salva i lavori e aggiungi alla lista ciò che è importante. Flux non vede se in una pagina hai scritto qualcosa senza inviarlo: chiudendo la scheda quel testo si perde.
 
### App da non chiudere mai
 
La lista la scegli tu in Preferenze con «Aggiungi app…», anche per le app spente, oppure scrivendo in chat «non chiudere Spotify». La prima volta Flux ci mette le app installate di musica, messaggi e chiamate, Claude, Terminale, iTerm, Xcode, Final Cut, Logic, FineTune e Stats: puoi toglierle.
 
<details>
<summary><b>Schede del browser</b></summary>
 
<br>
 
In Safari, Chrome, Brave ed Edge, con gli stessi tempi, chiude le schede ferme che non c'entrano con quello che stai facendo. Restano aperte:
 
- la scheda attiva di ogni finestra e l'ultima rimasta in una finestra;
- quelle dello stesso sito, o con una parola in comune nel titolo, rispetto a ciò che hai guardato nell'ultima mezz'ora;
- documenti, posta, calendario, chiamate, pagamenti e pagine di modifica riconosciuti dall'indirizzo;
- tutto il browser, se sta riproducendo audio o è nella tua lista.
 
L'indirizzo di ogni scheda chiusa resta nel diario di Flux. La funzione si spegne in Preferenze.
 
</details>
 
<details>
<summary><b>Processi di macOS bloccati</b></summary>
 
<br>
 
A batteria (o con Esco), se uno di questi resta al massimo per almeno quattro minuti, Flux interviene al massimo una volta l'ora:
 
- `siriactionsd` (Comandi Rapidi e Siri) viene riavviato; un comando rapido lungo in corso si interrompe;
- `mediaanalysisd`, `photoanalysisd`, `suggestd` e `corespotlightd` vengono spostati sui core a basso consumo.
 
</details>
 
## Monitoraggio e Statistiche
 
**Monitoraggio**: carica delle ultime 24 ore, consigli sulla ricarica (a che % di solito attacchi e stacchi), consumo stimato per app e quanto hai recuperato chiudendo quelle inutili. Per le app conta solo il processore, non lo schermo.
 
<p align="center">
  <img src="docs/resoconto.png" width="420" alt="La pagina Monitoraggio di Flux">
</p>
 
**Statistiche**: consumo e ricariche di oggi, degli ultimi 7 giorni e da sempre. Mostrano la % media a cui attacchi e stacchi e quanto resti collegato, con un grafico per giorno. Si azzerano con una conferma. Partono dalla prima apertura della versione 1.2.
 
## Chat
 
Scrivi in italiano:
 
- «oggi sto a casa», «torno alle 19», «gioco»
- «quanto mi dura?», «cosa posso chiudere?»
- «chiudi Roblox», «non chiudere Spotify», «puoi richiudere Spotify»
 
Alle domande libere risponde l'IA del Mac, tenendo conto della conversazione, delle app aperte e delle impostazioni. Il modello sul dispositivo è piccolo: controlla i suoi consigli prima di fidarti.
 
## Requisiti
 
- macOS 26 o successivo (Apple Silicon o Intel).
- Le funzioni di intelligenza artificiale richiedono Apple Intelligence attiva; senza, comandi e consigli di base restano disponibili.
- Provata su MacBook Pro 14" con M4 Pro e macOS 27. Su altri Mac non è stata verificata.
 
Il menu dell'app contiene: Generali (notifiche, apertura all'avvio, versione e logo), Widget, Monitoraggio, Preferenze, Statistiche, Chat.
 
## Permessi e impostazioni che Flux modifica
 
- **Interruttore generale:** in Preferenze, «Flux agisce sul Mac». Spento, Flux non cambia la modalità energia, non chiude app o schede e non imposta il limite di carica.
- **Avvio al login:** al primo avvio si aggiunge da sola. Si disattiva in Preferenze → Apri all'avvio.
- **Controllo del browser:** per le schede macOS chiede il permesso di controllare ogni browser. Senza, Flux non le tocca. L'app è firmata in locale, quindi dopo un aggiornamento la richiesta può ripresentarsi.
- **Notifiche:** facoltative. L'app non è firmata con un certificato Apple e macOS può rifiutarle: in quel caso leggi cosa ha fatto Flux in chat con «cosa hai fatto?».
- **Risparmio energia:** si attiva da **Preferenze → Attiva** e chiede la password del Mac una sola volta. Crea `/etc/sudoers.d/batteriasana`, che permette di eseguire senza password solo alcuni comandi `pmset`: modalità energia, spegnimento dello schermo e Power Nap. Non tocca la luminosità. In alternativa c'è `abilita-energia.command`, che non include Power Nap.
- **Limite di carica** (80, 85, 90, 95 o 100%): Flux non lo cambia direttamente. Lancia i comandi rapidi `Flux 80`, `Flux 85`, `Flux 90`, `Flux 95` o `Flux 100`, che devi creare tu in Comandi Rapidi. Senza, imposta il limite dalle impostazioni Batteria di macOS.
 
## Privacy
 
- Impostazioni, monitoraggio, statistiche e abitudini d'uso delle app restano sul Mac.
- Per le schede Flux legge indirizzi e titoli sul Mac, senza inviarli. Nel diario scrive solo quelle che chiude.
- Le domande libere in chat usano il modello Apple sul dispositivo, con app aperte, abitudini d'uso e impostazioni come contesto. Se sul Mac è disponibile il comando `fm` di macOS e ne hai accettato le condizioni, vengono invece inviate ad **Apple Private Cloud Compute** insieme alla conversazione recente e, se la domanda riguarda Flux o la batteria, a dati di batteria, app più pesanti e impostazioni (compresa la lista delle app).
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
4. Per cancellare anche i dati: `~/Library/Application Support/BatteriaSana`.
 
## Struttura del progetto
 
| Cartella | Contenuto |
|---|---|
| `App/` | Applicazione: impostazioni, chat, monitoraggio, statistiche, ottimizzazione |
| `Widget/` | Estensione widget |
| `Shared/` | Logica e disegno condivisi |
| `Test/` | Programmi di prova |
| `tools/` | Generatore del progetto Xcode e dell'icona |
 
Il progetto è nato come «Batteria Sana»: identificativo dell'app, cartella dati e schema `batteriasana://` mantengono quel nome, così impostazioni e widget restano al loro posto.
 
