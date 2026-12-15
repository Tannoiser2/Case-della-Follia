extends Node
## Tutorial guidato: una partita vera a "Fuga da Innsmouth" con Wilson Richards (tu) e Agatha Crane (IA).
## Le spiegazioni compaiono la prima volta che succede qualcosa: turno, movimento, segnalini, prove, oggetti,
## fase dei Miti, mostri e prove di orrore. Alla fine, i consigli di strategia.

var ui
var visti: Dictionary = {}
var _occupato := false

const PASSI := {
	"benvenuto": ["Benvenuto, investigatore", "Questa è una partita vera: [b]Fuga da Innsmouth[/b], il primo scenario della scatola base. Giochi con [b]Wilson Richards[/b]; [b]Agatha Crane[/b] è una compagna guidata dall'IA.\n\nIl [b]Custode[/b] (cioè il gioco) racconta la storia con i testi originali dell'app. Leggi con attenzione: ogni messaggio può contenere indizi sull'obiettivo. Ti fermerò ogni volta che c'è qualcosa di nuovo da imparare."],
	"schermo": ["Lo schermo", "• [b]A sinistra[/b]: gli investigatori, con salute (goccia), sanità mentale (cervello), indizi, condizioni e azioni rimaste. Tocca un investigatore per selezionarlo.\n• [b]Al centro[/b]: il tavolo. Trascina con un dito (o il mouse) per spostarlo, pizzica con due dita (o usa la rotella) per lo zoom, ruota con due dita (o tasto destro) per girarlo.\n• [b]A destra[/b]: le azioni dell'investigatore selezionato e il diario degli ultimi eventi.\n• [b]In basso[/b]: le carte possedute. Le carte sono i comandi: toccale per usarle.\n• [b]In alto[/b]: round, fase, minaccia, l'obiettivo attuale e il regolamento completo."],
	"turno": ["Il tuo turno", "Nella [b]fase degli investigatori[/b] ognuno fa [b]2 azioni[/b], nell'ordine che preferite.\n\nProva adesso a muoverti: tocca una delle caselle illuminate sul tavolo (fino a 2 caselle di distanza). I segnalini che puoi usare da dove sei sono cerchiati d'oro e compaiono anche come pulsanti a destra. Poi guarda i segnalini sul tavolo: sono il cuore dell'indagine."],
	"segnalini": ["I segnalini", "Sul tavolo ci sono i segnalini dell'app originale:\n• [b]Punto di domanda giallo[/b]: ricerca. Stando nella sua casella, toccalo per cercare (1 azione).\n• [b]Lanterna rossa[/b]: esplorazione, di solito su una porta. Toccalo dalla sua casella o da quella accanto alla porta per scoprire una nuova stanza (1 azione).\n• [b]Occhio[/b]: vista. Rivela ciò che vedi in lontananza e [b]non costa azioni[/b].\n• [b]Fumetto[/b] e [b]ritratti[/b]: interazione e persone con cui parlare.\n\nSe annulli una scelta nella finestra del Custode, l'azione ti viene restituita."],
	"tiro": ["Le prove", "Ecco la tua prima [b]prova[/b]. Si tirano tanti dadi quanto il valore dell'abilità indicata tra parentesi.\n• [img=24]res://assets/icone/successo.png[/img] è un [b]successo[/b].\n• [img=24]res://assets/icone/lente.png[/img] è un risultato d'[b]indagine[/b]: spendendo un indizio diventa un successo.\n• Il cerchio vuoto non vale nulla.\nIl numero dopo i due punti è la [b]soglia[/b] da raggiungere. Se sei [b]concentrato[/b], tocca un dado per ritirarlo. Quando hai finito premi [b]Conferma[/b]."],
	"oggetto": ["Oggetti e carte", "Hai ottenuto una carta: la trovi nella fascia in basso. Toccala per leggerla, usarla (se ha [i]Azione:[/i]) o attaccare (se è un'arma).\n\nLe [b]armi da fuoco[/b] colpiscono fino a 3 caselle di distanza; quelle [b]pesanti[/b] e [b]da taglio[/b] solo nella tua casella. Gli oggetti si passano ai compagni nella stessa casella con [b]Scambia oggetti[/b]."],
	"compagno": ["Il compagno IA", "Ora gioca Agatha Crane, guidata dall'IA. Le sue scelte nelle finestre del Custode sono evidenziate in giallo: le leggi e poi proseguono da sole. Puoi toccare un pulsante per andare avanti più in fretta.\n\nL'IA segue i consigli dei giocatori esperti: esplora presto, non spreca azioni, resta vicina ai compagni e combatte con l'arma migliore."],
	"miti": ["La fase dei Miti", "Tutti hanno giocato: ora tocca al [b]Custode[/b].\n1. Il [b]fuoco[/b], se c'è, si propaga.\n2. Un [b]evento[/b]: della storia oppure un evento dei Miti che colpisce uno o più investigatori, spesso con una prova.\n3. I [b]mostri[/b] si muovono e attaccano chi è nella loro casella.\n4. Le [b]prove di orrore[/b]: chi è entro 3 caselle da un mostro deve resistere al suo aspetto terrificante.\nPoi la [b]minaccia[/b] cresce: è l'orologio nascosto della storia."],
	"mostro": ["Un mostro!", "È comparso un mostro. Toccalo sul tavolo per vederne la scheda: [b]consapevolezza[/b] (quanto è difficile sfuggirgli), [b]orrore[/b] (quanto spaventa), [b]forza[/b] e la [b]salute[/b] rimasta (il numero rosso).\n\nPer attaccare scegli un'arma dalle carte in basso (oppure [b]Attacca senza armi[/b]) e tocca il mostro. Se resti nella sua casella e fai altro, prima dovrai [b]eluderlo[/b]."],
	"ferito": ["Danni e orrori", "Quando i danni raggiungono la salute, l'investigatore diventa [b]ferito[/b]; quando gli orrori raggiungono la sanità, [b]impazzisce[/b]. Resta in gioco, ma la seconda volta viene [b]eliminato[/b]. Curati con oggetti, incantesimi e capacità prima che sia tardi."],
	"strategia": ["Consigli per vincere", "• Esplora presto: ogni stanza nuova porta indizi e oggetti prima che la minaccia salga.\n• Se sei già sul segnalino, usalo subito.\n• Resta entro 3 caselle dai compagni.\n• Tieni 1-2 indizi per le prove decisive e i rompicapo.\n• Concentrati prima delle prove difficili.\n• Rileggi l'[b]Obiettivo[/b] (in alto) ogni volta che cambia.\n\nIl tutorial termina qui: ora l'indagine è tutta tua. Buona fortuna!"],
}

