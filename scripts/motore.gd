class_name Motore
extends Node
## Il Custode digitale: rigioca le macchine a stati degli scenari dell'app ufficiale e applica le regole
## (investigatori, prove, mostri, fase dei Miti). L'interfaccia (o l'IA) risponde tramite l'oggetto `ui`.

signal aggiorna
## Impostato dall'interfaccia: attende che le pedine abbiano finito di scivolare sul tavolo
var attendi_animazioni: Callable
signal diario(testo: String)
signal camera(pos: Vector2, zoom: float)
signal fine_partita(vittoria: bool)
signal ferita(inv: Dictionary, carta: Dictionary)   # carta danno/orrore pescata a faccia in su

const DIR = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const AZIONI_PER_TURNO = 2

var ui                      # interfaccia: messaggio(), tiro(), scegli()...
var rng = RandomNumberGenerator.new()
var sc: Dictionary = {}
var voce_catalogo: Dictionary = {}
var macchine: Array = []    # tutte le FSM
var per_go: Dictionary = {} # percorso -> [macchine]
var flag: Dictionary = {}
var cont: Dictionary = {}
var tessere: Dictionary = {}
var nodi: Dictionary = {}
var mappe: Dictionary = {}
var punti: Dictionary = {}
var oggetti_scena: Dictionary = {}
var mostri: Array = []
var investigatori: Array = []
var celle: Dictionary = {}      # Vector2i -> percorso tessera
var muri: Dictionary = {}       # "x,y|x,y" -> true
var round_n = 1
var minaccia = 0
var minaccia_totale = 0
var fase = "investigatori"
var obiettivo = ""
var finita = false
var vittoria = false
var coda_mito: Array = []
var attese: Array = []
var attivo = -1                # investigatore che sta agendo
var azione_corrente: Dictionary = {}
var mito_in_corso = false
var _fine_mito = false
var _id_mostro = 0
var incendi: Dictionary = {}    # cella -> true
var oscurita: Dictionary = {}
var registro: Array = []
var velocita = 1.0
var rompicapo_progressi: Dictionary = {}
var salute_attesa: Dictionary = {}   # mostro della scena -> salute impostata prima che compaia
var nomi_mostri: Dictionary = {}     # mostro della scena -> nome mostrato

func _modello_scena(go: String) -> String:
	return str(Dati.mostri_scena.get(_variante, {}).get(go, ""))

## Mostro già collocato nella scena dell'app: compare quando la storia lo rivela
func _rivela_mostro(go: String) -> bool:
	var mod = _modello_scena(go)
	if mod == "":
		return false
	for mo in mostri:
		if mo["go"] == go:
			return true
	var pos = _posizione_punto(go)
	var c: Vector2i = cella_di(pos.x, pos.y) if pos != null else (investigatori[max(attivo, 0)]["cella"])
	var salute = int(salute_attesa.get(go, 0))
	if salute <= 0:
		salute = max(int(Dati.modelli["mostri"].get(mod, {}).get("robustezza", 4)), 2)
	_id_mostro += 1
	var mo = {"id": _id_mostro, "go": go, "modello": mod, "nome": nomi_mostri.get(go, Dati.nome_mostro(mod)),
		"cella": c, "salute": salute, "danni": 0, "ritardo": 0, "stat": Dati.statistiche_mostro(mod), "tipo": Dati.tipo_mostro(mod)}
	mostri.append(mo)
	_aggiorna_variabili()
	_controlla_attese()
	scrivi("Compare: " + mo["nome"])
	aggiorna.emit()
	camera.emit(centro(c), 1.0)
	return true

class Macchina:
	var go = ""
	var d: Dictionary
	var stato = ""
	var vars: Dictionary = {}
	var gen = 0
	var finita = false
	var attiva = true

# ------------------------------------------------------------------ avvio

func avvia(voce: Dictionary, variante: String, scelti: Array, seme = 0) -> void:
	voce_catalogo = voce
	_variante = variante
	if seme == 0:
		rng.randomize()
	else:
		rng.seed = seme
	Dati.carica_pacchetto(voce.get("testi", ""))
	sc = Dati.json_gz("res://data/scenari/" + variante + ".json.gz")
	oggetti_scena = sc.get("objs", {})
	for t in sc["tiles"]:
		var mod: Dictionary = Dati.modelli["tessere"].get(t["model"], {"w": 2, "h": 1})
		tessere[t["go"]] = {"go": t["go"], "modello": t["model"], "x": t["x"], "y": t["y"], "rot": t["rot"],
			"w": int(mod.get("w", 2)), "h": int(mod.get("h", 1)), "visibile": false, "esplorata": false}
	for n in sc["nodes"]:
		nodi[n["go"]] = {"go": n["go"], "tipo": n["kind"], "sprite": n.get("sprite", ""), "x": n["x"], "y": n["y"],
			"visibile": false, "clic": n.get("click", false), "modello": n.get("model", ""), "evidenzia": false}
	for k in sc.get("maps", {}):
		mappe[k] = sc["maps"][k]
	punti = sc.get("spawns", {})
	# investigatori
	for i in scelti.size():
		var s: Dictionary = scelti[i]
		var d: Dictionary = s["dati"]
		investigatori.append({"i": i, "dati": d, "nome": d["nome"], "umano": s.get("umano", true),
			"cella": Vector2i(0, 0), "in_gioco": false, "danni": 0, "danni_su": 0, "orrori": 0, "orrori_su": 0,
			"indizi": 0, "concentrato": 0, "oggetti": [], "condizioni": [], "potenziamenti": {},
			"azioni": AZIONI_PER_TURNO, "fatto": false, "ferito": false, "impazzito": false, "eliminato": false,
			"usi_round": {}, "colore": s.get("colore", Color.WHITE), "ferite": [], "mosso": false, "inizio": [0, 0]})
	cont["PlayerCount"] = investigatori.size()
	_aggiorna_variabili()
	# macchine a stati
	for f in sc["fsms"]:
		var m = Macchina.new()
		m.go = f["go"]
		m.d = f
		m.vars = f.get("vars", {}).duplicate()
		m.attiva = f.get("enabled", true) and f.get("active", true)
		macchine.append(m)
		if not per_go.has(m.go):
			per_go[m.go] = []
		per_go[m.go].append(m)
	_ricalcola_celle()
	# oggetti iniziali delle capacità
	for inv in investigatori:
		_oggetti_iniziali(inv)
	# avvio: tutte le macchine entrano nel loro stato iniziale
	for m in macchine:
		if m.attiva:
			_entra(m, m.d["start"])
	await get_tree().process_frame
	# la preparazione parte con l'evento BEGIN SCENARIO, inviato a tutte le macchine come fa l'app
	for m in macchine.duplicate():
		if m.attiva and _transizione(m, "BEGIN SCENARIO") != "":
			await _evento(m, "BEGIN SCENARIO")
	_colloca_investigatori()
	fase = "investigatori"
	_inizio_round()
	aggiorna.emit()

func _oggetti_iniziali(inv: Dictionary) -> void:
	match inv["dati"]["capacita"]:
		"inizia_becky": inv["oggetti"].append(_oggetto_unico("Becky"))
		"inizia_tromba": inv["oggetti"].append(_oggetto_unico("Tromba Dorata"))
		"inizia_duke": inv["oggetti"].append(_oggetto_unico("Duke"))
		"inizia_stabilizzatore": inv["oggetti"].append(_oggetto_unico("Stabilizzatore di Flusso"))
		"inizia_tempesta": inv["oggetti"].append(_incantesimo("Tempesta di Spiriti"))

func _colloca_investigatori() -> void:
	# casella iniziale: il segnalino "ENTRANCE"/investigatori se c'è, altrimenti la prima tessera visibile
	var start = null
	for g in nodi:
		var n: Dictionary = nodi[g]
		if str(n["sprite"]).to_lower().find("investigator") >= 0 or g.to_lower().ends_with("/entrance"):
			if n["visibile"] or start == null:
				start = cella_di(n["x"], n["y"])
	if start == null or not celle.has(start):
		for c in celle:
			start = c
			break
	if start == null:
		start = Vector2i(0, 0)
	for inv in investigatori:
		inv["cella"] = start
		inv["in_gioco"] = true

# ------------------------------------------------------------------ geometria

## Le caselle sono quadrati di lato 1 appartenenti a una tessera. Le tessere possono essere sfalsate di mezza
## casella (come sul tavolo vero), quindi la chiave di una casella è il suo centro in mezze unità.
func chiave(x: float, y: float) -> Vector2i:
	return Vector2i(roundi(x * 2.0), roundi(y * 2.0))

func _cella_in_tessera(t: Dictionary, x: float, y: float, marg: float):
	var w: int = t["w"]
	var h: int = t["h"]
	var a = deg_to_rad(float(t["rot"]))
	var dx: float = x - t["x"]
	var dy: float = y - t["y"]
	var lx: float = dx * cos(a) + dy * sin(a)
	var ly: float = -dx * sin(a) + dy * cos(a)
	if abs(lx) > w / 2.0 + marg or abs(ly) > h / 2.0 + marg:
		return null
	var i: int = clampi(floori(lx + w / 2.0), 0, w - 1)
	var j: int = clampi(floori(ly + h / 2.0), 0, h - 1)
	return _cella_locale(t, i, j)

func cella_di(x: float, y: float) -> Vector2i:
	# prima le tessere visibili, poi quelle nascoste, poi un margine per i segnalini sui bordi
	for marg in [0.0, 0.2]:
		for solo_vis in [true, false]:
			for g in tessere:
				var t: Dictionary = tessere[g]
				if solo_vis != tessera_visibile(t):
					continue
				var c = _cella_in_tessera(t, x, y, marg)
				if c != null:
					return c
	var best = null
	var bd = 9e9
	for c in celle:
		var d = centro(c).distance_squared_to(Vector2(x, y))
		if d < bd:
			bd = d
			best = c
	if best != null and bd < 1.0:
		return best
	return chiave(floor(x) + 0.5, floor(y) + 0.5)

func centro(c: Vector2i) -> Vector2:
	return Vector2(c.x, c.y) * 0.5

## Caselle confinanti (lato in comune, anche solo per metà con le tessere sfalsate), muri esclusi
const ADJ = [Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, -1), Vector2i(-2, 0), Vector2i(-2, 1), Vector2i(-2, -1),
	Vector2i(0, 2), Vector2i(1, 2), Vector2i(-1, 2), Vector2i(0, -2), Vector2i(1, -2), Vector2i(-1, -2)]

func confinanti(c: Vector2i) -> Array:
	var r = []
	for d in ADJ:
		if celle.has(c + d):
			r.append(c + d)
	return r

func _mappa_di(go: String) -> String:
	var p = go.split("/")
	if p.size() >= 2 and p[0] == "Maps":
		return "Maps/" + p[1]
	return ""

func mappa_visibile(go: String) -> bool:
	var m = _mappa_di(go)
	return m == "" or not mappe.has(m) or mappe[m]

func tessera_visibile(t: Dictionary) -> bool:
	return t["visibile"] and mappa_visibile(t["go"])

func nodo_visibile(n: Dictionary) -> bool:
	return n["visibile"] and mappa_visibile(n["go"])

func celle_tessera(t: Dictionary) -> Array:
	var r = []
	var w: int = t["w"]
	var h: int = t["h"]
	var a = deg_to_rad(float(t["rot"]))
	for i in w:
		for j in h:
			r.append(_cella_locale(t, i, j))
	return r

func _ricalcola_celle() -> void:
	celle.clear()
	for g in tessere:
		var t: Dictionary = tessere[g]
		if tessera_visibile(t):
			for c in celle_tessera(t):
				celle[c] = g
	muri.clear()
	if not OS.has_environment("SENZA_MURI"):
		_muri_tessere()
	for g in nodi:
		var n: Dictionary = nodi[g]
		if not nodo_visibile(n):
			continue
		var nome = g.get_slice("/", g.get_slice_count("/") - 1).to_upper()
		if nome.begins_with("WALL") or nome.begins_with("BARRICADE") or nome.begins_with("BARRIER"):
			var bordo = _bordo_vicino(n["x"], n["y"])
			if bordo != "":
				muri[bordo] = true

## Muri disegnati sui bordi delle tessere: tra due tessere vicine c'è un muro se almeno una delle due
## lo ha disegnato su quel lato e nessuna delle due ha una porta lì. Se così una parte della mappa resterebbe irraggiungibile,
## il muro più utile viene aperto (la grafica può ingannare: meglio un passaggio in più che una partita bloccata).
func _cella_locale(t: Dictionary, i: int, j: int) -> Vector2i:
	var w: int = t["w"]
	var h: int = t["h"]
	var a = deg_to_rad(float(t["rot"]))
	var lx = i - w / 2.0 + 0.5
	var ly = j - h / 2.0 + 0.5
	return chiave(t["x"] + lx * cos(a) - ly * sin(a), t["y"] + lx * sin(a) + ly * cos(a))

func _dir_mondo(t: Dictionary, dx: int, dy: int) -> Vector2i:
	var a = deg_to_rad(float(t["rot"]))
	return Vector2i(roundi(dx * cos(a) - dy * sin(a)), roundi(dx * sin(a) + dy * cos(a)))

func _muri_tessere() -> void:
	var lati = {}   # chiave bordo -> lati con muro
	var porte = {}  # chiave bordo -> c'è una porta
	var tra_tessere = {}
	for g in tessere:
		var t: Dictionary = tessere[g]
		if not tessera_visibile(t):
			continue
		var b: Dictionary = Dati.bordi.get(str(t["modello"]).to_upper(), {})
		if b.is_empty() or int(b["w"]) != int(t["w"]) or int(b["h"]) != int(t["h"]):
			continue
		for tipo in ["muri", "porte"]:
			for k in b.get(tipo, []):
				var p = str(k).split(",")
				var c = _cella_locale(t, int(p[0]), int(p[1]))
				var dv = _dir_mondo(t, int(p[2]), int(p[3]))
				for n in confinanti(c):
					var dd: Vector2i = n - c
					if celle[n] == g:
						continue
					if (dv.x != 0 and dd.x != 2 * dv.x) or (dv.y != 0 and dd.y != 2 * dv.y):
						continue
					var kb = _chiave_bordo(c, n)
					if tipo == "muri":
						lati[kb] = lati.get(kb, 0) + 1
					else:
						porte[kb] = true
	# tra due tessere vicine: ogni bordo condiviso
	for c in celle:
		for n in confinanti(c):
			if celle[n] != celle[c]:
				tra_tessere[_chiave_bordo(c, n)] = [c, n]
	var chiusi = []
	for kb in tra_tessere:
		if lati.get(kb, 0) >= 1 and not porte.has(kb):
			muri[kb] = true
			chiusi.append(kb)
	# sicurezza: tutta la mappa visibile deve restare collegata
	var giri = 0
	while chiusi.size() > 0 and giri < 50:
		giri += 1
		var parti = _componenti()
		if parti.size() <= 1:
			break
		var aperto = false
		for kb in chiusi:
			var cc: Array = tra_tessere[kb]
			if parti[cc[0]] != parti[cc[1]]:
				muri.erase(kb)
				chiusi.erase(kb)
				aperto = true
				break
		if not aperto:
			break

