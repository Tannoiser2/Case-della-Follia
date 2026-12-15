extends SubViewportContainer
## La vista 3D del tavolo: le stesse tessere, segnalini, mostri e investigatori, appoggiati su un tavolo di legno.
## Le pedine restano ferme con il loro orientamento (nessuna rotazione verso la camera).
## Comandi: un dito (o tasto sinistro) sposta, due dita pizzicano per lo zoom, ruotano nel verso delle dita
## e, trascinate insieme in su o in giù, inclinano la mappa; rotella = zoom, tasto destro = ruota e inclina.

var tavolo   # il Control 2D che possiede i dati e riceve i tocchi
var vp: SubViewport
var radice: Node3D
var contenuto: Node3D
var cam: Camera3D
var bersaglio = Vector3.ZERO
var yaw = 0.0
var pitch = 55.0
var dist = 9.0
var _mat: Dictionary = {}
var _dest = null
var _pedine := {}   # chiave della pedina -> nodo 3D, per farla scivolare senza ricostruire la scena

const ALTO_TESSERA = 0.04

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.own_world_3d = true
	vp.handle_input_locally = false
	add_child(vp)
	radice = Node3D.new()
	vp.add_child(radice)
	var amb = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.045, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.78, 0.68)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	amb.environment = env
	radice.add_child(amb)
	var sole = DirectionalLight3D.new()
	sole.light_color = Color(1.0, 0.9, 0.78)
	sole.light_energy = 0.55
	sole.shadow_enabled = true
	sole.shadow_opacity = 0.55
	sole.rotation_degrees = Vector3(-62, 28, 0)
	radice.add_child(sole)
	var piano = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(200, 200)
	piano.mesh = pm
	var mt = StandardMaterial3D.new()
	mt.albedo_color = Color(0.2, 0.13, 0.09)
	mt.roughness = 1.0
	mt.metallic_specular = 0.0
	piano.material_override = mt
	piano.position.y = -0.01
	radice.add_child(piano)
	contenuto = Node3D.new()
	radice.add_child(contenuto)
	cam = Camera3D.new()
	cam.fov = 45
	cam.near = 0.05
	cam.far = 300
	radice.add_child(cam)
	_aggiorna_camera()

# ------------------------------------------------------------------ camera

func _aggiorna_camera() -> void:
	pitch = clampf(pitch, 22.0, 89.0)
	dist = clampf(dist, 2.0, 60.0)
	var p = deg_to_rad(pitch)
	var y = deg_to_rad(yaw)
	var off = Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * dist
	cam.position = bersaglio + off
	cam.look_at(bersaglio, Vector3.UP)

func _process(d: float) -> void:
	if _dest != null:
		bersaglio = bersaglio.lerp(_dest, min(1.0, d * 6.0))
		if bersaglio.distance_to(_dest) < 0.01:
			_dest = null
		_aggiorna_camera()

func centra(pos_unita: Vector2) -> void:
	_dest = Vector3(pos_unita.x, 0, -pos_unita.y)

func inquadra_tutto() -> void:
	var m = tavolo.m
	if m == null or m.celle.is_empty():
		return
	var mn = Vector2(1e9, 1e9)
	var mx = Vector2(-1e9, -1e9)
	for c in m.celle:
		mn = mn.min(m.centro(c) - Vector2(0.5, 0.5))
		mx = mx.max(m.centro(c) + Vector2(0.5, 0.5))
	var cen = (mn + mx) / 2.0
	bersaglio = Vector3(cen.x, 0, -cen.y)
	_dest = null
	var asp = max(1.0, size.x / max(1.0, size.y))
	var est = max((mx - mn).y + 1.5, ((mx - mn).x + 1.5) / asp)
	dist = est / (2.0 * tan(deg_to_rad(cam.fov / 2.0))) * 1.3
	yaw = 0.0
	pitch = 60.0
	_aggiorna_camera()

func a_unita(schermo: Vector2):
	var o = cam.project_ray_origin(schermo)
	var dir = cam.project_ray_normal(schermo)
	if abs(dir.y) < 1e-4:
		return null
	var t = -o.y / dir.y
	if t < 0:
		return null
	var p = o + dir * t
	return Vector2(p.x, -p.z)

func pan(delta: Vector2) -> void:
	# sposta la mappa seguendo il dito: il punto sotto il dito resta sotto il dito
	var fattore = dist * 2.0 * tan(deg_to_rad(cam.fov / 2.0)) / max(1.0, size.y)
	var y = deg_to_rad(yaw)
	var destra = Vector3(cos(y), 0, -sin(y))
	var avanti = Vector3(-sin(y), 0, -cos(y))
	var sp = sin(deg_to_rad(pitch))
	bersaglio -= destra * delta.x * fattore
	bersaglio += avanti * delta.y * fattore / max(0.4, sp)
	_dest = null
	_aggiorna_camera()

