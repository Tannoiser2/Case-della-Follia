extends RefCounted
## Regolamento completo di Le Case della Follia (seconda edizione) adattato alla versione digitale.
## Impaginato per capitoli e pagine: niente barre di scorrimento.

const I_F = "[img=24]res://assets/icone/forza.png[/img]"
const I_A = "[img=24]res://assets/icone/agilita.png[/img]"
const I_O = "[img=24]res://assets/icone/osservazione.png[/img]"
const I_S = "[img=24]res://assets/icone/sapienza.png[/img]"
const I_I = "[img=24]res://assets/icone/influenza.png[/img]"
const I_V = "[img=24]res://assets/icone/volonta.png[/img]"
const I_SU = "[img=24]res://assets/icone/successo.png[/img]"
const I_L = "[img=24]res://assets/icone/lente.png[/img]"
const I_AZ = "[img=24]res://assets/icone/azione.png[/img]"

var capitoli: Array = [
	["Il gioco", [
		"[b]Le Case della Follia[/b] è un gioco cooperativo di investigazione e orrore ambientato negli anni '20, nell'universo di H. P. Lovecraft. Da 1 a 5 investigatori esplorano luoghi inquietanti, raccolgono indizi, affrontano mostri e cercano di sventare un piano sovrannaturale prima che sia troppo tardi.\n\nNel gioco da tavolo un'applicazione fa da [b]Custode[/b]: racconta la storia, rivela la mappa, muove i mostri e risolve gli eventi. In questa versione digitale il Custode è il gioco stesso, che usa [i]gli stessi scenari, gli stessi testi e le stesse scelte[/i] dell'app ufficiale, mentre tutto il resto (dadi, carte, segnalini, conti) lo gestisce il computer.",
		"[b]Vincere e perdere[/b]\nOgni scenario ha un [b]obiettivo[/b] che all'inizio è nascosto: lo scoprirete indagando. Il pulsante [i]Obiettivo[/i] in alto mostra quello attuale. Quando l'obiettivo è raggiunto il Custode annuncia la vittoria.\n\nSi perde se tutti gli investigatori sono eliminati, oppure quando la storia lo stabilisce: spesso c'è un limite di tempo nascosto, legato al [b]livello di minaccia[/b] che cresce a ogni round. Se un investigatore viene eliminato, gli altri hanno [b]fino alla fine della successiva fase degli investigatori[/b] per vincere.",
		"[b]Regole d'oro[/b]\n• Gli effetti delle carte e del Custode hanno sempre la precedenza sul regolamento.\n• Un effetto che dice [i]non può[/i] è assoluto.\n• Quando bisogna scegliere e il gruppo non si accorda, decide l'investigatore di turno.\n• Le informazioni sono di tutti: gli investigatori possono parlarsi e consigliarsi liberamente.\n\n[b]Gli investigatori guidati dall'IA[/b]\nI posti non occupati da giocatori sono presi da compagni guidati dall'IA: esplorano, cercano, combattono e prendono decisioni nei dialoghi. Le loro scelte nelle finestre del Custode sono evidenziate e potete leggerle prima che proseguano."]],
	["L'investigatore", [
		"Ogni investigatore ha una scheda con:\n• [b]Salute[/b] (cuore): quanti danni può subire prima di essere [i]ferito[/i].\n• [b]Sanità mentale[/b] (cervello): quanti orrori può subire prima di [i]impazzire[/i].\n• Sei [b]abilità[/b]: " + I_F + " Forza, " + I_A + " Agilità, " + I_O + " Osservazione, " + I_S + " Sapienza, " + I_I + " Influenza, " + I_V + " Volontà. Il valore indica quanti dadi si tirano nelle prove.\n• Una [b]capacità speciale[/b] unica.\n\nNel pannello a sinistra vedete per ogni investigatore salute, sanità, indizi, condizioni e azioni rimaste. Toccate un investigatore per selezionarlo.",
		"[b]Oggetti e incantesimi[/b]\nLe carte possedute dall'investigatore selezionato sono nella fascia in basso: [b]le carte sono i comandi[/b]. Toccatele per attaccare con un'arma, usare un'azione dell'oggetto o semplicemente leggerle.\n• [b]Armi[/b]: Pesanti e da Taglio colpiscono nella propria casella (mischia); le Armi da Fuoco colpiscono entro gittata (3 caselle). Il numero rosso è il valore di danno.\n• [b]Incantesimi[/b]: hanno un fronte e un retro. Dopo averlo usato, l'incantesimo si gira: si risolve il retro (spesso una prova di " + I_S + "), poi si scarta e se ne prende un'altra copia.\n• [b]Oggetti unici[/b]: legati alla storia (chiavi, prove, reperti)."]],
	["Il round", [
		"Ogni round ha due fasi.\n\n[b]1. Fase degli investigatori[/b]: ogni investigatore, nell'ordine che preferite, effettua [b]2 azioni[/b]. Si può svolgere la stessa azione due volte. Finito il turno premete [i]Fine turno[/i]; quando tutti hanno giocato compare il pulsante [i]Fase dei Miti[/i].\n\n[b]2. Fase dei Miti[/b]: il Custode prende il controllo.\n  a) Il fuoco si propaga.\n  b) [b]Eventi[/b]: eventi della storia o eventi dei Miti che colpiscono uno o più investigatori.\n  c) [b]Mostri[/b]: ogni mostro si muove e attacca.\n  d) [b]Prove di orrore[/b]: ogni investigatore entro gittata da un mostro effettua una prova di orrore contro quello più spaventoso.\nPoi la minaccia cresce e inizia un nuovo round."]],
	["Le azioni", [
		"[b]Movimento[/b] — Muovetevi fino a [b]2 caselle[/b]. Premete [i]Muovi[/i]: le caselle raggiungibili si illuminano, toccate quella di destinazione. Non si attraversano le pareti; le porte bloccano solo se c'è una barricata o un segnalino esplorazione.\n\n[b]Esplorare[/b] — Toccate un segnalino [i]esplorazione[/i] stando nella sua casella o accanto alla porta su cui si trova. Il Custode rivela la nuova stanza, i segnalini e a volte persone o mostri.\n\n[b]Cercare[/b] — Toccate un segnalino [i]ricerca[/i] nella vostra casella. Spesso serve una prova; si trovano oggetti, indizi o sorprese.\n\n[b]Interagire[/b] — Toccate una [i]persona[/i] o un segnalino [i]interazione[/i] nella vostra casella: dialoghi, scelte, prove.",
		"[b]Segnalini vista[/b] — Si risolvono senza spendere azioni: rivelano ciò che si vede oltre una porta o in fondo alla strada.\n\n[b]Attaccare[/b] — Scegliete l'arma (o [i]Attacca senza armi[/i]) e toccate il mostro. Il Custode descrive l'attacco e indica l'abilità da usare; in genere il mostro subisce [b]il danno dell'arma più i successi[/b] ottenuti.\n\n[b]Scambiare[/b] — Date oggetti a un investigatore nella vostra stessa casella (1 azione).\n\n[b]Azioni delle carte[/b] — Molte carte e capacità dicono [i]Azione:[/i]: usarle costa una delle due azioni.\n\n[b]Spegnere il fuoco[/b] — In una casella in fiamme: prova di " + I_A + ", ogni successo spegne un incendio."]],
	["Le prove", [
		"Quando un testo mostra un'abilità tra parentesi, ad esempio (" + I_O + ": 2), si effettua una prova: si tirano tanti dadi quanto il valore dell'abilità, più o meno i modificatori.\n\nOgni dado ha otto facce:\n• 3 facce " + I_SU + " [b]successo[/b]\n• 2 facce " + I_L + " [b]indagine[/b] (lente)\n• 3 facce vuote\n\nIl numero dopo i due punti è la [b]soglia[/b]: servono almeno tanti successi per superare la prova.\n\nAlcune prove dicono [b]nega[/b], come (" + I_V + " nega): ogni successo annulla un danno o un orrore. Altre non hanno soglia: conta il risultato (per esempio i danni inflitti).",
		"[b]Migliorare il tiro[/b]\n• [b]Indizi[/b]: dopo il tiro potete spendere un indizio per trasformare una " + I_L + " in un " + I_SU + ". Nell'[i]oscurità[/i] gli indizi non si possono usare, a meno di avere una fonte di luce.\n• [b]Concentrazione[/b]: ogni segnalino concentrazione permette di ritirare un dado (toccate il dado nella finestra del tiro). Si possono avere al massimo 2 segnalini.\n• Carte e capacità possono aggiungere dadi o permettere di ritirare.\n\nNella finestra del tiro vedete i dadi, i successi, gli indizi e la concentrazione; quando avete finito premete [i]Conferma[/i]."]],
	["Danni e orrori", [
		"I [b]danni[/b] feriscono il corpo, gli [b]orrori[/b] la mente.\n• Quando i danni raggiungono la salute, l'investigatore diventa [b]ferito[/b]: scarta i danni a faccia in giù e resta in gioco, ma se poi raggiunge di nuovo la salute è [b]eliminato[/b].\n• Quando gli orrori raggiungono la sanità mentale, l'investigatore [b]impazzisce[/b]: scarta gli orrori a faccia in giù; se li raggiunge di nuovo è eliminato.\n\nDanni e orrori arrivano [b]a faccia in su[/b], salvo che il testo dica [i]a faccia in giù[/i]. Per ogni danno o orrore a faccia in su si pesca una carta dal mazzo dei danni o degli orrori (compare in alto a destra del tavolo):\n• [i]Risolvi immediatamente[/i]: l'effetto si applica subito, poi la carta si gira a faccia in giù (resta come danno semplice) oppure si scarta (il danno se ne va).\n• [i]Tieni a faccia in su[/i]: la carta resta tra le carte dell'investigatore con il suo effetto (per esempio un dado in meno in certe prove) finché non viene curata.\nCurandosi si tolgono per prime le carte a faccia in su. Alcuni effetti dicono di [i]girare a faccia in su[/i] un danno già subito: anche allora si pesca una carta.\n\nUn investigatore eliminato lascia i suoi oggetti nella casella e non gioca più."]],
	["Le condizioni", [
		"Le condizioni si ottengono quando un testo dice [i]diventa…[/i]. Non si può avere due volte la stessa condizione.\n\n• [b]Concentrato[/b]: puoi ritirare un dado (vedi Prove).\n• [b]Stordito[/b]: hai una sola azione nel tuo prossimo turno.\n• [b]Immobilizzato[/b]: non puoi muoverti finché non ti liberi.\n• [b]Frastornato[/b]: le prove sono più difficili.\n• [b]Avvelenato[/b]: subisci danni nel tempo.\n• [b]Teso[/b]: tiri un dado in meno nelle prove di " + I_V + ".\n• [b]Ferito[/b] e [b]Impazzito[/b]: vedi Danni e orrori.\n• [b]Impavido[/b], [b]Virtuoso[/b], [b]Ipnotizzato[/b], [b]Perso nel Tempo e nello Spazio[/b]: effetti speciali delle espansioni, spiegati dal testo che li assegna."]],
	["I mostri", [
		"Ogni mostro ha tre valori stampati sulla sua tessera:\n• [b]Consapevolezza[/b] (occhio verde): quanto è difficile sfuggirgli.\n• [b]Orrore[/b] (blu): quanto è terrificante; decide chi provoca le prove di orrore.\n• [b]Forza[/b] (rosso): usata per sfondare barricate.\nLa [b]salute[/b] la indica il Custode (numero rosso sul segnalino nel tavolo).\n\n[b]Eludere[/b]: se nella vostra casella c'è un mostro e fate un'azione che non sia attaccare (o vi allontanate), dovete prima eluderlo. Il Custode descrive la prova; se fallite potete perdere l'azione.\n\n[b]Attivazione[/b]: nella fase dei Miti ogni mostro si muove verso gli investigatori secondo le istruzioni del Custode e attacca chi è nella sua casella.",
		"[b]Tratti speciali[/b]\n• [b]Intangibile[/b]: attraversa pareti e bordi invalicabili.\n• [b]Volante[/b]: attraversa i bordi invalicabili.\n• [b]Acquatico[/b]: attraversa i bordi che rappresentano l'acqua.\n• [b]Inarrestabile[/b]: quando tenta di distruggere una barricata, converte tutte le " + I_L + " in " + I_SU + ".\n\nToccate un mostro sul tavolo per vederne la scheda. Un mostro sconfitto viene rimosso; alcune capacità degli investigatori si attivano in quel momento."]],
	["La mappa", [
		"[b]Caselle[/b]: le tessere sono divise in caselle; due caselle sono adiacenti se si toccano senza una parete in mezzo. Tra due stanze si passa solo dove la grafica mostra una porta o un'apertura: le pareti disegnate sulle tessere bloccano movimento e gittata.\n[b]Gittata[/b]: fino a 3 caselle di distanza, senza passare attraverso pareti o porte chiuse.\n[b]Caselle esterne[/b]: strade, vicoli, moli, giardini e simili. Alcuni effetti valgono solo all'aperto.\n\n[b]Segnalini sulla mappa[/b]\n• [b]Esplorazione[/b] e [b]Vista[/b]: aprono nuove zone.\n• [b]Ricerca[/b] e [b]Interazione[/b]: indagini e dialoghi.\n• [b]Persone[/b]: personaggi con cui parlare.\n• [b]Fuoco[/b]: entrare o finire un'azione nel fuoco costa 1 danno; si propaga a ogni fase dei Miti.\n• [b]Oscurità[/b]: impedisce di usare gli indizi.\n• [b]Barricate[/b], [b]porte[/b], [b]passaggi segreti[/b] (collegano caselle lontane), [b]detriti[/b], [b]acqua[/b], [b]vegetazione[/b] e [b]varchi[/b] delle espansioni."]],
	["I rompicapo", [
		"Alcuni segnalini propongono un [b]rompicapo[/b] legato a un'abilità. Avete un numero di tentativi pari al valore di quell'abilità (più eventuali bonus); ogni indizio speso aggiunge un tentativo.\n\nIn questa versione i rompicapo sono [b]a codice[/b]: dovete scoprire una sequenza segreta di simboli. Dopo ogni tentativo scoprite quanti simboli sono giusti e al posto giusto ([b]oro[/b]) e quanti sono giusti ma al posto sbagliato ([b]bianco[/b]).\n\nPotete chiudere il rompicapo e riprenderlo più tardi: i tentativi già fatti restano. Se lo risolvete, il Custode prosegue la storia."]],
	["Strategia", [
		"[b]Consigli dei giocatori esperti[/b]\n• [b]Esplorate presto[/b]: le prime fasi decidono la partita. Ogni stanza nuova porta indizi, oggetti e informazioni sulla storia prima che la minaccia salga.\n• [b]Non sprecate azioni[/b]: se siete già nella casella di un segnalino, usatelo subito.\n• [b]Restate entro gittata[/b]: molte capacità e oggetti aiutano i compagni vicini; un investigatore isolato è una preda facile.\n• [b]Conservate 1-2 indizi[/b] per le prove decisive e i rompicapo.\n• [b]Concentrazione prima delle prove difficili[/b]: un ritiro vale spesso quanto un indizio.\n• [b]Combattete con l'arma giusta[/b]: mostri robusti con armi da fuoco o pesanti, e concentrate gli attacchi sullo stesso bersaglio.\n• [b]Curatevi in tempo[/b]: un investigatore ferito o impazzito è a un passo dall'eliminazione.\n• [b]Leggete con attenzione[/b]: i testi del Custode contengono indizi sulla soluzione e sull'obiettivo."]],
]