func _componenti() -> Dictionary:
	var comp = {}
	var n = 0
	for c in celle:
		if comp.has(c):
			continue
		var coda = [c]
		comp[c] = n
		while coda.size() > 0:
			var x: Vector2i = coda.pop_back()
			for v in vicini(x):
				if not comp.has(v):
					comp[v] = n
					coda.append(v)
		n += 1
	var r = {}
	for c in comp:
		r[c] = comp[c]
	r["__n"] = n
	return r if n > 1 else {"__n": 1}

func _chiave_bordo(a: Vector2i, b: Vector2i) -> String:
	if a.x > b.x or (a.x == b.x and a.y > b.y):
		var t = a
		a = b
		b = t
	return "%d,%d|%d,%d" % [a.x, a.y, b.x, b.y]

func _bordo_vicino(x: float, y: float) -> String:
	var c = cella_di(x, y)
	var best = ""
	var bd = 9.0
	for n in confinanti(c):
		var mid = (centro(c) + centro(n)) * 0.5
		var dist = mid.distance_to(Vector2(x, y))
		if dist < bd:
			bd = dist
			best = _chiave_bordo(c, n)
	return best if bd < 0.45 else ""

func vicini(c: Vector2i, per_mostro = false) -> Array:
	var r = []
	for n in confinanti(c):
		if not muri.has(_chiave_bordo(c, n)):
			r.append(n)
	return r

func distanze(da: Vector2i, maxd = 99) -> Dictionary:
	var dist = {da: 0}
	var coda = [da]
	while coda.size() > 0:
		var c: Vector2i = coda.pop_front()
		if dist[c] >= maxd:
			continue
		for n in vicini(c):
			if not dist.has(n):
				dist[n] = dist[c] + 1
				coda.append(n)
	return dist

func esterna(c: Vector2i) -> bool:
	const EST = ["STREET", "ALLEY", "PIER", "DOCK", "BEACH", "YARD", "GARDEN", "PARK", "CEMETERY", "GRAVEYARD",
		"FOREST", "CLEARING", "RIVER", "JUNGLE", "PATH", "PLAZA", "COURTYARD", "DECK", "TRACK", "ROAD", "SQUARE",
		"FIELD", "WOOD", "SHORE", "CAMPSITE", "TREE", "HILL", "LAWN", "PORCH", "BRIDGE", "LIFE_BOAT", "PROW"]
	if not celle.has(c):
		return false
	var m: String = tessere[celle[c]]["modello"]
	for k in EST:
		if m.find(k) >= 0:
			return true
	return false

func nome_stanza(c: Vector2i) -> String:
	if not celle.has(c):
		return ""
	return Dati.nome_tessera(tessere[celle[c]]["modello"])

# ------------------------------------------------------------------ variabili e attese

func _aggiorna_variabili() -> void:
	cont["Round"] = round_n
	cont["MonsterCount"] = mostri.size()
	cont["TotalThreat"] = minaccia_totale
	cont["Threat"] = minaccia
	cont["PlayerCount"] = investigatori.size()

func _vero(v) -> bool:
	if v == null:
		return false
	if v is String or v is StringName:
		return v != "" and v.to_lower() != "false" and v != "0"
	if v is Dictionary or v is Array:
		return not v.is_empty()
	return true if v is Object else (v != 0 if (v is int or v is float) else v == true)

func _val(v, m: Macchina = null):
	if v is Dictionary and v.has("var"):
		var n: String = v["var"]
		if m != null and m.vars.has(n):
			return m.vars[n]
		if cont.has(n):
			return cont[n]
		if flag.has(n):
			return flag[n]
		return 0
	return v

func _imposta_var(v, valore, m: Macchina) -> void:
	if v is Dictionary and v.has("var"):
		var n: String = v["var"]
		if n == "":
			return
		if m != null and m.vars.has(n):
			m.vars[n] = valore
		elif valore is bool:
			flag[n] = valore
		else:
			cont[n] = valore
		_controlla_attese()

func _confronta(a, op: int, b) -> bool:
	a = int(a) if not (a is bool) else int(a)
	b = int(b) if not (b is bool) else int(b)
	match op:
		0: return a == b
		1: return a >= b
		2: return a < b
		3: return a <= b
		4: return a > b
		5: return a != b
	return false

func _controlla_attese() -> void:
	var ancora = []
	var da_fare = []
	for w in attese:
		var m: Macchina = w["m"]
		if m.gen != w["gen"]:
			continue
		if w["cond"].call():
			da_fare.append(w)
		else:
			ancora.append(w)
	attese = ancora
	for w in da_fare:
		_evento(w["m"], w["ev"])

# ------------------------------------------------------------------ macchine a stati

func _transizione(m: Macchina, ev: String) -> String:
	var st: Dictionary = m.d["states"].get(m.stato, {})
	if st.get("tr", {}).has(ev):
		return st["tr"][ev]
	if m.d.get("gtr", {}).has(ev):
		return m.d["gtr"][ev]
	return ""

func _evento(m: Macchina, ev: String) -> void:
	if not m.attiva or m.finita and not m.d.get("gtr", {}).has(ev):
		return
	var dest = _transizione(m, ev)
	if dest != "":
		m.finita = false
		await _entra(m, dest)

func invia(go: String, ev: String) -> void:
	for m in per_go.get(go, []):
		_evento(m, ev)

func trasmetti(ev: String) -> void:
	for m in macchine:
		_evento(m, ev)

var _occupate = 0

func _attendi_quiete() -> void:
	# aspetta che nessuna macchina stia eseguendo azioni
	var n = 0
	while _occupate > 0 and n < 100000:
		await get_tree().process_frame
		n += 1

func _entra(m: Macchina, s: String) -> void:
	_occupate += 1
	await _esegui_stati(m, s)
	_occupate -= 1

func _esegui_stati(m: Macchina, s: String) -> void:
	var passi = 0
	while s != "" and not finita:
		passi += 1
		if passi > 400:
			push_warning("ciclo senza fine fermato in " + m.go + " / " + s)
			return
		m.stato = s
		m.gen += 1
		var g = m.gen
		var st: Dictionary = m.d["states"].get(s, {})
		if st.is_empty():
			return
		var ev = ""
		for a in st.get("a", []):
			var r = await _azione(m, a[0], a[1])
			if m.gen != g or finita:
				return
			if r == "ATTESA":
				return
			if r != null and str(r) != "":
				ev = str(r)
				break
		if ev == "":
			ev = "FINISHED"
		var dest: String = st.get("tr", {}).get(ev, m.d.get("gtr", {}).get(ev, ""))
		if dest == "" and ev == "NEXT":
			dest = st.get("tr", {}).get("FINISHED", "")
		s = dest

func _ev(x) -> String:
	var s = str(x)
	return s.substr(3) if s.begins_with("EV:") else s

func _attendi(m: Macchina, cond: Callable, ev: String) -> String:
	if cond.call():
		return ev
	attese.append({"m": m, "gen": m.gen, "cond": cond, "ev": ev})
	return "ATTESA"

# ------------------------------------------------------------------ testi

func testo(k: String, m: Macchina = null, p: Dictionary = {}) -> String:
	var t = Dati.c(k)
	if t == "":
		return ""
	# inserti {0}: mostro più recente, investigatore attivo, oggetto...
	if t.find("{0}") >= 0 or t.find("{1}") >= 0:
		var ins = _inserti(p, m)
		for i in ins.size():
			t = t.replace("{%d}" % i, ins[i])
	return t

func _inserti(p: Dictionary, m: Macchina) -> Array:
	var r = []
	for ins in p.get("inserts", []):
		var v = ""
		if ins.has("Monster") and ins["Monster"]:
			v = _nome_da_rif(str(ins["Monster"]))
		elif ins.has("Item") and ins["Item"]:
			v = _nome_da_rif(str(ins["Item"]))
		elif ins.has("Room") and ins["Room"]:
			v = Dati.pulisci(Dati.c(Dati.modelli["stanze"].get(str(ins["Room"]), str(ins["Room"]))))
		elif ins.has("VariableInt"):
			v = str(_val(ins["VariableInt"], m))
		elif ins.has("VariableString"):
			v = Dati.pulisci(Dati.c(str(_val(ins["VariableString"], m))))
		elif ins.has("keys"):
			v = Dati.pulisci(Dati.c(ins["keys"][rng.randi() % ins["keys"].size()]))
		if v == "" and ins.get("Filter", 0) == 1:
			v = _ultimo_mostro_nome()
		if v == "" and attivo >= 0:
			v = investigatori[attivo]["nome"]
		r.append(v)
	while r.size() < 3:
		r.append(investigatori[attivo]["nome"] if attivo >= 0 else (_ultimo_mostro_nome()))
	return r

func _nome_da_rif(rif: String) -> String:
	var nome = rif.get_slice("/", rif.get_slice_count("/") - 1)
	if nome.begins_with("MONSTER") or nome.begins_with("UNIQUE_MONSTER"):
		return Dati.nome_mostro(nome)
	if nodi.has(rif) and nodi[rif]["modello"] != "":
		var mod: String = nodi[rif]["modello"]
		return Dati.nome_mostro(mod) if mod.find("MONSTER") >= 0 else Dati.nome_oggetto(mod)
	return Dati.nome_oggetto(nome)

func _ultimo_mostro_nome() -> String:
	return mostri[-1]["nome"] if mostri.size() > 0 else ""

func scrivi(t: String) -> void:
	registro.append(t)
	diario.emit(t)

# ------------------------------------------------------------------ azioni delle macchine

