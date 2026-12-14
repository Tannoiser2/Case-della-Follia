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
# tubi: griglia di pezzi [tipo, rotazione]; tipo 0 dritto, 1 curva, 2 a T, 3 vuoto
var tubi: Array = []
var tw = 5
var th = 4
var ingresso = 0   # riga d'ingresso a sinistra
var uscita = 0     # riga d'uscita a destra
# quadranti: anelli concentrici, ciascuno con una sequenza di simboli; conta il simbolo in alto
var anelli: Array = []     # [[simboli...], scarto]
var obiettivo: Array = []  # simbolo voluto in alto per ogni anello
const SIMBOLI = ["forza", "agilita", "osservazione", "sapienza", "influenza", "volonta"]
var _ic: Dictionary = {}
# torre: colonne dell'immagine, ogni colonna è una pila che ruota di un pezzo alla volta
var colonne: Array = []    # per ogni colonna: ordine dei pezzi dall'alto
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
	return {"tipo": tipo, "blocchi": blocchi, "pos": pos, "n": n, "ordine": ordine, "tubi": tubi, "tw": tw, "th": th,
		"ingresso": ingresso, "uscita": uscita, "anelli": anelli, "obiettivo": obiettivo, "colonne": colonne}

func ripristina(st: Dictionary, img: Texture2D) -> void:
	tipo = st["tipo"]
	for k in ["blocchi", "pos", "ordine", "tubi", "anelli", "obiettivo", "colonne"]:
		set(k, st.get(k, []))
	for k in ["n", "tw", "th", "ingresso", "uscita"]:
		set(k, int(st.get(k, get(k))))
	immagine = img
	queue_redraw()

func completo() -> bool:
	if tipo == "lucchetto":
		return int(pos[0][0]) >= LATO - 2
	if tipo == "tubi":
		return _collegato()
	if tipo == "quadranti":
		for i in anelli.size():
			if _in_alto(i) != int(obiettivo[i]):
				return false
		return true
	if tipo == "torre":
		for c in colonne:
			for i in c.size():
				if int(c[i]) != i:
					return false
		return true
	for i in ordine.size() - 1:
		if ordine[i] != i:
			return false
	return true

func _process(_d: float) -> void:
	var lato_px = min(size.x, size.y)
	var c = lato_px / (LATO + 0.6) if tipo == "lucchetto" else lato_px / float(n)
	if tipo == "tubi":
		c = min(size.x / (tw + 1.4), size.y / float(th))
	elif tipo == "torre":
		c = min(size.x / float(colonne.size()), size.y / float(colonne[0].size() if colonne.size() > 0 else 1))
	if abs(c - _cella) > 0.5:
		_cella = c
		queue_redraw()

func _origine() -> Vector2:
	if tipo == "tubi":
		return Vector2((size.x - _cella * tw) / 2.0, (size.y - _cella * th) / 2.0)
	if tipo == "torre":
		return Vector2((size.x - _cella * colonne.size()) / 2.0, (size.y - _cella * colonne[0].size()) / 2.0)
	var tot = _cella * (LATO if tipo == "lucchetto" else n)
	return Vector2((size.x - tot) / 2.0 - (_cella * 0.3 if tipo == "lucchetto" else 0.0), (size.y - tot) / 2.0)

func _draw() -> void:
	var o = _origine()
	if tipo == "tubi":
		_disegna_tubi(o)
		return
	if tipo == "quadranti":
		_disegna_quadranti()
		return
	if tipo == "torre":
		_disegna_torre(o)
		return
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
	if tipo in ["tubi", "torre", "quadranti"]:
		if premuto:
			_tocca_altro(p, Vector2i(cel))
		return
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


# ------------------------------------------------------------------ tubi

const APERTURE = {0: [0, 2], 1: [0, 1], 2: [0, 1, 2], 3: []}   # direzioni 0 dx, 1 giù, 2 sx, 3 su (prima della rotazione)
const DIRV = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

func _aperture(x: int, y: int) -> Array:
	var t = tubi[y * tw + x]
	var r = []
	for d in APERTURE[int(t[0])]:
		r.append((d + int(t[1])) % 4)
	return r