func avvia(u) -> void:
	ui = u
	ui.tutorial = self
	var sc := [
		{"dati": _inv("Wilson Richards"), "umano": true, "colore": ui.COLORI_INV[0]},
		{"dati": _inv("Agatha Crane"), "umano": false, "colore": ui.COLORI_INV[1]}]
	var voce = null
	for v in Dati.catalogo:
		if v["nome"] == "Escape From Innsmouth":
			voce = v
	await mostra("benvenuto")
	ui.avvia_partita(voce, voce["varianti"][0], sc, 1926)

func _inv(nome: String) -> Dictionary:
	for d in Dati.investigatori:
		if d["nome"] == nome:
			return d
	return Dati.investigatori[0]

func mostra(k: String) -> void:
	if visti.has(k) or not PASSI.has(k):
		return
	visti[k] = true
	_occupato = true
	await ui.messaggio(PASSI[k][1], ["Ho capito"], {"titolo": "Tutorial — " + PASSI[k][0], "locale": true})
	_occupato = false

## Chiamato dall'interfaccia nei momenti chiave
func evento(k: String) -> void:
	await mostra(k)

func _process(_d: float) -> void:
	if ui == null or ui.m == null or _occupato or ui.finestra != null:
		return
	var m = ui.m
	if m.fase == "investigatori" and m.round_n >= 1 and m.investigatori.size() > 0 and m.investigatori[0]["in_gioco"]:
		if not visti.has("schermo"):
			mostra("schermo")
			return
		if not visti.has("turno") and not m.investigatori[0]["fatto"]:
			mostra("turno")
			return
		if not visti.has("segnalini") and m.investigatori[0]["azioni"] < 2:
			mostra("segnalini")
			return
		if not visti.has("oggetto") and m.investigatori[0]["oggetti"].size() > 0:
			mostra("oggetto")
			return
		if not visti.has("compagno") and m.investigatori[0]["fatto"]:
			mostra("compagno")
			return
		if visti.has("miti") and not visti.has("strategia") and m.round_n >= 3:
			mostra("strategia")
			return
	if not visti.has("mostro") and m.mostri.size() > 0:
		mostra("mostro")
		return
	if not visti.has("ferito"):
		for inv in m.investigatori:
			if inv["danni"] >= inv["dati"]["salute"] - 2 or inv["orrori"] >= inv["dati"]["sanita"] - 2:
				mostra("ferito")
				return