func _azione(m: Macchina, nome: String, p: Dictionary):
	match nome:
		"DisplayMessage", "DisplayMessageAndReveal", "ShowMenuMessage":
			var t = testo(str(p.get("msg", p.get("key_None", ""))), m, p)
			if t == "" and p.has("key_None"):
				t = testo(str(p["key_None"]), m, p)
			if nome == "DisplayMessageAndReveal" and p.get("src", "") is String and p.get("src", "") != "":
				var src: String = p["src"]
				if _rivela_mostro(src):
					pass
				elif nodi.has(src):
					_nodo_visibile(src, true, true)
				elif tessere.has(src):
					tessere[src]["visibile"] = true
					tessere[src]["esplorata"] = true
					_ricalcola_celle()
				camera.emit(_pos(oggetti_scena.get(src, [0, 0])[0], oggetti_scena.get(src, [0, 0])[1]), 1.0)
			if t != "":
				await _messaggio_storia(t, m)
			return "NEXT"
		"DisplayMessageCancelConfirm":
			var t2 = testo(str(p.get("msg", "")), m, p)
			var ok = Dati.pulisci(Dati.c(str(p.get("confirm", "UI_CONFIRM"))))
			var no = Dati.pulisci(Dati.c(str(p.get("cancel", "UI_CANCEL"))))
			var r: int = await _mostra(t2, [ok if ok != "" else "Conferma", no if no != "" else "Annulla"], {"fonte": m.go, "annulla": 1})
			if r == 1:
				_rimborsa()
				return "CANCEL"
			return "CONFIRM"
		"ShowMenuMessageBinary":
			var t3 = testo(str(p.get("msg", "")), m, p)
			var r3: int = await _mostra(t3, ["Sì", "No"], {"fonte": m.go})
			return _ev(p.get("EventA" if r3 == 0 else "EventB", ""))
		"DisplayMessageMultipleChoice", "DisplayMessageMultipleChoiceWithFlags":
			return await _scelta_multipla(m, p, nome.ends_with("Flags"))
		"DisplayMessageChallenge":
			return await _sfida(m, p)
		"SetFlag":
			var bv = p.get("boolVariable")
			var val: bool = _vero(_val(p.get("boolValue", true), m))
			if bv is Dictionary and bv.has("var"):
				flag[bv["var"]] = val
				if m.vars.has(bv["var"]):
					m.vars[bv["var"]] = val
			_controlla_attese()
			return ""
		"GetFlag", "BoolTest":
			var v = _val(p.get("boolVariable"), m)
			return _ev(p.get("isTrue" if _vero(v) else "isFalse", ""))
		"SetBoolValue":
			_imposta_var(p.get("boolVariable"), _vero(_val(p.get("boolValue", false), m)), m)
			return ""
		"BoolAllTrue", "BoolAnyTrue", "BoolNoneTrue":
			var arr: Array = p.get("boolVariables", [])
			var vals = []
			for b in arr:
				vals.append(_vero(_val(b, m)))
			var ris = false
			if nome == "BoolAllTrue":
				ris = not vals.has(false)
			elif nome == "BoolAnyTrue":
				ris = vals.has(true)
			else:
				ris = not vals.has(true)
			if p.has("storeResult"):
				_imposta_var(p["storeResult"], ris, m)
			if ris and p.has("sendEvent"):
				return _ev(p["sendEvent"])
			return ""
		"SetCounter", "SetIntValue":
			var dst = p.get("variable", p.get("intVariable"))
			var vv = int(_val(p.get("value", p.get("intValue", 0)), m))
			if p.get("IsNegative", false):
				vv = -vv
			_imposta_var_int(dst, vv, m)
			return ""
		"IncrementCounter", "IntAdd":
			var dst2 = p.get("variable", p.get("intVariable"))
			var add = int(_val(p.get("value", p.get("add", 1)), m))
			if p.get("IsNegative", false):
				add = -add
			_imposta_var_int(dst2, int(_val(dst2, m)) + add, m)
			return ""
		"CheckCounter":
			var v2 = int(_val(p.get("variable"), m))
			var ins: Array = p.get("input", [])
			var outs: Array = p.get("outEvent", [])
			for i in ins.size():
				if int(_val(ins[i], m)) == v2 and i < outs.size():
					return _ev(outs[i])
			# fuori dall'elenco: il valore più vicino
			if ins.size() > 0 and outs.size() > 0:
				var best = 0
				for i in ins.size():
					if int(_val(ins[i], m)) <= v2:
						best = i
				return _ev(outs[min(best, outs.size() - 1)])
			return ""
		"IntSwitch":
			var v3 = int(_val(p.get("intVariable"), m))
			var ct: Array = p.get("compareTo", [])
			var se: Array = p.get("sendEvent", [])
			for i in ct.size():
				if int(_val(ct[i], m)) == v3 and i < se.size():
					return _ev(se[i])
			return ""
		"TestInt", "CheckConditionNew":
			var a = int(_val(p.get("LeftSide", 0), m))
			var b = int(_val(p.get("RightSide", 0), m))
			return _ev(p.get("TrueEvent" if _confronta(a, int(p.get("Operator", 0)), b) else "FalseEvent", ""))
		"IntCompare":
			var a2 = int(_val(p.get("integer1", 0), m))
			var b2 = int(_val(p.get("integer2", 0), m))
			if a2 == b2:
				return _ev(p.get("equal", ""))
			return _ev(p.get("lessThan" if a2 < b2 else "greaterThan", ""))
		"IntOperator":
			var a3 = int(_val(p.get("integer1", 0), m))
			var b3 = int(_val(p.get("integer2", 0), m))
			var r4 = a3 + b3
			match int(p.get("operation", 0)):
				1: r4 = a3 - b3
				2: r4 = a3 * b3
				3: r4 = a3 / max(b3, 1)
				4: r4 = min(a3, b3)
				5: r4 = max(a3, b3)
			_imposta_var_int(p.get("storeResult"), r4, m)
			return ""
		"RandomInt":
			var lo = int(_val(p.get("min", 0), m))
			var hi = int(_val(p.get("max", 1), m))
			if not p.get("inclusiveMax", false):
				hi -= 1
			_imposta_var_int(p.get("storeResult"), rng.randi_range(lo, max(lo, hi)), m)
			return ""
		"WaitForCounter":
			var vr = p.get("variable")
			var op = int(p.get("conditionOperator", 0))
			var target = p.get("value", 0)
			return _attendi(m, func(): return _confronta(_val(vr, m), op, _val(target, m)), _ev(p.get("continueEvent", "NEXT")))
		"WaitFor":
			var tgt = int(p.get("target", 0))
			var op2 = int(p.get("conditionOperator", 0))
			var tv = p.get("value", 0)
			return _attendi(m, func():
				var cur = 0
				match tgt:
					0: cur = round_n
					1: cur = minaccia
					2: cur = mostri.size()
					3: cur = minaccia_totale
				return _confronta(cur, op2, _val(tv, m)), _ev(p.get("continueEvent", "NEXT")))
		"CheckCondition":
			var tgt2 = int(p.get("target", 2))
			var cur2 = mostri.size()
			if tgt2 == 0:
				cur2 = round_n
			elif tgt2 == 3:
				cur2 = minaccia_totale
			var ok2 = _confronta(cur2, int(p.get("conditionOperator", 0)), int(_val(p.get("variable", 0), m)))
			if tgt2 == 2 and int(p.get("conditionOperator", 0)) == 0 and int(_val(p.get("variable", 0), m)) == 0:
				ok2 = mostri.size() > 0
			return _ev(p.get("trueEvent" if ok2 else "falseEvent", ""))
		"WaitForFlag":
			var bv2 = p.get("boolVariable")
			var want: bool = _vero(p.get("Value", true))
			return _attendi(m, func(): return _vero(_val(bv2, m)) == want, _ev(p.get("EventToFire", "NEXT")))
		"WaitForRoundDelay":
			var dl = int(_val(p.get("Delay", 1), m))
			var chiave_f = "__finale_" + m.stato
			if not m.vars.has(chiave_f):
				m.vars[chiave_f] = round_n + dl
			var finale = int(m.vars[chiave_f])
			return _attendi(m, func():
				if round_n >= finale:
					m.vars.erase(chiave_f)
					return true
				return false, _ev(p.get("continueEvent", "FINISHED")))
		"WaitForFSM":
			var altra: String = str(p.get("FsmToYieldOn", ""))
			return _attendi(m, func():
				for x in per_go.get(altra, []):
					if not x.finita:
						return false
				return true, "FINISHED")
		"Delay":
			if velocita > 0.0 and not _auto():
				await get_tree().create_timer(min(float(_val(p.get("Seconds", 0.0), m)), 1.0) * 0.3 / velocita).timeout
			return ""
		"FinishFSM":
			m.finita = true
			_controlla_attese()
			return ""
		"RestartFSM":
			var go2: String = str(p.get("FsmToRestart", ""))
			for x in per_go.get(go2, []):
				x.finita = false
				x.attiva = true
				_entra(x, x.d["start"])
			return ""
		"RunFSM":
			# l'unico modello usato è la sequenza dei Miti
			await sequenza_mito()
			return _ev(p.get("finishEvent", "FINISHED"))
		"SendEvent", "SendEventByName", "ExecuteEvent":
			var e: String = _ev(p.get("sendEvent", p.get("EventName", "")))
			var tg = p.get("eventTarget", p.get("Target"))
			var dest_go = ""
			var a_se = false
			if tg is Dictionary:
				dest_go = str(tg.get("go", ""))
				var tt = int(tg.get("target", 0))
				if tt == 0 or dest_go == "OWNER" or dest_go == "":
					a_se = tt == 0 or dest_go == "OWNER"
				if tt == 4:
					# a tutte le macchine
					trasmetti(e)
					return ""
			elif tg is String:
				dest_go = tg
			if a_se:
				return e
			if dest_go != "":
				invia(dest_go, e)
			return ""
		"SendRandomEvent":
			var evs: Array = p.get("events", [])
			var ws: Array = p.get("weights", [])
			if evs.is_empty():
				return ""
			var tot = 0.0
			for w in ws:
				tot += float(w)
			var x = rng.randf() * max(tot, 0.0001)
			for i in evs.size():
				x -= float(ws[i]) if i < ws.size() else 1.0
				if x <= 0:
					return _ev(evs[i])
			return _ev(evs[-1])
		"RandomEvent":
			var tr: Dictionary = m.d["states"][m.stato].get("tr", {})
			var ks = tr.keys()
			ks.erase("FINISHED")
			if ks.is_empty():
				return ""
			return ks[rng.randi() % ks.size()]
		"StoreKey":
			_imposta_var(p.get("StoreResult"), str(p.get("Key", "")), m)
			return ""
		# --- mappa
		"RevealTile":
			var tg2: String = str(p.get("Tile", ""))
			if tessere.has(tg2):
				tessere[tg2]["visibile"] = true
				tessere[tg2]["esplorata"] = true
				_ricalcola_celle()
				if p.get("FocusCamera", false):
					camera.emit(_pos(tessere[tg2]["x"], tessere[tg2]["y"]), 1.0)
				aggiorna.emit()
			return ""
		"HideTile":
			var tg3: String = str(p.get("Tile", ""))
			if tessere.has(tg3):
				tessere[tg3]["visibile"] = false
				_ricalcola_celle()
				aggiorna.emit()
			return ""
		"MoveTile":
			var tg4: String = str(p.get("Tile", ""))
			var dove = oggetti_scena.get(str(p.get("Transform", "")), null)
			if tessere.has(tg4) and dove != null:
				tessere[tg4]["x"] = dove[0]
				tessere[tg4]["y"] = dove[1]
				var nt: String = str(p.get("Transform", ""))
				var suf: String = nt.get_slice(" - ", nt.get_slice_count(" - ") - 1) if nt.find(" - ") >= 0 else ""
				if suf.is_valid_int():
					tessere[tg4]["rot"] = float(int(suf))
				_ricalcola_celle()
			return ""
		"RevealMap":
			mappe[str(p.get("MapGameObject", ""))] = true
			_ricalcola_celle()
			aggiorna.emit()
			return ""
		"HideMap":
			mappe[str(p.get("MapGameObject", ""))] = false
			_ricalcola_celle()
			aggiorna.emit()
			return ""
		"IsTileExplored":
			var tg5: String = str(p.get("Tile", ""))
			var es: bool = tessere.has(tg5) and tessere[tg5]["esplorata"] and (tessere[tg5]["visibile"] or p.get("HasEver", false))
			return _ev(p.get("TrueEvent" if es else "FalseEvent", ""))
		"RevealNode":
			_nodo_visibile(str(p.get("Node", "")), true, p.get("Highlight", false))
			return ""
		"HideNode":
			_nodo_visibile(str(p.get("Node", "")), false)
			return ""
		"HideThisNode":
			_nodo_visibile(m.go, false)
			return ""
		"ExploreNode":
			var esp: String = str(p.get("Node", ""))
			for x in per_go.get(esp, []):
				if x != m:
					await _evento(x, "MOM/EXPLORE")
			return ""
		"MoveNode":
			var nn: String = str(p.get("Node", ""))
			var sp: String = str(p.get("SpawnPoint", ""))
			var pos = _posizione_punto(sp)
			if pos != null:
				if nodi.has(nn):
					nodi[nn]["x"] = pos.x
					nodi[nn]["y"] = pos.y
				for mo in mostri:
					if mo["go"] == nn:
						mo["cella"] = cella_di(pos.x, pos.y)
				_ricalcola_celle()
				aggiorna.emit()
			return ""
		"IsNodeRevealed":
			var nn2: String = str(p.get("Node", ""))
			var vis = false
			if nodi.has(nn2):
				vis = nodo_visibile(nodi[nn2])
			else:
				for mo in mostri:
					if mo["go"] == nn2:
						vis = true
			return _ev(p.get("TrueEvent" if vis else "FalseEvent", ""))
		"SetRoomFlare", "ResetRoomFlares", "GetRoomFlare":
			if nome == "GetRoomFlare":
				return _ev(p.get("falseEvent", ""))
			return ""
		"FocusCameraOnObjects":
			for k in p:
				var v4 = p[k]
				if v4 is String and (tessere.has(v4) or nodi.has(v4)):
					var o: Dictionary = tessere.get(v4, nodi.get(v4))
					camera.emit(_pos(o["x"], o["y"]), float(p.get("ZoomPercentage", 1.0)))
					break
			return ""
		"FocusCameraOnWorldPositions", "HighlightNodes", "PlaySound", "SetMenuVisibility", "LockMenu", "SelectMenuItem", "SetMenuMessageViewVisibility", "SetMostRecentMonster", "SetParent", "GetFsmVariable", "SetFsmVariable", "GameObjectIsVisible", "AssignMonsterID", "SetItemInteraction":
			return ""
		# --- mostri
		"SpawnMonster":
			await _genera_mostro(m, p)
			return "NEXT" if p.has("msg") else ""
		"RevealNamedMonster":
			# dà al mostro il suo nome proprio (es. un personaggio della storia)
			var nm = Dati.pulisci(testo(str(p.get("key_MonsterName", p.get("Key", ""))), m, p))
			var rif = str(p.get("MonsterNode", ""))
			if nm != "":
				nomi_mostri[rif] = nm
				for mo5 in mostri:
					if mo5["go"] == rif or (p.get("UseMostRecent", false) and mo5 == mostri[-1]):
						mo5["nome"] = nm
				aggiorna.emit()
			return ""
		"SetMonsterHP":
			var mo2 = _mostro_rif(p.get("MonsterNode"), p.get("UseMostRecent", false))
			if mo2 != null:
				mo2["salute"] = int(_val(p.get("HitPoints", mo2["salute"]), m))
				aggiorna.emit()
			elif p.get("MonsterNode") != null:
				salute_attesa[str(p["MonsterNode"])] = int(_val(p.get("HitPoints", 0), m))
			return ""
		"AddActivationDelay":
			var mo3 = _mostro_rif(p.get("MonsterNode"), p.get("UseMostRecent", false))
			if mo3 != null:
				mo3["ritardo"] += int(_val(p.get("Delay", 1), m))
			return ""
		"DefeatAllMonsters":
			for mo4 in mostri.duplicate():
				_sconfitto(mo4)
			return ""
		# --- oggetti
		"SpawnItem":
			await _genera_oggetto(m, p)
			return "NEXT" if p.has("msg") else ""
		"CollectItem":
			_raccogli(str(p.get("Item", "")))
			return ""
		"RemoveItem":
			var it: String = str(p.get("Item", ""))
			var mod = it.get_slice("/", it.get_slice_count("/") - 1)
			for inv in investigatori:
				for o2 in inv["oggetti"].duplicate():
					if o2.get("modello", "") == mod:
						inv["oggetti"].erase(o2)
			aggiorna.emit()
			return ""
		"IsProductOwned":
			return _ev(p.get("trueEvent", ""))
		"CheckInvestigator":
			return _ev(p.get("InvestigatorNotInPlayEvent", ""))
		"GetInvestigatorId":
			_imposta_var_int(p.get("storeResult"), 0, m)
			return ""
		# --- partita
		"SetGameObjective":
			var k2: String = str(p.get("key_Objective", p.get("Key", p.get("msg", ""))))
			obiettivo = testo(k2, m, p)
			if p.get("ShowMessage", false) and obiettivo != "":
				await _mostra(obiettivo, ["Continua"], {"titolo": "Obiettivo"})
			aggiorna.emit()
			return ""
		"SetGameOver":
			if p.get("IsForManualQuit", false):
				return ""
			if OS.has_environment("DEBUG_FINE"):
				print("FINE da ", m.go, " / ", m.stato, " ", p)
			finita = true
			vittoria = _vero(p.get("IsVictory", false))
			fine_partita.emit(vittoria)
			return ""
		"IncreaseThreat":
			var add2 = int(_val(p.get("value", 1), m))
			minaccia += add2
			minaccia_totale += add2
			_aggiorna_variabili()
			_controlla_attese()
			return ""
		"SpendThreat":
			minaccia = max(0, minaccia - int(_val(p.get("value", 1), m)))
			_aggiorna_variabili()
			return ""
		"ForceEndCurrentPhase":
			return ""
		"AddThisMythosEvent":
			if not coda_mito.has(m.go):
				coda_mito.append(m.go)
			return ""
		"AddStoryEvent":
			var go3: String = str(p.get("StoryEventObject", ""))
			if go3 != "" and not coda_mito.has(go3):
				coda_mito.append(go3)
			return ""
		"FinishMythosEvent":
			_fine_mito = true
			return ""
		# --- rompicapo
		"DisplayCodePuzzle", "DisplayLockPuzzle", "DisplaySlidePuzzle", "DisplayTowerPuzzle", "DisplayPipePuzzle", "DisplayRotatePuzzle":
			return await _rompicapo(m, nome, p)
	push_warning("azione non gestita: " + nome)
	return ""

