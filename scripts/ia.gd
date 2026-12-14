class_name IA
extends RefCounted
## Compagni investigatori guidati dall'IA. Strategia (dai consigli dei giocatori esperti di Le Case della Follia):
## - esplorare presto: le stanze nuove portano indizi, oggetti e fanno avanzare la storia prima che la minaccia salga;
## - non dividersi troppo: restare entro gittata (3 caselle) per aiutarsi con capacità e scambi;
## - cercare e interagire subito quando si è già nella casella giusta (nessun movimento sprecato);
## - affrontare i mostri con l'arma migliore, concentrare gli attacchi sullo stesso mostro, allontanare i feriti;
## - tenere 1-2 indizi per le prove decisive e i rompicapo, spenderli quando servono per superare la soglia;
## - curarsi e usare la concentrazione prima delle prove difficili.

var m: Motore
var usati: Dictionary = {}

var sterili: Dictionary = {}  # nodo -> situazione in cui usarlo non ha cambiato nulla
var _round_usi = -1

func _init(motore: Motore) -> void:
	m = motore

## La situazione della storia: segnali, contatori, tessere e segnalini visibili, obiettivo, oggetti.
## Un segnalino che, usato, non ha cambiato nulla non si ritenta finché la situazione non cambia
## (o passano due round: le prove fallite si possono ritentare).
func _stato() -> String:
	var c = {}
	for k in m.cont:
		if not k in ["Round", "Threat", "TotalThreat", "MonsterCount"]:
			c[k] = m.cont[k]
	var vis = []
	for g in m.nodi:
		if m.nodo_visibile(m.nodi[g]):
			vis.append(g)
	for g in m.tessere:
		if m.tessere[g]["visibile"]:
			vis.append(g)
	var ogg = []
	for x in m.investigatori:
		for o in x["oggetti"]:
			ogg.append(str(o.get("nome", "")))
		ogg.append(str(x["indizi"]))
	return str([m.flag, c, vis, m.obiettivo.hash(), ogg]).sha1_text()

func _chiave_sterile() -> String:
	return _stato() + "|" + str(m.round_n / 2)

func _usi(g: String) -> int:
	if _round_usi != m.round_n:
		_round_usi = m.round_n
		usati.clear()
	if sterili.get(g, "") == _chiave_sterile():
		return 99
	return usati.get(g, 0)

func _segna(g: String) -> void:
	_usi(g)
	usati[g] = usati.get(g, 0) + 1

func _usa(inv: Dictionary, g: String) -> void:
	var prima = _stato()
	_segna(g)
	if OS.has_environment("DEBUG_IA"):
		print("IA r%d %s usa %s (%d)" % [m.round_n, inv["nome"], g.get_file(), usati[g]])
	await m.usa_nodo(inv, g)
	if _stato() == prima:
		sterili[g] = _chiave_sterile()

func turno(inv: Dictionary) -> void:
	var giri = 0
	while m.puo_agire(inv) and giri < 6 and not m.finita:
		giri += 1
		var prima: int = inv["azioni"]
		await _una_azione(inv)
		if inv["azioni"] == prima:
			break
	# i segnalini vista non costano azioni: si risolvono comunque
	for g in _nodi_vista(inv):
		await m.usa_nodo(inv, g)
	m.fine_turno(inv)

func _nodi_vista(inv: Dictionary) -> Array:
	var r = []
	for g in m.nodi:
		var n: Dictionary = m.nodi[g]
		if m.nodo_visibile(n) and n["clic"] and _vista(g, n) and m.vicino_al_nodo(inv, g) and _usi(g) < 1:
			_segna(g)
			r.append(g)
	return r

func _vista(g: String, n: Dictionary) -> bool:
	var nome = g.get_slice("/", g.get_slice_count("/") - 1)
	return str(n["sprite"]).to_lower().find("sight") >= 0 or nome.begins_with("SIGHT") or nome.begins_with("REVEAL")