func _collegato() -> bool:
	var vis = {}
	var coda = [Vector2i(0, ingresso)]
	if not _aperture(0, ingresso).has(2):
		return false
	vis[coda[0]] = true
	while coda.size() > 0:
		var c: Vector2i = coda.pop_back()
		for d in _aperture(c.x, c.y):
			var nc = c + DIRV[d]
			if c.x == tw - 1 and c.y == uscita and d == 0:
				return true
			if nc.x < 0 or nc.y < 0 or nc.x >= tw or nc.y >= th or vis.has(nc):
				continue
			if _aperture(nc.x, nc.y).has((d + 2) % 4):
				vis[nc] = true
				coda.append(nc)
	return false

static func genera_tubi(larg: int, alt: int, rotazioni: int, rng: RandomNumberGenerator) -> Dictionary:
	# percorso casuale da sinistra a destra, poi pezzi adatti; il resto riempito a caso
	var ing = rng.randi() % alt
	var usc = rng.randi() % alt
	var percorso = [Vector2i(0, ing)]
	var c = Vector2i(0, ing)
	while c.x < larg - 1 or c.y != usc:
		var opz = []
		if c.x < larg - 1:
			opz.append(Vector2i(1, 0))
			opz.append(Vector2i(1, 0))
		if c.y < alt - 1 and not percorso.has(c + Vector2i(0, 1)):
			opz.append(Vector2i(0, 1))
		if c.y > 0 and not percorso.has(c + Vector2i(0, -1)):
			opz.append(Vector2i(0, -1))
		if c.x == larg - 1:
			opz = [Vector2i(0, 1) if usc > c.y else Vector2i(0, -1)]
		var nc = c + opz[rng.randi() % opz.size()]
		if percorso.has(nc):
			nc = c + Vector2i(1, 0) if c.x < larg - 1 else c + (Vector2i(0, 1) if usc > c.y else Vector2i(0, -1))
		percorso.append(nc)
		c = nc
	var t = []
	for i in larg * alt:
		t.append([rng.randi() % 3, rng.randi() % 4])
	for i in percorso.size():
		var p: Vector2i = percorso[i]
		var da = Vector2i(-1, 0) if i == 0 else percorso[i - 1] - p
		var a = Vector2i(1, 0) if i == percorso.size() - 1 else percorso[i + 1] - p
		var d1 = DIRV.find(da)
		var d2 = DIRV.find(a)
		var tipo = 0 if (d1 + 2) % 4 == d2 else 1
		var rot = 0
		for r in 4:
			var ap = []
			for d in APERTURE[tipo]:
				ap.append((d + r) % 4)
			if ap.has(d1) and ap.has(d2):
				rot = r
				break
		t[p.y * larg + p.x] = [tipo, rot]
	# mescola: ruota alcuni pezzi del percorso (ognuno richiede da 1 a 3 rotazioni per tornare a posto)
	var fatti = 0
	var giri = 0
	while fatti < rotazioni and giri < 200:
		giri += 1
		var p2: Vector2i = percorso[rng.randi() % percorso.size()]
		var k = p2.y * larg + p2.x
		var quante = 3 if t[k][0] == 0 else 3
		t[k][1] = (int(t[k][1]) + quante) % 4   # serve 1 rotazione per rimetterlo
		fatti += 1
	return {"tubi": t, "ingresso": ing, "uscita": usc}

