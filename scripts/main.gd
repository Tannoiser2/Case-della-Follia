extends Control
## Le Case della Follia: menu, scelta di scenario e investigatori, tavolo di gioco, messaggi del Custode,
## tiri di dado, rompicapo, regolamento e tutorial.

const CARTA = Color("e9dcc0")
const CARTA_SCURA = Color("cbb994")
const INCHIOSTRO = Color("2a1d14")
const SANGUE = Color("7d1a12")
const ORO = Color("c9a45c")
const NOTTE = Color("100c0b")
const VERDE = Color("2f4a33")
const COLORI_INV = [Color("b8432f"), Color("3f7cac"), Color("5d9a4e"), Color("c08a2e"), Color("8a5cae")]

var m: Motore
var ia: IA
var tema: Theme
var schermo: Control
var tavolo
var pannello_inv: VBoxContainer
var pannello_azioni: VBoxContainer
var plancia: PanelContainer
var zona: Control
var plancia_base: HBoxContainer
var suggerimento: RichTextLabel
var alto_carta := 300.0
var _in_plancia := false
var mano: HBoxContainer
var barra: HBoxContainer
var etichetta_stato: Label
var diario: RichTextLabel
var velo: ColorRect
var finestra: PanelContainer
var sel := 0
var modo := ""
var arma: Dictionary = {}
var _coda_msg := 0
var _risposta := -1
var _in_corso := false
var _scelto_scenario: Dictionary = {}
var _scelti_inv: Array = []
var _umani: Dictionary = {}
var lettura_auto := true
var _tutorial: Array = []
var _passo_tutorial := -1
var tutorial = null
var rete: Rete
var posti: Dictionary = {}       # posto del telefono -> nome del giocatore
var online = false
var _salvata = ""
var _seq = 0
var _richiesta: Dictionary = {}
var _pubblica_presto = false
var _tiro_ctx: Dictionary = {}
var _in_menu = false
var _stanza_box: VBoxContainer

func _ready() -> void:
	tema = _crea_tema()
	theme = tema
	var sfondo := ColorRect.new()
	sfondo.color = NOTTE
	sfondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	sfondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sfondo)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	rete.cerca_partita()
	menu_principale()

# ------------------------------------------------------------------ tema

func _crea_tema() -> Theme:
	var t := Theme.new()
	t.default_font = Dati.font_testo
	t.default_font_size = 22
	var pul := StyleBoxFlat.new()
	pul.bg_color = Color("3a2a1e")
	pul.border_color = ORO
	pul.set_border_width_all(2)
	pul.set_corner_radius_all(6)
	pul.content_margin_left = 14
	pul.content_margin_right = 14
	pul.content_margin_top = 6
	pul.content_margin_bottom = 6
	var pul_h := pul.duplicate()
	pul_h.bg_color = Color("5a3d24")
	var pul_p := pul.duplicate()
	pul_p.bg_color = SANGUE
	var pul_d := pul.duplicate()
	pul_d.bg_color = Color("241a14")
	pul_d.border_color = Color("6b5a40")
	t.set_stylebox("normal", "Button", pul)
	t.set_stylebox("hover", "Button", pul_h)
	t.set_stylebox("pressed", "Button", pul_p)
	t.set_stylebox("disabled", "Button", pul_d)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", CARTA)
	t.set_color("font_hover_color", "Button", Color("fff2d0"))
	t.set_color("font_disabled_color", "Button", Color("7d6a50"))
	t.set_font("font", "Button", Dati.font_titoli)
	t.set_font_size("font_size", "Button", 22)
	t.set_color("font_color", "Label", CARTA)
	var pan := StyleBoxFlat.new()
	pan.bg_color = Color("1c1512")
	pan.border_color = Color("5c4630")
	pan.set_border_width_all(2)
	pan.set_corner_radius_all(8)
	pan.content_margin_left = 10
	pan.content_margin_right = 10
	pan.content_margin_top = 8
	pan.content_margin_bottom = 8
	t.set_stylebox("panel", "PanelContainer", pan)
	t.set_color("default_color", "RichTextLabel", CARTA)
	t.set_font("normal_font", "RichTextLabel", Dati.font_testo)
	t.set_font("italics_font", "RichTextLabel", Dati.font_corsivo)
	t.set_font("bold_font", "RichTextLabel", Dati.font_titoli)
	return t

func _pergamena() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = CARTA
	s.border_color = Color("6b4a2a")
	s.set_border_width_all(4)
	s.set_corner_radius_all(4)
	s.shadow_color = Color(0, 0, 0, 0.6)
	s.shadow_size = 18
	s.content_margin_left = 34
	s.content_margin_right = 34
	s.content_margin_top = 24
	s.content_margin_bottom = 24
	return s

func _titolo(t: String, dim := 40, col := ORO) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", Dati.font_titoli)
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _testo(t: String, dim := 22, col := CARTA) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = t
	r.add_theme_font_size_override("normal_font_size", dim)
	r.add_theme_font_size_override("italics_font_size", dim)
	r.add_theme_font_size_override("bold_font_size", dim)
	r.add_theme_color_override("default_color", col)
	r.custom_minimum_size.x = 200
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r

func _bottone_compatto(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 17)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(260, 0)

func _bottone(t: String, f: Callable, minx := 160) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(minx, 48)
	b.pressed.connect(f)
	return b

func _svuota() -> void:
	if schermo:
		schermo.queue_free()
	schermo = Control.new()
	schermo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(schermo)
	velo = null
	finestra = null

# ------------------------------------------------------------------ menu

func menu_principale() -> void:
	if tutorial and is_instance_valid(tutorial):
		tutorial.queue_free()
	tutorial = null
	_svuota()
	_in_menu = true
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.custom_minimum_size = Vector2(640, 0)
	v.add_theme_constant_override("separation", 18)
	schermo.add_child(v)
	var img := TextureRect.new()
	img.texture = Dati.immagine("res://assets/ritratti/oval_investigator_agatha_crane.webp")
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size = Vector2(0, 220)
	v.add_child(img)
	v.add_child(_titolo("Le Case della Follia", 72))
	v.add_child(_titolo("Seconda Edizione  ·  il Custode digitale", 26, CARTA_SCURA))
	if _salvata != "":
		var info_s = JSON.parse_string(_salvata)
		var etich = "Continua l'indagine"
		if info_s is Dictionary and info_s.has("scenario"):
			for voce in Dati.catalogo:
				if voce["nome"] == info_s["scenario"]:
					etich = "Continua: %s (round %d)" % [voce["titolo"], int(info_s.get("round", 1))]
		v.add_child(_bottone(etich, riprendi_partita, 420))
	v.add_child(_bottone("Nuova indagine", scelta_scenario, 420))
	v.add_child(_bottone("Tutorial guidato", avvia_tutorial, 420))
	v.add_child(_bottone("Regolamento", regolamento, 420))
	var nota := _testo("[center][i]Le avventure, i testi e le carte sono quelli dell'app e del gioco ufficiale in italiano. I posti non occupati da giocatori li prendono gli investigatori guidati dall'IA.[/i][/center]", 18, CARTA_SCURA)
	v.add_child(nota)