func _una_azione(inv: Dictionary) -> void:
	# 1. curarsi se gravemente ferito
	var sal: int = inv["dati"]["salute"]
	if inv["danni"] >= sal - 2 or inv["orrori"] >= inv["dati"]["sanita"] - 2:
		for ob in inv["oggetti"]:
			if m.azioni_oggetto(ob) and str(ob.get("effetti", [])).find("cura") >= 0:
				await m.usa_oggetto(inv, ob)
				return
	# 2. mostri: attaccare quello nella casella o entro gittata con un'arma da fuoco
	var bersaglio = _mostro_bersaglio(inv)
	if not bersaglio.is_empty():
		var arma = _arma_migliore(inv, bersaglio)
		if bersaglio["cella"] == inv["cella"] or (not arma.is_empty() and (arma.get("tipo") == "fuoco" or arma.get("attacco") == "distanza")):
			await m.attacca(inv, bersaglio, arma)
			return
	# 3. segnalino nella casella
	var g = _nodo_utile(inv, true)
	if g != "":
		await _usa(inv, g)
		return
	# 4. capacità d'azione
	if not inv["usi_round"].has("capacita") and inv["dati"]["capacita"].begins_with("az_"):
		var b = _compagno_bisognoso(inv)
		if not b.is_empty() or inv["dati"]["capacita"] in ["az_esterno_indizi", "az_senza_indizi"]:
			if inv["dati"]["capacita"] != "az_esterno_indizi" or m.esterna(inv["cella"]):
				if inv["dati"]["capacita"] != "az_senza_indizi" or inv["indizi"] == 0:
					var prima: int = inv["azioni"]
					m.usa_capacita(inv, b if not b.is_empty() else inv)
					if inv["azioni"] < prima:
						return
	# 5. muoversi verso il segnalino utile più vicino (o verso un mostro da affrontare)
	var dest = _destinazione(inv)
	if dest != null:
		var poss = m.celle_movimento(inv)
		if poss.is_empty():
			return
		var dist = m.distanze(dest)
		var meglio = null
		var dm = 9999
		for c in poss:
			var d: int = dist.get(c, 9999)
			if d < dm:
				dm = d
				meglio = c
		if meglio != null and dm < dist.get(inv["cella"], 9999):
			await m.muovi(inv, meglio)
			return
	# niente da fare: fine del turno
	if OS.has_environment("DEBUG_IA"):
		var vis = []
		for g2 in m.nodi:
			var n2 = m.nodi[g2]
			if m.nodo_visibile(n2) and n2["clic"]:
				vis.append("%s u%d c%s d%.2f" % [g2.get_slice("/", g2.get_slice_count("/") - 1), usati.get(g2, 0), str(m.cella_di(n2["x"], n2["y"])), m.centro(inv["cella"]).distance_to(Vector2(n2["x"], n2["y"]))])
		print("IA ferma: ", inv["nome"], " cella ", inv["cella"], " celle ", m.celle.keys(), " nodi ", vis)
	inv["azioni"] = 0

func _mostro_bersaglio(inv: Dictionary) -> Dictionary:
	var dist = m.distanze(inv["cella"], 3)
	var best: Dictionary = {}
	var bv = 999
	for mo in m.mostri:
		if dist.has(mo["cella"]):
			var rimasti: int = mo["salute"] - mo["danni"]
			var v: int = dist[mo["cella"]] * 3 + rimasti
			if v < bv:
				bv = v
				best = mo
	return best