func _disegna_tubi(o: Vector2) -> void:
	draw_rect(Rect2(o - Vector2(8, 8), Vector2(_cella * tw + 16, _cella * th + 16)), Color(0.18, 0.12, 0.08))
	var pieno = {}
	# evidenzia il tratto collegato all'ingresso
	var coda = []
	if _aperture(0, ingresso).has(2):
		coda.append(Vector2i(0, ingresso))
		pieno[Vector2i(0, ingresso)] = true
	while coda.size() > 0:
		var c: Vector2i = coda.pop_back()
		for d in _aperture(c.x, c.y):
			var nc = c + DIRV[d]
			if nc.x < 0 or nc.y < 0 or nc.x >= tw or nc.y >= th or pieno.has(nc):
				continue
			if _aperture(nc.x, nc.y).has((d + 2) % 4):
				pieno[nc] = true
				coda.append(nc)
	for y in th:
		for x in tw:
			var r = Rect2(o + Vector2(x, y) * _cella + Vector2(2, 2), Vector2(_cella - 4, _cella - 4))
			draw_rect(r, Color(0.36, 0.27, 0.18))
			var cen = r.get_center()
			var col = Color(0.85, 0.65, 0.25) if pieno.has(Vector2i(x, y)) else Color(0.55, 0.55, 0.52)
			for d in _aperture(x, y):
				draw_line(cen, cen + Vector2(DIRV[d]) * (_cella / 2.0 - 2), col, _cella * 0.22)
			if _aperture(x, y).size() > 0:
				draw_circle(cen, _cella * 0.11, col)
	# ingresso e uscita
	var yi = o.y + (ingresso + 0.5) * _cella
	draw_rect(Rect2(Vector2(o.x - 30, yi - _cella * 0.11), Vector2(28, _cella * 0.22)), Color(0.85, 0.65, 0.25))
	var yu = o.y + (uscita + 0.5) * _cella
	var xe = o.x + tw * _cella
	draw_colored_polygon(PackedVector2Array([Vector2(xe + 8, yu - 14), Vector2(xe + 28, yu), Vector2(xe + 8, yu + 14)]), Color(0.85, 0.65, 0.25))

# ------------------------------------------------------------------ quadranti

func _in_alto(i: int) -> int:
	var a: Array = anelli[i][0]
	return int(a[(int(anelli[i][1])) % a.size()])

static func genera_quadranti(n_anelli: int, n_simb: int, mosse_n: int, rng: RandomNumberGenerator) -> Dictionary:
	var an = []
	var ob = []
	for i in n_anelli:
		var seq = []
		for k in 6:
			seq.append(rng.randi() % n_simb)
		an.append([seq, 0])
		ob.append(seq[0])
	# ogni tocco ruota un anello e (se c'è) quello successivo: si mescola all'indietro
	for k in mosse_n:
		var i = rng.randi() % n_anelli
		an[i][1] = (int(an[i][1]) + 5) % 6
		if i + 1 < n_anelli:
			an[i + 1][1] = (int(an[i + 1][1]) + 5) % 6
	return {"anelli": an, "obiettivo": ob}

func _raggio_q() -> float:
	return min(size.x - 110.0, size.y) / 2.0 - 8.0

func _centro_q() -> Vector2:
	return Vector2(size.x / 2.0 - 50.0, size.y / 2.0)

func _disegna_quadranti() -> void:
	var c = _centro_q()
	var rmax = _raggio_q()
	var na = anelli.size()
	for i in na:
		var hub = rmax * 0.24
		var r_est = hub + (rmax - hub) * (na - i) / float(na)
		var r_int = hub + (rmax - hub) * (na - i - 1) / float(na)
		draw_circle(c, r_est, Color(0.42, 0.31, 0.2) if i % 2 == 0 else Color(0.34, 0.25, 0.16))
		draw_arc(c, r_est, 0, TAU, 64, Color(0.18, 0.12, 0.08), 3.0)
		var seq: Array = anelli[i][0]
		var rm = (r_est + max(r_int, 0.0)) / 2.0
		var dim = (r_est - r_int) * 0.62
		for k in 6:
			var ang = -PI / 2 + TAU * (k - int(anelli[i][1])) / 6.0
			var pp = c + Vector2(cos(ang), sin(ang)) * rm
			var tx = _icona(SIMBOLI[int(seq[k])])
			draw_circle(pp, dim * 0.62, Color(0.9, 0.84, 0.7, 1.0 if k == int(anelli[i][1]) % 6 else 0.6))
			if tx:
				draw_texture_rect(tx, Rect2(pp - Vector2(dim, dim) / 2.0, Vector2(dim, dim)), false, Color(1, 1, 1, 1.0 if k == int(anelli[i][1]) % 6 else 0.55))
	draw_circle(c, rmax * 0.24, Color(0.18, 0.12, 0.08))
	# indicatore in alto
	draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -rmax - 16), c + Vector2(12, -rmax - 16), c + Vector2(0, -rmax + 2)]), Color(0.85, 0.65, 0.25))
	# obiettivo a destra: simbolo voluto in alto, dall'anello esterno a quello interno
	var x0 = c.x + rmax + 24
	var h = min(76.0, (size.y - 40) / float(na))
	for i in na:
		var tx2 = _icona(SIMBOLI[int(obiettivo[i])])
		var r2 = Rect2(Vector2(x0, size.y / 2.0 - na * h / 2.0 + i * h), Vector2(h - 10, h - 10))
		draw_rect(r2.grow(4), Color(0.18, 0.12, 0.08))
		draw_rect(r2.grow(2), Color(0.85, 0.65, 0.25) if _in_alto(i) == int(obiettivo[i]) else Color(0.42, 0.31, 0.2))
		if tx2:
			draw_texture_rect(tx2, r2, false)