func zoom_a(_p: Vector2, f: float) -> void:
	dist /= f
	_aggiorna_camera()

func ruota(ang: float) -> void:
	yaw += rad_to_deg(ang)
	_aggiorna_camera()

func inclina(dy: float) -> void:
	pitch += dy * 0.25
	_aggiorna_camera()

# ------------------------------------------------------------------ costruzione

func _materiale(percorso: String, trasparente := false) -> StandardMaterial3D:
	var k = percorso + ("#t" if trasparente else "")
	if _mat.has(k):
		return _mat[k]
	var mt = StandardMaterial3D.new()
	mt.roughness = 1.0
	mt.metallic_specular = 0.1
	var tx: Texture2D = tavolo.tex(percorso)
	if tx:
		mt.albedo_texture = tx
	else:
		mt.albedo_color = Color(0.3, 0.25, 0.2)
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if trasparente:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mt.alpha_scissor_threshold = 0.4
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat[k] = mt
	return mt

func _colore(c: Color, alfa := 1.0, emissione := false) -> StandardMaterial3D:
	var mt = StandardMaterial3D.new()
	mt.albedo_color = Color(c.r, c.g, c.b, alfa)
	mt.roughness = 0.9
	mt.metallic_specular = 0.1
	if alfa < 1.0:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emissione:
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mt

func _quad(dim: Vector2, mt: Material) -> MeshInstance3D:
	var q = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = dim
	q.mesh = pm
	q.material_override = mt
	return q

func _disco(r: float, h: float, mt: Material) -> MeshInstance3D:
	var c = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 32
	cm.rings = 1
	c.mesh = cm
	c.material_override = mt
	return c

func _etichetta(t: String, dim: int) -> Label3D:
	var l = Label3D.new()
	l.text = t
	l.font = Dati.font_titoli
	l.font_size = dim
	l.pixel_size = 0.004
	l.outline_size = 10
	l.modulate = Color.WHITE
	l.outline_modulate = Color(0.2, 0.02, 0.02)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.rotation_degrees.x = -90
	return l