func _imposta_var_int(dst, v: int, m: Macchina) -> void:
	if dst is Dictionary and dst.has("var"):
		var n: String = dst["var"]
		if m != null and m.vars.has(n):
			m.vars[n] = v
		else:
			cont[n] = v
		_controlla_attese()

func _pos(x: float, y: float) -> Vector2:
	return Vector2(x, y)

func _posizione_punto(sp: String):
	if punti.has(sp):
		return Vector2(punti[sp][0], punti[sp][1])
	if oggetti_scena.has(sp):
		return Vector2(oggetti_scena[sp][0], oggetti_scena[sp][1])
	if nodi.has(sp):
		return Vector2(nodi[sp]["x"], nodi[sp]["y"])
	return null

func _nodo_visibile(go: String, v: bool, evid = false) -> void:
	if v and _modello_scena(go) != "" and _rivela_mostro(go):
		return
	if nodi.has(go):
		nodi[go]["visibile"] = v
		nodi[go]["evidenzia"] = evid and v
		_ricalcola_celle()
		aggiorna.emit()
	else:
		# può essere un mostro o un oggetto: nascondere = togliere dal tabellone
		if not v:
			for mo in mostri.duplicate():
				if mo["go"] == go:
					mostri.erase(mo)
					_aggiorna_variabili()
		if oggetti_scena.has(go):
			oggetti_scena[go][2] = v

func _rimborsa() -> void:
	if azione_corrente.get("costo", 0) > 0 and not azione_corrente.get("rimborsata", false):
		var inv: Dictionary = investigatori[azione_corrente["inv"]]
		inv["azioni"] += azione_corrente["costo"]
		azione_corrente["rimborsata"] = true
		aggiorna.emit()

func _auto() -> bool:
	return ui == null or ui.has_method("automatico") and ui.automatico()

func _mostra(t: String, pulsanti: Array, opz: Dictionary) -> int:
	scrivi(Dati.piano(t))
	if ui == null:
		return 0
	opz["inv"] = attivo
	return await ui.messaggio(t, pulsanti, opz)

## Messaggio della storia: se contiene una prova o danni diretti a "te", li risolve per l'investigatore giusto
func _messaggio_storia(t: String, m: Macchina) -> void:
	var pr = Regole.trova_prova(t)
	var low = t.to_lower()
	var vivi = []
	for x in investigatori:
		if not x["eliminato"]:
			vivi.append(x)
	if vivi.is_empty():
		return
	if low.find("ogni investigatore") >= 0 and pr.is_empty():
		await _mostra(t, ["Continua"], {"fonte": m.go})
		var e0 = Regole.effetti(t)
		if e0["danni"] + e0["danni_giu"] + e0["orrori"] + e0["orrori_giu"] > 0 or not e0["condizioni"].is_empty():
			for x in vivi:
				applica_testo(x, t)
		return
	var seconda = low.find("subisci") >= 0 or low.find("diventa ") >= 0 or low.find("ottieni") >= 0
	if pr.is_empty() and not seconda:
		await _mostra(t, ["Continua"], {"fonte": m.go})
		return
	var inv = await _chi(t)
	await risolvi_testo(inv, t, {"titolo": inv["nome"]})

func _chi(t: String) -> Dictionary:
	if attivo >= 0 and not investigatori[attivo]["eliminato"]:
		return investigatori[attivo]
	var vivi = []
	for x in investigatori:
		if not x["eliminato"]:
			vivi.append(x)
	# in fase dei Miti: l'investigatore più vicino a un mostro
	if mostri.size() > 0:
		var best = vivi[0]
		var bd = 999
		for x in vivi:
			var d = distanze(x["cella"])
			for mo in mostri:
				if d.get(mo["cella"], 999) < bd:
					bd = d[mo["cella"]]
					best = x
		return best
	if ui != null and ui.has_method("scegli_investigatore"):
		var i = await ui.scegli_investigatore(vivi, t)
		return vivi[clamp(i, 0, vivi.size() - 1)]
	return vivi[rng.randi() % vivi.size()]

func _scelta_multipla(m: Macchina, p: Dictionary, con_flag: bool) -> String:
	var t = testo(str(p.get("msg", "")), m, p)
	var etichette = []
	var eventi = []
	var annulla = -1
	if con_flag:
		var vs = p.get("Variable", [])
		var ks = p.get("key_Localization", [])
		var es = p.get("Event", [])
		if not vs is Array:
			vs = [vs]
		if not ks is Array:
			ks = [ks]
		if not es is Array:
			es = [es]
		for i in ks.size():
			var mostra = true
			if i < vs.size():
				mostra = _vero(_val(vs[i], m))
			if mostra and i < es.size():
				etichette.append(Dati.pulisci(Dati.c(str(ks[i]))))
				eventi.append(_ev(es[i]))
	for ch in p.get("choices", []):
		var k: String = str(ch.get("key", ""))
		var e = _ev(ch.get("event", ""))
		if k == "" or e == "":
			continue
		if ch.get("cancel", false):
			annulla = etichette.size()
		etichette.append(Dati.pulisci(Dati.c(k)) if Dati.c(k) != "" else k)
		eventi.append(e)
	if etichette.is_empty():
		return "NEXT"
	var r: int = await _mostra(t, etichette, {"fonte": m.go, "annulla": annulla})
	if r == annulla:
		_rimborsa()
	return eventi[clamp(r, 0, eventi.size() - 1)]

func _sfida(m: Macchina, p: Dictionary) -> String:
	var raw = testo(str(p.get("msg", "")), m, p)
	var pr = Regole.trova_prova(raw)
	var coppie: Array = p.get("pairs", [])
	var ris = 0
	if attivo < 0:
		attivo = 0
	if pr.is_empty():
		# prova senza simbolo: l'interfaccia chiede il risultato
		ris = await _prova_libera(raw)
	else:
		ris = await prova(investigatori[attivo], pr["abilita"], pr["mod"], pr.get("soglia", 0), raw)
	if p.has("Sum") and p["Sum"] is Dictionary:
		_imposta_var_int(p["Sum"], ris, m)
	var scelta: Dictionary = {}
	for c in coppie:
		if int(c.get("sum", 0)) <= ris:
			if scelta.is_empty() or int(c["sum"]) >= int(scelta["sum"]):
				scelta = c
	if scelta.is_empty() and coppie.size() > 0:
		scelta = coppie[0]
	return _ev(scelta.get("event", "NEXT"))

func _prova_libera(t: String) -> int:
	if ui == null:
		return rng.randi_range(0, 3)
	var inv: Dictionary = investigatori[attivo]
	var ab = "osservazione"
	var r = await prova(inv, ab, 0, 0, t)
	return r

# ------------------------------------------------------------------ prove

func valore(inv: Dictionary, ab: String) -> int:
	var v: int = int(inv["dati"]["abilita"].get(ab, 3)) + int(inv["potenziamenti"].get(ab, 0))
	return v

func dadi_extra(inv: Dictionary, ab: String, contesto: Dictionary) -> int:
	var n = 0
	for o in inv["oggetti"]:
		for e in o.get("effetti", []):
			if e == "dado:" + ab:
				n += 1
			elif e == "dado_mito" and fase == "miti":
				n += 1
			elif e == "dado_eludere" and contesto.get("eludere", false):
				n += 1
			elif e == "dado_difesa" and contesto.get("attaccato", false):
				n += 1
			elif e == "dado_incantesimo" and contesto.get("incantesimo", false):
				n += 1
			elif e.begins_with("dado_disarmato") and contesto.get("disarmato", false):
				n += int(e.get_slice(":", 1))
	if inv["condizioni"].has("Teso") and ab == "volonta":
		n -= 1
	return n

func in_oscurita(c: Vector2i) -> bool:
	if not oscurita.has(c):
		return false
	for inv in investigatori:
		if inv["cella"] == c:
			for o in inv["oggetti"]:
				if o.get("effetti", []).has("luce"):
					return false
	return true

## Prova: tira i dadi dell'abilità, poi l'interfaccia (o l'IA) spende indizi e concentrazione.
func prova(inv: Dictionary, ab: String, mod: int, soglia: int, t: String, contesto: Dictionary = {}) -> int:
	var meno = 0
	var no_ind = false
	for f in inv["ferite"]:
		if f["eff"] == "prova:" + ab:
			meno += 1
		if f["eff"].begins_with("no_indizi:") and ab in f["eff"].substr(10).split(","):
			no_ind = true
	var n: int = max(1, valore(inv, ab) + mod + dadi_extra(inv, ab, contesto) - meno)
	var dadi = Regole.tira(n, rng)
	var info = {"inv": inv["i"], "abilita": ab, "soglia": soglia, "dadi": dadi, "testo": t, "n": n,
		"indizi_usabili": not in_oscurita(inv["cella"]) and not no_ind, "contesto": contesto}
	var finale: Array = dadi
	if ui != null:
		finale = await ui.tiro(info)
	else:
		finale = _tiro_automatico(inv, info)
	var s = Regole.successi(finale)
	scrivi("%s prova %s: %d successi%s" % [inv["nome"], Dati.NOMI_ABILITA.get(ab, ab), s, (" (servono %d)" % soglia) if soglia > 0 else ""])
	if inv["dati"]["capacita"] in ["dopo_orrore_concentrato", "dopo_orrore_indizio"] and contesto.get("orrore", false):
		if inv["dati"]["capacita"] == "dopo_orrore_concentrato":
			diventa(inv, "Concentrato")
		else:
			guadagna_indizi(inv, 1)
	return s

## Scelte automatiche sul tiro (IA e prove dei compagni): converte lenti con gli indizi e ritira con la concentrazione
func _tiro_automatico(inv: Dictionary, info: Dictionary) -> Array:
	var dadi: Array = info["dadi"].duplicate()
	var soglia: int = info["soglia"]
	var bersaglio: int = soglia if soglia > 0 else 99
	while Regole.successi(dadi) < bersaglio and inv["concentrato"] > 0 and (dadi.has("V") or dadi.has("L") and inv["indizi"] == 0):
		var i = dadi.find("V")
		if i < 0:
			i = dadi.find("L")
		dadi[i] = Regole.tira_dado(rng)
		inv["concentrato"] -= 1
	if info.get("indizi_usabili", true):
		var serve = bersaglio - Regole.successi(dadi)
		var lenti = dadi.count("L")
		var spendi: int = min(lenti, inv["indizi"], max(serve, 0) if soglia > 0 else (1 if inv["indizi"] > 2 else 0))
		for k in spendi:
			dadi[dadi.find("L")] = "S"
			inv["indizi"] -= 1
	return dadi

# ------------------------------------------------------------------ investigatori: danni, orrori, condizioni

func subisci(inv: Dictionary, danni: int, orrori: int, su = true) -> void:
	if inv["eliminato"]:
		return
	if danni >= 2:
		for o in inv["oggetti"]:
			if o.get("effetti", []).has("riduci_danni"):
				danni -= 1
				break
	if orrori >= 2 and inv["dati"]["capacita"] == "riduci_orrore":
		orrori -= 1
	inv["danni"] += max(danni, 0)
	inv["orrori"] += max(orrori, 0)
	if danni > 0 or orrori > 0:
		scrivi("%s subisce %s%s%s" % [inv["nome"], ("%d danni" % danni) if danni > 0 else "", " e " if danni > 0 and orrori > 0 else "", ("%d orrori" % orrori) if orrori > 0 else ""])
	if su:
		# danni e orrori a faccia in su: si pescano le carte e si risolvono
		for k in max(danni, 0):
			inv["danni_su"] += 1
			_pesca_ferita(inv, "danno")
		for k in max(orrori, 0):
			inv["orrori_su"] += 1
			_pesca_ferita(inv, "orrore")
	_controlla_limiti(inv)
	aggiorna.emit()

func _controlla_limiti(inv: Dictionary) -> void:
	var sal: int = inv["dati"]["salute"]
	var san: int = inv["dati"]["sanita"]
	if inv["danni"] >= sal:
		if inv["ferito"]:
			_elimina(inv)
			return
		inv["ferito"] = true
		if not inv["condizioni"].has("Ferito"):
			inv["condizioni"].append("Ferito")
		var giu: int = inv["danni"] - inv["danni_su"]
		inv["danni"] -= giu
		scrivi(inv["nome"] + " è ferito.")
	if inv["orrori"] >= san:
		if inv["impazzito"]:
			_elimina(inv)
			return
		inv["impazzito"] = true
		if not inv["condizioni"].has("Impazzito"):
			inv["condizioni"].append("Impazzito")
		var giu2: int = inv["orrori"] - inv["orrori_su"]
		inv["orrori"] -= giu2
		scrivi(inv["nome"] + " impazzisce.")

func _elimina(inv: Dictionary) -> void:
	if inv["eliminato"]:
		return
	inv["eliminato"] = true
	inv["in_gioco"] = false
	scrivi(inv["nome"] + " è stato eliminato.")
	var vivi = 0
	for x in investigatori:
		if not x["eliminato"]:
			vivi += 1
	if vivi == 0:
		finita = true
		vittoria = false
		fine_partita.emit(false)

func cura(inv: Dictionary, danni: int, orrori: int) -> void:
	# si scartano prima le carte a faccia in su con effetti che restano
	for tipo in ["danno", "orrore"]:
		var n = danni if tipo == "danno" else orrori
		for f in inv["ferite"].duplicate():
			if n <= 0:
				break
			if f["mazzo"] == tipo:
				inv["ferite"].erase(f)
				inv["danni_su" if tipo == "danno" else "orrori_su"] -= 1
				n -= 1
	inv["danni"] = max(0, inv["danni"] - danni)
	inv["danni_su"] = min(inv["danni_su"], inv["danni"])
	inv["orrori"] = max(0, inv["orrori"] - orrori)
	inv["orrori_su"] = min(inv["orrori_su"], inv["orrori"])
	aggiorna.emit()