func scelta_scenario() -> void:
	_svuota()
	_in_menu = false
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 24
	h.offset_right = -24
	h.offset_top = 20
	h.offset_bottom = -20
	h.add_theme_constant_override("separation", 20)
	schermo.add_child(h)
	var sx := VBoxContainer.new()
	sx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sx.size_flags_stretch_ratio = 1.3
	h.add_child(sx)
	sx.add_child(_titolo("Scegli l'indagine", 44))
	var griglia := GridContainer.new()
	griglia.columns = 3
	griglia.add_theme_constant_override("h_separation", 10)
	griglia.add_theme_constant_override("v_separation", 8)
	griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sx.add_child(griglia)
	var dx := VBoxContainer.new()
	dx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dx.add_theme_constant_override("separation", 12)
	h.add_child(dx)
	var dettaglio := PanelContainer.new()
	dettaglio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dx.add_child(dettaglio)
	var dv := VBoxContainer.new()
	dettaglio.add_child(dv)
	for voce in Dati.catalogo:
		var b := Button.new()
		b.text = voce["titolo"]
		b.custom_minimum_size = Vector2(250, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.tooltip_text = voce["espansione"]
		b.pressed.connect(func():
			_scelto_scenario = voce
			for c in dv.get_children():
				c.queue_free()
			dv.add_child(_titolo(voce["titolo"], 36))
			dv.add_child(_titolo(voce["espansione"], 20, CARTA_SCURA))
			dv.add_child(_testo(Dati.bb(voce["descrizione"]), 21))
			dv.add_child(_testo("[i]%d varianti: a ogni partita l'app ne sceglie una a caso, come nell'originale.[/i]" % voce["varianti"].size(), 18, CARTA_SCURA))
			dv.add_child(_bottone("Scegli gli investigatori", scelta_investigatori, 360)))
		griglia.add_child(b)
	dv.add_child(_testo("[i]Scegli un'indagine a sinistra.[/i]", 22, CARTA_SCURA))
	dx.add_child(_bottone("Indietro", menu_principale))

func scelta_investigatori() -> void:
	_svuota()
	_scelti_inv = []
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 24
	v.offset_right = -24
	v.offset_top = 16
	v.offset_bottom = -16
	v.add_theme_constant_override("separation", 10)
	schermo.add_child(v)
	v.add_child(_titolo("Gli investigatori  —  " + str(_scelto_scenario["titolo"]), 38))
	v.add_child(_testo("[center]Scegli da 1 a 5 investigatori. Tocca di nuovo un ritratto per passare da [b]giocatore[/b] a [b]IA[/b] e per toglierlo.[/center]", 20, CARTA_SCURA))
	var corpo := HBoxContainer.new()
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.add_theme_constant_override("separation", 16)
	v.add_child(corpo)
	var griglia := GridContainer.new()
	griglia.columns = 8
	griglia.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	griglia.size_flags_stretch_ratio = 2.2
	corpo.add_child(griglia)
	var scheda := PanelContainer.new()
	scheda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	corpo.add_child(scheda)
	var sv := VBoxContainer.new()
	scheda.add_child(sv)
	var carta_box := VBoxContainer.new()
	sv.add_child(carta_box)
	var riepilogo := _testo("", 22)
	var aggiorna_riepilogo := func():
		var t := "[b]Squadra[/b]\n"
		for d in _scelti_inv:
			t += "• %s  [i](%s)[/i]\n" % [d["nome"], "giocatore" if _umani.get(d["id"], true) else "IA"]
		if _scelti_inv.is_empty():
			t += "[i]nessuno[/i]"
		riepilogo.text = t
	var mostra := func(d: Dictionary):
		for c in carta_box.get_children():
			c.queue_free()
		var tr := TextureRect.new()
		tr.texture = Dati.immagine("res://assets/tts/" + d["carta"])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(0, 260)
		carta_box.add_child(tr)
	for d in Dati.investigatori:
		var b := TextureButton.new()
		b.texture_normal = Dati.immagine(d.get("ritratto", ""))
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.custom_minimum_size = Vector2(118, 118)
		b.tooltip_text = d["nome"] + " — " + d["titolo"]
		var cornice := ColorRect.new()
		cornice.color = Color(0, 0, 0, 0)
		cornice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cornice.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(cornice)
		var et := Label.new()
		et.add_theme_font_size_override("font_size", 16)
		et.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		et.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		et.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(et)
		b.pressed.connect(func():
			mostra.call(d)
			if not _scelti_inv.has(d):
				if _scelti_inv.size() >= 5:
					return
				_scelti_inv.append(d)
				_umani[d["id"]] = _scelti_inv.size() == 1
			elif _umani.get(d["id"], true) and _scelti_inv.size() > 0:
				_umani[d["id"]] = false
			else:
				_scelti_inv.erase(d)
			for x in griglia.get_children():
				pass
			cornice.color = Color(0, 0, 0, 0)
			et.text = ""
			if _scelti_inv.has(d):
				et.text = "GIOCATORE" if _umani[d["id"]] else "IA"
				cornice.color = Color(0.8, 0.65, 0.3, 0.25) if _umani[d["id"]] else Color(0.3, 0.5, 0.8, 0.25)
			aggiorna_riepilogo.call())
		griglia.add_child(b)
	sv.add_child(riepilogo)
	aggiorna_riepilogo.call()
	_stanza_box = VBoxContainer.new()
	_stanza_box.add_theme_constant_override("separation", 6)
	sv.add_child(_stanza_box)
	if rete.web:
		var bt = _bottone("Investigatori dal telefono", func():
			online = true
			rete.avvia(rete.codice)
			_disegna_stanza(), 360)
		_stanza_box.add_child(bt)
	if online:
		_disegna_stanza()
	var piede := HBoxContainer.new()
	piede.alignment = BoxContainer.ALIGNMENT_CENTER
	piede.add_theme_constant_override("separation", 20)
	v.add_child(piede)
	piede.add_child(_bottone("Indietro", scelta_scenario))
	piede.add_child(_bottone("Inizia l'indagine", func():
		if _scelti_inv.is_empty():
			return
		var sc := []
		for i in _scelti_inv.size():
			var d = _scelti_inv[i]
			sc.append({"dati": d, "umano": _umani.get(d["id"], true), "colore": COLORI_INV[i]})
		var var_id: String = _scelto_scenario["varianti"][randi() % _scelto_scenario["varianti"].size()]
		avvia_partita(_scelto_scenario, var_id, sc), 360))

# ------------------------------------------------------------------ partita

func _nuovo_motore(voce: Dictionary) -> void:
	_svuota()
	_in_menu = false
	if m:
		m.queue_free()
	m = Motore.new()
	add_child(m)
	ia = IA.new(m)
	m.ui = self
	m.aggiorna.connect(_aggiorna)
	m.diario.connect(_al_diario)
	m.camera.connect(func(p, z): if tavolo: tavolo.centra(p, -1.0))
	m.attendi_animazioni = _attendi_pedine
	m.fine_partita.connect(_fine)
	m.ferita.connect(_mostra_ferita)
	m.salvabile.connect(func():
		if not m.finita and tutorial == null:
			var d = m.serializza()
			_salvata = JSON.stringify(d)
			rete.salva_partita(d))
	_costruisci_tavolo(voce)
	sel = 0

func riprendi_partita() -> void:
	var d = JSON.parse_string(_salvata)
	if not d is Dictionary:
		return
	var voce = {}
	for v in Dati.catalogo:
		if v["nome"] == d["scenario"]:
			voce = v
	_nuovo_motore(voce)
	await m.ripristina(d)
	for k in 3:
		await get_tree().process_frame
	tavolo.inquadra_tutto()
	_aggiorna()
	_ciclo()

func avvia_partita(voce: Dictionary, var_id: String, sc: Array, seme := 0) -> void:
	_nuovo_motore(voce)
	await m.avvia(voce, var_id, sc, seme)
	tavolo.inquadra_tutto()
	_aggiorna()
	_ciclo()

func _costruisci_tavolo(voce: Dictionary) -> void:
	var radice := VBoxContainer.new()
	radice.set_anchors_preset(Control.PRESET_FULL_RECT)
	radice.add_theme_constant_override("separation", 0)
	schermo.add_child(radice)
	# barra in alto
	var bp := PanelContainer.new()
	radice.add_child(bp)
	barra = HBoxContainer.new()
	barra.add_theme_constant_override("separation", 18)
	bp.add_child(barra)
	var tit := _titolo(voce["titolo"], 30)
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tit.custom_minimum_size.x = 380
	barra.add_child(tit)
	etichetta_stato = Label.new()
	etichetta_stato.add_theme_font_override("font", Dati.font_titoli)
	etichetta_stato.add_theme_font_size_override("font_size", 24)
	etichetta_stato.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etichetta_stato.custom_minimum_size.x = 300
	barra.add_child(etichetta_stato)
	barra.add_child(_bottone("Obiettivo", func(): _info(m.obiettivo if m.obiettivo != "" else "Nessun obiettivo ancora.", "Obiettivo"), 150))
	var b3d := _bottone("Vista 3D", func(): pass, 140)
	b3d.pressed.connect(func():
		var su = tavolo.vista3d == null
		tavolo.imposta_3d(su)
		b3d.text = "Vista 2D" if su else "Vista 3D")
	barra.add_child(b3d)
	if rete.web:
		barra.add_child(_bottone("Telefoni", _finestra_telefoni, 140))
	barra.add_child(_bottone("Regole", regolamento_in_partita, 120))
	barra.add_child(_bottone("Esci", func(): _conferma("Abbandonare l'indagine?", menu_principale), 100))
	# corpo
	var corpo := HBoxContainer.new()
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.add_theme_constant_override("separation", 0)
	radice.add_child(corpo)
	var sp := PanelContainer.new()
	sp.custom_minimum_size.x = 330
	corpo.add_child(sp)
	pannello_inv = VBoxContainer.new()
	pannello_inv.add_theme_constant_override("separation", 6)
	sp.add_child(pannello_inv)
	tavolo = Control.new()
	tavolo.set_script(load("res://scripts/tavolo.gd"))
	tavolo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tavolo.m = m
	corpo.add_child(tavolo)
	tavolo.tocco.connect(_tocco_tavolo)
	# plancia in basso: racconto del Custode, comandi e carte, tutto insieme
	plancia = PanelContainer.new()
	var sp_pl := StyleBoxFlat.new()
	sp_pl.bg_color = Color("1d1512")
	sp_pl.border_color = Color("6b4a2a")
	sp_pl.border_width_top = 3
	sp_pl.content_margin_left = 12
	sp_pl.content_margin_right = 12
	sp_pl.content_margin_top = 10
	sp_pl.content_margin_bottom = 10
	plancia.add_theme_stylebox_override("panel", sp_pl)
	radice.add_child(plancia)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 14)
	plancia.add_child(ph)
	zona = Control.new()
	zona.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zona.clip_contents = true
	ph.add_child(zona)
	plancia_base = HBoxContainer.new()
	plancia_base.set_anchors_preset(Control.PRESET_FULL_RECT)
	plancia_base.add_theme_constant_override("separation", 14)
	zona.add_child(plancia_base)
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_theme_constant_override("separation", 4)
	plancia_base.add_child(nv)
	suggerimento = _testo("", 21, ORO)
	nv.add_child(suggerimento)
	diario = RichTextLabel.new()
	diario.bbcode_enabled = true
	diario.scroll_active = false
	diario.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diario.custom_minimum_size = Vector2(300, 60)
	diario.add_theme_color_override("default_color", CARTA)
	diario.clip_contents = true
	nv.add_child(diario)
	diario.resized.connect(_adatta_diario)
	pannello_azioni = VBoxContainer.new()
	pannello_azioni.add_theme_constant_override("separation", 6)
	pannello_azioni.custom_minimum_size.x = 330
	plancia_base.add_child(pannello_azioni)
	# mano: le carte dell'investigatore selezionato sono i comandi
	mano = HBoxContainer.new()
	mano.add_theme_constant_override("separation", 8)
	mano.alignment = BoxContainer.ALIGNMENT_END
	ph.add_child(mano)
	_dimensiona_plancia()
	get_viewport().size_changed.connect(_dimensiona_plancia)