func ricostruisci() -> void:
	for c in contenuto.get_children():
		c.queue_free()
	_pedine.clear()
	var m = tavolo.m
	if m == null:
		return
	# tessere: lastre di cartone con la grafica sopra
	for gid in m.tessere:
		var te: Dictionary = m.tessere[gid]
		if not m.tessera_visibile(te):
			continue
		var n = Node3D.new()
		n.position = Vector3(te["x"], 0, -te["y"])
		n.rotation_degrees.y = float(te["rot"])
		contenuto.add_child(n)
		var lastra = MeshInstance3D.new()
		var bm = BoxMesh.new()
		bm.size = Vector3(te["w"] - 0.01, ALTO_TESSERA, te["h"] - 0.01)
		lastra.mesh = bm
		lastra.material_override = _colore(Color(0.16, 0.12, 0.09))
		lastra.position.y = ALTO_TESSERA / 2.0
		n.add_child(lastra)
		var sopra = _quad(Vector2(te["w"] - 0.01, te["h"] - 0.01), _materiale("res://assets/tessere/" + str(te["modello"]).to_lower() + ".webp"))
		sopra.position.y = ALTO_TESSERA + 0.001
		n.add_child(sopra)
	var y0 = ALTO_TESSERA + 0.002
	# celle raggiungibili
	for c in tavolo.celle_evidenziate:
		var cc: Vector2 = m.centro(c)
		var q = _quad(Vector2(0.86, 0.86), _colore(Color(1.0, 0.85, 0.4), 0.3, true))
		q.position = Vector3(cc.x, y0 + 0.006, -cc.y)
		contenuto.add_child(q)
		# cornice dorata ben visibile anche con la mappa inclinata
		var oro = _colore(Color(1.0, 0.86, 0.45), 1.0, true)
		for lato in [[Vector3(0, 0, 0.42), Vector3(0.88, 0.02, 0.04)], [Vector3(0, 0, -0.42), Vector3(0.88, 0.02, 0.04)],
				[Vector3(0.42, 0, 0), Vector3(0.04, 0.02, 0.88)], [Vector3(-0.42, 0, 0), Vector3(0.04, 0.02, 0.88)]]:
			var bb = MeshInstance3D.new()
			var bx = BoxMesh.new()
			bx.size = lato[1]
			bb.mesh = bx
			bb.material_override = oro
			bb.position = Vector3(cc.x, y0 + 0.01, -cc.y) + lato[0]
			contenuto.add_child(bb)
	# incendi
	for c in m.incendi:
		var f = _quad(Vector2(0.45, 0.45), _materiale("res://assets/segni/feature_fire.webp", true))
		f.position = Vector3(m.centro(c).x, y0 + 0.004, -m.centro(c).y)
		contenuto.add_child(f)
	# segnalini: dischetti di cartone
	for gid in m.nodi:
		var nd: Dictionary = m.nodi[gid]
		if not m.nodo_visibile(nd):
			continue
		var sp = str(nd["sprite"]).to_lower()
		if sp == "":
			continue
		var tx: Texture2D = tavolo.tex("res://assets/segni/" + sp + ".webp")
		var dim = 0.27 if nd["clic"] else 0.3
		if sp.begins_with("feature_wall") or sp.begins_with("feature_door") or sp.find("barricade") >= 0 or sp.find("passage") >= 0:
			dim = 0.32
		var asp = 1.0
		if tx:
			asp = float(tx.get_width()) / max(1.0, float(tx.get_height()))
		var s = Node3D.new()
		s.position = Vector3(nd["x"], y0, -nd["y"])
		contenuto.add_child(s)
		if nd.get("evidenzia", false) or tavolo.nodi_evidenziati.has(gid):
			var al = _disco(dim * 0.72, 0.004, _colore(Color(1, 0.85, 0.4), 0.6))
			s.add_child(al)
		var q2 = _quad(Vector2(dim * asp, dim), _materiale("res://assets/segni/" + sp + ".webp", true))
		q2.position.y = 0.012
		s.add_child(q2)
	# mostri: pedine spesse con la grafica sopra e i punti vita
	var per_cella = {}
	for mo in m.mostri:
		var c: Vector2i = mo["cella"]
		var k: int = per_cella.get(c, 0)
		per_cella[c] = k + 1
		var cm: Vector2 = m.centro(c)
		var u2: Vector2 = tavolo.pos_pedina("m%d" % mo["id"], c, Vector2(cm.x - 0.2 + (k % 2) * 0.4, cm.y + 0.2 - (k / 2) * 0.4))
		var pos = Vector3(u2.x, y0, -u2.y)
		var p = Node3D.new()
		p.position = pos
		_pedine["m%d" % mo["id"]] = p
		contenuto.add_child(p)
		if tavolo.mostri_evidenziati.has(mo):
			var al2 = _disco(0.26, 0.006, _colore(Color(0.9, 0.1, 0.05), 0.6))
			p.add_child(al2)
		var nome_m: String = Dati.mostro_da_modello.get(mo["modello"], Dati.mostro_da_modello.get(Dati._base_unico(mo["modello"]), ""))
		var mini_m = _miniatura(nome_m, 0.62, 0.55)
		var fig: Texture2D = null if mini_m else Dati.figura_mostro(mo["modello"])
		var base = _disco(0.2, 0.06 if fig == null else 0.03, _colore(Color(0.25, 0.04, 0.03)))
		base.position.y = 0.03 if fig == null else 0.015
		p.add_child(base)
		var tm: Texture2D = Dati.immagine_mostro(mo["modello"])
		if mini_m:
			p.add_child(mini_m)
		elif fig:
			p.add_child(_sagoma(fig, 0.62, 0.5))
		elif tm:
			var mt = StandardMaterial3D.new()
			mt.albedo_texture = tm
			mt.roughness = 1.0
			mt.metallic_specular = 0.1
			mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			var top = _quad(Vector2(0.38, 0.38), mt)
			top.position.y = 0.061
			p.add_child(top)
		var hv = 0.07 if fig == null else 0.04
		var vita = _disco(0.06, 0.02, _colore(Color(0.55, 0.05, 0.04)))
		vita.position = Vector3(0.15, hv, 0.15)
		p.add_child(vita)
		var et = _etichetta(str(mo["salute"] - mo["danni"]), 64)
		et.position = Vector3(0.15, hv + 0.012, 0.15)
		p.add_child(et)
	# investigatori: basetta del loro colore e sagoma in piedi con il ritratto (orientata verso sud, ferma)
	for inv in m.investigatori:
		if not inv["in_gioco"] or inv["eliminato"]:
			continue
		var c2: Vector2i = inv["cella"]
		var k2: int = per_cella.get(c2, 0)
		per_cella[c2] = k2 + 1
		var p2 = Node3D.new()
		var ci: Vector2 = m.centro(c2)
		var u3: Vector2 = tavolo.pos_pedina("i%d" % inv["i"], c2, Vector2(ci.x - 0.22 + (k2 % 3) * 0.22, ci.y - 0.2 + (k2 / 3) * 0.24))
		p2.position = Vector3(u3.x, y0, -u3.y)
		_pedine["i%d" % inv["i"]] = p2
		contenuto.add_child(p2)
		if tavolo.selezionato == inv["i"]:
			var al3 = _disco(0.15, 0.006, _colore(Color(1, 0.85, 0.4), 0.8, true))
			p2.add_child(al3)
		var b = _disco(0.11, 0.03, _colore(inv["colore"]))
		b.position.y = 0.015
		p2.add_child(b)
		var mini_i = _miniatura(str(inv["dati"]["nome"]), 0.48, 0.36)
		var fi: Texture2D = null if mini_i else Dati.figura(str(inv["dati"]["nome"]))
		if mini_i:
			p2.add_child(mini_i)
		elif fi:
			p2.add_child(_sagoma(fi, 0.45, 0.34))
		else:
			var sag = _quad(Vector2(0.2, 0.2), _materiale(str(inv["dati"].get("ritratto", "")), true))
			sag.rotation_degrees.x = 90
			sag.position = Vector3(0, 0.13, 0)
			p2.add_child(sag)
			var bordo = _disco(0.105, 0.012, _colore(inv["colore"]))
			bordo.rotation_degrees.x = 90
			bordo.position = Vector3(0, 0.13, -0.008)
			p2.add_child(bordo)