func diventa(inv: Dictionary, cond: String) -> void:
	if cond == "Concentrato":
		inv["concentrato"] = min(inv["concentrato"] + 1, 2)
		aggiorna.emit()
		return
	var cap: String = inv["dati"]["capacita"]
	if cap == "immune_stordito_immobilizzato" and cond in ["Stordito", "Immobilizzato"]:
		return
	for o in inv["oggetti"]:
		if o.get("effetti", []).has("immune:" + cond.to_lower()):
			return
	if not inv["condizioni"].has(cond):
		inv["condizioni"].append(cond)
		scrivi(inv["nome"] + " diventa " + cond.to_lower() + ".")
		if ha_ferita(inv, "cond_indizio") and inv["indizi"] > 0:
			inv["indizi"] -= 1
			scrivi(inv["nome"] + " scarta 1 indizio (Sfinimento).")
	aggiorna.emit()

func guadagna_indizi(inv: Dictionary, n: int) -> void:
	if n <= 0:
		return
	var cap: String = inv["dati"]["capacita"]
	if cap == "indizio_extra" and not inv["usi_round"].has("indizio_extra"):
		inv["usi_round"]["indizio_extra"] = true
		n += 1
	inv["indizi"] += n
	scrivi("%s ottiene %d indizi." % [inv["nome"], n])
	aggiorna.emit()

## Applica a un investigatore gli effetti di un testo (già scelta la parte successo/fallimento)
func applica_testo(inv: Dictionary, t: String, successi = 0, nega = false) -> Dictionary:
	var e = Regole.effetti(t)
	var d: int = e["danni"] + e["danni_giu"]
	var o: int = e["orrori"] + e["orrori_giu"]
	if nega:
		var rid = successi
		while rid > 0 and (d > 0 or o > 0):
			if o > 0 and (o >= d):
				o -= 1
			elif d > 0:
				d -= 1
			rid -= 1
	if d > 0 or o > 0:
		subisci(inv, d, o, e["danni_giu"] == 0 and e["orrori_giu"] == 0)
	if e["gira_su_danni"] > 0:
		gira_su(inv, "danno", e["gira_su_danni"])
	if e["gira_su_orrori"] > 0:
		gira_su(inv, "orrore", e["gira_su_orrori"])
	if e["cura_danni"] > 0 or e["cura_orrori"] > 0:
		cura(inv, e["cura_danni"], e["cura_orrori"])
	for c in e["condizioni"]:
		diventa(inv, c)
	if e["indizi"] > 0:
		guadagna_indizi(inv, e["indizi"])
	if e["perdi_indizi"] > 0 and inv["dati"]["capacita"] != "indizi_protetti":
		inv["indizi"] = max(0, inv["indizi"] - e["perdi_indizi"])
	if e["lascia_cadere"] and inv["oggetti"].size() > 0:
		var proteggi = false
		for ob in inv["oggetti"]:
			if ob.get("nome", "") == "Borsa":
				proteggi = true
		if not proteggi:
			var caduto = inv["oggetti"].pop_at(rng.randi() % inv["oggetti"].size())
			scrivi(inv["nome"] + " lascia cadere " + str(caduto.get("nome", "un oggetto")) + ".")
	aggiorna.emit()
	return e

## Risolve un testo con eventuale prova per un investigatore (attacchi dei mostri, eventi dei Miti...)
func risolvi_testo(inv: Dictionary, t: String, opz: Dictionary = {}) -> Dictionary:
	var pr = Regole.trova_prova(t)
	attivo = inv["i"]
	await _mostra(t, ["Tira i dadi" if not pr.is_empty() else "Continua"], {"titolo": opz.get("titolo", ""), "img": opz.get("img", null)})
	if pr.is_empty():
		return applica_testo(inv, t)
	var s = await prova(inv, pr["abilita"], pr["mod"], pr["soglia"], t, opz)
	var es = Regole.esiti(t)
	if pr["tipo"] == "nega":
		return applica_testo(inv, t, s, true)
	if pr["tipo"] == "soglia":
		var ok: bool = s >= int(pr["soglia"])
		var parte: String = es["successo"] if ok else es["fallimento"]
		if parte == "" and not ok:
			parte = t.substr(int(pr["pos"]))
		var e = applica_testo(inv, parte + "\n" + es["poi"])
		e["superata"] = ok
		e["successi"] = s
		return e
	var e2 = applica_testo(inv, t.substr(int(pr["pos"])))
	e2["successi"] = s
	return e2

# ------------------------------------------------------------------ mostri e oggetti

func _genera_mostro(m: Macchina, p: Dictionary) -> void:
	var mod: String = str(p.get("Monster", ""))
	if mod == "" or mod == "null" or mod == "<null>":
		mod = _mostro_casuale(int(p.get("RequiredTraits", 0)), int(p.get("ExcludeTraits", 0)))
	var pos = _posizione_punto(str(p.get("SpawnPoint", "")))
	var c: Vector2i
	if pos != null:
		c = cella_di(pos.x, pos.y)
	elif attivo >= 0:
		c = investigatori[attivo]["cella"]
	else:
		c = investigatori[0]["cella"]
	var salute = int(_val(p.get("Health", 0), m))
	if salute <= 0:
		salute = int(Dati.modelli["mostri"].get(mod, {}).get("robustezza", 4))
		salute = max(salute, 2)
	_id_mostro += 1
	var st = Dati.statistiche_mostro(mod)
	var mo = {"id": _id_mostro, "go": "MOSTRO_%d" % _id_mostro, "modello": mod, "nome": Dati.nome_mostro(mod),
		"cella": c, "salute": salute, "danni": 0, "ritardo": 0, "stat": st, "tipo": Dati.tipo_mostro(mod)}
	mostri.append(mo)
	_aggiorna_variabili()
	_controlla_attese()
	scrivi("Compare: " + mo["nome"])
	aggiorna.emit()
	camera.emit(centro(c), 1.0)
	# l'incantesimo Invocare la Tempesta colpisce i mostri generati entro gittata
	for inv in investigatori:
		for o in inv["oggetti"]:
			if o.get("effetti", []).has("generato_entro_gittata_danno") and distanze(inv["cella"], 3).has(c):
				ferisci_mostro(mo, 1)
	var t = testo(str(p.get("msg", "")), m, {"inserts": [{"Monster": mod}]})
	if t != "":
		await _mostra(t, ["Continua"], {"img": Dati.immagine_mostro(mod), "titolo": mo["nome"]})

func _mostro_casuale(req: int, esc: int) -> String:
	var cand = []
	for k in Dati.modelli["mostri"]:
		if k.begins_with("UNIQUE"):
			continue
		var tr = int(Dati.modelli["mostri"][k].get("tratti", 0))
		if (tr & req) == req and (tr & esc) == 0 and Dati.mostro_da_modello.has(k):
			cand.append(k)
	if cand.is_empty():
		return "MONSTER_CULTIST"
	return cand[rng.randi() % cand.size()]

func _mostro_rif(rif, recente: bool):
	if recente or rif == null or str(rif) == "":
		return mostri[-1] if mostri.size() > 0 else null
	for mo in mostri:
		if mo["go"] == str(rif):
			return mo
	if _modello_scena(str(rif)) != "":
		return null   # mostro della scena non ancora comparso
	return mostri[-1] if mostri.size() > 0 else null

func ferisci_mostro(mo: Dictionary, n: int) -> void:
	if n <= 0:
		return
	mo["danni"] += n
	scrivi("%s subisce %d danni (%d/%d)." % [mo["nome"], n, mo["danni"], mo["salute"]])
	if mo["danni"] >= mo["salute"]:
		_sconfitto(mo)
	aggiorna.emit()

func _sconfitto(mo: Dictionary) -> void:
	if not mostri.has(mo):
		return
	mostri.erase(mo)
	scrivi(mo["nome"] + " è sconfitto!")
	# la macchina della storia legata al mostro (ricompense, finali) riceve la notizia della sua morte
	if per_go.has(mo["go"]):
		invia(mo["go"], "MONSTER/DEATH/START")
	for inv in investigatori:
		match inv["dati"]["capacita"]:
			"mostro_sconfitto_indizio": guadagna_indizi(inv, 1)
			"mostro_sconfitto_concentrato": diventa(inv, "Concentrato")
	_aggiorna_variabili()
	_controlla_attese()
	aggiorna.emit()

func _genera_oggetto(m: Macchina, p: Dictionary) -> void:
	var mod: String = str(p.get("Item", ""))
	if mod == "" or mod == "null" or mod == "<null>":
		mod = _oggetto_casuale(int(p.get("RequiredTraits", 0)), int(p.get("ExcludeTraits", 0)))
	mod = mod.get_slice("/", mod.get_slice_count("/") - 1)
	var ob = crea_oggetto(mod)
	var inv: Dictionary = investigatori[max(attivo, 0)]
	var t = testo(str(p.get("msg", "")), m, {"inserts": [{"Item": mod}]})
	inv["oggetti"].append(ob)
	scrivi("%s ottiene %s." % [inv["nome"], ob["nome"]])
	if inv["dati"]["capacita"] == "oggetto_cura_orrore" and not inv["usi_round"].has("oggetto"):
		inv["usi_round"]["oggetto"] = true
		cura(inv, 0, 1)
	aggiorna.emit()
	if t != "":
		await _mostra(t, ["Continua"], {"img": Dati.immagine(ob.get("immagine", "")), "titolo": ob["nome"]})

func _oggetto_casuale(req: int, esc: int) -> String:
	var cand = []
	for k in Dati.modelli["oggetti"]:
		if not k.begins_with("COMMON_ITEM"):
			continue
		var tr = int(Dati.modelli["oggetti"][k].get("tratti", 0))
		if (tr & req) == req and (tr & esc) == 0:
			cand.append(k)
	if cand.is_empty():
		return "COMMON_ITEM_TORCH"
	return cand[rng.randi() % cand.size()]

func _raccogli(rif: String) -> void:
	var mod = ""
	if nodi.has(rif):
		mod = nodi[rif]["modello"]
		nodi[rif]["visibile"] = false
	if mod == "":
		mod = rif.get_slice("/", rif.get_slice_count("/") - 1)
	var ob = crea_oggetto(mod)
	var inv: Dictionary = investigatori[max(attivo, 0)]
	inv["oggetti"].append(ob)
	scrivi("%s ottiene %s." % [inv["nome"], ob["nome"]])
	aggiorna.emit()

var _oggetti_comuni: Array = []
var _incantesimi: Array = []

func crea_oggetto(mod: String) -> Dictionary:
	if _oggetti_comuni.is_empty():
		_oggetti_comuni = Dati._json("res://data/oggetti_comuni.json")
		_incantesimi = Dati._json("res://data/incantesimi.json")
	var nome = Dati.nome_oggetto(mod)
	if mod.begins_with("SPELL"):
		return _incantesimo(nome)
	var ob = {"modello": mod, "nome": nome, "tipo": "unico" if mod.begins_with("UNIQUE") else "equip", "danno": 0, "effetti": []}
	for c in _oggetti_comuni:
		if not c["retro"] and c["nome"].to_lower() == nome.to_lower():
			ob["tipo"] = c["tipo"]
			ob["danno"] = c["danno"]
			ob["effetti"] = c["effetti"].duplicate()
			ob["carta"] = "res://assets/tts/" + c["carta"]
			break
	var img: String = Dati.modelli["oggetti"].get(mod, {}).get("img", "")
	ob["immagine"] = "res://assets/oggetti/" + img.to_lower() + ".webp" if img != "" else ""
	if not ob.has("carta"):
		for c2 in Dati.carte_tts:
			if c2["gruppo"] == "Oggetti Unici" and str(c2["nome"]).strip_edges().to_lower() == nome.to_lower():
				ob["carta"] = "res://assets/tts/" + c2["file"]
				break
	return ob

func _oggetto_unico(nome: String) -> Dictionary:
	var ob = {"modello": "", "nome": nome, "tipo": "unico", "danno": 0, "effetti": []}
	for c2 in Dati.carte_tts:
		if c2["gruppo"] == "Oggetti Unici" and str(c2["nome"]).strip_edges().to_lower() == nome.to_lower():
			ob["carta"] = "res://assets/tts/" + c2["file"]
	return ob

func _incantesimo(nome: String) -> Dictionary:
	if _incantesimi.is_empty():
		_incantesimi = Dati._json("res://data/incantesimi.json")
		_oggetti_comuni = Dati._json("res://data/oggetti_comuni.json")
	for s in _incantesimi:
		if s["nome"].to_lower().replace("’", "'") == nome.to_lower().replace("’", "'"):
			return {"modello": "SPELL", "nome": s["nome"], "tipo": "incantesimo", "attacco": s["attacco"], "danno": s["danno"],
				"effetti": s["effetti"].duplicate(), "retro": s["retro"], "carta": "res://assets/tts/" + s["carta"],
				"carta_retro": "res://assets/tts/" + s["carta_retro"]}
	return {"modello": "SPELL", "nome": nome, "tipo": "incantesimo", "attacco": "", "danno": 0, "effetti": []}

# ------------------------------------------------------------------ rompicapo

func _rompicapo(m: Macchina, nome: String, p: Dictionary) -> String:
	var inv: Dictionary = investigatori[max(attivo, 0)]
	var ab: String = ["forza", "agilita", "osservazione", "sapienza", "influenza", "volonta"][clamp(int(p.get("AbilityType", 3)), 0, 5)]
	var passi = valore(inv, ab)
	if inv["dati"]["capacita"] == "rompicapo_mosse":
		passi += 2
	for o in inv["oggetti"]:
		for e in o.get("effetti", []):
			if e.begins_with("rompicapo:"):
				passi += int(e.get_slice(":", 1))
	var chiave = m.go + "|" + m.stato
	var dati = {"tipo": nome.replace("Display", "").replace("Puzzle", "").to_lower(), "abilita": ab, "passi": passi,
		"indizi": inv["indizi"], "inv": inv["i"], "stato": rompicapo_progressi.get(chiave, null),
		"difficolta": int(_val(p.get("DifficultyMin", p.get("Difficulty", 2)), m)),
		"difficolta_max": int(_val(p.get("DifficultyMax", p.get("Difficulty", 2)), m)),
		"dim": int(p.get("Size", 0)),
		"lunghezza": int(p.get("SolutionSize", 4)), "simboli": int(p.get("SymbolSize", 4))}
	var r: Dictionary
	if ui != null:
		r = await ui.rompicapo(dati)
	else:
		r = {"risolto": rng.randf() < 0.5, "indizi_usati": 0}
	inv["indizi"] = max(0, inv["indizi"] - int(r.get("indizi_usati", 0)))
	rompicapo_progressi[chiave] = r.get("stato", null)
	if r.get("risolto", false):
		scrivi(inv["nome"] + " risolve il rompicapo.")
		if inv["dati"]["capacita"] == "rompicapo_premio":
			guadagna_indizi(inv, 2)
		return _ev(p.get("CompletedEvent", "NEXT"))
	return _ev(p.get("FailEvent", "CANCEL"))

