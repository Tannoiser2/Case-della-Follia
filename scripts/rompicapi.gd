extends Control
## Rompicapo a mosse dell'app: "lucchetto" (far scorrere i blocchi per liberare la chiave verso destra)
## e "scorrevole" (ricomporre l'immagine facendo scorrere le tessere nello spazio vuoto).
## Ogni mossa costa un passo; il rompicapo si risolve con le mosse dell'investigatore (più gli indizi spesi).

signal mossa
signal risolto

const LATO = 6
var tipo = "lucchetto"
var blocchi: Array = []   # [["h"|"v", lunghezza]]
var pos: Array = []       # [[x, y]] (il blocco 0 è la chiave)
var n = 3                 # scorrevole: lato
var ordine: Array = []    # scorrevole: tessera in ogni casella (-1 = vuota)
var immagine: Texture2D
var bloccato = false
var _cella = 72.0
var _presa = -1
var _inizio = Vector2.ZERO
var _orig = Vector2i.ZERO
var _spost = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(440, 440)

func imposta_lucchetto(b: Array, p: Array) -> void:
	tipo = "lucchetto"
	blocchi = b
	pos = p
	queue_redraw()

func imposta_scorrevole(lato: int, ord: Array, img: Texture2D) -> void:
	tipo = "scorrevole"
	n = lato
	ordine = ord
	immagine = img
	queue_redraw()

func stato() -> Dictionary:
	return {"tipo": tipo, "blocchi": blocchi, "pos": pos, "n": n, "ordine": ordine}

func completo() -> bool:
	if tipo == "lucchetto":
		return int(pos[0][0]) >= LATO - 2
	for i in ordine.size() - 1:
		if ordine[i] != i:
			return false
	return true

func _process(_d: float) -> void:
	var lato_px = min(size.x, size.y)
	var c = lato_px / (LATO + 0.6) if tipo == "lucchetto" else lato_px / float(n)
	if abs(c - _cella) > 0.5:
		_cella = c
		queue_redraw()

func _origine() -> Vector2:
	var tot = _cella * (LATO if tipo == "lucchetto" else n)
	return Vector2((size.x - tot) / 2.0 - (_cella * 0.3 if tipo == "lucchetto" else 0.0), (size.y - tot) / 2.0)

func _draw() -> void:
	var o = _origine()
	if tipo == "lucchetto":
		var tot = _cella * LATO
		draw_rect(Rect2(o - Vector2(8, 8), Vector2(tot + 16, tot + 16)), Color(0.18, 0.12, 0.08))
		draw_rect(Rect2(o, Vector2(tot, tot)), Color(0.36, 0.27, 0.18))
		for i in LATO + 1:
			draw_line(o + Vector2(i * _cella, 0), o + Vector2(i * _cella, tot), Color(0.25, 0.18, 0.12), 2.0)
			draw_line(o + Vector2(0, i * _cella), o + Vector2(tot, i * _cella), Color(0.25, 0.18, 0.12), 2.0)
		# uscita a destra sulla riga della chiave
		var ey = o.y + 2.5 * _cella
		draw_rect(Rect2(Vector2(o.x + tot, o.y + 2 * _cella + 6), Vector2(14, _cella - 12)), Color(0.08, 0.05, 0.03))
		draw_colored_polygon(PackedVector2Array([Vector2(o.x + tot + 22, ey - 14), Vector2(o.x + tot + 40, ey), Vector2(o.x + tot + 22, ey + 14)]), Color(0.85, 0.7, 0.35))
		for i in blocchi.size():
			var b = blocchi[i]
			var p = Vector2(pos[i][0], pos[i][1])
			var dim = Vector2(b[1], 1) if b[0] == "h" else Vector2(1, b[1])
			var r = Rect2(o + p * _cella + Vector2(4, 4), dim * _cella - Vector2(8, 8))
			if i == _presa:
				r.position += (Vector2(_spost, 0) if b[0] == "h" else Vector2(0, _spost))
			var col = Color(0.78, 0.62, 0.3) if i == 0 else Color(0.5, 0.36, 0.22)
			draw_rect(r, col.darkened(0.35))
			draw_rect(r.grow(-4), col)
			for k in range(1, 4):
				var yy = r.position.y + r.size.y * k / 4.0
				if b[0] == "h":
					draw_line(Vector2(r.position.x + 6, yy), Vector2(r.end.x - 6, yy), col.darkened(0.15), 1.5)
			if i == 0:
				# toppa della chiave disegnata (niente simboli di testo)
				var c = r.get_center()
				draw_circle(c + Vector2(0, -6), _cella * 0.13, Color(0.15, 0.08, 0.05))
				draw_colored_polygon(PackedVector2Array([c + Vector2(-_cella * 0.07, -4), c + Vector2(_cella * 0.07, -4), c + Vector2(_cella * 0.12, _cella * 0.22), c + Vector2(-_cella * 0.12, _cella * 0.22)]), Color(0.15, 0.08, 0.05))
	else:
		var tot2 = _cella * n
		draw_rect(Rect2(o - Vector2(6, 6), Vector2(tot2 + 12, tot2 + 12)), Color(0.18, 0.12, 0.08))
		for i in ordine.size():
			var t = ordine[i]
			var cel = Vector2(i % n, i / n)
			var r2 = Rect2(o + cel * _cella + Vector2(2, 2), Vector2(_cella - 4, _cella - 4))
			if t < 0:
				draw_rect(r2, Color(0.08, 0.05, 0.03))
				continue
			var src_c = Vector2(t % n, t / n)
			if immagine:
				var ts = Vector2(immagine.get_width(), immagine.get_height()) / float(n)
				draw_texture_rect_region(immagine, r2, Rect2(src_c * ts, ts))
			else:
				draw_rect(r2, Color(0.5, 0.4, 0.3))
			draw_rect(r2, Color(0.1, 0.06, 0.04), false, 2.0)