## Sagoma in piedi sulla basetta, rivolta verso sud e ferma (non segue la camera)
func sposta_pedine() -> void:
	for k in _pedine:
		var n = _pedine[k]
		if is_instance_valid(n) and tavolo._anim.has(k):
			var p: Vector2 = tavolo._anim[k]["p"]
			n.position.x = p.x
			n.position.z = -p.y

func _sagoma(tx: Texture2D, alt_max: float, larg_max: float) -> Node3D:
	var asp = float(tx.get_width()) / max(1.0, float(tx.get_height()))
	var h = alt_max
	var w = h * asp
	if w > larg_max:
		w = larg_max
		h = w / asp
	var mt = StandardMaterial3D.new()
	mt.albedo_texture = tx
	mt.roughness = 1.0
	mt.metallic_specular = 0.1
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mt.alpha_scissor_threshold = 0.5
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var q = _quad(Vector2(w, h), mt)
	q.rotation_degrees.x = 90
	q.position = Vector3(0, 0.03 + h / 2.0, 0)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return q

## Miniatura 3D vera (assets/miniature/<nome>.glb), scalata all'altezza voluta e appoggiata sulla basetta
var _mini_cache: Dictionary = {}

func _miniatura(nome: String, alt: float, larg: float):
	if nome == "":
		return null
	var re = RegEx.new()
	re.compile("[^a-z0-9]+")
	var s = re.sub(nome.to_lower(), "_", true).trim_prefix("_").trim_suffix("_")
	if not _mini_cache.has(s):
		var scena = null
		for est in ["glb", "gltf", "fbx", "obj"]:
			var p = "res://assets/miniature/%s.%s" % [s, est]
			if ResourceLoader.exists(p):
				scena = load(p)
				break
		_mini_cache[s] = scena
	var sc = _mini_cache[s]
	if sc == null:
		return null
	var n: Node3D
	if sc is PackedScene:
		n = sc.instantiate()
	elif sc is Mesh:
		n = MeshInstance3D.new()
		n.mesh = sc
	else:
		return null
	var box = _ingombro(n, Transform3D.IDENTITY)
	if box.size.y <= 0.0001:
		return null
	var sc_f = min(alt / box.size.y, larg / max(box.size.x, box.size.z))
	var contenitore = Node3D.new()
	n.scale = Vector3.ONE * sc_f
	n.position = Vector3(-(box.position.x + box.size.x / 2.0) * sc_f, 0.03 - box.position.y * sc_f, -(box.position.z + box.size.z / 2.0) * sc_f)
	contenitore.add_child(n)
	return contenitore

func _ingombro(n: Node, t: Transform3D) -> AABB:
	var tt = t
	if n is Node3D:
		tt = t * n.transform
	var r = AABB()
	var primo = true
	if n is MeshInstance3D and n.mesh:
		r = tt * n.mesh.get_aabb()
		primo = false
	for c in n.get_children():
		var b = _ingombro(c, tt)
		if b.size != Vector3.ZERO:
			r = b if primo else r.merge(b)
			primo = false
	return r