# ------------------------------------------------------------------ turni

func _inizio_round() -> void:
	fase = "investigatori"
	for inv in investigatori:
		inv["azioni"] = AZIONI_PER_TURNO
		inv["fatto"] = inv["eliminato"]
		inv["usi_round"] = {}
		inv["mosso"] = false
		inv["inizio"] = [inv["cella"].x, inv["cella"].y]
		if inv["dati"]["capacita"] == "turno_indizio" and inv["indizi"] == 0 and not inv["eliminato"]:
			guadagna_indizi(inv, 1)
	scrivi("— Round %d —" % round_n)
	aggiorna.emit()
	salvabile.emit()

func tutti_fatti() -> bool:
	for inv in investigatori:
		if not inv["fatto"] and not inv["eliminato"]:
			return false
	return true

func fine_turno(inv: Dictionary) -> void:
	_ferite_fine_turno(inv)
	inv["fatto"] = true
	inv["azioni"] = 0
	attivo = -1
	aggiorna.emit()

## Fine della fase degli investigatori: la macchina principale alza la minaccia e avvia i Miti.
func fine_fase_investigatori() -> void:
	if finita:
		return
	fase = "miti"
	aggiorna.emit()
	mito_in_corso = false
	var gestita = false
	_mito_fatto = false
	for m in macchine:
		if m.d.get("name", "") == "FSM Main Turn Sequence":
			if _transizione(m, "INVESTIGATOR_PHASE_END") != "":
				gestita = true
				await _evento(m, "INVESTIGATOR_PHASE_END")
	if not gestita or not _mito_fatto:
		if not gestita:
			minaccia += 3 + investigatori.size()
			minaccia_totale += 3 + investigatori.size()
			_aggiorna_variabili()
		await sequenza_mito()
	_mito_fatto = false
	if finita:
		return
	round_n += 1
	_aggiorna_variabili()
	_controlla_attese()
	for ev in ["MYTHOS_PHASE_END", "MOM/MYTHOS/MYTHOS_PHASE_END"]:
		for m in macchine.duplicate():
			await _evento(m, ev)
	_inizio_round()

var _mito_fatto = false

func sequenza_mito() -> void:
	if mito_in_corso:
		return
	mito_in_corso = true
	attivo = -1
	_aggiorna_variabili()
	_controlla_attese()
	await get_tree().process_frame
	# 1. incendi che si propagano
	_propaga_incendi()
	# 2. eventi della storia, in ordine di priorità
	var eseguiti = 0
	var coda = coda_mito.duplicate()
	coda_mito.clear()
	var info = []
	for go in coda:
		var pr = 0
		for x in sc["mythos"]:
			if x["go"] == go:
				pr = int(x["priority"])
		info.append([pr, go])
	info.sort_custom(func(a, b): return a[0] > b[0])
	for pg in info:
		if finita:
			break
		var go: String = pg[1]
		_fine_mito = false
		var mosse = false
		for m in per_go.get(go, []):
			if _transizione(m, "BEGIN_MYTHOS") != "":
				mosse = true
				await _evento(m, "BEGIN_MYTHOS")
		if mosse:
			eseguiti += 1
	# 3. un evento dei Miti generico se non c'è stato un evento della storia
	if eseguiti == 0 and not finita:
		await evento_mito_generico()
	# 4. mostri
	if not finita:
		await attiva_mostri()
	# 5. prove di orrore
	if not finita:
		await prove_orrore()
	for mo in mostri:
		if mo["ritardo"] > 0:
			mo["ritardo"] -= 1
	mito_in_corso = false
	_mito_fatto = true

func _propaga_incendi() -> void:
	if incendi.is_empty():
		return
	var nuovi = []
	for c in incendi:
		var v = vicini(c)
		if v.size() > 0:
			nuovi.append(v[rng.randi() % v.size()])
	if nuovi.size() > 0:
		incendi[nuovi[rng.randi() % nuovi.size()]] = true
	aggiorna.emit()

func evento_mito_generico() -> void:
	var famiglie = {}
	for k in Dati.generale:
		if k.begins_with("MYTHOS_EVENT_"):
			var base: String = k.trim_suffix("_ALT")
			if base.ends_with("_01") or base.ends_with("_02"):
				base = base.substr(0, base.length() - 3)
			famiglie[base] = true
	var chiavi = famiglie.keys()
	for tentativo in 30:
		var f: String = chiavi[rng.randi() % chiavi.size()]
		var vivi = []
		for inv in investigatori:
			if not inv["eliminato"]:
				vivi.append(inv)
		if vivi.is_empty():
			return
		if Dati.ha(f + "_01") and Dati.ha(f + "_02"):
			var t1 = Dati.c(f + "_01")
			var b = Regole.bersaglio_mito(t1)
			var cand = []
			for inv in vivi:
				if b["luogo"] == "esterna" and not esterna(inv["cella"]):
					continue
				if b["luogo"] != "" and b["luogo"] != "esterna" and nome_stanza(inv["cella"]).to_lower().find(Dati.pulisci(b["luogo"]).to_lower().split(" o ")[0].strip_edges()) < 0:
					continue
				cand.append(inv)
			if t1.find("{0}") >= 0 or cand.is_empty():
				continue
			var bersagli = cand
			if not b["tutti"]:
				bersagli = [_scegli_per_criterio(cand, b["criterio"])]
			await _mostra(t1, ["Continua"], {"titolo": "Fase dei Miti"})
			for inv in bersagli:
				await risolvi_testo(inv, Dati.c(f + "_02"), {"titolo": inv["nome"]})
			return
		elif Dati.ha(f):
			var inv2: Dictionary = vivi[rng.randi() % vivi.size()]
			var k = f
			if inv2["dati"].get("femmina", false) and Dati.ha(f + "_ALT"):
				k = f + "_ALT"
			var t = Dati.c(k).replace("{0}", inv2["nome"])
			var low = t.to_lower()
			if low.find("ogni investigatore") >= 0:
				await _mostra(t, ["Continua"], {"titolo": "Fase dei Miti"})
				for x in vivi:
					applica_testo(x, t)
				return
			await risolvi_testo(inv2, t, {"titolo": "Fase dei Miti"})
			return

func _scegli_per_criterio(cand: Array, criterio: String) -> Dictionary:
	if criterio == "" or cand.size() == 1:
		return cand[rng.randi() % cand.size()]
	var piu = criterio.begins_with("più")
	var cosa = criterio.get_slice(":", 1)
	var best: Dictionary = cand[0]
	var bv = -999.0 if piu else 999.0
	for inv in cand:
		var v = 0.0
		if cosa in Regole.ABILITA:
			v = valore(inv, cosa)
		elif cosa.begins_with("dann"):
			v = inv["danni"]
		elif cosa.begins_with("orror"):
			v = inv["orrori"]
		elif cosa.begins_with("indiz"):
			v = inv["indizi"]
		elif cosa.begins_with("oggett"):
			v = inv["oggetti"].size()
		else:
			v = rng.randf()
		v += rng.randf() * 0.01
		if (piu and v > bv) or (not piu and v < bv):
			bv = v
			best = inv
	return best

func _chiavi_mostro(mo: Dictionary, cosa: String) -> Array:
	var pref = Dati.chiave_testi_mostro(mo["modello"])
	var r = []
	for i in range(1, 40):
		var k = "%s_%s_%02d" % [pref, cosa, i]
		if Dati.ha(k):
			r.append(k)
	return r

func attiva_mostri() -> void:
	for mo in mostri.duplicate():
		if finita or not mostri.has(mo):
			continue
		if mo["ritardo"] > 0:
			continue
		var vivi = []
		for inv in investigatori:
			if not inv["eliminato"]:
				vivi.append(inv)
		if vivi.is_empty():
			return
		var mosse = _chiavi_mostro(mo, "MOVE")
		var tm = ""
		if mosse.size() > 0:
			tm = Dati.c(mosse[rng.randi() % mosse.size()]).replace("{0}", mo["nome"])
		var b = Regole.bersaglio_mostro(tm)
		# movimento verso l'investigatore più vicino
		var dist = distanze(mo["cella"])
		var vicino: Dictionary = {}
		var dv = 999
		for inv in vivi:
			var d: int = dist.get(inv["cella"], 999)
			if d < dv:
				dv = d
				vicino = inv
		if vicino.is_empty():
			continue
		if dv > 0 and b["passi"] > 0:
			mo["cella"] = _avvicina(mo["cella"], vicino["cella"], b["passi"])
		aggiorna.emit()
		camera.emit(centro(mo["cella"]), 1.0)
		if attendi_animazioni.is_valid():
			await attendi_animazioni.call()
		if tm != "":
			await _mostra(tm, ["Continua"], {"titolo": mo["nome"], "img": Dati.immagine_mostro(mo["modello"])})
		# attacco
		var nella = []
		for inv in vivi:
			if inv["cella"] == mo["cella"]:
				nella.append(inv)
		if nella.is_empty() or not b["attacca"]:
			continue
		var bers = _scegli_per_criterio(nella, b["criterio"])
		var att = _chiavi_mostro(mo, "ATTACK")
		if att.is_empty():
			subisci(bers, 2, 0)
			continue
		var ta = Dati.c(att[rng.randi() % att.size()]).replace("{0}", mo["nome"])
		var e = await risolvi_testo(bers, ta, {"titolo": mo["nome"] + " attacca " + bers["nome"], "img": Dati.immagine_mostro(mo["modello"]), "attaccato": true})
		if int(e.get("danni_mostro", -1)) > 0:
			ferisci_mostro(mo, int(e["danni_mostro"]))

func _avvicina(da: Vector2i, a: Vector2i, passi: int) -> Vector2i:
	var dist = distanze(a)
	var c = da
	for i in passi:
		var meglio = c
		var dm: int = dist.get(c, 999)
		for n in vicini(c, true):
			if dist.get(n, 999) < dm:
				dm = dist[n]
				meglio = n
		if meglio == c:
			break
		c = meglio
		if c == a:
			break
	return c

func prove_orrore() -> void:
	for inv in investigatori:
		if inv["eliminato"] or finita:
			continue
		var dist = distanze(inv["cella"], 3)
		var peggiore: Dictionary = {}
		for mo in mostri:
			if dist.has(mo["cella"]):
				if peggiore.is_empty() or int(mo["stat"]["orrore"]) > int(peggiore["stat"]["orrore"]):
					peggiore = mo
		if peggiore.is_empty():
			continue
		var ks = _chiavi_mostro(peggiore, "HORROR")
		if ks.is_empty():
			continue
		var t = Dati.c(ks[rng.randi() % ks.size()]).replace("{0}", peggiore["nome"])
		await risolvi_testo(inv, t, {"titolo": "Prova di orrore: " + inv["nome"], "img": Dati.immagine_mostro(peggiore["modello"]), "orrore": true})

# ------------------------------------------------------------------ azioni degli investigatori

func puo_agire(inv: Dictionary) -> bool:
	return not finita and fase == "investigatori" and not inv["eliminato"] and not inv["fatto"] and inv["azioni"] > 0

func _spendi(inv: Dictionary, n = 1) -> void:
	inv["azioni"] -= n
	if inv["condizioni"].has("Stordito") and n > 0:
		pass
	aggiorna.emit()

## Celle raggiungibili con un'azione di movimento
func celle_movimento(inv: Dictionary) -> Dictionary:
	var passi = 2
	if inv["dati"]["capacita"] == "movimento_extra":
		passi += 1
	for o in inv["oggetti"]:
		if o.get("effetti", []).has("movimento_extra"):
			passi += 1
			break
	if inv["condizioni"].has("Immobilizzato"):
		return {}
	var d = distanze(inv["cella"], passi)
	d.erase(inv["cella"])
	return d

func muovi(inv: Dictionary, dest: Vector2i) -> void:
	if not puo_agire(inv):
		return
	attivo = inv["i"]
	await _eludi_se_serve(inv)
	if not puo_agire(inv) and inv["azioni"] <= 0:
		pass
	_spendi(inv)
	var da: Vector2i = inv["cella"]
	inv["cella"] = dest
	inv["mosso"] = true
	if incendi.has(dest):
		subisci(inv, 1, 0, false)
	scrivi("%s si muove in %s." % [inv["nome"], nome_stanza(dest)])
	if ha_ferita(inv, "mov2") and distanze(da, 3).get(dest, 0) >= 2:
		scrivi(inv["nome"] + ": la gamba cede (Gamba Rotta).")
		gira_su(inv, "danno", 1)
	aggiorna.emit()
	if attendi_animazioni.is_valid():
		await attendi_animazioni.call()

func _eludi_se_serve(inv: Dictionary) -> bool:
	## prova di eludere contro il mostro con più consapevolezza nella casella; false se l'azione è soppressa
	var qui = []
	for mo in mostri:
		if mo["cella"] == inv["cella"]:
			qui.append(mo)
	if qui.is_empty():
		return true
	for x in investigatori:
		if x != inv and x["cella"] == inv["cella"] and x["dati"]["capacita"] == "altri_no_eludere":
			return true
	qui.sort_custom(func(a, b): return int(a["stat"]["consapevolezza"]) > int(b["stat"]["consapevolezza"]))
	var mo: Dictionary = qui[0]
	var ks = _chiavi_mostro(mo, "EVADE")
	if ks.is_empty():
		return true
	var t = Dati.c(ks[rng.randi() % ks.size()]).replace("{0}", mo["nome"])
	var e = await risolvi_testo(inv, t, {"titolo": "Eludere: " + mo["nome"], "img": Dati.immagine_mostro(mo["modello"]), "eludere": true})
	if int(e.get("danni_mostro", -1)) > 0:
		ferisci_mostro(mo, int(e["danni_mostro"]))
	if e.get("sopprimi", false):
		scrivi(inv["nome"] + " perde l'azione.")
		_spendi(inv)
		return false
	return true