var _ui
var _cap := 0
var _pag := 0
var _testo: RichTextLabel
var _titolo: Label
var _nav: Label

func costruisci(ui, schermo: Control, indietro: Callable) -> void:
	_ui = ui
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 24
	h.offset_right = -24
	h.offset_top = 20
	h.offset_bottom = -20
	h.add_theme_constant_override("separation", 20)
	schermo.add_child(h)
	_corpo(h, indietro)

func _corpo(h: HBoxContainer, indietro: Callable) -> void:
	var indice := VBoxContainer.new()
	indice.custom_minimum_size.x = 330
	indice.add_theme_constant_override("separation", 6)
	h.add_child(indice)
	indice.add_child(_ui._titolo("Regolamento", 40))
	for i in capitoli.size():
		var k := i
		var b: Button = _ui._bottone(capitoli[i][0], func():
			_cap = k
			_pag = 0
			_mostra(), 320)
		indice.add_child(b)
	var vuoto := Control.new()
	vuoto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	indice.add_child(vuoto)
	indice.add_child(_ui._bottone("Chiudi", indietro, 320))
	var pag := PanelContainer.new()
	pag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pag.add_theme_stylebox_override("panel", _ui._pergamena())
	h.add_child(pag)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pag.add_child(v)
	_titolo = _ui._titolo("", 38, _ui.SANGUE)
	v.add_child(_titolo)
	_testo = _ui._testo("", 25, _ui.INCHIOSTRO)
	_testo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_testo)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 20)
	v.add_child(nav)
	nav.add_child(_ui._bottone("Pagina precedente", func(): _sposta(-1), 260))
	_nav = Label.new()
	_nav.add_theme_color_override("font_color", _ui.INCHIOSTRO)
	_nav.custom_minimum_size.x = 160
	_nav.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(_nav)
	nav.add_child(_ui._bottone("Pagina successiva", func(): _sposta(1), 260))
	_mostra()

func _sposta(d: int) -> void:
	_pag += d
	if _pag < 0:
		_cap = max(0, _cap - 1)
		_pag = capitoli[_cap][1].size() - 1 if d < 0 and _cap >= 0 else 0
	elif _pag >= capitoli[_cap][1].size():
		_cap = min(capitoli.size() - 1, _cap + 1)
		_pag = 0
	_mostra()

func _mostra() -> void:
	_titolo.text = capitoli[_cap][0]
	_testo.text = capitoli[_cap][1][_pag]
	_nav.text = "%d / %d" % [_pag + 1, capitoli[_cap][1].size()]

## Regolamento sopra la partita in corso
func finestra(ui) -> void:
	_ui = ui
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.85)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(velo)
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 24
	h.offset_right = -24
	h.offset_top = 20
	h.offset_bottom = -20
	h.add_theme_constant_override("separation", 20)
	velo.add_child(h)
	var chiuso := [false]
	_corpo(h, func(): chiuso[0] = true)
	while not chiuso[0]:
		await ui.get_tree().process_frame
	velo.queue_free()