func _dimensiona_plancia() -> void:
	if plancia == null or not is_instance_valid(plancia):
		return
	var h: float = clampf(get_viewport_rect().size.y * 0.22, 230.0, 300.0)
	plancia.custom_minimum_size.y = h
	alto_carta = h - 24.0
	if m:
		_mano()

## Riduce il corpo del testo finché sta nel suo riquadro (niente barre di scorrimento)
func _adatta_testo(rt: RichTextLabel, mx: int, mn: int) -> void:
	if not is_instance_valid(rt) or rt.size.y < 10:
		return
	var d := mx
	while d >= mn:
		for k in ["normal_font_size", "italics_font_size", "bold_font_size", "bold_italics_font_size"]:
			rt.add_theme_font_size_override(k, d)
		if rt.get_content_height() <= rt.size.y or d == mn:
			break
		d -= 1

var _righe_diario: Array = []

func _al_diario(t: String) -> void:
	_righe_diario.append(t)
	if _righe_diario.size() > 9:
		_righe_diario.pop_front()
	_scrivi_diario()

func _scrivi_diario() -> void:
	if diario == null or not is_instance_valid(diario):
		return
	_adatta_diario.call_deferred()

## Gli ultimi eventi per intero (mai tagliati): se non ci stanno si toglie il più vecchio, poi si riduce il corpo
func _adatta_diario() -> void:
	if diario == null or not is_instance_valid(diario) or diario.size.y < 10:
		return
	var n := _righe_diario.size()
	for quante in range(min(4, n), 0, -1):
		var s := ""
		for i in range(n - quante, n):
			var r: String = Dati.piano(_righe_diario[i])
			s += (r if i == n - 1 else "[color=#a8987a]" + r + "[/color]\n")
		diario.text = s
		for d in range(22, 16, -1):
			for k in ["normal_font_size", "italics_font_size", "bold_font_size"]:
				diario.add_theme_font_size_override(k, d)
			if diario.get_content_height() <= diario.size.y:
				return
	_adatta_testo(diario, 18, 14)

func _inv_sel() -> Dictionary:
	return m.investigatori[clamp(sel, 0, m.investigatori.size() - 1)]

func _aggiorna() -> void:
	if m == null or tavolo == null or not is_instance_valid(tavolo):
		return
	var fase_t := "Fase degli investigatori" if m.fase == "investigatori" else "Fase dei Miti"
	etichetta_stato.text = "Round %d   ·   %s   ·   Minaccia %d" % [m.round_n, fase_t, m.minaccia]
	tavolo.selezionato = sel
	tavolo.celle_evidenziate = {}
	tavolo.mostri_evidenziati = []
	tavolo.nodi_evidenziati = []
	var inv := _inv_sel()
	var di_turno: bool = inv["umano"] and m.fase == "investigatori" and not m.finita and m.puo_agire(inv) and not _in_corso
	if di_turno:
		for g in m.nodi:
			var n: Dictionary = m.nodi[g]
			if m.nodo_visibile(n) and n["clic"] and m.vicino_al_nodo(inv, g):
				tavolo.nodi_evidenziati.append(g)
	if (modo == "muovi" or modo == "") and di_turno:
		# le caselle raggiungibili sono sempre illuminate: basta toccarne una per muoversi
		tavolo.celle_evidenziate = m.celle_movimento(inv)
	elif modo == "attacca":
		var d := m.distanze(inv["cella"], 3)
		for mo in m.mostri:
			if mo["cella"] == inv["cella"] or (arma.get("tipo", "") == "fuoco" or arma.get("attacco", "") == "distanza") and d.has(mo["cella"]):
				tavolo.mostri_evidenziati.append(mo)
	tavolo.ridisegna()
	_pubblica_presto = true
	_pannello_investigatori()
	_pannello_azioni()
	_mano()

func _barra_valore(icona: String, val: int, mx: int, col: Color) -> HBoxContainer:
	var h := HBoxContainer.new()
	var ic := TextureRect.new()
	ic.texture = Dati.immagine("res://assets/icone/%s.png" % icona)
	ic.custom_minimum_size = Vector2(24, 24)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(ic)
	var pb := ProgressBar.new()
	pb.max_value = mx
	pb.value = mx - val
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(110, 14)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	pb.add_theme_stylebox_override("fill", sb)
	h.add_child(pb)
	var l := Label.new()
	l.text = "%d/%d" % [mx - val, mx]
	l.add_theme_font_size_override("font_size", 16)
	l.custom_minimum_size.x = 44
	h.add_child(l)
	return h

func _pannello_investigatori() -> void:
	for c in pannello_inv.get_children():
		c.queue_free()
	for inv in m.investigatori:
		var p := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color("2a1f18") if inv["i"] != sel else Color("4a3520")
		st.border_color = inv["colore"]
		st.set_border_width_all(3 if inv["i"] == sel else 1)
		st.set_corner_radius_all(6)
		st.content_margin_left = 6
		st.content_margin_right = 6
		st.content_margin_top = 4
		st.content_margin_bottom = 4
		p.add_theme_stylebox_override("panel", st)
		p.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT or ev is InputEventScreenTouch and ev.pressed:
				sel = inv["i"]
				modo = ""
				_aggiorna())
		pannello_inv.add_child(p)
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(h)
		var r := TextureRect.new()
		r.texture = Dati.immagine(inv["dati"].get("ritratto", ""))
		r.custom_minimum_size = Vector2(64, 64)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		h.add_child(v)
		var n := Label.new()
		var stato := ""
		if inv["eliminato"]:
			stato = "  · eliminato"
		elif m.fase == "investigatori":
			stato = "  · fatto" if inv["fatto"] else ("  · %d azioni" % inv["azioni"])
		n.text = inv["nome"] + ("" if inv["umano"] else " (IA)") + stato
		n.add_theme_font_override("font", Dati.font_titoli)
		n.add_theme_font_size_override("font_size", 18)
		n.clip_text = true
		n.custom_minimum_size.x = 200
		v.add_child(n)
		v.add_child(_barra_valore("danno", inv["danni"], inv["dati"]["salute"], Color("9e2a1d")))
		v.add_child(_barra_valore("orrore", inv["orrori"], inv["dati"]["sanita"], Color("4b7fa8")))
		var info := Label.new()
		var cond: Array = inv["condizioni"].duplicate()
		if inv["concentrato"] > 0:
			cond.append("Concentrato x%d" % inv["concentrato"])
		info.text = "Indizi %d   %s" % [inv["indizi"], ", ".join(cond)]
		info.add_theme_font_size_override("font_size", 15)
		info.clip_text = true
		info.custom_minimum_size.x = 200
		v.add_child(info)

func _pannello_azioni() -> void:
	for c in pannello_azioni.get_children():
		c.queue_free()
	var inv := _inv_sel()
	var abil := ""
	for k in Regole.ABILITA:
		abil += "[img=20]res://assets/icone/%s.png[/img] %d  " % [k, m.valore(inv, k)]
	var intest := _testo("[center][b]%s[/b][/center]\n[center]%s[/center]" % [inv["nome"], abil], 18, ORO)
	pannello_azioni.add_child(intest)
	suggerimento.text = ""
	var bottoni := []
	if m.finita:
		bottoni.append(_bottone("Torna al menu", menu_principale, 280))
	elif m.fase != "investigatori":
		suggerimento.text = "[i]Fase dei Miti in corso…[/i]"
	elif not inv["umano"]:
		suggerimento.text = "[i]%s è guidato dall'IA.[/i]" % inv["nome"]
	elif m.puo_agire(inv):
		suggerimento.text = "[b]Tocca a %s[/b] · azioni rimaste: [b]%d[/b] · tocca una casella illuminata per muoverti, un segnalino cerchiato o un pulsante qui a destra; le carte si usano toccandole." % [inv["nome"], inv["azioni"]]
		for g in tavolo.nodi_evidenziati:
			var gg: String = g
			bottoni.append(_bottone(m._nome_nodo(gg, m.nodi[gg]), func():
				modo = ""
				_esegui(func(): await m.usa_nodo(inv, gg)), 280))
		for mo in m.mostri:
			if mo["cella"] == inv["cella"]:
				var mm: Dictionary = mo
				bottoni.append(_bottone("Attacca %s a mani nude" % mo["nome"], func():
					_esegui(func(): await m.attacca(inv, mm, {})), 280))
		if inv["dati"]["capacita"].begins_with("az_") and not inv["usi_round"].has("capacita"):
			bottoni.append(_bottone("Capacità speciale", func(): _usa_capacita(inv), 280))
		if m.incendi.has(inv["cella"]):
			bottoni.append(_bottone("Spegni l'incendio", func(): _esegui(func(): await m.spegni_incendio(inv)), 280))
		var compagni := []
		for x in m.investigatori:
			if x != inv and x["cella"] == inv["cella"] and not x["eliminato"]:
				compagni.append(x)
		if compagni.size() > 0 and inv["oggetti"].size() > 0:
			bottoni.append(_bottone("Scambia oggetti", func(): _scambio(inv, compagni), 280))
		bottoni.append(_bottone("Fine turno", func():
			modo = ""
			m.fine_turno(inv)
			_ciclo(), 280))
	elif not inv["fatto"] and not inv["eliminato"] and m.fase == "investigatori":
		suggerimento.text = "[b]%s ha finito le azioni[/b]: premi [b]Fine turno[/b] per passare la mano." % inv["nome"]
		bottoni.append(_bottone("Fine turno", func():
			modo = ""
			m.fine_turno(inv)
			_ciclo(), 280))
	else:
		suggerimento.text = "[i]%s ha concluso il turno.[/i]" % inv["nome"]
	if not m.finita and m.fase == "investigatori" and m.tutti_fatti():
		bottoni.append(_bottone("Fase dei Miti", func(): _esegui(func():
			if tutorial:
				await tutorial.evento("miti")
			await m.fine_fase_investigatori()), 280))
	# molti comandi: su due colonne, sempre senza scorrere
	var g2 := GridContainer.new()
	g2.columns = 2 if bottoni.size() > 4 else 1
	g2.add_theme_constant_override("h_separation", 6)
	g2.add_theme_constant_override("v_separation", 6)
	pannello_azioni.custom_minimum_size.x = 520 if g2.columns == 2 else 330
	pannello_azioni.add_child(g2)
	for bt in bottoni:
		bt.add_theme_font_size_override("font_size", 17 if g2.columns == 2 else 19)
		bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bt.custom_minimum_size = Vector2(255 if g2.columns == 2 else 330, 40)
		g2.add_child(bt)

