<!-- =============================================================================
ARMOR-IOS-CONTROL
Copyright (C) JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/ARMOR_BANNER.svg" alt="Banner di ARMOR-IOS-CONTROL" width="100%">
</p>

# 📱 ARMOR-IOS-CONTROL

<p align="center">
  <a href="README.md">🇺🇸 English</a> |
  <a href="README_spa.md">🇪🇸 Español</a> |
  <a href="README_fra.md">🇫🇷 Français</a> |
  🇮🇹 <b>Italiano</b> |
  <a href="README_deu.md">🇩🇪 Deutsch</a> |
  <a href="README_zho.md">🇨🇳 简体中文</a> |
  <a href="README_jpn.md">🇯🇵 日本語</a> |
  <a href="README_por.md">🇵🇹 Português</a>
</p>

### Client operatore per iPhone di ARMOR-SERVER: stato, armamento, allarmi, centrali di allarme, telecamere e assistente, in otto lingue

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 o successiva">
  <img src="https://img.shields.io/badge/Language-Swift-f05138.svg" alt="Linguaggio">
  <img src="https://img.shields.io/badge/UI-SwiftUI-0a84ff.svg" alt="UI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Lingue">
  <img src="https://img.shields.io/badge/Tests-731%20passing-2ea44f.svg" alt="Test">
  <img src="https://img.shields.io/badge/Version-0.1.9-0f6cbd.svg" alt="Versione">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturità">
</p>

---

**Controllo di onestà - cosa funziona oggi:** le regole dell'app (collegamento al server, lettura delle risposte, scelta dell'indirizzo, blocco del telefono, cassaforte della sessione, fiducia nel certificato, politica degli allarmi, casi d'uso, taglio dell'MJPEG) sono il pacchetto Swift `ArmorCore`, coperto da 731 test unitari che girano con `swift test` su macOS o Linux, e `tools/ios_lint.py` controlla la struttura, le otto tabelle delle lingue e il contratto senza Mac. Ciò che **non** è ancora provato: le schermate SwiftUI e le parti che richiedono un iPhone (Face ID, portachiavi, regole del certificato, telecamera dal vivo, push con Firebase) non sono state compilate in Xcode né eseguite su un dispositivo. L'app funziona inoltre da un capo all'altro con un server simulato e un orologio simulato, tagli e guasti compresi (prova: simulatore).

---

## 📋 In breve

| | |
|---|---|
| Versione | `0.1.9` |
| Maturità | Impalcatura |
| Ruolo | Client operatore per iPhone di ARMOR-SERVER (famiglia: Clients, padre: ARMOR-SERVER) |
| Tecnologia | Swift 5.9+ / SwiftUI, iOS 16+ |
| Test | 731 (`swift test`) |
| Lingue | 8 (1793 frasi per lingua, verificate da `ios_lint.py`) |
| Gira su | Un iPhone con iOS 16+; i test girano su macOS o Linux |
| Su hardware reale | Non ancora eseguito su un iPhone né su un Apple Watch; le regole sono testate su Linux e l'app funziona con un server e un orologio simulati |
| Simulazione | Un server simulato (`SimulatedServer`) e un orologio simulato (`SimulatedWatch`) fanno funzionare l'app da un capo all'altro senza hardware; i test di scenario guidano il controller reale |
| Licenza | GPL-3.0-or-later |

