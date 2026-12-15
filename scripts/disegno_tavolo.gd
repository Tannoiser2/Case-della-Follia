extends Node2D
## Disegna il contenuto del tavolo con la grafica originale dell'app.

var tavolo
var font: Font

func _ready() -> void:
	font = Dati.font_titoli

func _draw() -> void:
	var t = tavolo
	var m: Motore = t.m
	if m == null:
		return
	var U: float = t.U
	# tessere
	for gid in m.tessere:
		var te: Dictionary = m.tessere[gid]
		if not m.tessera_visibile(te):
			continue
		var tx: Texture2D = t.tex("res://assets/tessere/" + str(te["modello"]).to_lower() + ".webp")
		var w: float = te["w"] * U
		var h: float = te["h"] * U
		draw_set_transform(t.g(te["x"], te["y"]), -deg_to_rad(float(te["rot"])), Vector2.ONE)
		if tx:
			draw_texture_rect(tx, Rect2(-w / 2, -h / 2, w, h), false)
		else:
			draw_rect(Rect2(-w / 2, -h / 2, w, h), Color(0.3, 0.25, 0.2))
		draw_rect(Rect2(-w / 2, -h / 2, w, h), Color(0, 0, 0, 0.55), false, 3.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# controllo dei muri (solo per i test)
	if OS.has_environment("MURI_DEBUG"):
		for kb in m.muri:
			var pp = kb.split("|")
			var a = pp[0].split(",")
			var b = pp[1].split(",")
			var ca = Vector2(int(a[0]), int(a[1])) * 0.5
			var cb = Vector2(int(b[0]), int(b[1])) * 0.5
			var mid = (ca + cb) / 2.0
			var dd = cb - ca
			var dir = (Vector2(sign(dd.x), 0) if abs(dd.x) > abs(dd.y) else Vector2(0, sign(dd.y))).orthogonal() * 0.45
			draw_line(t.g(mid.x - dir.x, mid.y - dir.y), t.g(mid.x + dir.x, mid.y + dir.y), Color(1, 0, 0), 14.0)
	# celle raggiungibili
	for c in t.celle_evidenziate:
		var cc0: Vector2 = m.centro(c)
		var p: Vector2 = t.g(cc0.x - 0.5, cc0.y + 0.5)
		draw_rect(Rect2(p, Vector2(U, U)).grow(-8), Color(1.0, 0.82, 0.35, 0.28))
		draw_rect(Rect2(p, Vector2(U, U)).grow(-8), Color(1.0, 0.88, 0.5, 0.95), false, 7.0)
	# incendi e oscurità
	for c in m.incendi:
		var p2: Vector2 = t.g(m.centro(c).x, m.centro(c).y)
		var tf: Texture2D = t.tex("res://assets/segni/feature_fire.webp")
		if tf:
			draw_texture_rect(tf, Rect2(p2 - Vector2(45, 45), Vector2(90, 90)), false)
	# segnalini
	for gid in m.nodi:
		var n: Dictionary = m.nodi[gid]
		if not m.nodo_visibile(n):
			continue
		var sp: String = str(n["sprite"]).to_lower()
		if sp == "":
			continue
		var tx2: Texture2D = t.tex("res://assets/segni/" + sp + ".webp")
		var pos: Vector2 = t.g(n["x"], n["y"])
		var dim: float = 0.27 * U if n["clic"] else 0.3 * U
		if sp.begins_with("feature_wall") or sp.begins_with("feature_door") or sp.find("barricade") >= 0 or sp.find("passage") >= 0:
			dim = 0.32 * U
		if n.get("evidenzia", false):
			draw_circle(pos, dim * 0.62, Color(1.0, 0.85, 0.4, 0.35))
		if t.nodi_evidenziati.has(gid):
			draw_circle(pos, dim * 0.72, Color(1.0, 0.82, 0.3, 0.45))
			draw_arc(pos, dim * 0.72, 0, TAU, 48, Color(1.0, 0.9, 0.5), 6.0, true)
		if tx2:
			var asp: float = float(tx2.get_width()) / max(1.0, float(tx2.get_height()))
			var r := Rect2(pos - Vector2(dim * asp, dim) / 2.0, Vector2(dim * asp, dim))
			draw_set_transform(pos, -t.mondo.rotation, Vector2.ONE)
			draw_texture_rect(tx2, Rect2(-r.size / 2.0, r.size), false)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# mostri
	var per_cella := {}
	for mo in m.mostri:
		var c: Vector2i = mo["cella"]
		var k: int = per_cella.get(c, 0)
		per_cella[c] = k + 1
		var cm: Vector2 = m.centro(c)
		var u2: Vector2 = t.pos_pedina("m%d" % mo["id"], c, Vector2(cm.x - 0.2 + (k % 2) * 0.4, cm.y + 0.2 - (k / 2) * 0.4))
		var pos2: Vector2 = t.g(u2.x, u2.y)
		var tm: Texture2D = Dati.immagine_mostro(mo["modello"])
		var r2: float = 0.2 * U
		if t.mostri_evidenziati.has(mo):
			draw_circle(pos2, r2 + 10, Color(0.9, 0.1, 0.05, 0.6))
		draw_circle(pos2, r2 + 4, Color(0.25, 0.04, 0.03))
		draw_set_transform(pos2, -t.mondo.rotation, Vector2.ONE)
		if tm:
			draw_texture_rect(tm, Rect2(-r2, -r2, r2 * 2, r2 * 2), false)
		var vita: int = mo["salute"] - mo["danni"]
		draw_circle(Vector2(r2 * 0.75, r2 * 0.75), 22, Color(0.55, 0.05, 0.04))
		draw_string(font, Vector2(r2 * 0.75 - 14, r2 * 0.75 + 10), str(vita), HORIZONTAL_ALIGNMENT_CENTER, 28, 26, Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# investigatori
	for inv in m.investigatori:
		if not inv["in_gioco"] or inv["eliminato"]:
			continue
		var c2: Vector2i = inv["cella"]
		var k2: int = per_cella.get(c2, 0)
		per_cella[c2] = k2 + 1
		var ci: Vector2 = m.centro(c2)
		var u3: Vector2 = t.pos_pedina("i%d" % inv["i"], c2, Vector2(ci.x - 0.22 + (k2 % 3) * 0.22, ci.y - 0.2 + (k2 / 3) * 0.24))
		var pos3: Vector2 = t.g(u3.x, u3.y)
		var r3: float = 0.13 * U
		var col: Color = inv["colore"]
		if t.selezionato == inv["i"]:
			draw_circle(pos3, r3 + 12, Color(1, 0.85, 0.4, 0.8))
		draw_circle(pos3, r3 + 5, col)
		var tr: Texture2D = t.tex(str(inv["dati"].get("ritratto", "")))
		draw_set_transform(pos3, -t.mondo.rotation, Vector2.ONE)
		if tr:
			draw_texture_rect(tr, Rect2(-r3, -r3, r3 * 2, r3 * 2), false)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

static func _ritratto(inv: Dictionary) -> String:
	return "res://assets/ritratti/circle_investigator_" + str(inv["dati"]["nome"]).to_lower().replace(" ", "_").replace("\"", "").replace("'", "") + ".webp"