func _mano() -> void:
	if mano == null or not is_instance_valid(mano) or m == null or m.investigatori.is_empty():
		return
	for c in mano.get_children():
		c.queue_free()
	var inv := _inv_sel()
	var carte := []
	# carte danno e orrore a faccia in su (effetti che restano)
	for f in inv.get("ferite", []):
		carte.append({"img": Dati.immagine(f["img"]), "nome": f["nome"], "ferita": f})
	for ob in inv["oggetti"]:
		var p: String = ob.get("carta", "")
		carte.append({"img": Dati.immagine(p) if p != "" else Dati.immagine(ob.get("immagine", "")), "nome": ob["nome"], "ob": ob})
	if carte.is_empty():
		var l := _testo("[center][i]%s non possiede oggetti né incantesimi.[/i][/center]" % inv["nome"], 18, CARTA_SCURA)
		l.custom_minimum_size.x = 200
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mano.add_child(l)
		return
	# le carte più grandi possibile: tutta l'altezza della plancia, restringendo solo se sono tante
	var largo: float = get_viewport_rect().size.x - pannello_azioni.custom_minimum_size.x - 420.0
	var h: float = alto_carta
	var w: float = h * 0.66
	var n := carte.size()
	if n * (w + 8) > largo:
		w = max(90.0, largo / n - 8)
		h = w / 0.66
	var di_turno: bool = inv["umano"] and m.fase == "investigatori" and m.puo_agire(inv) and not m.finita
	for c in carte:
		var cornice := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0, 0, 0, 0)
		st.set_border_width_all(4)
		st.set_corner_radius_all(6)
		var usabile: bool = c.has("ob") and di_turno and (m.azioni_oggetto(c["ob"]) or (c["ob"].get("tipo", "") in ["pesante", "taglio", "fuoco"] and m.mostri.size() > 0))
		st.border_color = Color("e8c55a") if usabile else (Color("8a1c12") if c.has("ferita") else Color(0, 0, 0, 0))
		cornice.add_theme_stylebox_override("panel", st)
		var b := TextureButton.new()
		b.texture_normal = c["img"]
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.custom_minimum_size = Vector2(w, h)
		b.tooltip_text = c["nome"]
		if b.texture_normal == null:
			var l2 := Label.new()
			l2.text = c["nome"]
			l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l2.custom_minimum_size = Vector2(w - 8, 0)
			b.add_child(l2)
		if c.has("ferita"):
			var f: Dictionary = c["ferita"]
			b.pressed.connect(func(): messaggio("[b]%s[/b] — %s a faccia in su" % [f["nome"], "danno" if f["mazzo"] == "danno" else "orrore"], ["Chiudi"], {"img": Dati.immagine(f["img"]), "grande": true, "locale": true, "sopra": true}))
		else:
			var ob: Dictionary = c["ob"]
			b.pressed.connect(func(): _usa_carta(inv, ob))
		cornice.add_child(b)
		mano.add_child(cornice)

func _usa_carta(inv: Dictionary, ob: Dictionary) -> void:
	if not inv["umano"] or not m.puo_agire(inv):
		_info_carta(ob)
		return
	var t: String = ob.get("tipo", "")
	var attacco: bool = t in ["pesante", "taglio", "fuoco"] or (t == "incantesimo" and ob.get("attacco", "") != "")
	var opzioni := []
	if attacco and m.mostri.size() > 0:
		opzioni.append("Attacca con questa carta")
	if m.azioni_oggetto(ob):
		opzioni.append("Usa (1 azione)")
	opzioni.append("Guarda la carta")
	opzioni.append("Chiudi")
	var r: int = await messaggio("[b]%s[/b]" % ob["nome"], opzioni, {"img": Dati.immagine(ob.get("carta", ob.get("immagine", ""))), "grande": true, "locale": true})
	match opzioni[r]:
		"Attacca con questa carta":
			arma = ob
			modo = "attacca"
			_aggiorna()
		"Usa (1 azione)":
			var b := inv
			var cosa := str(ob.get("effetti", []))
			if cosa.find("gittata") >= 0:
				b = await _scegli_compagno(inv, "Su chi?")
			_esegui(func(): await m.usa_oggetto(inv, ob, b))
		"Guarda la carta":
			_info_carta(ob)

func _info_carta(ob: Dictionary) -> void:
	var img = Dati.immagine(ob.get("carta", ob.get("immagine", "")))
	var t := "[b]%s[/b]" % ob["nome"]
	if ob.has("carta_retro"):
		await messaggio(t + "\n[i]Fronte[/i]", ["Retro", "Chiudi"], {"img": img, "grande": true, "locale": true, "sopra": true})
		await messaggio(t + "\n[i]Retro (quando la giri)[/i]", ["Chiudi"], {"img": Dati.immagine(ob["carta_retro"]), "grande": true, "locale": true, "sopra": true})
	else:
		await messaggio(t, ["Chiudi"], {"img": img, "grande": true, "locale": true, "sopra": true})

func _scegli_compagno(inv: Dictionary, domanda: String) -> Dictionary:
	var d := m.distanze(inv["cella"], 3)
	var lista := []
	var nomi := []
	for x in m.investigatori:
		if not x["eliminato"] and d.has(x["cella"]):
			lista.append(x)
			nomi.append(x["nome"])
	var r: int = await messaggio(domanda, nomi, {"locale": true})
	return lista[r]

func _usa_capacita(inv: Dictionary) -> void:
	var b := inv
	if inv["dati"]["capacita"] in ["az_concentra_altro", "az_azione_altro", "az_cura_orrore", "az_cura_danno", "az_indizio_altro"]:
		b = await _scegli_compagno(inv, inv["dati"]["testo"] + "\n\nSu chi?")
	m.usa_capacita(inv, b)

func _scambio(inv: Dictionary, compagni: Array) -> void:
	var nomi := []
	for o in inv["oggetti"]:
		nomi.append(o["nome"])
	nomi.append("Annulla")
	var r: int = await messaggio("Quale oggetto vuoi dare?", nomi, {"locale": true})
	if r >= inv["oggetti"].size():
		return
	var ob = inv["oggetti"][r]
	var n2 := []
	for x in compagni:
		n2.append(x["nome"])
	var r2: int = await messaggio("A chi?", n2, {"locale": true})
	m.scambia(inv, compagni[r2], ob)

func _esegui(f: Callable) -> void:
	if _in_corso:
		return
	_in_corso = true
	await f.call()
	_in_corso = false
	modo = ""
	_aggiorna()
	_ciclo()