**Vai a:** [Panoramica](#-panoramica) · [Architettura](#-architettura) · [Sicurezza](#-sicurezza-e-protezione) · [Interfacce](#-interfacce) · [Configurazione](#-configurazione) · [Avvio rapido](#-avvio-rapido) · [Test](#-test) · [Problemi](#-risoluzione-dei-problemi) · [Struttura](#-struttura-del-repository) · [Correlati](#-progetti-correlati)

## 🚦 Stato del progetto

Ogni riga è una parte di questo repository e il semaforo dice a che punto è oggi. È scritta in base a ciò che il repository può mostrare (test, compilazioni, esecuzioni), non a ciò che è previsto.

🟢 Fatto e verificato · 🟡 Funziona, con limiti noti · 🟠 Fatto a metà o non ancora verificato · 🔴 Non fatto o non funzionante

| Area | Stato | Cosa significa qui |
|---|---|---|
| Software | 🟡 | Le regole dell'app sono un pacchetto Swift (`ArmorCore`) e l'app SwiftUI è compilata per il simulatore dalla CI su macOS; non ha girato su un iPhone. |
| Test | 🟡 | Superano 731 test unitari con `swift test` su macOS o Linux, e `tools/ios_lint.py` controlla la struttura, le tabelle delle otto lingue e il contratto senza un Mac; nessun test gira su un dispositivo. |
| Interfaccia | 🟠 | Le schermate SwiftUI sono compilate per il simulatore dalla CI su macOS ma non sono state eseguite su un iPhone. |
| Hardware | 🟠 | Non ha girato su un iPhone né su un Apple Watch; l'app funziona da un capo all'altro con un server simulato e un orologio simulato, tagli e guasti compresi (prova: simulatore), e la prova su un iPhone e un orologio reali resta da fare. |
| Sicurezza | 🟠 | Il blocco del telefono, il deposito della sessione e la fiducia nel certificato sono regole provate su Linux; Face ID, il portachiavi e le regole del certificato non sono stati eseguiti su un dispositivo. |
| Integrazione | 🟠 | La telecamera dal vivo e il push tramite Firebase non sono stati provati; il collegamento al server e il parsing sono provati contro il contratto condiviso. |
| Documentazione | 🟡 | Otto lingue e il registro delle modifiche sono aggiornati. |

## 🎯 Panoramica

* **Accedi con il login del server stesso:** gli indirizzi di casa (in casa e fuori), utente e password; la password crea una sessione HttpOnly e non viene mai conservata sul telefono; con **Ricordami** viene conservato solo il nome utente (nel portachiavi di questo telefono, mai nel backup). Il ruolo **viewer** guarda soltanto: ogni pulsante che cambia qualcosa è spento.
* **Due indirizzi:** quello privato sul Wi-Fi di casa, quello per fuori (un nome DNS dinamico o la VPN) con i dati mobili; se uno non risponde si prova l'altro e il messaggio dice cosa non va.
* **Blocco con il telefono:** Face ID, Touch ID o il codice prima di armare, disarmare, silenziare una sirena, sbloccare e gli altri ordini critici (attivo di default solo con Face ID o Touch ID) e, se lo attivi, per aprire l'app. Il tuo amministratore può imporlo, mai abbassare ciò che hai scelto; un telefono senza codice non resta mai fuori e la schermata di blocco offre sempre di accedere con la password. Facoltativamente (disattivato, con avviso) la sessione salvata è leggibile solo con il telefono sbloccato.
* **Armare e disarmare** dopo il controllo di ciò che resterebbe cieco o rumoroso, con il PIN per disarmare; **allarmi** da confermare, con contatore; le **centrali di allarme** (armare fuori o in casa, disarmare, silenziare la sirena) e lo **storico**; **dispositivi** con Acceso / Spento e conferma per circuiti e critici.
* **Il dettaglio di un allarme:** come l'app Android: il pulsante Dettagli di un allarme apre un foglio con gravità, origine, ora e stato e tutti i fatti che porta con la loro etichetta nella lingua dell'app (la tabella è quella del contratto, letta nella libreria di base); un fatto che la tabella non conosce viene mostrato così com'è.
* **Telecamere** tramite il server (l'app non ha mai la password della telecamera): una griglia in cui girano solo le immagini visibili, una vista completa con croce direzionale per muovere la telecamera e foto, e un flusso richiesto di nuovo con attese crescenti se si interrompe.
* **Avvisi a tua scelta:** silenziare tutto o mostrarlo senza suono; disattivare gravità e tipi (un allarme critico non viene mai nascosto, salvo con l'interruttore che silenzia tutto); un file audio tuo per ogni gravità e ogni tipo, con pulsante di riproduzione; e la voce che dice gli allarmi (donna, uomo, età, stile, velocità, avvisi di bassa gravità), con pulsante di prova. Una telecamera con due obiettivi in un'unica immagine appare come due finestre. Gli avvisi compaiono anche con l'app aperta (un banner e il suono dell'avviso); quanto hai scelto per nascondere o silenziare un avviso viene comunque prima.
* **L'assistente:** comandi scritti (il microfono della tastiera detta) e, solo se lo attivi nelle impostazioni (spento per impostazione predefinita), un comando vocale con un suo pulsante, con una conferma legata a te per armare e disarmare, dietro il blocco.
* **Fiducia nel certificato:** la chiave del certificato dell'installazione viene ricordata la prima volta o associata con il QR di Studio; se cambia, la connessione viene rifiutata e ti viene detto.
* **Otto lingue** (inglese, spagnolo, tedesco, francese, italiano, giapponese, cinese e portoghese del Portogallo), scelte in *Altro > Lingua* o seguendo il telefono, con un aiuto per ogni schermata.
* **Configurare un nodo di campo via Bluetooth e il suo codice di abbinamento:** Altro > Configura un nodo trova i nodi che si annunciano, accede con un utente del nodo o crea il suo amministratore con il codice di configurazione e imposta nome, Wi-Fi, indirizzo, broker e modalità Bluetooth; poi cerca di nuovo il nodo e dice se è entrato nella rete o perché no. Mostra il codice QR di un nodo (il suo nome e l'indirizzo del server, senza segreti) e ne legge uno con la fotocamera. Segue l'app Android; le regole sono testate, la radio e la fotocamera non sono state provate su un iPhone.
* **La salute dei nodi:** Altro > Salute dei nodi (operatori e amministratori) mostra ciò che ogni nodo riferisce (tempo di attività, motivo del riavvio, memoria, collegamento, ultimo errore) e gli avvisi sollevati dal server, con i nodi da guardare per primi.
* **Controllo dei nodi (amministratori):** Altro > Controllo dei nodi riavvia, mette in pausa, riprende, mette in attesa, identifica, chiede una diagnosi o attiva e termina la manutenzione di un nodo o di tutti; gli ordini delicati chiedono di riscrivere il nome del nodo, e la riga di ogni nodo mostra fin dove è arrivato. Nulla cancella impostazioni o credenziali né spegne un nodo.
* **Il configuratore di un nodo, nell'app:** Altro > Configura i nodi apre la pagina propria del nodo (dal suo indirizzo nella rete di casa, o tramite il server da qualsiasi posto), limitata a quel nodo. Salvare un file dalla pagina (l'esportazione delle impostazioni) non è ancora portato. Quando il server serve i pannelli dei nodi da un'origine propria, l'app gli chiede un biglietto monouso e apre il pannello lì, confermando la tua identità se il server lo richiede.
* **I dispositivi che si collegano e la mappa del radar:** *Allarmi > Connessioni* elenca i dispositivi e le app visti dal server; *Altro > Radar* disegna il sito come l'ha progettato Studio, in 2D, con le persone seguite dai radar (la vista 3D dell'app Android non è ancora portata).
* **Presenza e una foto nell'avviso (entrambe spente finché non le scegli):** un interruttore lascia che il telefono dica al server solo la parola *in casa* o *fuori* quando attraversa il cerchio del promemoria all'uscita (il luogo non lascia mai il telefono; il server deve avere attiva l'opzione «Presenza per persona»); un altro aggiunge all'avviso di una telecamera che non risponde più la sua foto, richiesta al tuo server e mai tramite un servizio push.
* **Nascondere il testo degli avvisi (spento finché non lo scegli):** l'avviso dice solo che ce n'è uno nuovo, anche con il telefono sbloccato; testo e foto si vedono aprendo l'app. La voce degli allarmi dice allora solo che c'è un nuovo avviso. Per i push che arrivano ad app chiusa lo fa un'estensione di servizio delle notifiche, che richiede una firma con il gruppo di app. Non provato su un iPhone.
* **Aggiornare la macchina dal telefono (amministratori):** Altro > Aggiorna la macchina mostra se il server e l'assistente lo consentono (disattivato per impostazione predefinita: con l'interruttore spento non offre nulla), elenca i programmi aggiornabili, mostra un'anteprima con la versione installata e quella pubblicata e un piano monouso con conto alla rovescia, e lo applica dopo aver digitato il nome del progetto, con la tua prova d'identità e il codice monouso dell'amministratore; i passaggi e il registro del lavoro si seguono dal vivo e ogni rifiuto del server è detto in parole semplici.
* **Modalità di inserimento del server (Fuori casa, In casa, Notte):** quando il server ha attive le modalità di inserimento (Studio, Configurazione > Sicurezza), il pulsante di inserimento della schermata di stato apre un selettore per inserire in una modalità, passare dall'una all'altra o disinserire; una modalità senza nulla di assegnato chiede conferma, un passaggio a una modalità che protegge meno chiede il PIN come disinserire, e lo stato mostra la modalità in vigore. L'inserimento da disinserito esegue prima il controllo prima dell'inserimento, come un inserimento semplice. Con le modalità spente l'app inserisce e disinserisce come prima. Segue l'app Android; il codice e i suoi test sono scritti e non sono stati compilati né provati su un iPhone.
* **Solare, batterie e rete elettrica, per amministratori e operatori:** Altro > Solare mostra i totali (sole, consumo, stato di carica, rete) e ogni inverter e batteria con i suoi valori, celle, contatori e registro eventi; Altro > Elettrica mostra l'ingresso di rete, i circuiti e i bus in continua con i commutatori; Altro > Manutenzione delle batterie (solo amministratori) offre le operazioni semplici su una batteria Pylontech in due passi (il nodo controlla, la schermata mostra esattamente cosa verrà fatto e si scrive solo dopo aver digitato di nuovo il numero di serie). Le schermate chiedono di nuovo ogni pochi secondi, con un ritmo tenuto in un file di configurazione. Segue l'app Android; il codice e i suoi test sono scritti e non sono stati compilati né provati su un iPhone. Ogni modulo di batteria mostra il suo stato in icona, parola e colore e tutte le sue celle (tensione e barra), con un lampeggio leggero in caso di guasto che resta fermo con Riduci movimento.
* **Meteo, rete, ricerca di nodi, servizi e sicurezza:** Altro > Meteo mostra il tempo di un luogo scelto (adesso, la pioggia dell'ora successiva, 48 ore, dieci giorni, aria, polline, sole e luna) con un radar di pioggia e nuvole in diretta; solo le coordinate del luogo lasciano il telefono e il server non interviene. Altro > Rete mostra internet, i dispositivi, le interruzioni e ciò che è cambiato; le schermate Solare ed Elettrica hanno un pannello che cerca nodi sulla rete. Altro > Servizi elenca i programmi e i nodi di campo, attivi o no. Altro > Sicurezza gestisce il secondo fattore dell'account, le sessioni aperte e come il server vede il telefono (per gli amministratori anche la VPN di casa e l'indirizzo dinamico; la chiave privata di un dispositivo si mostra una volta, non viene mai conservata e copiarla è disattivato salvo che le impostazioni lo permettano). Un allarme solare, di batteria o elettrico apre la sua schermata dal dettaglio. Segue l'app Android; il codice e i suoi test sono scritti e non sono stati compilati né provati su un iPhone.
* **Tutto il sistema nella schermata di stato e una finestra per gli allarmi:** la schermata di stato conta i nodi di ogni tipo (radar, solare, elettrico, centrale d'allarme, pannello a muro), non solo i nodi radar del flusso in diretta, e un tocco apre il loro stato di salute; finché un allarme aspetta una persona, un banner pulsa su tutte le schermate tranne gli allarmi (rosso e rapido se critico, ambra per gli altri, fermo se il telefono è impostato per meno movimento), dice qual è l'allarme peggiore e quanti aspettano, e permette di aprire gli allarmi, confermare dal banner o chiuderlo fino all'arrivo di un altro allarme. Il telefono comunica inoltre al server la lingua dell'app quando si registra per il push, così l'avviso è scritto in quella lingua. Segue l'app Android; il codice e i suoi test sono scritti e non sono stati provati su un iPhone.
* **Aprire la telecamera da un avviso, e un widget in arrivo:** un avviso su una telecamera (una che ha smesso di rispondere, o un allarme sollevato da una telecamera) porta l'azione «Apri telecamera»; toccandola l'app passa alla sezione Telecamere con quella telecamera a schermo intero. Ciò che dice un widget della schermata Home (inserito, disinserito o nessun dato) è pronto nel nucleo nelle otto lingue, e il suo sorgente aspetta in `docs/widget` che un Mac lo costruisca come target; come il tile dell'app Android, mostra soltanto e apre l'app, non inserisce né disinserisce mai. Segue l'app Android; il codice e i suoi test sono scritti e non sono stati provati su un iPhone.
* **Un telefono fidato, spento finché non lo accendi:** quando l'amministratore lo consente in Studio, un interruttore in Altro > Blocco con il telefono fa creare al telefono una coppia di chiavi nel Secure Enclave (non si può esportare e funziona solo a telefono sbloccato), registrare la metà pubblica sul server e rinnovare la sessione firmando una sfida monouso invece di chiedere di nuovo la password e il codice. Un telefono che il server non conosce più dimentica il suo identificativo, un telefono bloccato riprova più tardi, e spegnere l'interruttore o uscire fa dimenticare il telefono al server. Segue l'app Android; le regole sono provate con un server finto e una chiave finta, e il Secure Enclave in sé non è stato provato su un iPhone.
* **Gli allarmi su un Apple Watch, spenti per impostazione predefinita:** un interruttore nelle impostazioni della voce degli allarmi invia gli avvisi che vedresti (solo il titolo e il testo, mai uno che hai scelto di nascondere) a un orologio associato che esegue l'app Apple Watch di ARMOR-WATCH, il quale può confermare un allarme con un tocco; il telefono agisce su quella conferma solo per un avviso appena inviato, una volta, con la propria sessione. I messaggi sono quelli del contratto di ARMOR-WATCH, gli stessi che l'app Android invia a un orologio Wear OS, e sono provati su un Mac in CI; l'app Apple Watch viaggia dentro questa app (il progetto Xcode la incorpora e la CI compila entrambe per il simulatore) e nulla è mai stato eseguito con un orologio reale.
* **Grafici solari richiudibili:** la schermata Solare disegna lo storico che ARMOR-SERVER conserva dell'intero banco, di ogni pacco, di ogni batteria con le sue celle e di ogni inverter, da 1 ora a 30 giorni, in sezioni che il telefono ricorda. Compilato e provato solo dalla CI; non eseguito su un iPhone.
* **Modalità manutenzione delle batterie (amministratori e operatori; non ancora compilata: in attesa di un Mac):** Altro > Modalità manutenzione delle batterie mette un gruppo in servizio mentre un modulo viene tolto per un po', per sempre, sostituito, aggiunto o spostato in un altro gruppo o nodo, così un gruppo che smette di riferire non viene scambiato per guasto. Apri una sessione (il modulo dall'elenco o dalla sua etichetta, letta con la fotocamera), segui le fasi, leggi gli avvisi prima del primo passo, rispondi alle domande del nodo e registri una batteria nuova solo leggendo la sua etichetta (mai digitata, e mai due volte: un seriale che è altrove viene rifiutato). Una batteria che si sposta sono due sessioni collegate, e una rimasta in viaggio viene elencata e segnalata in alto. Una batteria senza seriale leggibile riceve una chiave che inventi tu, che inizia con `SYN-`. L'Apple Watch è avvisato di ogni evento e lo schermo te lo ricorda ogni ora quando il tempo è scaduto (mai un allarme). Non viene mai inviato nulla a una batteria.

## 🧩 Ruolo in A.R.M.O.R.

ARMOR-IOS-CONTROL è la finestra dell'iPhone sullo stesso [ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER) che usano [ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO) e [ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL): legge e ordina attraverso di esso e nient'altro, e parla lo stesso contratto dell'app Android.

| Nome | Come | A cosa serve |
|---|---|---|
| ARMOR-SERVER | HTTP `/api/v1`, MJPEG | Tutto ciò che l'app legge e ordina; non parla con nient'altro |
| ARMOR-ANDROID-CONTROL | stesso contratto | `ios_lint.py` verifica che l'app chiami solo percorsi chiamati dal client Android |
| ARMOR-STUDIO | QR | Associa la chiave del certificato dell'installazione |

## 🏛️ Architettura

<p align="center">
  <img src="images/architecture.svg" alt="Architettura di ARMOR-IOS-CONTROL: chi lo chiama, cosa contiene e da cosa dipende" width="100%">
</p>

## 🔒 Sicurezza e protezione

| Minaccia | Difesa |
|---|---|
| La password sul telefono | Mai salvata: *Ricordami* conserva solo il nome utente, nel Keychain di questo telefono e mai nei backup; la sessione è un cookie HttpOnly del server |
| Un ordine critico con il telefono in altre mani | Face ID, Touch ID o il codice prima di inserire, disinserire, silenziare una sirena, sbloccare e gli altri ordini critici; l'amministratore può imporlo, mai abbassare la tua scelta; un telefono senza codice non resta mai escluso |
| Un certificato cambiato o falsificato | La chiave del certificato dell'installazione viene ricordata la prima volta o associata con il QR di Studio; se cambia, la connessione è rifiutata e ne sei avvisato |
| La password inviata in chiaro | HTTP in chiaro solo per un indirizzo di rete privata o loopback (`NSAllowsLocalNetworking`); tutto il resto richiede https, altrimenti l'app rifiuta di inviare la password |
| Una password di telecamera sul telefono | Le telecamere passano dal server: l'app non ha password di telecamera né indirizzo RTSP |
| Un visualizzatore cambia qualcosa | Il ruolo *visualizzatore* guarda soltanto: ogni pulsante che cambia qualcosa è spento; il server lo ricontrolla |
| L'assistente inserisce o disinserisce per errore | Comandi scritti (il microfono della tastiera detta), o un comando vocale solo se lo attivi (spento per impostazione predefinita); inserire e disinserire richiedono una conferma legata a te, dietro il blocco del telefono |

I testi dei permessi (Face ID, rete locale, Bluetooth, fotocamera, microfono e posizione, anche "sempre") esistono in tutte e otto le lingue. La posizione è chiesta solo per il promemoria all'uscita di casa; non esce dal telefono, tranne la parola a casa o fuori se attivi la condivisione della presenza. Nulla di tutto ciò è girato su un iPhone: Face ID, il Keychain e le regole del certificato non sono testati su un dispositivo. Leggi [docs/CLIENT_BOUNDARY.md](docs/CLIENT_BOUNDARY.md) e [SECURITY.md](SECURITY.md).

## 🔌 Interfacce

È un client: chiama 81 percorsi di ARMOR-SERVER (`tools/ios_lint.py` li conta e verifica che li chiami anche il client Android) e taglia il flusso MJPEG delle telecamere con un parser proprio (`MjpegParser.swift`).

| Parte | Cosa imposta |
|---|---|
| Due indirizzi | Quella privata sul Wi-Fi di casa e quella per fuori (un nome DNS dinamico o la VPN) con i dati mobili; se una non risponde si prova l'altra e il messaggio dice cosa è fallito (`Reach.swift`, `Connector.swift`) |
| Telecamere | Una griglia dove girano solo le immagini a schermo, una vista completa con un pad per muovere la telecamera e un'istantanea, e un flusso richiesto di nuovo con attese crescenti se cade |
| Push | Gli allarmi raggiungono un'app chiusa solo via push (`Push.swift`, Firebase), e solo se il server ha il push attivo e l'installazione porta il proprio `GoogleService-Info.plist`; non provato |

## ⚙️ Configurazione

| Nome | Valore | Cosa imposta |
|---|---|---|
| iOS | 16.0+ | Versione minima, definita in `project.yml` |
| Xcode / Swift | 15+ / 5.9+ | Per compilare l'app / per eseguire i test |
| `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` | 0.1.9, 13 | La versione dell'app, da `project.yml` |
| `GoogleService-Info.plist` | per il push | Il file proprio dell'installazione, mai conservato nel repository |
| `pins_strict_chain` | on | Richiedere anche che la catena del server porti allo stesso certificato conservato all'abbinamento (firmato anello per anello); un abbinamento precedente resta valido, con un avviso. Un interruttore nel pannello di abbinamento dei certificati lo spegne |
| `scheme_memory` | attivo | A un host che ha risposto in https non si invia nulla in http non cifrato; si dimentica quando si cambia l'indirizzo nelle impostazioni o si dimenticano i certificati salvati |

Nell'app: i due indirizzi, *Ricordami*, il blocco del telefono e la lingua (le otto lingue o seguire il telefono) in *Altro > Lingua*.

## 🚀 Avvio rapido

**Requisiti:** un Mac con Xcode 15+ e iOS 16+ per compilare l'app; Swift 5.9+ (macOS o Linux) per i test; Python 3.11 per le verifiche.

```sh
swift test                  # 731 tests of ArmorCore (macOS or Linux)
python tools/ios_lint.py    # structure, eight languages, contract (any system)
xcodegen generate           # then open ARMOR-IOS-CONTROL.xcodeproj in Xcode (on a Mac)
```

Il progetto Xcode si genera da `project.yml` con XcodeGen. Scegli un team di firma, aggiungi l'icona dell'app e, per il push, il `GoogleService-Info.plist` dell'installazione (mai conservato nel repository). Vedi il [confine del client](docs/CLIENT_BOUNDARY.md).

**Un iPhone senza account Apple Developer:** il workflow manuale *iOS unsigned build* (Actions > Run workflow) compila l'app per il simulatore e impacchetta un IPA senza firma; entrambi restano come artefatti, con il loro SHA-256 nel riepilogo dell'esecuzione. Scarica l'IPA, controlla la sua somma di controllo e firmalo tu con il tuo Apple ID in AltStore o Sideloadly (My Apps > + > l'IPA): la firma dura 7 giorni e si rinnova dallo stesso strumento, e le notifiche push non funzionano in una build firmata così. Niente di tutto questo è stato eseguito su un iPhone reale.

## 🧪 Test

```sh
swift test                  # macOS or Linux
python tools/ios_lint.py    # any system, no Mac needed
python -I tools/armor_ci_validate.py
```

| File di test | Test | Cosa copre |
|---|---|---|
| `ControllerTests.swift` | 15 | I casi d'uso del controller |
| `ClientTests.swift` | 15 | Il collegamento al server e la sua interpretazione |
| `LockTests.swift` | 12 | Il blocco del telefono |
| `ModelsTests.swift` | 12 | I modelli letti dal server |
| `ReachTests.swift` | 11 | La scelta tra i due indirizzi |
| `SecurityTests.swift` | 8 | Il deposito della sessione e la fiducia nel certificato |
| `EndpointTests.swift`, `MjpegTests.swift`, `TranslatorTests.swift` | 7 + 10 + 7 | La lettura degli indirizzi, il taglio MJPEG e il traduttore |
| `ResponseLimitTests.swift` | 2 | La risposta più lunga che l'app accetta da un server |
| `SimulationScenarioTests.swift` | 18 | L'app da un capo all'altro con un server simulato e un orologio simulato: accesso, inserimento, allarmi, un allarme confermato sull'orologio, tagli e rifiuti |
| `OpenCameraTests.swift`, `TrustedPhoneTests.swift`, `AlarmBannerTests.swift` | 8 + 18 + 10 | L'azione telecamera di un avviso, il telefono fidato (le sue regole, con un server finto e una chiave finta) e la finestra d'allarme |
| `ElevationFormTests.swift`, `QrImageTests.swift` | 3 + 5 | Il foglio della nuova prova d'identità e il QR code di abbinamento disegnato e riletto come immagine (i 5 del QR richiedono un Mac) |
| `NodeBleTests.swift`, `NodeHealthTests.swift` | 17 + 5 | Il canale Bluetooth di un nodo (trame, richieste, codice di configurazione, impostazioni, SHA-256) e la salute dei nodi |
| `SessionAndScreensTests.swift` | 14 | Le schermate non affermano nulla di non letto: stato e permessi letti uno per uno, allarmi in ritardo ancora in corso, passaggio tra i due indirizzi, coda dell'orologio, pulsanti delle notifiche |
| `NodeControlTests.swift`, `ConnectionsTests.swift`, `NodePanelTests.swift`, `SiteDesignTests.swift` | 8 + 2 + 6 + 11 | Il controllo dei nodi, le connessioni, l'indirizzo della pagina di un nodo e la mappa del radar |
| `PolicyTests.swift`, `AlarmCodesTests.swift`, `AlarmFactsTests.swift` | 6 + 4 + 7 | La politica degli allarmi e i codici di allarme |
| `SolarTests.swift`, `BatteryTests.swift`, `ElectricalTests.swift`, `ScreenPollingTests.swift`, `EquipmentClientTests.swift`, `AlarmRouteTests.swift`, `NetworkTests.swift`, `WeatherTests.swift`, `ServicesSecurityTests.swift` | 14 + 10 + 5 + 3 + 10 + 2 + 9 + 11 + 8 | Solare, batterie, rete elettrica e chiamate del client |

I 731 test usano dati di un server reale. `tools/ios_lint.py` passa senza Mac: 133 file Swift, 1793 frasi in 8 lingue, 86 percorsi del server. Nessun test gira su un dispositivo.

## 🏗️ Compilazione e rilascio

Il progetto Xcode si genera da `project.yml` con XcodeGen: scegli un team di firma, aggiungi l'icona dell'app a `App/Resources/Assets.xcassets/AppIcon.appiconset` e, per il push, il `GoogleService-Info.plist` dell'installazione. Non è mai stato compilato in Xcode.

## 🩺 Risoluzione dei problemi

| Vedi | Perché | Fai |
|---|---|---|
| La connessione è rifiutata e ne sei avvisato | La chiave del certificato dell'installazione è cambiata | Associa di nuovo con il QR di Studio se l'hai cambiato di proposito |
| Nessuno dei due indirizzi risponde | Indirizzo errato, nessuna rete, o http verso un luogo fuori casa (rifiutato: la password non si invia in chiaro) | Controlla i due indirizzi; usa https fuori casa |
| `wrong_pin`, `pin_locked`, `pin_not_set` | Il server rifiuta il PIN di disinserimento; l'app mostra il codice nella tua lingua | Digita di nuovo il PIN o attendi la fine del blocco; impostalo in Studio |

## 📂 Struttura del repository

<p align="center">
  <img src="images/repository-structure.svg" alt="Struttura del repository di ARMOR-IOS-CONTROL" width="100%">
</p>

<details>
<summary>Versione testuale dell'albero</summary>

```text
ARMOR-IOS-CONTROL/
├── Sources/ArmorCore/                   le regole dell'app: un pacchetto Swift
├── App/                                 le schermate SwiftUI e le parti che richiedono un iPhone
├── Tests/                               731 test e dati di un server reale
├── docs/                                le guide di questo repository
├── tools/                               i controlli CI condivisi e gli strumenti del progetto
├── .github/                             workflow CI e modelli per issue e pull request
├── images/                              banner, icona e le due immagini di questo README
├── NoticeService/                       il servizio che nasconde il testo di un push su richiesta
├── Radar/                               la pagina radar della schermata del meteo
├── armor.project.json                   manifesto: versione, ruolo, maturità, comando di build
├── CHANGELOG.md                         cosa è cambiato in ogni versione
├── SECURITY.md SUPPORT.md LICENSE       politica di sicurezza, supporto e licenza
├── CONTRIBUTING.md CODE_OF_CONDUCT.md   come contribuire e il codice di condotta
├── Package.swift                        il pacchetto Swift: ArmorCore e i suoi test
├── project.yml                          XcodeGen: da qui si genera il progetto Xcode
└── .gitattributes .gitignore            impostazioni di Git
```

</details>

## 🗺️ Roadmap e limiti noti

**Limiti noti oggi**

* Nulla è girato su un iPhone: le schermate SwiftUI non sono state compilate in Xcode; Face ID, il Keychain, le regole del certificato, la telecamera dal vivo, i suoni degli avvisi, la voce e il push via Firebase non sono testati.
* Solo le regole (`ArmorCore`) sono testate, e solo su Linux.
* L'app non sorveglia in background: iOS non lascia che un'app chiusa interroghi il server.

**Prossimi passi**

* Compilare le schermate in Xcode e far girare l'app su un iPhone contro il banco di prova CM5.
* Provare Face ID, il Keychain, le regole del certificato, la telecamera dal vivo e il push.

## 🌍 Lingue

Il README e i testi esistono in inglese, spagnolo, francese, italiano, tedesco, cinese, giapponese e portoghese europeo.

## 🔗 Progetti correlati

**A.R.M.O.R.** (Autonomous Radar & Multimodal Observation Range) è un sistema di sicurezza perimetrale fatto di repository indipendenti. Ognuno ha la propria versione, i propri test e il proprio README; ecco la famiglia:

* **[ARMOR-COMMON](https://github.com/JuanenRac/ARMOR-COMMON)** - Contratti dei messaggi, validatori, vettori di conformità e tipi generati
* **[ARMOR-NODE-RADAR](https://github.com/JuanenRac/ARMOR-NODE-RADAR)** - Firmware del nodo di campo per ESP32-S3 con tre radar e un proprio pannello web
* **[ARMOR-NODE-SOLAR](https://github.com/JuanenRac/ARMOR-NODE-SOLAR)** - Protocolli di inverter e batterie solari e messaggi di un nodo gateway
* **[ARMOR-NODE-ELECTRICAL](https://github.com/JuanenRac/ARMOR-NODE-ELECTRICAL)** - Nodo elettrico: contatori, il messaggio delle letture della rete e le regole di manovra
* **[ARMOR-NODE-ALARM](https://github.com/JuanenRac/ARMOR-NODE-ALARM)** - Nodo e centrale d'allarme: zone, inserimento, ritardi, sirena e PIN, con il server o senza
* **[ARMOR-NODE-HMI](https://github.com/JuanenRac/ARMOR-NODE-HMI)** - Pannello touch: lo stato del sistema su uno schermo a parete, attivare e riconoscere gli allarmi, e la casa dell'assistente vocale
* **[ARMOR-NODE-SOLAR-HMI](https://github.com/JuanenRac/ARMOR-NODE-SOLAR-HMI)** - Schermo touch solare: batterie e inverter come li conosce ARMOR-SERVER (funziona sulla sua scheda reale)
* **[ARMOR-NETWORK](https://github.com/JuanenRac/ARMOR-NETWORK)** - La rete locale: i suoi dispositivi, internet e ciò che cambia
* **[ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER)** - Coordinatore centrale: telemetria, allarmi, dispositivi, letture solari e telecamere
* **[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO)** - Console web: telecamere, radar, allarmi, energia solare e progettista del sito 2D/3D
* **[ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL)** - Client Android dell'operatore con radar 2D/3D in tempo reale
* **ARMOR-IOS-CONTROL** (questo repository) - Client operatore per iPhone
* **[ARMOR-WATCH](https://github.com/JuanenRac/ARMOR-WATCH)** - Client orologio minimale: avvisi di allarme e conferma dell'allarme
* **[ARMOR-SERVER-AI](https://github.com/JuanenRac/ARMOR-SERVER-AI)** - Politica di inferenza visiva che spiega le sue decisioni e non agisce mai
* **[ARMOR-VISION](https://github.com/JuanenRac/ARMOR-VISION)** - Zone delle telecamere, maschere e regole di rilevamento per la Jetson Orin NX
* **[ARMOR-VOICE-AI](https://github.com/JuanenRac/ARMOR-VOICE-AI)** - Intenti vocali offline con una conferma impossibile da falsificare
* **[ARMOR-HARDWARE](https://github.com/JuanenRac/ARMOR-HARDWARE)** - Contenitori, elettronica e matrice di accettazione da banco
* **[ARMOR-DEVOPS](https://github.com/JuanenRac/ARMOR-DEVOPS)** - Distribuzione, banco di prova CM5, backup e TLS
* **[ARMOR-SIMULATOR](https://github.com/JuanenRac/ARMOR-SIMULATOR)** - Simulatore di telemetria offline con guasti ripetibili
* **[ARMOR-UPDATER](https://github.com/JuanenRac/ARMOR-UPDATER)** - Rileva, installa e aggiorna i repository stessi dell'ecosistema
* **[ARMOR-DOCS](https://github.com/JuanenRac/ARMOR-DOCS)** - Architettura, base di sicurezza e matrice delle capacità

## 📚 Documentazione

* [Confini del client](docs/CLIENT_BOUNDARY.md): cosa fa e non fa mai il client, e come compilarlo
* [Matrice delle capacità: cosa è provato e cosa no](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/CAPABILITY_MATRIX.md)
* [Catalogo dei progetti: versioni e dipendenze tra i repository](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/PROJECT_CATALOG.md)
* [Cronologia delle modifiche di questo repository](CHANGELOG.md)

## 🤝 Contribuire e comunità

* Prima di una pull request esegui `swift test` and `python tools/ios_lint.py` and `python -I tools/armor_ci_validate.py`: deve passare. Vedi [CONTRIBUTING.md](CONTRIBUTING.md) e il [codice di condotta](CODE_OF_CONDUCT.md).
* Il README esiste in otto lingue ed è generato dalle sorgenti in ARMOR-DOCS: una modifica al testo si fa lì.
* Una modifica a un messaggio tra componenti parte da ARMOR-COMMON.
* Non descrivere come funzionante su una scheda ciò che è stato solo compilato.
* Segnala una vulnerabilità in privato: [SECURITY.md](SECURITY.md). Domande, idee e segnalazioni: electrohobby3d@gmail.com ([SUPPORT.md](SUPPORT.md)).

## 👤 AUTORE

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 LICENZA

GPL-3.0-or-later - vedi [LICENSE](LICENSE).
