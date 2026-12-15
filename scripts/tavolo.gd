extends Control
## Il tavolo 2D: tessere, segnalini, investigatori e mostri. Pan, zoom e rotazione con mouse e con le dita
## (un dito trascina, due dita pizzicano e ruotano nel verso delle dita; staccando le dita la mappa resta ferma).

signal tocco(pos_unita: Vector2)

const U = 220.0
var m: Motore
var mondo: Node2D
var disegno: Node2D
var celle_evidenziate: Dictionary = {}
var mostri_evidenziati: Array = []
var nodi_evidenziati: Array = []   # segnalini che l'investigatore selezionato può usare adesso
var selezionato = -1
var _tex: Dictionary = {}
var _tocchi: Dictionary = {}
var _base := {}
var _trascina := false
var _press := Vector2.ZERO
var _press_t := 0
var _ruota := false
var _anim_dest = null
var vista3d = null   # SubViewportContainer della vista 3D, quando è attiva
## Pedine in movimento: chiave -> {p: posizione mostrata, cella, coda di tappe, fine}. Le pedine scivolano
## casella per casella dalla partenza all'arrivo invece di sparire e ricomparire.
var _anim := {}
const VEL_PEDINE := 3.2   # caselle al secondo

func imposta_3d(attiva: bool) -> void:
	if attiva and vista3d == null:
		vista3d = SubViewportContainer.new()
		vista3d.set_script(load("res://scripts/tavolo3d.gd"))
		vista3d.tavolo = self
		vista3d.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(vista3d)
		mondo.visible = false
		vista3d.ricostruisci()
		vista3d.inquadra_tutto.call_deferred()
	elif not attiva and vista3d != null:
		vista3d.queue_free()
		vista3d = null
		mondo.visible = true

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mondo = Node2D.new()
	add_child(mondo)
	disegno = Node2D.new()
	disegno.set_script(load("res://scripts/disegno_tavolo.gd"))
	disegno.tavolo = self
	mondo.add_child(disegno)
	mondo.scale = Vector2(0.55, 0.55)

func tex(p: String) -> Texture2D:
	if _tex.has(p):
		return _tex[p]
	var t: Texture2D = null
	if p != "" and ResourceLoader.exists(p):
		t = load(p)
	_tex[p] = t
	return t

func ridisegna() -> void:
	disegno.queue_redraw()
	if vista3d:
		vista3d.ricostruisci()

func g(x: float, y: float) -> Vector2:
	return Vector2(x * U, -y * U)

func a_unita(schermo: Vector2) -> Vector2:
	if vista3d:
		var u = vista3d.a_unita(schermo)
		return u if u != null else Vector2(-9999, -9999)
	var w: Vector2 = mondo.get_global_transform().affine_inverse() * (get_global_transform() * schermo)
	return Vector2(w.x / U, -w.y / U)

func centra(pos_unita: Vector2, zoom := -1.0) -> void:
	if vista3d:
		vista3d.centra(pos_unita)
		return
	if zoom > 0:
		mondo.scale = Vector2.ONE * clampf(zoom * 0.6, 0.2, 2.5)
	var w: Vector2 = g(pos_unita.x, pos_unita.y)
	_anim_dest = size / 2.0 - (mondo.transform.basis_xform(w))

func inquadra_tutto() -> void:
	if vista3d:
		vista3d.inquadra_tutto()
		return
	if m == null or m.celle.is_empty():
		return
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for c in m.celle:
		var p: Vector2 = g(m.centro(c).x, m.centro(c).y)
		mn = mn.min(p)
		mx = mx.max(p)
	var dim: Vector2 = mx - mn + Vector2(U * 2, U * 2)
	var z: float = clampf(min(size.x / dim.x, size.y / dim.y), 0.15, 1.2)
	mondo.rotation = 0
	mondo.scale = Vector2(z, z)
	mondo.position = size / 2.0 - (mn + mx) / 2.0 * z

func pos_pedina(chiave: String, cella: Vector2i, fine: Vector2) -> Vector2:
	var a = _anim.get(chiave)
	if a == null:
		_anim[chiave] = {"p": fine, "cella": cella, "coda": [], "fine": fine}
		return fine
	if a["cella"] != cella:
		var tappe := []
		for c in _percorso(a["cella"], cella):
			tappe.append(m.centro(c))
		tappe.append(fine)
		a["coda"] = tappe
		a["cella"] = cella
	elif a["fine"] != fine:
		if a["coda"].is_empty():
			a["coda"] = [fine]
		else:
			a["coda"][-1] = fine
	a["fine"] = fine
	return a["p"]