func _tocco_tavolo(p: Vector2) -> void:
	if m == null or _in_corso or finestra != null:
		return
	var inv := _inv_sel()
	# investigatore toccato: lo seleziona
	for x in m.investigatori:
		if x["in_gioco"] and not x["eliminato"] and m.cella_di(p.x, p.y) == x["cella"] and modo == "" and x["i"] != sel and not tavolo.celle_evidenziate.has(x["cella"]):
			var vicino := false
			for g2 in m.nodi:
				var n0: Dictionary = m.nodi[g2]
				if m.nodo_visibile(n0) and n0["clic"] and Vector2(n0["x"], n0["y"]).distance_to(p) < 0.22:
					vicino = true
			if not vicino:
				sel = x["i"]
				_aggiorna()
				return
	if modo == "attacca":
		for mo in tavolo.mostri_evidenziati:
			if m.cella_di(p.x, p.y) == mo["cella"]:
				var a := arma
				_esegui(func(): await m.attacca(inv, mo, a))
				return
		modo = ""
		_aggiorna()
		return
	if not inv["umano"]:
		return
	# segnalini
	var best := ""
	var bd := 0.3
	for g2 in m.nodi:
		var n: Dictionary = m.nodi[g2]
		if not m.nodo_visibile(n) or not n["clic"]:
			continue
		var d := Vector2(n["x"], n["y"]).distance_to(p)
		if d < bd:
			bd = d
			best = g2
	if best != "":
		if not m.vicino_al_nodo(inv, best):
			_info("Devi trovarti nella casella del segnalino (o accanto alla porta) per usarlo.", "Troppo lontano")
			return
		modo = ""
		_esegui(func(): await m.usa_nodo(inv, best))
		return
	var cm := m.cella_di(p.x, p.y)
	if tavolo.celle_evidenziate.has(cm) and m.celle.has(cm):
		_esegui(func(): await m.muovi(inv, cm))
		return
	if modo == "muovi":
		modo = ""
		_aggiorna()
		return
	# mostro toccato: scheda
	for mo in m.mostri:
		if m.cella_di(p.x, p.y) == mo["cella"]:
			var st: Dictionary = mo["stat"]
			_info("[b]%s[/b]\nSalute %d/%d · Consapevolezza %d · Orrore %d · Forza %d %s" % [mo["nome"], mo["salute"] - mo["danni"], mo["salute"], st["consapevolezza"], st["orrore"], st["forza"], ("· " + st["tratto"]) if st["tratto"] != "" else ""], mo["nome"])
			return

## Fa giocare gli investigatori dell'IA e passa la selezione al prossimo giocatore
func _ciclo() -> void:
	if m == null or m.finita or _in_corso:
		return
	if m.fase != "investigatori":
		return
	for inv in m.investigatori:
		if not inv["fatto"] and not inv["eliminato"] and not inv["umano"]:
			_in_corso = true
			sel = inv["i"]
			_aggiorna()
			await ia.turno(inv)
			_in_corso = false
			_aggiorna()
			_ciclo()
			return
	for inv in m.investigatori:
		if not inv["fatto"] and not inv["eliminato"] and inv["umano"]:
			if _inv_sel()["fatto"] or not _inv_sel()["umano"]:
				sel = inv["i"]
			_aggiorna()
			return
	# tutti hanno giocato: la fase dei Miti parte da sola se non ci sono giocatori umani
	var umani := false
	for inv in m.investigatori:
		if inv["umano"]:
			umani = true
	# quando l'ultimo ha chiuso il turno parte da sola la fase dei Miti
	await get_tree().create_timer(0.6 if umani else 0.5).timeout
	if m.fase == "investigatori" and m.tutti_fatti() and not m.finita:
		_esegui(func():
			if tutorial and umani:
				await tutorial.evento("miti")
			await m.fine_fase_investigatori())

func _attendi_pedine() -> void:
	if tavolo == null or not is_instance_valid(tavolo):
		return
	_aggiorna()
	for k in 3:
		await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(tavolo) and tavolo.in_moto() and Time.get_ticks_msec() - t0 < 3000:
		await get_tree().process_frame

func _fine(v: bool) -> void:
	_salvata = ""
	rete.salva_partita({})
	await get_tree().create_timer(0.4).timeout
	_info("[center][b]%s[/b][/center]\n\nL'indagine è terminata dopo %d round." % ["Vittoria!" if v else "Sconfitta…", m.round_n], "Fine dell'indagine")
	_aggiorna()

# ------------------------------------------------------------------ finestre (interfaccia del Custode)

func automatico() -> bool:
	return false

func _apri_finestra(larghezza := 980, nella_plancia := true) -> VBoxContainer:
	# durante la partita le finestre del Custode stanno nella plancia in basso: la mappa resta libera
	_in_plancia = nella_plancia and zona != null and is_instance_valid(zona) and tavolo != null and is_instance_valid(tavolo)
	finestra = PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	finestra.add_child(v)
	if _in_plancia:
		var st := _pergamena()
		st.shadow_size = 0
		st.content_margin_left = 18
		st.content_margin_right = 18
		st.content_margin_top = 10
		st.content_margin_bottom = 10
		finestra.add_theme_stylebox_override("panel", st)
		finestra.set_anchors_preset(Control.PRESET_FULL_RECT)
		plancia_base.visible = false
		zona.add_child(finestra)
		v.add_theme_constant_override("separation", 8)
		return v
	velo = ColorRect.new()
	velo.color = Color(0, 0, 0, 0.55)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(velo)
	finestra.add_theme_stylebox_override("panel", _pergamena())
	finestra.custom_minimum_size = Vector2(larghezza, 0)
	velo.add_child(finestra)
	_centra_finestra.call_deferred()
	return v

func _centra_finestra() -> void:
	if finestra and not _in_plancia:
		finestra.reset_size()
		var dim: Vector2 = get_viewport_rect().size
		finestra.size.x = min(finestra.custom_minimum_size.x, dim.x - 40)
		finestra.position = (dim - finestra.size) / 2.0

func _chiudi_finestra() -> void:
	if velo:
		velo.queue_free()
	elif finestra and is_instance_valid(finestra):
		finestra.queue_free()
	if _in_plancia and plancia_base and is_instance_valid(plancia_base):
		plancia_base.visible = true
	velo = null
	finestra = null
	_in_plancia = false

## Messaggio con pulsanti; ritorna l'indice scelto. I messaggi sono in coda: uno alla volta.
func messaggio(t: String, pulsanti: Array, opz: Dictionary = {}) -> int:
	_coda_msg += 1
	while finestra != null:
		await get_tree().process_frame
	_coda_msg -= 1
	var chi: int = int(opz.get("inv", -1))
	var ia_risponde: bool = chi >= 0 and chi < m.investigatori.size() and not m.investigatori[chi]["umano"] and not opz.get("locale", false) if m else false
	if chi >= 0 and m and chi < m.investigatori.size() and m.investigatori[chi]["umano"] and sel != chi:
		# il messaggio riguarda un investigatore: le sue carte restano a portata di mano
		sel = chi
		_aggiorna()
	var v := _apri_finestra(1100 if opz.get("img") else 900, not opz.get("sopra", false))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	if _in_plancia:
		h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if opz.get("img") != null:
		var tr := TextureRect.new()
		tr.texture = opz["img"]
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if _in_plancia:
			var ah: float = alto_carta - 20.0
			tr.custom_minimum_size = Vector2(ah * (0.66 if opz.get("grande", false) else 1.0), ah)
		else:
			tr.custom_minimum_size = Vector2(420, 640) if opz.get("grande", false) else Vector2(220, 220)
		h.add_child(tr)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	h.add_child(col)
	if opz.get("titolo", "") != "":
		col.add_child(_titolo(Dati.pulisci(opz["titolo"]), 28 if _in_plancia else 30, SANGUE))
	var rt := _testo(Dati.bb(t, 26), 25, INCHIOSTRO)
	rt.custom_minimum_size.x = 420 if _in_plancia else 560
	col.add_child(rt)
	if _in_plancia:
		rt.fit_content = false
		rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rt.resized.connect(func(): _adatta_testo(rt, 26, 15))
	var bh: Container
	if _in_plancia:
		var bv := VBoxContainer.new()
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bv.add_theme_constant_override("separation", 8)
		bv.custom_minimum_size.x = 300
		h.add_child(bv)
		bh = bv
	else:
		var hf := HFlowContainer.new()
		hf.alignment = FlowContainer.ALIGNMENT_CENTER
		hf.add_theme_constant_override("h_separation", 12)
		hf.add_theme_constant_override("v_separation", 10)
		v.add_child(hf)
		bh = hf
	_risposta = -1
	_seq += 1
	if m and not ia_risponde and not opz.get("locale", false):
		# messaggio per un investigatore (lo risponde il suo telefono) o per tutti (inv -1: qualunque telefono può proseguire)
		var per = chi if chi >= 0 and chi < m.investigatori.size() and m.investigatori[chi]["umano"] else -1
		_richiesta = {"n": _seq, "tipo": "msg", "inv": per, "chi": m.investigatori[per]["nome"] if per >= 0 else "", "titolo": Dati.pulisci(opz.get("titolo", "")),
			"testo": _html(t), "pulsanti": pulsanti.map(func(x): return _senza_icone(str(x))), "annulla": int(opz.get("annulla", -1))}
		_pubblica()
	var scelta_ia := -1
	if ia_risponde:
		scelta_ia = ia.scegli(t, pulsanti, opz)
	for i in pulsanti.size():
		var b := Button.new()
		b.text = Dati.pulisci(str(pulsanti[i]))
		b.custom_minimum_size = Vector2(300 if _in_plancia else 220, 46 if _in_plancia else 52)
		b.add_theme_font_size_override("font_size", (20 if pulsanti.size() <= 4 else 17) if _in_plancia else 22)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if i == scelta_ia:
			b.add_theme_color_override("font_color", Color("ffe08a"))
			b.text = "IA: " + b.text
		var k := i
		b.pressed.connect(func(): _risposta = k)
		bh.add_child(b)
	_centra_finestra.call_deferred()
	if ia_risponde and lettura_auto:
		var attesa: float = clampf(1.5 + t.length() / 60.0, 2.0, 9.0)
		var t0 := Time.get_ticks_msec()
		while _risposta < 0 and Time.get_ticks_msec() - t0 < attesa * 1000:
			await get_tree().process_frame
		if _risposta < 0:
			_risposta = scelta_ia
	while _risposta < 0:
		await get_tree().process_frame
	var r := _risposta
	_richiesta = {}
	_pubblica_presto = true
	_chiudi_finestra()
	if ia_risponde and r != scelta_ia and scelta_ia >= 0:
		pass
	return r