func _arma_migliore(inv: Dictionary, mo: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var bv = 0
	var stessa: bool = mo["cella"] == inv["cella"]
	for ob in inv["oggetti"]:
		var t: String = ob.get("tipo", "")
		var ok = false
		if t in ["pesante", "taglio"] and stessa:
			ok = true
		elif t == "fuoco":
			ok = not (ob.get("effetti", []).has("min_distanza:1") and stessa)
		elif t == "incantesimo" and ob.get("attacco", "") != "":
			ok = stessa or ob["attacco"] == "distanza"
		if ok and int(ob.get("danno", 0)) + 1 > bv:
			bv = int(ob.get("danno", 0)) + 1
			best = ob
	return best

func _compagno_bisognoso(inv: Dictionary) -> Dictionary:
	var dist = m.distanze(inv["cella"], 3)
	var best: Dictionary = {}
	var bv = 0
	for x in m.investigatori:
		if x["eliminato"] or not dist.has(x["cella"]):
			continue
		var v: int = x["danni"] + x["orrori"]
		if inv["dati"]["capacita"] in ["az_concentra_altro", "az_azione_altro", "az_indizio_altro"] and x == inv:
			continue
		if v >= bv:
			bv = v
			best = x
	return best

func _priorita_nodo(g: String, n: Dictionary) -> int:
	var nome = g.get_slice("/", g.get_slice_count("/") - 1).to_upper()
	var s = str(n["sprite"]).to_lower()
	if nome.begins_with("EXPLORE") or s.find("explore") >= 0:
		return 3
	if nome.begins_with("SEARCH") or s.find("search") >= 0:
		return 3
	if nome.begins_with("PERSON") or s.find("person") >= 0:
		return 4
	if nome.begins_with("INTERACT") or s.find("interact") >= 0:
		return 3
	return 1

func _nodo_utile(inv: Dictionary, solo_qui: bool) -> String:
	var best = ""
	var bv = -1
	for g in m.nodi:
		var n: Dictionary = m.nodi[g]
		if not m.nodo_visibile(n) or not n["clic"] or _vista(g, n):
			continue
		if _usi(g) >= 2:
			continue
		if solo_qui and not m.vicino_al_nodo(inv, g):
			continue
		var p = _priorita_nodo(g, n) * 10 - _usi(g) * 15
		if p > bv:
			bv = p
			best = g
	return best

func _destinazione(inv: Dictionary):
	var dist = m.distanze(inv["cella"])
	var best = null
	var bv = -99999
	for g in m.nodi:
		var n: Dictionary = m.nodi[g]
		if not m.nodo_visibile(n) or not n["clic"] or _usi(g) >= 2:
			continue
		var c: Vector2i = m.cella_di(n["x"], n["y"])
		var cand = [c] + m.vicini(c)
		for cc in cand:
			if not dist.has(cc):
				continue
			if m.centro(cc).distance_to(Vector2(n["x"], n["y"])) > 0.95:
				continue
			var v = _priorita_nodo(g, n) * 10 - dist[cc] * 4 - _usi(g) * 15
			if _vista(g, n):
				v += 8
			# restare vicini ai compagni
			for x in m.investigatori:
				if x != inv and not x["eliminato"] and m.distanze(x["cella"], 4).has(cc):
					v += 2
			if v > bv:
				bv = v
				best = cc
	# se c'è un mostro e abbiamo un'arma, avvicinarsi
	if m.mostri.size() > 0:
		for mo in m.mostri:
			if dist.has(mo["cella"]) and not _arma_migliore(inv, {"cella": inv["cella"]}).is_empty():
				var v2: int = 25 - dist[mo["cella"]] * 4
				if v2 > bv:
					bv = v2
					best = mo["cella"]
	return best

## Scelte nei messaggi dell'app: si accetta la proposta (esplorare, cercare, parlare), non si annulla
func scegli(testo: String, pulsanti: Array, opz: Dictionary) -> int:
	var annulla = int(opz.get("annulla", -1))
	var cand = []
	for i in pulsanti.size():
		if i != annulla:
			cand.append(i)
	if cand.is_empty():
		return 0
	# varia le scelte per non bloccarsi su un'opzione ripetuta
	var k = str(opz.get("fonte", "")) + "|" + testo.substr(0, 30)
	var n: int = usati.get(k, 0)
	usati[k] = n + 1
	return cand[n % cand.size()]