## Caselle intermedie tra partenza e arrivo (senza le due estremità), lungo il percorso più breve
func _percorso(da: Vector2i, a: Vector2i) -> Array:
	if not m.celle.has(da) or not m.celle.has(a):
		return []
	var prec := {da: da}
	var fr := [da]
	while not fr.is_empty() and not prec.has(a) and prec.size() < 400:
		var nf := []
		for c in fr:
			for n in m.vicini(c):
				if not prec.has(n):
					prec[n] = c
					nf.append(n)
		fr = nf
	if not prec.has(a):
		return []
	var r := []
	var c: Vector2i = prec[a]
	while c != da:
		r.push_front(c)
		c = prec[c]
	return r

func in_moto() -> bool:
	for k in _anim:
		if not _anim[k]["coda"].is_empty():
			return true
	return false

func _process(d: float) -> void:
	var mosso := false
	for k in _anim:
		var a = _anim[k]
		var passo: float = VEL_PEDINE * d
		while passo > 0.0 and not a["coda"].is_empty():
			var t: Vector2 = a["coda"][0]
			var dist: float = a["p"].distance_to(t)
			if dist <= passo:
				a["p"] = t
				passo -= dist
				a["coda"].pop_front()
			else:
				a["p"] = a["p"].move_toward(t, passo)
				passo = 0.0
			mosso = true
	if mosso:
		disegno.queue_redraw()
		if vista3d:
			vista3d.sposta_pedine()
	if _anim_dest != null:
		mondo.position = mondo.position.lerp(_anim_dest, min(1.0, d * 6.0))
		if mondo.position.distance_to(_anim_dest) < 1.0:
			_anim_dest = null

func _sposta(d: Vector2) -> void:
	if vista3d:
		vista3d.pan(d)
	else:
		mondo.position += d

func _zoom_a(p: Vector2, f: float) -> void:
	if vista3d:
		vista3d.zoom_a(p, f)
		return
	var prima: Vector2 = mondo.get_transform().affine_inverse() * p
	var s: float = clampf(mondo.scale.x * f, 0.12, 3.0)
	mondo.scale = Vector2(s, s)
	mondo.position += p - mondo.get_transform() * prima

func _ruota_a(p: Vector2, ang: float) -> void:
	if vista3d:
		vista3d.ruota(ang)
		return
	var prima: Vector2 = mondo.get_transform().affine_inverse() * p
	mondo.rotation += ang
	mondo.position += p - mondo.get_transform() * prima

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			_zoom_a(ev.position, 1.12)
			_anim_dest = null
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_zoom_a(ev.position, 1.0 / 1.12)
			_anim_dest = null
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_press = ev.position
				_trascina = false
			else:
				if not _trascina:
					tocco.emit(a_unita(ev.position))
				_trascina = false
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			_ruota = ev.pressed
	elif ev is InputEventMouseMotion:
		if ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if _trascina or ev.position.distance_to(_press) > 8:
				_trascina = true
				_sposta(ev.relative)
				_anim_dest = null
		elif ev.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_ruota_a(size / 2.0, ev.relative.x * 0.006)
			if vista3d:
				vista3d.inclina(ev.relative.y)
	elif ev is InputEventMagnifyGesture:
		_zoom_a(ev.position, ev.factor)
	elif ev is InputEventPanGesture:
		_sposta(-ev.delta * 8.0)
	elif ev is InputEventScreenTouch:
		if ev.pressed:
			_tocchi[ev.index] = ev.position
			if _tocchi.size() == 1:
				_press = ev.position
				_press_t = Time.get_ticks_msec()
				_trascina = false
		else:
			var era_uno: bool = _tocchi.size() == 1
			_tocchi.erase(ev.index)
			if era_uno and not _trascina and Time.get_ticks_msec() - _press_t < 600:
				tocco.emit(a_unita(ev.position))
			_trascina = true  # dopo un gesto a due dita, il dito rimasto non deve far saltare la mappa
		_base = {}
		accept_event()
	elif ev is InputEventScreenDrag:
		var prima: Vector2 = _tocchi.get(ev.index, ev.position)
		_tocchi[ev.index] = ev.position
		_anim_dest = null
		if _tocchi.size() == 1:
			if _trascina or ev.position.distance_to(_press) > 10:
				if not _trascina:
					_trascina = true
					return
				_sposta(ev.position - prima)
		elif _tocchi.size() >= 2:
			_trascina = true
			var k: Array = _tocchi.keys()
			var a: Vector2 = _tocchi[k[0]]
			var b: Vector2 = _tocchi[k[1]]
			var mid: Vector2 = (a + b) / 2.0
			var dist: float = a.distance_to(b)
			var ang: float = (b - a).angle()
			if _base.is_empty():
				_base = {"mid": mid, "dist": dist, "ang": ang}
				return
			if vista3d:
				# due dita insieme in su o in giù inclinano la mappa
				var dm: Vector2 = mid - _base["mid"]
				vista3d.inclina(dm.y)
			else:
				mondo.position += mid - _base["mid"]
			if _base["dist"] > 10:
				_zoom_a(mid, dist / _base["dist"])
			_ruota_a(mid, angle_difference(_base["ang"], ang))
			_base = {"mid": mid, "dist": dist, "ang": ang}
		accept_event()