func _info(t: String, titolo := "") -> void:
	await messaggio(t, ["Chiudi"], {"titolo": titolo, "locale": true})

func _conferma(t: String, f: Callable) -> void:
	var r: int = await messaggio(t, ["Sì", "No"], {"locale": true})
	if r == 0:
		f.call()

func scegli_investigatore(lista: Array, t: String) -> int:
	var nomi := []
	for x in lista:
		nomi.append(x["nome"])
	return await messaggio(t + "\n\n[i]Chi effettua la prova?[/i]", nomi, {"locale": true})

## Tiro dei dadi: l'investigatore umano può spendere indizi e concentrazione
func tiro(info: Dictionary) -> Array:
	var inv: Dictionary = m.investigatori[info["inv"]]
	if tutorial and inv["umano"]:
		await tutorial.evento("tiro")
	var dadi: Array = info["dadi"].duplicate()
	if not inv["umano"]:
		dadi = m._tiro_automatico(inv, info)
		await _mostra_dadi(inv, info, dadi, false)
		return dadi
	return await _mostra_dadi(inv, info, dadi, true)

func _mostra_dadi(inv: Dictionary, info: Dictionary, dadi: Array, interattivo: bool) -> Array:
	while finestra != null:
		await get_tree().process_frame
	var v0 := _apri_finestra(980)
	var nome_ab: String = Dati.NOMI_ABILITA.get(info["abilita"], info["abilita"])
	# nella plancia: dadi a sinistra, pulsanti a destra
	var hv := HBoxContainer.new()
	hv.add_theme_constant_override("separation", 20)
	hv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v0.add_child(hv)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	hv.add_child(v)
	v.add_child(_titolo("%s — prova di %s" % [inv["nome"], nome_ab], 28, SANGUE))
	if info["soglia"] > 0:
		v.add_child(_testo("[center]Servono [b]%d[/b] successi.[/center]" % info["soglia"], 21, INCHIOSTRO))
	var riga := HBoxContainer.new()
	riga.alignment = BoxContainer.ALIGNMENT_CENTER
	riga.add_theme_constant_override("separation", 10)
	v.add_child(riga)
	var stato := _testo("", 21, INCHIOSTRO)
	v.add_child(stato)
	var bh := VBoxContainer.new() if _in_plancia else HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 10)
	if _in_plancia:
		bh.custom_minimum_size.x = 340
		hv.add_child(bh)
	else:
		v.add_child(bh)
	var fatto := [false]
	var ridisegna := func(): pass
	_seq += 1
	var n_tiro = _seq
	ridisegna = func():
		for c in riga.get_children():
			c.queue_free()
		for i in dadi.size():
			var b := TextureButton.new()
			var f: String = dadi[i]
			b.texture_normal = Dati.immagine("res://assets/icone/successo.png" if f == "S" else ("res://assets/icone/lente.png" if f == "L" else "res://assets/icone/dado_vuoto.png"))
			b.ignore_texture_size = true
			b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			b.custom_minimum_size = Vector2(76, 76)
			b.tooltip_text = "Tocca per ritirare (spende 1 concentrazione)"
			var k := i
			b.pressed.connect(func():
				if interattivo and inv["concentrato"] > 0 and dadi[k] != "S":
					inv["concentrato"] -= 1
					dadi[k] = Regole.tira_dado(m.rng)
					ridisegna.call())
			riga.add_child(b)
		var s := Regole.successi(dadi)
		if interattivo:
			_richiesta = {"n": n_tiro, "tipo": "tiro", "inv": inv["i"], "chi": inv["nome"], "titolo": "%s — prova di %s" % [inv["nome"], nome_ab],
				"dadi": dadi, "soglia": info["soglia"], "usabili": info.get("indizi_usabili", true)}
			_tiro_ctx = {"dadi": dadi, "inv": inv, "ridisegna": ridisegna, "fatto": fatto, "usabili": info.get("indizi_usabili", true)}
			_pubblica()
		stato.text = "[center]Successi: [b]%d[/b]   ·   Indizi: %d   ·   Concentrazione: %d%s[/center]" % [s, inv["indizi"], inv["concentrato"], "" if info.get("indizi_usabili", true) else "   ·   [i]oscurità: niente indizi[/i]"]
		for c in bh.get_children():
			c.queue_free()
		if interattivo:
			if inv["indizi"] > 0 and dadi.has("L") and info.get("indizi_usabili", true):
				var bi := _bottone("Spendi 1 indizio: lente in successo", func():
					inv["indizi"] -= 1
					dadi[dadi.find("L")] = "S"
					ridisegna.call(), 330)
				bi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				bh.add_child(bi)
			bh.add_child(_bottone("Conferma", func(): fatto[0] = true, 330 if _in_plancia else 200))
		_centra_finestra.call_deferred()
	ridisegna.call()
	if interattivo:
		while not fatto[0]:
			await get_tree().process_frame
		_richiesta = {}
		_tiro_ctx = {}
		_pubblica_presto = true
	else:
		var t0 := Time.get_ticks_msec()
		var vai := [false]
		bh.add_child(_bottone("Continua", func(): vai[0] = true, 200))
		while not vai[0] and Time.get_ticks_msec() - t0 < 2200:
			await get_tree().process_frame
	_chiudi_finestra()
	_aggiorna()
	return dadi

## Rompicapo: codice (mastermind con simboli). Ogni tentativo costa un passo; gli indizi aggiungono passi.
func rompicapo(d: Dictionary) -> Dictionary:
	var inv: Dictionary = m.investigatori[d["inv"]]
	if not inv["umano"]:
		var p := clampf(0.25 + 0.08 * d["passi"], 0.2, 0.9)
		var ok := m.rng.randf() < p
		await messaggio("%s tenta di risolvere il rompicapo… %s" % [inv["nome"], "riuscito!" if ok else "non ce la fa, per ora."], ["Continua"], {"inv": inv["i"]})
		return {"risolto": ok, "indizi_usati": 0}
	while finestra != null:
		await get_tree().process_frame
	if d["tipo"] in ["lock", "slide", "pipe", "rotate", "tower"]:
		return await _rompicapo_mosse(d)
	var lung: int = clamp(int(d.get("lunghezza", 4)), 3, 5)
	var nsimb: int = clamp(int(d.get("simboli", 4)), 3, 6)
	var simboli := ["forza", "agilita", "osservazione", "sapienza", "influenza", "volonta"].slice(0, nsimb)
	var stato = d.get("stato", null)
	var soluzione: Array = []
	var tentativi: Array = []
	if stato is Dictionary:
		soluzione = stato["soluzione"]
		tentativi = stato["tentativi"]
	else:
		for i in lung:
			soluzione.append(m.rng.randi() % nsimb)
	var passi: int = d["passi"]
	var usati_ind := 0
	var v := _apri_finestra(1000, false)
	v.add_child(_titolo("Rompicapo", 34, SANGUE))
	v.add_child(_testo("[center]Trova la sequenza segreta di %d simboli. Dopo ogni tentativo: [b]oro[/b] = simbolo giusto al posto giusto, [b]bianco[/b] = simbolo giusto al posto sbagliato. Hai [b]%d[/b] tentativi (la tua %s); ogni indizio speso ne aggiunge uno.[/center]" % [lung, passi, Dati.NOMI_ABILITA.get(d["abilita"], "")], 20, INCHIOSTRO))
	var storia := VBoxContainer.new()
	v.add_child(storia)
	var cur: Array = []
	for i in lung:
		cur.append(0)
	var riga := HBoxContainer.new()
	riga.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(riga)
	var info := _testo("", 21, INCHIOSTRO)
	v.add_child(info)
	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 12)
	v.add_child(bh)
	var esito := [0]
	var aggiorna_r := func(): pass
	aggiorna_r = func():
		for c in riga.get_children():
			c.queue_free()
		for i in lung:
			var b := TextureButton.new()
			b.texture_normal = Dati.immagine("res://assets/icone/%s.png" % simboli[cur[i]])
			b.ignore_texture_size = true
			b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			b.custom_minimum_size = Vector2(76, 76)
			var k := i
			b.pressed.connect(func():
				cur[k] = (cur[k] + 1) % nsimb
				aggiorna_r.call())
			riga.add_child(b)
		for c in storia.get_children():
			c.queue_free()
		for tt in tentativi:
			var h := HBoxContainer.new()
			h.alignment = BoxContainer.ALIGNMENT_CENTER
			for s in tt["seq"]:
				var ic := TextureRect.new()
				ic.texture = Dati.immagine("res://assets/icone/%s.png" % simboli[s])
				ic.custom_minimum_size = Vector2(36, 36)
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				h.add_child(ic)
			var l := Label.new()
			l.text = "   oro %d   bianco %d" % [tt["oro"], tt["bianco"]]
			l.add_theme_color_override("font_color", INCHIOSTRO)
			h.add_child(l)
			storia.add_child(h)
		info.text = "[center]Tentativi rimasti: [b]%d[/b]   ·   Indizi: %d[/center]" % [passi, inv["indizi"] - usati_ind]
		_centra_finestra.call_deferred()
	aggiorna_r.call()
	bh.add_child(_bottone("Prova la sequenza", func():
		if passi <= 0:
			return
		passi -= 1
		var oro := 0
		var bianco := 0
		var cs := {}
		var cg := {}
		for i in lung:
			if cur[i] == soluzione[i]:
				oro += 1
			else:
				cs[soluzione[i]] = cs.get(soluzione[i], 0) + 1
				cg[cur[i]] = cg.get(cur[i], 0) + 1
		for k in cg:
			bianco += min(cg[k], cs.get(k, 0))
		tentativi.append({"seq": cur.duplicate(), "oro": oro, "bianco": bianco})
		if oro == lung:
			esito[0] = 1
		elif passi <= 0:
			esito[0] = 2
		aggiorna_r.call(), 300))
	bh.add_child(_bottone("Spendi un indizio (+1 tentativo)", func():
		if inv["indizi"] - usati_ind > 0:
			usati_ind += 1
			passi += 1
			aggiorna_r.call(), 380))
	bh.add_child(_bottone("Chiudi (riprendi più tardi)", func(): esito[0] = 2, 320))
	while esito[0] == 0:
		await get_tree().process_frame
	_chiudi_finestra()
	return {"risolto": esito[0] == 1, "indizi_usati": usati_ind, "stato": {"soluzione": soluzione, "tentativi": tentativi}}