func _gui_input(ev: InputEvent) -> void:
	if bloccato:
		return
	var premuto = false
	var rilasciato = false
	var p = Vector2.ZERO
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		premuto = ev.pressed
		rilasciato = not ev.pressed
		p = ev.position
	elif ev is InputEventScreenTouch:
		premuto = ev.pressed
		rilasciato = not ev.pressed
		p = ev.position
	elif (ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT) or ev is InputEventScreenDrag:
		if tipo == "lucchetto" and _presa >= 0:
			_trascina(ev.position)
		accept_event()
		return
	else:
		return
	accept_event()
	var cel = ((p - _origine()) / _cella).floor()
	if tipo == "scorrevole":
		if premuto:
			_tocca_scorrevole(Vector2i(cel))
		return
	if premuto:
		_presa = -1
		for i in blocchi.size():
			var b = blocchi[i]
			var x0 = int(pos[i][0])
			var y0 = int(pos[i][1])
			var dentro = (b[0] == "h" and int(cel.y) == y0 and int(cel.x) >= x0 and int(cel.x) < x0 + b[1]) or (b[0] == "v" and int(cel.x) == x0 and int(cel.y) >= y0 and int(cel.y) < y0 + b[1])
			if dentro:
				_presa = i
				_inizio = p
				_orig = Vector2i(x0, y0)
				_spost = 0.0
		queue_redraw()
	elif rilasciato and _presa >= 0:
		var passi = roundi(_spost / _cella)
		var i = _presa
		_presa = -1
		_spost = 0.0
		if passi != 0:
			if blocchi[i][0] == "h":
				pos[i] = [_orig.x + passi, _orig.y]
			else:
				pos[i] = [_orig.x, _orig.y + passi]
			mossa.emit()
			if completo():
				risolto.emit()
		queue_redraw()

func _trascina(p: Vector2) -> void:
	var i = _presa
	var b = blocchi[i]
	var d = (p - _inizio).x if b[0] == "h" else (p - _inizio).y
	var lim = _limiti(i)
	_spost = clampf(d, lim.x * _cella, lim.y * _cella)
	queue_redraw()

## quante caselle il blocco può scorrere indietro (x, negativo) e avanti (y)
func _limiti(i: int) -> Vector2:
	var occ = {}
	for j in blocchi.size():
		if j == i:
			continue
		for k in blocchi[j][1]:
			var c = Vector2i(int(pos[j][0]) + k, int(pos[j][1])) if blocchi[j][0] == "h" else Vector2i(int(pos[j][0]), int(pos[j][1]) + k)
			occ[c] = true
	var b = blocchi[i]
	var x0 = int(pos[i][0])
	var y0 = int(pos[i][1])
	var indietro = 0
	var avanti = 0
	while true:
		var c2 = Vector2i(x0 - indietro - 1, y0) if b[0] == "h" else Vector2i(x0, y0 - indietro - 1)
		if c2.x < 0 or c2.y < 0 or occ.has(c2):
			break
		indietro += 1
	while true:
		var c3 = Vector2i(x0 + b[1] + avanti, y0) if b[0] == "h" else Vector2i(x0, y0 + b[1] + avanti)
		if c3.x >= LATO or c3.y >= LATO or occ.has(c3):
			break
		avanti += 1
	return Vector2(-indietro, avanti)

func _tocca_scorrevole(c: Vector2i) -> void:
	if c.x < 0 or c.y < 0 or c.x >= n or c.y >= n:
		return
	var i = c.y * n + c.x
	var vuota = ordine.find(-1)
	var cv = Vector2i(vuota % n, vuota / n)
	if abs(cv.x - c.x) + abs(cv.y - c.y) != 1:
		return
	ordine[vuota] = ordine[i]
	ordine[i] = -1
	queue_redraw()
	mossa.emit()
	if completo():
		risolto.emit()

static func mescola_scorrevole(lato: int, mosse_n: int, rng: RandomNumberGenerator) -> Array:
	var o = []
	for i in lato * lato - 1:
		o.append(i)
	o.append(-1)
	var prima = -1
	var fatte = 0
	var giri = 0
	while fatte < mosse_n and giri < 500:
		giri += 1
		var v = o.find(-1)
		var vicine = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var c = Vector2i(v % lato, v / lato) + d
			if c.x >= 0 and c.y >= 0 and c.x < lato and c.y < lato and c.y * lato + c.x != prima:
				vicine.append(c.y * lato + c.x)
		var s = vicine[rng.randi() % vicine.size()]
		o[v] = o[s]
		o[s] = -1
		prima = v
		fatte += 1
	return o