## Tocco su un segnalino della mappa (ricerca, esplorazione, interazione, persona, vista...)
func usa_nodo(inv: Dictionary, go: String) -> void:
	if not nodi.has(go) or finita:
		return
	var n: Dictionary = nodi[go]
	var vista: bool = str(n["sprite"]).to_lower().find("sight") >= 0 or go.get_slice("/", go.get_slice_count("/") - 1).begins_with("SIGHT") or go.get_slice("/", go.get_slice_count("/") - 1).begins_with("REVEAL")
	var costo = 0 if vista else 1
	if costo > 0 and not puo_agire(inv):
		return
	if not vista and fase != "investigatori":
		return
	attivo = inv["i"]
	if costo > 0:
		if not await _eludi_se_serve(inv):
			return
		if inv["azioni"] <= 0:
			return
		_spendi(inv, costo)
	azione_corrente = {"inv": inv["i"], "costo": costo, "nodo": go}
	for m in per_go.get(go, []):
		if _transizione(m, "NODE CLICKED") != "":
			await _evento(m, "NODE CLICKED")
	azione_corrente = {}
	if inv["dati"]["capacita"] in ["esplora_muovi", "ricerca_muovi"]:
		pass
	aggiorna.emit()

func vicino_al_nodo(inv: Dictionary, go: String) -> bool:
	if not nodi.has(go):
		return false
	var n: Dictionary = nodi[go]
	var p = Vector2(n["x"], n["y"])
	return centro(inv["cella"]).distance_to(p) <= 0.95

## Attacco: arma (pesante, taglio, fuoco), incantesimo o senza armi
func attacca(inv: Dictionary, mo: Dictionary, arma: Dictionary) -> void:
	if not puo_agire(inv) or not mostri.has(mo):
		return
	attivo = inv["i"]
	if ha_ferita(inv, "attacco"):
		gira_su.call_deferred(inv, "orrore", 1)
	var tipo = "UNARMED"
	var mischia = true
	if not arma.is_empty():
		match arma.get("tipo", ""):
			"pesante": tipo = "HEAVY"
			"taglio": tipo = "BLADED"
			"fuoco":
				tipo = "FIREARM"
				mischia = false
			"incantesimo":
				tipo = "SPELL"
				mischia = arma.get("attacco", "") == "mischia"
	var d = distanze(inv["cella"], 3)
	if mischia and mo["cella"] != inv["cella"]:
		if not (arma.get("effetti", []).has("adiacente") and d.get(mo["cella"], 9) <= 1):
			return
	if not mischia and not d.has(mo["cella"]):
		return
	_spendi(inv)
	var tm: String = mo["tipo"].to_upper()
	tm = {"BEAST": "BEAST", "HUMANOID": "HUMANOID", "SPIRIT": "SPIRIT", "FLESHLESS": "FLESHLESS", "HORROR": "HORROR",
		"ANCIENT": "HORROR", "SNAKEPERSON": "SNAKE_PERSON", "SNAKE PERSON": "SNAKE_PERSON"}.get(tm, "HUMANOID")
	var pref = "ATTACK_%s_VS_%s" % [tipo, tm]
	var ks = []
	for i in range(1, 40):
		for p in [pref, pref.replace("HEAVY_", "HEAVY_WEAPON_")]:
			var k = "%s_%02d" % [p, i]
			if Dati.ha(k):
				ks.append(k)
	var t = "Attacchi " + mo["nome"] + " (: 1)."
	if ks.size() > 0:
		t = Dati.c(ks[rng.randi() % ks.size()]).replace("{0}", mo["nome"])
	var e = await risolvi_testo(inv, t, {"titolo": inv["nome"] + " attacca " + mo["nome"], "img": Dati.immagine_mostro(mo["modello"]),
		"disarmato": arma.is_empty(), "incantesimo": tipo == "SPELL", "arma": arma})
	var s = int(e.get("successi", 0))
	var danno_arma = int(arma.get("danno", 0))
	var tot = 0
	var f: String = e.get("danni_mostro_formula", "")
	var superata: bool = e.get("superata", true)
	if int(e.get("danni_mostro", -1)) >= 0:
		tot = int(e["danni_mostro"])
	elif f != "" and superata:
		if f == "arma+risultato":
			tot = danno_arma + s
		elif f.begins_with("risultato"):
			tot = s + (int(f.get_slice("+", 1)) if f.find("+") >= 0 else 0)
		elif f.begins_with("arma"):
			tot = danno_arma + (int(f.get_slice("+", 1)) if f.find("+") >= 0 else 0)
	if tot > 0:
		for ef in arma.get("effetti", []):
			if ef.begins_with("danno_extra_attacco"):
				tot += int(ef.get_slice(":", 1))
			elif ef.begins_with("danno_extra_stessa_casella") and mo["cella"] == inv["cella"]:
				tot += 1
			elif ef == "danno_pari_successi":
				tot = s
		if arma.is_empty() and inv["dati"]["capacita"] == "disarmato_danni":
			tot += 2
	ferisci_mostro(mo, tot)
	if tipo == "SPELL":
		await _gira_incantesimo(inv, arma)

func _gira_incantesimo(inv: Dictionary, sp: Dictionary) -> void:
	var r: Dictionary = sp.get("retro", {})
	if r.is_empty():
		return
	var esito: Array = r.get("sempre", []).duplicate()
	if r.get("abilita", "") != "":
		var s = await prova(inv, r["abilita"], 0, int(r["soglia"]), "Retro dell'incantesimo " + sp["nome"])
		esito += r.get("successo", []) if s >= int(r["soglia"]) else r.get("fallimento", [])
	for e in esito:
		var k: String = e.get_slice(":", 0)
		var n = int(e.get_slice(":", 1)) if e.find(":") >= 0 else 1
		match k:
			"orrore_giu", "orrore": subisci(inv, 0, n, k == "orrore")
			"danno_giu": subisci(inv, n, 0, false)
			"indizio": guadagna_indizi(inv, n)
			"perdi_indizio": inv["indizi"] = max(0, inv["indizi"] - n)
			"cura_orrore": cura(inv, 0, n)
			"orrore_su": gira_su(inv, "orrore", n)
	scrivi(inv["nome"] + " gira la carta " + sp["nome"] + " e ne prende un'altra copia.")

## Azione di un oggetto o di un incantesimo non di attacco
func usa_oggetto(inv: Dictionary, ob: Dictionary, bersaglio: Dictionary = {}) -> void:
	if not puo_agire(inv):
		return
	attivo = inv["i"]
	var fatto = false
	var b: Dictionary = bersaglio if not bersaglio.is_empty() else inv
	for e in ob.get("effetti", []):
		if not e.begins_with("azione:"):
			continue
		var parti: PackedStringArray = e.split(":")
		var cosa: String = parti[1]
		var n = int(parti[2]) if parti.size() > 2 and parti[2].is_valid_int() else 1
		match cosa:
			"potenzia":
				var ab: String = parti[2]
				inv["potenziamenti"][ab] = int(inv["potenziamenti"].get(ab, 0)) + 1
				scrivi("%s potenzia %s." % [inv["nome"], Dati.NOMI_ABILITA.get(ab, ab)])
			"cura_danno", "cura_danno_gittata": cura(b, n, 0)
			"cura_orrore", "cura_orrore_gittata": cura(b, 0, n)
			"indizi": guadagna_indizi(inv, n)
			"indizio_gittata": guadagna_indizi(b, n)
			"concentrato_gittata": diventa(b, "Concentrato")
			"spegni_incendi":
				for c in [inv["cella"]] + vicini(inv["cella"]):
					incendi.erase(c)
			_:
				scrivi("%s usa %s." % [inv["nome"], ob["nome"]])
		fatto = true
	if ob.get("effetti", []).has("concentrato"):
		diventa(inv, "Concentrato")
	if not fatto:
		return
	_spendi(inv)
	if ob.get("effetti", []).has("consumabile"):
		inv["oggetti"].erase(ob)
	if ob.get("tipo", "") == "incantesimo":
		await _gira_incantesimo(inv, ob)
	aggiorna.emit()

func azioni_oggetto(ob: Dictionary) -> bool:
	for e in ob.get("effetti", []):
		if e.begins_with("azione:"):
			return true
	return false

## Capacità "Azione:" dell'investigatore
func usa_capacita(inv: Dictionary, bersaglio: Dictionary) -> void:
	if not puo_agire(inv) or inv["usi_round"].has("capacita"):
		return
	var cap: String = inv["dati"]["capacita"]
	match cap:
		"az_concentra_altro": diventa(bersaglio, "Concentrato")
		"az_azione_altro":
			bersaglio["azioni"] += 1
			bersaglio["fatto"] = false
		"az_esterno_indizi":
			if not esterna(inv["cella"]):
				return
			guadagna_indizi(inv, 2)
		"az_cura_orrore": cura(bersaglio, 0, 1)
		"az_cura_danno": cura(bersaglio, 1, 0)
		"az_senza_indizi":
			if inv["indizi"] > 0:
				return
			guadagna_indizi(inv, 2)
			cura(inv, 0, 1)
		"az_indizio_altro": guadagna_indizi(bersaglio, 1)
		_:
			return
	inv["usi_round"]["capacita"] = true
	_spendi(inv)
	scrivi("%s usa la sua capacità." % inv["nome"])

func scambia(da: Dictionary, a: Dictionary, ob: Dictionary) -> void:
	if not puo_agire(da) or da["cella"] != a["cella"]:
		return
	da["oggetti"].erase(ob)
	a["oggetti"].append(ob)
	_spendi(da)
	scrivi("%s dà %s a %s." % [da["nome"], ob["nome"], a["nome"]])

func spegni_incendio(inv: Dictionary) -> void:
	if not puo_agire(inv) or not incendi.has(inv["cella"]):
		return
	_spendi(inv)
	var s = await prova(inv, "agilita", 0, 1, "Spegnere l'incendio")
	if s > 0:
		incendi.erase(inv["cella"])
	aggiorna.emit()

func mostri_in(c: Vector2i) -> Array:
	var r = []
	for mo in mostri:
		if mo["cella"] == c:
			r.append(mo)
	return r

# ------------------------------------------------------------------ salvataggio e ripresa

signal salvabile

const ATTESE = ["WaitForCounter", "WaitFor", "WaitForFlag", "WaitForRoundDelay", "WaitForFSM"]

func serializza() -> Dictionary:
	var ms := []
	for m in macchine:
		ms.append([m.stato, m.vars, m.finita, m.attiva])
	var mos := []
	for mo in mostri:
		var x: Dictionary = mo.duplicate()
		x["cella"] = [mo["cella"].x, mo["cella"].y]
		mos.append(x)
	var invs := []
	for inv in investigatori:
		var y: Dictionary = inv.duplicate(true)
		y["dati"] = inv["dati"]["id"]
		y["cella"] = [inv["cella"].x, inv["cella"].y]
		y["colore"] = inv["colore"].to_html()
		invs.append(y)
	var t := {}
	for g in tessere:
		t[g] = [tessere[g]["visibile"], tessere[g]["esplorata"], tessere[g]["x"], tessere[g]["y"], tessere[g]["rot"]]
	var n := {}
	for g in nodi:
		n[g] = [nodi[g]["visibile"], nodi[g]["x"], nodi[g]["y"]]
	var inc := []
	for c in incendi:
		inc.append([c.x, c.y])
	return {"v": 2, "scenario": voce_catalogo.get("nome", ""), "variante": sc.get("id", ""), "variante_id": _variante,
		"flag": flag, "cont": cont, "tessere": t, "nodi": n, "mappe": mappe, "mostri": mos, "inv": invs,
		"round": round_n, "minaccia": minaccia, "minaccia_totale": minaccia_totale, "obiettivo": obiettivo,
		"coda_mito": coda_mito, "incendi": inc, "macchine": ms, "id_mostro": _id_mostro,
		"registro": registro.slice(max(0, registro.size() - 30)), "rompicapo": rompicapo_progressi,
		"salute_attesa": salute_attesa, "nomi_mostri": nomi_mostri, "mazzi_ferite": mazzi_ferite}

var _variante := ""

## Salvataggi della prima versione: le caselle erano quadrati della griglia intera
func _cella_salvata(c, vecchio: bool) -> Vector2i:
	if vecchio:
		return cella_di(float(c[0]) + 0.5, float(c[1]) + 0.5)
	return Vector2i(int(c[0]), int(c[1]))