# ------------------------------------------------------------------ regolamento e tutorial

func regolamento() -> void:
	_svuota()
	var r = load("res://scripts/regolamento.gd").new()
	r.costruisci(self, schermo, menu_principale)

func regolamento_in_partita() -> void:
	var r = load("res://scripts/regolamento.gd").new()
	await r.finestra(self)

func avvia_tutorial() -> void:
	var tut = load("res://scripts/tutorial.gd").new()
	add_child(tut)
	tut.avvia(self)


# ------------------------------------------------------------------ telefoni e salvataggi

func _process(_d: float) -> void:
	if _pubblica_presto:
		_pubblica_presto = false
		_pubblica()

func _evento_rete(e: Dictionary) -> void:
	match e.get("e", ""):
		"salvata":
			_salvata = str(e.get("stato", ""))
			if _in_menu:
				menu_principale()
		"stanza":
			_disegna_stanza()
		"posto":
			posti[int(e["i"])] = str(e.get("nome", ""))
			_disegna_stanza()
			_pubblica_presto = true
			if m:
				_aggiorna()
		"via":
			posti.erase(int(e["i"]))
			_disegna_stanza()
		"azione":
			_azione_telefono(int(e["s"]), str(e["k"]), JSON.parse_string(str(e.get("v", "{}"))))

func _disegna_stanza() -> void:
	if _stanza_box == null or not is_instance_valid(_stanza_box) or not online:
		return
	for c in _stanza_box.get_children():
		c.queue_free()
	if rete.codice == "":
		_stanza_box.add_child(_testo("[i]Apro la stanza…[/i]", 19))
		return
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_stanza_box.add_child(h)
	var qr = TextureRect.new()
	qr.texture = rete.qr(rete.url)
	qr.custom_minimum_size = Vector2(170, 170)
	qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(qr)
	var t = "[b]Codice %s[/b]\nInquadrate il QR con il telefono: ogni giocatore umano prende il suo investigatore, nell'ordine della squadra.\n" % rete.codice
	var k = posti.keys()
	k.sort()
	for i in k:
		t += "• posto %d: %s\n" % [i + 1, posti[i]]
	var tt := _testo(t, 18)
	tt.custom_minimum_size = Vector2(300, 0)
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tt.fit_content = true
	h.add_child(tt)

func _inv_umani() -> Array:
	var r = []
	if m:
		for inv in m.investigatori:
			if inv["umano"]:
				r.append(inv)
	return r

func _posto_di(inv: Dictionary) -> int:
	var u = _inv_umani()
	var i = u.find(inv)
	return i if posti.has(i) else -1

func _html(t: String) -> String:
	var s = Dati.pulisci(t).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
	for g in Dati.ICONE:
		s = s.replace(g, "<img class=\"ic\" src=\"icone/%s.png\" alt=\"\">" % Dati.ICONE[g])
	for k in ["b", "i"]:
		s = s.replace("[%s]" % k, "<%s>" % k).replace("[/%s]" % k, "</%s>" % k)
	var re = RegEx.new()
	re.compile("\\[/?[a-z]+[^\\]]*\\]")
	s = re.sub(s, "", true)
	return s.replace("\n", "<br>")

func _pubblica() -> void:
	if rete == null or rete.codice == "" or m == null:
		return
	var invs = []
	for inv in m.investigatori:
		var carte = []
		for f in inv.get("ferite", []):
			carte.append({"nome": f["nome"], "file": "ferite/" + str(f["img"]).get_file()})
		for o in inv["oggetti"]:
			var f = str(o.get("carta", ""))
			if f != "":
				carte.append({"nome": o["nome"], "file": "carte/" + f.get_file()})
		invs.append({"i": inv["i"], "nome": inv["nome"], "posto": _posto_di(inv), "colore": "#" + inv["colore"].to_html(false),
			"ritratto": "ritratti/" + str(inv["dati"].get("ritratto", "")).get_file(), "danni": inv["danni"], "salute": inv["dati"]["salute"],
			"orrori": inv["orrori"], "sanita": inv["dati"]["sanita"], "indizi": inv["indizi"], "conc": inv["concentrato"],
			"cond": inv["condizioni"], "azioni": inv["azioni"], "carte": carte})
	var turno = -1
	var azioni = []
	if m.fase == "investigatori" and not _in_corso and finestra == null and sel < m.investigatori.size():
		var x = m.investigatori[sel]
		if x["umano"] and m.puo_agire(x):
			turno = x["i"]
			azioni = m.azioni_disponibili(x)
	var diario_p = []
	for r in _righe_diario.slice(max(0, _righe_diario.size() - 8)):
		diario_p.append(Dati.piano(r).substr(0, 200))
	var d = {"seq": _seq, "round": m.round_n, "fase": "Investigatori" if m.fase == "investigatori" else "Miti", "minaccia": m.minaccia,
		"obiettivo": _html(m.obiettivo), "inv": invs, "turno": turno, "azioni": azioni, "richiesta": _richiesta, "diario": diario_p}
	var j = JSON.stringify(d)
	if j.length() > 19000:
		d["diario"] = []
		d["obiettivo"] = d["obiettivo"].substr(0, 800)
	rete.stato(d)

func _azione_telefono(s: int, k: String, v) -> void:
	if m == null or not v is Dictionary:
		return
	var u = _inv_umani()
	print("telefono: posto %d azione %s %s (richiesta n=%s inv=%s)" % [s, k, str(v), str(_richiesta.get("n", "-")), str(_richiesta.get("inv", "-"))])
	if s < 0 or s >= u.size():
		return
	var inv = u[s]
	match k:
		"risp":
			if _richiesta.get("tipo", "") == "msg" and int(v.get("n", -1)) == int(_richiesta.get("n", -2)) and int(_richiesta.get("inv", -1)) in [int(inv["i"]), -1]:
				_risposta = int(v.get("i", 0))
		"ind":
			if _tiro_ctx.get("inv") == inv and inv["indizi"] > 0 and _tiro_ctx["dadi"].has("L") and _tiro_ctx.get("usabili", true):
				inv["indizi"] -= 1
				_tiro_ctx["dadi"][_tiro_ctx["dadi"].find("L")] = "S"
				_tiro_ctx["ridisegna"].call()
		"conc":
			var i = int(v.get("i", -1))
			if _tiro_ctx.get("inv") == inv and inv["concentrato"] > 0 and i >= 0 and i < _tiro_ctx["dadi"].size() and _tiro_ctx["dadi"][i] != "S":
				inv["concentrato"] -= 1
				_tiro_ctx["dadi"][i] = Regole.tira_dado(m.rng)
				_tiro_ctx["ridisegna"].call()
		"ok":
			if _tiro_ctx.get("inv") == inv:
				_tiro_ctx["fatto"][0] = true
		"az":
			if _in_corso or finestra != null or not m.puo_agire(inv) or m.fase != "investigatori":
				return
			sel = inv["i"]
			var id = str(v.get("id", ""))
			_esegui(func(): await m.esegui_azione(inv, id))


# ------------------------------------------------------------------ carta danno/orrore appena pescata

var _coda_ferite: Array = []
var _ferita_box: Control

func _mostra_ferita(inv: Dictionary, c: Dictionary) -> void:
	_coda_ferite.append([inv, c])
	if _ferita_box == null or not is_instance_valid(_ferita_box):
		_scorri_ferite()

func _scorri_ferite() -> void:
	while _coda_ferite.size() > 0:
		var x = _coda_ferite.pop_front()
		if tavolo == null or not is_instance_valid(tavolo):
			_coda_ferite.clear()
			return
		var inv: Dictionary = x[0]
		var c: Dictionary = x[1]
		var box := PanelContainer.new()
		box.theme = theme
		_ferita_box = box
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		box.add_child(v)
		var t := Label.new()
		t.text = "%s: %s" % [inv["nome"], "danno a faccia in su" if c["mazzo"] == "danno" else "orrore a faccia in su"]
		t.add_theme_font_override("font", Dati.font_titoli)
		t.add_theme_font_size_override("font_size", 18)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(220, 0)
		v.add_child(t)
		var img := TextureRect.new()
		img.texture = Dati.immagine(c["img"])
		img.custom_minimum_size = Vector2(220, 336)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(img)
		var strato := CanvasLayer.new()
		strato.layer = 20
		add_child(strato)
		strato.add_child(box)
		box.custom_minimum_size = Vector2(236, 0)
		box.reset_size()
		var r: Rect2 = tavolo.get_global_rect()
		box.position = Vector2(r.end.x - 248, r.position.y + 12)
		box.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(box, "modulate:a", 1.0, 0.25)
		tw.tween_interval(2.6 if lettura_auto else 3.4)
		tw.tween_property(box, "modulate:a", 0.0, 0.4)
		await tw.finished
		strato.queue_free()
	_ferita_box = null