func _icona(nome: String) -> Texture2D:
	if not _ic.has(nome):
		_ic[nome] = load("res://assets/icone/%s.png" % nome)
	return _ic[nome]

# ------------------------------------------------------------------ torre

static func genera_torre(ncol: int, npz: int, mosse_n: int, rng: RandomNumberGenerator) -> Array:
	var cols = []
	for i in ncol:
		var c = []
		for k in npz:
			c.append(k)
		cols.append(c)
	for k in mosse_n:
		var i = rng.randi() % ncol
		cols[i].push_front(cols[i].pop_back())   # all'indietro: il tocco sposta il pezzo in alto in fondo
	return cols

func _disegna_torre(o: Vector2) -> void:
	var nc = colonne.size()
	var np = colonne[0].size()
	draw_rect(Rect2(o - Vector2(6, 6), Vector2(_cella * nc + 12, _cella * np + 12)), Color(0.18, 0.12, 0.08))
	for x in nc:
		for y in np:
			var pz = int(colonne[x][y])
			var r = Rect2(o + Vector2(x, y) * _cella + Vector2(2, 2), Vector2(_cella - 4, _cella - 4))
			if immagine:
				var ts = Vector2(immagine.get_width() / float(nc), immagine.get_height() / float(np))
				draw_texture_rect_region(immagine, r, Rect2(Vector2(x * ts.x, pz * ts.y), ts))
			else:
				draw_rect(r, Color(0.4 + 0.1 * pz, 0.3, 0.2))
			draw_rect(r, Color(0.1, 0.06, 0.04), false, 2.0)

# ------------------------------------------------------------------ tocchi

func _tocca_altro(p: Vector2, cel: Vector2i) -> void:
	if tipo == "tubi":
		if cel.x < 0 or cel.y < 0 or cel.x >= tw or cel.y >= th:
			return
		var k = cel.y * tw + cel.x
		tubi[k][1] = (int(tubi[k][1]) + 1) % 4
	elif tipo == "torre":
		if cel.x < 0 or cel.x >= colonne.size() or cel.y < 0 or cel.y >= colonne[0].size():
			return
		colonne[cel.x].push_back(colonne[cel.x].pop_front())
	elif tipo == "quadranti":
		var c = _centro_q()
		var rmax = _raggio_q()
		var d = p.distance_to(c)
		if d > rmax:
			return
		var na = anelli.size()
		var hub = rmax * 0.24
		if d < hub:
			return
		var i = clampi(na - 1 - int((d - hub) / ((rmax - hub) / float(na))), 0, na - 1)
		anelli[i][1] = (int(anelli[i][1]) + 1) % 6
		if i + 1 < na:
			anelli[i + 1][1] = (int(anelli[i + 1][1]) + 1) % 6
	else:
		return
	queue_redraw()
	mossa.emit()
	if completo():
		risolto.emit()
