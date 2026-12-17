<p align="center">
  <img src="docs/icona.png" width="128" alt="Icona di Flux">
</p>

<h1 align="center">Flux</h1>

<p align="center">App che ottimizza l'autonomia del MacBook in base alle necessità dell'utente.</p>

<p align="center">
  <a href="https://github.com/Toto-exe/Flux/releases/latest">Scarica l'ultima versione</a>
  · macOS 26 o successivo · interfaccia in italiano
</p>

Flux vive in sottofondo e in un widget sulla scrivania. Dice quando caricare, quanto può ancora durare la batteria e, quando serve, chiude o rallenta quello che non stai usando.

![Il widget di Flux in diversi stili e stati](docs/widget.png)

*Immagini generate con dati di esempio.*

## Cosa fa

**Widget (piccolo e medio)**
- Percentuale, autonomia rimanente e un consiglio breve.
- In carica: «Carica lenta» sotto i 60 W, «Carica a N W» da 60 a 89 W, da 90 W in su «quanto dureresti se stacchi» con i watt.
- Un cerchietto gira accanto all'autonomia mentre viene ricalcolata.
- Tasti Casa, Esco, Gioco, Chat e l'ingranaggio per le impostazioni. Il widget medio mostra anche le app che consumano, con una ✕ per chiuderle.
- Personalizzabile: disegno (Impatto, Anello, Barra), sfondo (vetro, sfumato, colore pieno), colore, numero grande, spessore, barra e cosa mostrare.

**Modalità**
| Modalità | Cosa succede |
|---|---|
| **Casa** | Il risparmio energetico si accende solo dal 50% in giù. |
| **Esco** | Risparmio energetico rigido finché non lo togli tu; le app ferme si chiudono prima. |
| **Gioco** | Si somma a Casa o a Esco, dura 3 ore e non chiude i giochi. |

**Chiusura e rallentamento automatici**
- A batteria chiude le app ferme da 15 minuti (10 con Esco), senza chiedere. In carica, dopo il numero di ore scelto (3 di base).
- Prima della chiusura rallenta le app che lavorano in sottofondo; tornano normali appena le riapri.
- Non tocca le app della lista **App da non chiudere mai**, che scegli tu in Preferenze con «Aggiungi app…», anche se sono spente. La prima volta Flux ci mette quelle installate di musica, messaggi e chiamate, Claude, Terminale, iTerm, Xcode, Final Cut, Logic, FineTune e Stats: puoi toglierle.
- Le app che riproducono, registrano o scaricano sono considerate in uso (i giochi no).
- I processi di Roblox, Steam, Minecraft ed Epic rimasti in sottofondo senza finestra vengono terminati.

**Processi di macOS bloccati**
A batteria (o con Esco), se uno di questi resta al massimo per almeno quattro minuti, Flux interviene senza chiedere, al massimo una volta l'ora:
- `siriactionsd` (Comandi Rapidi e Siri) viene riavviato; un comando rapido lungo in esecuzione in quel momento si interrompe.
- `mediaanalysisd`, `photoanalysisd`, `suggestd` e `corespotlightd` vengono solo spostati sui core a basso consumo.

> [!WARNING]
> La chiusura automatica è attiva fin dal primo avvio. Salva i tuoi lavori e, in **Preferenze → App da non chiudere mai**, aggiungi quelle importanti. Puoi anche spegnerla del tutto.

**Resoconto**
Carica delle ultime 24 ore, consigli sulla ricarica, consumo stimato per app e quanto hai recuperato chiudendo quelle inutili.

<p align="center">
  <img src="docs/resoconto.png" width="420" alt="La pagina Resoconto di Flux">
</p>

**Chat**
Scrivi in italiano: «oggi sto a casa», «torno alle 19», «quanto mi dura?», «chiudi Roblox», «cosa hai chiuso?».

## Requisiti

- macOS 26 o successivo (Apple Silicon o Intel).
- Le funzioni di intelligenza artificiale richiedono Apple Intelligence attiva; senza, comandi e consigli di base restano disponibili.
- Provata su MacBook Pro 14" con M4 Pro e macOS 27. Su altri Mac non è stata verificata.

## Installazione

### Dalla release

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
- **Notifiche:** facoltative. L'app non è firmata con un certificato Apple e macOS può rifiutarle: in quel caso quello che Flux fa lo leggi in chat con «cosa hai fatto?».
- **Risparmio energia:** si attiva da **Preferenze → Attiva** e chiede la password del Mac una sola volta. Crea `/etc/sudoers.d/batteriasana`, che permette di eseguire senza password solo alcuni comandi `pmset`: modalità energia, spegnimento dello schermo e Power Nap. Non tocca la luminosità. In alternativa c'è `abilita-energia.command`, che non include Power Nap.
- **Limite di carica:** Flux non lo cambia direttamente. Lancia i comandi rapidi `Flux 80`, `Flux 90` o `Flux 100`, che devi creare tu in Comandi Rapidi. Senza, imposta il limite dalle impostazioni Batteria di macOS.

## Privacy

- Impostazioni, resoconto e abitudini d'uso delle app restano sul Mac.
- Le domande libere in chat usano il modello Apple sul dispositivo. Se sul Mac è disponibile il comando `fm` di macOS e ne hai accettato le condizioni, vengono invece inviate a **Apple Private Cloud Compute**, insieme ai dati di batteria, app più pesanti e impostazioni quando la domanda li riguarda.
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
| `App/` | Applicazione: impostazioni, chat, resoconto, ottimizzazione |
| `Widget/` | Estensione widget |
| `Shared/` | Logica e disegno condivisi |
| `Test/` | Programmi di prova |
| `tools/` | Generatore del progetto Xcode e dell'icona |

Il progetto è nato come «Batteria Sana»: identificativo dell'app, cartella dati e schema `batteriasana://` mantengono quel nome, così impostazioni e widget restano al loro posto.