# ------------------------------------------------------------------ rompicapo a mosse (lucchetto, scorrevole)

var _banca_lucchetti = null

func _rompicapo_mosse(d: Dictionary) -> Dictionary:
	var inv: Dictionary = m.investigatori[d["inv"]]
	var lucchetto: bool = d["tipo"] == "lock"
	var nomi_t = {"lock": "lucchetto", "slide": "scorrevole", "pipe": "tubi", "rotate": "quadranti", "tower": "torre"}
	var w = Control.new()
	w.set_script(load("res://scripts/rompicapi.gd"))
	var stato = d.get("stato", null)
	var diffr: int = max(2, m.rng.randi_range(int(d["difficolta"]), max(int(d["difficolta"]), int(d.get("difficolta_max", d["difficolta"])))))
	if stato is Dictionary and stato.get("tipo", "") == nomi_t[d["tipo"]]:
		w.ripristina(stato, _immagine_rompicapo())
	elif d["tipo"] == "pipe":
		var gt = w.genera_tubi(5 if diffr <= 5 else 6, 4 if diffr <= 5 else 5, diffr, m.rng)
		w.tipo = "tubi"
		w.tw = 5 if diffr <= 5 else 6
		w.th = 4 if diffr <= 5 else 5
		w.tubi = gt["tubi"]
		w.ingresso = gt["ingresso"]
		w.uscita = gt["uscita"]
	elif d["tipo"] == "rotate":
		var gq = w.genera_quadranti(3, clampi(int(d.get("simboli", 4)), 3, 6), diffr, m.rng)
		w.tipo = "quadranti"
		w.anelli = gq["anelli"]
		w.obiettivo = gq["obiettivo"]
	elif d["tipo"] == "tower":
		var ncol = 3 + clampi(int(d.get("dim", 1)), 0, 2)
		w.tipo = "torre"
		w.colonne = w.genera_torre(ncol, 4, diffr, m.rng)
		w.immagine = _immagine_rompicapo()
	elif lucchetto:
		if _banca_lucchetti == null:
			_banca_lucchetti = JSON.parse_string(FileAccess.get_file_as_string("res://data/lucchetti.json"))
		var diff: int = clamp(m.rng.randi_range(int(d["difficolta"]), max(int(d["difficolta"]), int(d.get("difficolta_max", d["difficolta"])))), 2, 14)
		while not _banca_lucchetti.has(str(diff)) and diff > 2:
			diff -= 1
		var l: Array = _banca_lucchetti[str(diff)]
		var scelto: Dictionary = l[m.rng.randi() % l.size()]
		w.imposta_lucchetto(scelto["blocchi"].duplicate(true), scelto["pos"].duplicate(true))
	else:
		var lato = 3 if int(d.get("dim", 0)) == 0 else 4
		var diff2: int = max(3, m.rng.randi_range(int(d["difficolta"]), max(int(d["difficolta"]), int(d.get("difficolta_max", d["difficolta"])))))
		w.imposta_scorrevole(lato, w.mescola_scorrevole(lato, diff2, m.rng), _immagine_rompicapo())
	var passi = [int(d["passi"])]
	var usati_ind = [0]
	var v := _apri_finestra(900, false)
	var titoli = {"lock": "Il lucchetto", "slide": "Il puzzle", "pipe": "Le condutture", "rotate": "I quadranti", "tower": "La torre"}
	var spiegazioni = {"lock": "Fai scorrere i blocchi lungo la loro direzione per liberare la strada: porta il [b]blocco dorato[/b] fino all'uscita a destra.",
		"slide": "Ricomponi l'immagine: tocca una tessera accanto allo spazio vuoto per farla scorrere.",
		"pipe": "Tocca un pezzo per ruotarlo: collega l'ingresso a sinistra all'uscita a destra. Il tratto collegato si illumina d'oro.",
		"rotate": "Tocca un anello per ruotarlo: ruota anche l'anello subito più interno. Porta in alto, sotto l'indicatore, i simboli indicati a destra (dall'anello esterno a quello interno).",
		"tower": "Tocca una colonna per far scendere di un posto i suoi pezzi (quello in fondo torna in cima): ricomponi l'immagine."}
	v.add_child(_titolo(titoli[d["tipo"]], 34, SANGUE))
	var spieg = spiegazioni[d["tipo"]]
	v.add_child(_testo("[center]%s Ogni mossa costa un passo: hai [b]%d[/b] passi (la tua %s); ogni indizio speso ne aggiunge uno. Se finisci i passi puoi riprovare più tardi: il rompicapo resta com'è.[/center]" % [spieg, passi[0], Dati.NOMI_ABILITA.get(d["abilita"], "")], 20, INCHIOSTRO))
	var lato_w: float = clampf(get_viewport_rect().size.y - 400.0, 260.0, 460.0)
	var area := CenterContainer.new()
	area.custom_minimum_size = Vector2(0, lato_w + 10)
	v.add_child(area)
	w.custom_minimum_size = Vector2(lato_w + 40, lato_w)
	area.add_child(w)
	var info := _testo("", 22, INCHIOSTRO)
	v.add_child(info)
	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 12)
	v.add_child(bh)
	var esito = [0]
	var b_ind := _bottone("Spendi 1 indizio: +1 passo", func():
		if inv["indizi"] - usati_ind[0] > 0:
			usati_ind[0] += 1
			passi[0] += 1, 320)
	bh.add_child(b_ind)
	bh.add_child(_bottone("Fermati", func(): esito[0] = 2, 180))
	w.mossa.connect(func():
		passi[0] -= 1
		if passi[0] <= 0 and not w.completo():
			w.bloccato = true
			esito[0] = 3)
	w.risolto.connect(func(): esito[0] = 1)
	while esito[0] == 0:
		if not is_instance_valid(info):
			return {"risolto": false, "indizi_usati": usati_ind[0], "stato": w.stato() if is_instance_valid(w) else null}
		info.text = "[center]Passi rimasti: [b]%d[/b]     Indizi: %d[/center]" % [passi[0], inv["indizi"] - usati_ind[0]]
		b_ind.disabled = inv["indizi"] - usati_ind[0] <= 0
		await get_tree().process_frame
	info.text = "[center][b]%s[/b][/center]" % ("Risolto!" if esito[0] == 1 else ("Hai finito i passi." if esito[0] == 3 else "Ti fermi per ora."))
	await get_tree().create_timer(1.0).timeout
	_chiudi_finestra()
	return {"risolto": esito[0] == 1, "indizi_usati": usati_ind[0], "stato": null if esito[0] == 1 else w.stato()}

func _immagine_rompicapo() -> Texture2D:
	for g in m.tessere:
		var t: Dictionary = m.tessere[g]
		if m.tessera_visibile(t) and int(t["w"]) == 2 and int(t["h"]) == 2:
			var tx = Dati.immagine("res://assets/tessere/" + str(t["modello"]).to_lower() + ".webp")
			if tx:
				return tx
	return Dati.immagine("res://ludoteca/copertina.webp") if ResourceLoader.exists("res://ludoteca/copertina.webp") else null


## Pannello con QR e codice: per far entrare (o rientrare) i telefoni anche a partita iniziata o ripresa.
## È un pannello a sé (sopra il tavolo), così non si scontra con le finestre del Custode.
var _strato_tel: CanvasLayer

func _finestra_telefoni() -> void:
	if _strato_tel and is_instance_valid(_strato_tel):
		_strato_tel.queue_free()
		_strato_tel = null
		return
	if not online or rete.codice == "":
		online = true
		rete.avvia(rete.codice)
	_strato_tel = CanvasLayer.new()
	_strato_tel.layer = 30
	add_child(_strato_tel)
	var p := PanelContainer.new()
	p.theme = theme
	p.add_theme_stylebox_override("panel", _pergamena())
	_strato_tel.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_titolo("Investigatori dal telefono", 28, SANGUE))
	_stanza_box = VBoxContainer.new()
	_stanza_box.custom_minimum_size = Vector2(560, 0)
	v.add_child(_stanza_box)
	_disegna_stanza()
	v.add_child(_bottone("Chiudi", func():
		if _strato_tel:
			_strato_tel.queue_free()
			_strato_tel = null
		_pubblica_presto = true, 200))
	await get_tree().process_frame
	p.reset_size()
	var dim: Vector2 = get_viewport_rect().size
	p.position = Vector2(dim.x - p.size.x - 20, 70)


func _senza_icone(x: String) -> String:
	var r = Dati.pulisci(x)
	for g in Dati.ICONE:
		r = r.replace(g, "")
	var re = RegEx.new()
	re.compile("\\[/?[a-z]+[^\\]]*\\]")
	return re.sub(r, "", true).strip_edges()
