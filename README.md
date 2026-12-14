# Le Case della Follia — il Custode digitale

Versione digitale in Godot 4.7 di **Le Case della Follia (seconda edizione)**, il gioco cooperativo di investigazione
e orrore guidato da un'app. Qui il Custode è il gioco stesso: rigioca **gli scenari originali dell'app ufficiale**
(le stesse macchine a stati, gli stessi testi in italiano, le stesse scelte e le stesse prove), mentre dadi, carte,
segnalini, mostri e conti li gestisce il computer.

## Cosa c'è
- **24 indagini, 86 varianti**: gioco base (Fuga da Innsmouth, Il Ciclo dell'Eternità, Legami Infranti, Alta Marea,
  Il Male Nascosto, Riflessi Oscuri, Destini Intrecciati), Incubi Ricorrenti, Visioni dall'Oblio, Oltre la Soglia,
  Strade di Arkham, La Loggia del Crepuscolo, Viaggi Terrificanti, Il Sentiero del Serpente e gli scenari stampabili.
- **39 investigatori** con valori e capacità trascritti dalle carte italiane; compagni guidati dall'IA per i posti vuoti.
- **Grafica originale**: tessere, segnalini, persone e ritratti dell'app; carte oggetto, incantesimi e mostri del gioco.
- Prove con dadi (successo, lente, vuoto), indizi e concentrazione; danni, orrori, ferito e impazzito; condizioni.
- Mostri con statistiche delle tessere, movimenti, attacchi, elusione e prove di orrore dai testi dell'app.
- Fase dei Miti: eventi della storia in ordine di priorità, eventi dei Miti generici, mostri, prove di orrore, minaccia.
- Rompicapo a codice, regolamento completo a capitoli, tutorial guidato con una partita vera.
- Tavolo 2D con pan, zoom e rotazione anche col tocco (iPad).

## Come è fatto
- `scripts/motore.gd` — il Custode: interprete delle macchine a stati PlayMaker degli scenari (102 tipi di azione),
  regole, mostri e fase dei Miti.
- `scripts/regole.gd` — dadi e lettura dei testi dell'app (prove, soglie, «nega», danni, orrori, condizioni).
- `scripts/ia.gd` — gli investigatori guidati dall'IA.
- `scripts/main.gd`, `tavolo.gd`, `disegno_tavolo.gd` — interfaccia e tavolo.
- `scripts/regolamento.gd`, `tutorial.gd` — regolamento e tutorial.
- `data/` — catalogo, scenari e testi compressi, investigatori, mostri, oggetti, incantesimi.

## Rigenerare i dati
Il materiale di partenza (app ufficiale per Mac/iPad e modulo TTS) è sul Mac in `Desktop/Ludoteca/Le Case della Follia`.
1. `tools/estrai_scenari.py <pacchetto scenarios dell'app> <cartella>` — scene e macchine a stati in JSON.
2. `tools/prepara_dati.py <cartella di lavoro>` — catalogo, testi, scenari compressi e grafica nel progetto.
3. `python3 tools/controlla_glifi.py` — nessun carattere mancante nei font.

## Prove
- `godot --headless --path . res://tests/sim.tscn -- corto round=12` — una partita automatica per ogni scenario.
- `xvfb-run godot --path . res://tests/foto.tscn` — schermate dell'interfaccia in `build/foto/`.

## Pubblicazione
Solo su richiesta: Actions → Pubblica → Run workflow, oppure un commit con `[pubblica]` nel messaggio.
La ludoteca privata su Cloudflare prende il pacchetto da GitHub.

Materiale di gioco © Fantasy Flight Games: uso personale, nella ludoteca privata.