func ripristina(s: Dictionary) -> void:
	var voce := {}
	for v in Dati.catalogo:
		if v["nome"] == s["scenario"]:
			voce = v
	var scelti := []
	for x in s["inv"]:
		var d: Dictionary = {}
		for dd in Dati.investigatori:
			if dd["id"] == x["dati"]:
				d = dd
		scelti.append({"dati": d, "umano": x["umano"], "colore": Color.html(x["colore"])})
	voce_catalogo = voce
	_variante = s["variante_id"]
	Dati.carica_pacchetto(voce.get("testi", ""))
	sc = Dati.json_gz("res://data/scenari/" + _variante + ".json.gz")
	oggetti_scena = sc.get("objs", {})
	punti = sc.get("spawns", {})
	for t in sc["tiles"]:
		var mod: Dictionary = Dati.modelli["tessere"].get(t["model"], {"w": 2, "h": 1})
		var st: Array = s["tessere"].get(t["go"], [false, false, t["x"], t["y"]])
		tessere[t["go"]] = {"go": t["go"], "modello": t["model"], "x": st[2], "y": st[3], "rot": st[4] if st.size() > 4 else t["rot"],
			"w": int(mod.get("w", 2)), "h": int(mod.get("h", 1)), "visibile": st[0], "esplorata": st[1]}
	for nd in sc["nodes"]:
		var sn: Array = s["nodi"].get(nd["go"], [false, nd["x"], nd["y"]])
		nodi[nd["go"]] = {"go": nd["go"], "tipo": nd["kind"], "sprite": nd.get("sprite", ""), "x": sn[1], "y": sn[2],
			"visibile": sn[0], "clic": nd.get("click", false), "modello": nd.get("model", ""), "evidenzia": false}
	mappe = s["mappe"]
	flag = s["flag"]
	cont = s["cont"]
	round_n = int(s["round"])
	minaccia = int(s["minaccia"])
	minaccia_totale = int(s["minaccia_totale"])
	obiettivo = s["obiettivo"]
	coda_mito = s["coda_mito"]
	_id_mostro = int(s["id_mostro"])
	rompicapo_progressi = s.get("rompicapo", {})
	salute_attesa = s.get("salute_attesa", {})
	nomi_mostri = s.get("nomi_mostri", {})
	var vecchio: bool = int(s.get("v", 1)) < 2
	_ricalcola_celle()
	for c in s["incendi"]:
		incendi[_cella_salvata(c, vecchio)] = true
	for x in s["mostri"]:
		x["cella"] = _cella_salvata(x["cella"], vecchio)
		for k in ["id", "salute", "danni", "ritardo"]:
			if x.has(k):
				x[k] = int(x[k])
		mostri.append(x)
	for i in s["inv"].size():
		var x: Dictionary = s["inv"][i]
		x["dati"] = scelti[i]["dati"]
		x["cella"] = _cella_salvata(x["cella"], vecchio)
		if vecchio:
			x["inizio"] = [x["cella"].x, x["cella"].y]
		x["colore"] = scelti[i]["colore"]
		# i numeri tornano dal JSON come decimali: li riporta interi (confronti e indici)
		for k in ["i", "danni", "danni_su", "orrori", "orrori_su", "indizi", "concentrato", "azioni"]:
			if x.has(k):
				x[k] = int(x[k])
		for k in ["ferite", "mosso", "inizio"]:
			if not x.has(k):
				x[k] = [] if k == "ferite" else (false if k == "mosso" else [0, 0])
		investigatori.append(x)
	mazzi_ferite = s.get("mazzi_ferite", {})
	registro = s.get("registro", [])
	for k in range(macchine.size(), 0):
		pass
	var i2 := 0
	for f in sc["fsms"]:
		var m := Macchina.new()
		m.go = f["go"]
		m.d = f
		var ms: Array = s["macchine"][i2] if i2 < s["macchine"].size() else [f["start"], {}, false, true]
		m.stato = ms[0]
		m.vars = ms[1]
		m.finita = ms[2]
		m.attiva = ms[3]
		macchine.append(m)
		if not per_go.has(m.go):
			per_go[m.go] = []
		per_go[m.go].append(m)
		i2 += 1
	_ricalcola_celle()
	_aggiorna_variabili()
	# le macchine in attesa (contatori, round, segnali) tornano ad aspettare
	for m in macchine:
		if not m.attiva or m.stato == "":
			continue
		var st2: Dictionary = m.d["states"].get(m.stato, {})
		for a in st2.get("a", []):
			if a[0] in ATTESE:
				var r = await _azione(m, a[0], a[1])
				if r != "ATTESA" and r != null and str(r) != "":
					_evento(m, str(r))
				break
	fase = "investigatori"
	aggiorna.emit()

# ------------------------------------------------------------------ azioni disponibili (per i telefoni e l'IA)

## Elenco delle azioni possibili per un investigatore: [{id, testo, gruppo}]
func azioni_disponibili(inv: Dictionary) -> Array:
	var r := []
	if not puo_agire(inv):
		return r
	var mov := celle_movimento(inv)
	var dirs := {Vector2i(1, 0): "est", Vector2i(-1, 0): "ovest", Vector2i(0, 1): "nord", Vector2i(0, -1): "sud"}
	for c in mov:
		var d: Vector2i = c - inv["cella"]
		var dir := ""
		if abs(d.x) >= abs(d.y):
			dir = "est" if d.x > 0 else "ovest"
		else:
			dir = "nord" if d.y > 0 else "sud"
		r.append({"id": "m:%d,%d" % [c.x, c.y], "testo": "%s (%d %s, %s)" % [nome_stanza(c), mov[c], "casella" if mov[c] == 1 else "caselle", dir], "gruppo": "Muoviti"})
	for g in nodi:
		var n: Dictionary = nodi[g]
		if nodo_visibile(n) and n["clic"] and vicino_al_nodo(inv, g):
			r.append({"id": "n:" + g, "testo": _nome_nodo(g, n), "gruppo": "Segnalini"})
	var dist := distanze(inv["cella"], 3)
	for mo in mostri:
		var armi := [{}]
		for o in inv["oggetti"]:
			if o.get("tipo", "") in ["pesante", "taglio", "fuoco"] or (o.get("tipo", "") == "incantesimo" and o.get("attacco", "") != ""):
				armi.append(o)
		for a in armi:
			var mischia: bool = a.is_empty() or a.get("tipo", "") in ["pesante", "taglio"] or a.get("attacco", "") == "mischia"
			if (mischia and mo["cella"] == inv["cella"]) or (not mischia and dist.has(mo["cella"])):
				r.append({"id": "a:%d:%d" % [mo["id"], inv["oggetti"].find(a)], "testo": "%s con %s" % [mo["nome"], a.get("nome", "le mani nude")], "gruppo": "Attacca"})
	for i in inv["oggetti"].size():
		if azioni_oggetto(inv["oggetti"][i]):
			r.append({"id": "o:%d" % i, "testo": inv["oggetti"][i]["nome"], "gruppo": "Usa una carta"})
	if inv["dati"]["capacita"].begins_with("az_") and not inv["usi_round"].has("capacita"):
		r.append({"id": "c", "testo": inv["dati"]["testo"], "gruppo": "Capacità"})
	if incendi.has(inv["cella"]):
		r.append({"id": "f", "testo": "Spegni l'incendio", "gruppo": "Altro"})
	r.append({"id": "fine", "testo": "Fine turno", "gruppo": "Altro"})
	return r

func _nome_nodo(g: String, n: Dictionary) -> String:
	var nome := g.get_slice("/", g.get_slice_count("/") - 1)
	var tipo := nome.get_slice(" ", 0).to_upper()
	var resto := nome.substr(tipo.length()).strip_edges()
	var t: String = {"SEARCH": "Cerca", "EXPLORE": "Esplora", "INTERACT": "Interagisci", "PERSON": "Parla con",
		"SIGHT": "Guarda", "REVEAL": "Guarda", "DOOR": "Porta", "REDIRECT": "Esplora"}.get(tipo, "Usa")
	var s := str(n["sprite"]).to_lower()
	if s.find("search") >= 0:
		t = "Cerca"
	elif s.find("explore") >= 0:
		t = "Esplora"
	elif s.find("sight") >= 0:
		t = "Guarda"
	elif s.find("person") >= 0:
		t = "Parla con"
	if t == "Parla con" and resto != "":
		return "%s %s" % [t, resto]
	# nomi italiani: la stanza e il lato in cui si trova il segnalino
	var c = cella_di(n["x"], n["y"])
	if not celle.has(c):
		# segnalino su una porta verso una stanza non ancora esplorata: si nomina la stanza da cui ci si arriva
		var best = c
		var bd = 99.0
		for cc in celle:
			var dd = centro(cc).distance_to(Vector2(n["x"], n["y"]))
			if dd < bd:
				bd = dd
				best = cc
		c = best
	var d = Vector2(n["x"], n["y"]) - centro(c)
	var lato = ""
	if d.length() > 0.28:
		if abs(d.x) > abs(d.y):
			lato = "lato est" if d.x > 0 else "lato ovest"
		else:
			lato = "lato nord" if d.y > 0 else "lato sud"
	var stanza = nome_stanza(c)
	if stanza == "":
		stanza = "stanza inesplorata"
	return "%s: %s%s" % [t, stanza, (" (" + lato + ")") if lato != "" else ""]

## Esegue un'azione scelta da elenco (telefono)
func esegui_azione(inv: Dictionary, id: String) -> void:
	var p := id.split(":", true, 1)
	match p[0]:
		"m":
			var xy := p[1].split(",")
			await muovi(inv, Vector2i(int(xy[0]), int(xy[1])))
		"n":
			await usa_nodo(inv, p[1])
		"a":
			var q := p[1].split(":")
			for mo in mostri:
				if mo["id"] == int(q[0]):
					var k := int(q[1])
					await attacca(inv, mo, inv["oggetti"][k] if k >= 0 and k < inv["oggetti"].size() else {})
					break
		"o":
			var k2 := int(p[1])
			if k2 < inv["oggetti"].size():
				await usa_oggetto(inv, inv["oggetti"][k2])
		"c":
			usa_capacita(inv, inv)
		"f":
			await spegni_incendio(inv)
		"fine":
			fine_turno(inv)


# ------------------------------------------------------------------ carte danno e orrore a faccia in su

var mazzi_ferite: Dictionary = {}   # "danno"/"orrore" -> indici ancora da pescare

func ha_ferita(inv: Dictionary, eff: String) -> bool:
	for f in inv.get("ferite", []):
		if f["eff"] == eff:
			return true
	return false

func _pesca_ferita(inv: Dictionary, tipo: String, profondita = 0) -> void:
	var carte: Array = Dati.ferite.get(tipo, [])
	if carte.is_empty():
		return
	if mazzi_ferite.get(tipo, []).is_empty():
		var l = []
		for i in carte.size():
			var in_gioco = false
			for x in investigatori:
				for f in x.get("ferite", []):
					if f["mazzo"] == tipo and f["i"] == i:
						in_gioco = true
			if not in_gioco:
				l.append(i)
		for i in range(l.size() - 1, 0, -1):
			var j = rng.randi() % (i + 1)
			var t = l[i]
			l[i] = l[j]
			l[j] = t
		mazzi_ferite[tipo] = l
	var idx: int = mazzi_ferite[tipo].pop_back()
	var c: Dictionary = carte[idx].duplicate()
	c["mazzo"] = tipo
	c["i"] = idx
	scrivi("%s pesca %s: %s." % [inv["nome"], "un danno" if tipo == "danno" else "un orrore", c["nome"]])
	ferita.emit(inv, c)
	var chiave_su = "danni_su" if tipo == "danno" else "orrori_su"
	if c["tipo"] == "su":
		inv["ferite"].append(c)
		return
	# risolvi immediatamente
	var e: String = c["eff"]
	if e.begins_with("cond:"):
		diventa(inv, e.substr(5))
	elif e.begins_with("cade:"):
		for k in int(e.substr(5)):
			if inv["oggetti"].size() > 0:
				var caduto = inv["oggetti"].pop_at(rng.randi() % inv["oggetti"].size())
				scrivi(inv["nome"] + " lascia cadere " + str(caduto.get("nome", "un oggetto")) + ".")
	elif e.begins_with("indizio:"):
		var n = int(e.substr(8))
		if n > 0:
			guadagna_indizi(inv, n)
		else:
			inv["indizi"] = max(0, inv["indizi"] + n)
	elif e == "potenziamento":
		var pot: Dictionary = inv.get("potenziamenti", {})
		if not pot.is_empty():
			pot.erase(pot.keys()[0])
	elif e == "oscurita":
		oscurita[inv["cella"]] = true
	elif e == "orrore_giu":
		subisci(inv, 0, 1, false)
	elif e == "danno_giu":
		subisci(inv, 1, 0, false)
	elif e == "orrore_incantesimi":
		var n2 = 0
		for o in inv["oggetti"]:
			if o.get("tipo", "") == "incantesimo":
				n2 += 1
		if n2 > 0:
			subisci(inv, 0, n2, false)
	elif e == "su_orrore" and profondita < 3:
		gira_su(inv, "orrore", 1, profondita + 1)
	elif e == "su_danno" and profondita < 3:
		gira_su(inv, "danno", 1, profondita + 1)
	if c["poi"] == "scarta":
		# la carta si scarta: quel danno (o orrore) se ne va
		inv["danni" if tipo == "danno" else "orrori"] = max(0, inv["danni" if tipo == "danno" else "orrori"] - 1)
		inv[chiave_su] = max(0, inv[chiave_su] - 1)
	else:
		inv[chiave_su] = max(0, inv[chiave_su] - 1)   # resta come danno a faccia in giù

## Gira a faccia in su danni (o orrori) già a faccia in giù: si pescano le carte
func gira_su(inv: Dictionary, tipo: String, n: int, profondita = 0) -> void:
	var tot = "danni" if tipo == "danno" else "orrori"
	var su = "danni_su" if tipo == "danno" else "orrori_su"
	for k in n:
		if inv[tot] - inv[su] <= 0:
			return
		inv[su] += 1
		_pesca_ferita(inv, tipo, profondita)
	aggiorna.emit()

func _ferite_fine_turno(inv: Dictionary) -> void:
	if inv["eliminato"]:
		return
	for f in inv["ferite"].duplicate():
		match f["eff"]:
			"fine_gittata":
				for x in investigatori:
					if x != inv and not x["eliminato"] and distanze(inv["cella"], 3).has(x["cella"]):
						scrivi(inv["nome"] + ": " + f["nome"] + ".")
						gira_su(inv, "orrore", 1)
						break
			"fine_ruba":
				for x in investigatori:
					if x != inv and not x["eliminato"] and x["cella"] == inv["cella"] and x["oggetti"].size() > 0:
						var o = x["oggetti"].pop_at(rng.randi() % x["oggetti"].size())
						inv["oggetti"].append(o)
						scrivi("%s prende %s a %s (Cleptomania)." % [inv["nome"], o.get("nome", "un oggetto"), x["nome"]])
						break
			"fine_oscurita":
				if oscurita.has(inv["cella"]):
					subisci(inv, 0, 1, false)
			"fine_vicino":
				var ini = Vector2i(int(inv["inizio"][0]), int(inv["inizio"][1]))
				if distanze(ini, 2).has(inv["cella"]):
					scrivi(inv["nome"] + ": " + f["nome"] + ".")
					subisci(inv, 0, 1, false)
			"fine_perso":
				if inv["condizioni"].has("Perso nel Tempo e nello Spazio"):
					gira_su(inv, "orrore", 1)
			"fermo":
				if not inv["mosso"]:
					inv["ferite"].erase(f)
					inv["danni_su"] = max(0, inv["danni_su"] - 1)
					scrivi(inv["nome"] + ": il dolore passa (" + f["nome"] + ").")
	if ha_ferita(inv, "tre_oggetti") and inv["oggetti"].size() >= 3:
		while inv["oggetti"].size() > 2:
			var o2 = inv["oggetti"].pop_back()
			scrivi(inv["nome"] + " lascia cadere " + str(o2.get("nome", "un oggetto")) + " (Braccio Rotto).")
