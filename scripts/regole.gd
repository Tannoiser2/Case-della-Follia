class_name Regole
extends RefCounted
## Regole generali: dadi, prove e lettura dei testi dell'app (prove, danni, orrori, condizioni).

const ABILITA = ["forza", "agilita", "osservazione", "sapienza", "influenza", "volonta"]
const GLIFI = {
	"": "forza", "": "agilita", "": "osservazione",
	"": "sapienza", "": "influenza", "": "volonta",
}
const CONDIZIONI = {
	"stordit": "Stordito", "immobilizzat": "Immobilizzato", "frastornat": "Frastornato",
	"avvelenat": "Avvelenato", "concentrat": "Concentrato", "ferit": "Ferito", "tes": "Teso",
	"impavid": "Impavido", "virtuos": "Virtuoso", "ipnotizzat": "Ipnotizzato",
	"perso nel tempo e nello spazio": "Perso nel Tempo e nello Spazio",
}

## Un dado: 3 facce successo, 2 lente (indizio), 3 vuote
static func tira_dado(rng: RandomNumberGenerator) -> String:
	var f = rng.randi_range(1, 8)
	if f <= 3:
		return "S"
	if f <= 5:
		return "L"
	return "V"

static func tira(n: int, rng: RandomNumberGenerator) -> Array:
	var r = []
	for i in max(n, 0):
		r.append(tira_dado(rng))
	return r

static func successi(dadi: Array) -> int:
	return dadi.count("S")

## Cerca la prova in un testo dell'app.
## Ritorna {} se non c'è; altrimenti {abilita, soglia, mod, tipo}: "soglia" (: N), "nega" (danni ridotti), "risultato"
static func trova_prova(t: String) -> Dictionary:
	var re = RegEx.new()
	re.compile("\\(([+-]\\d+)?\\s*([\\x{f200}-\\x{f205}])\\s*([+-]\\d+)?\\s*:\\s*(\\d+)\\)")
	var m = re.search(t)
	if m:
		var mod = 0
		if m.get_string(1) != "":
			mod = int(m.get_string(1))
		if m.get_string(3) != "":
			mod = int(m.get_string(3))
		return {"abilita": GLIFI[m.get_string(2)], "soglia": int(m.get_string(4)), "mod": mod, "tipo": "soglia", "pos": m.get_start()}
	re.compile("\\(([+-]\\d+)?\\s*([\\x{f200}-\\x{f205}])\\s*([+-]\\d+)?\\s*nega\\)")
	m = re.search(t)
	if m:
		var mod2 = 0
		if m.get_string(1) != "":
			mod2 = int(m.get_string(1))
		if m.get_string(3) != "":
			mod2 = int(m.get_string(3))
		return {"abilita": GLIFI[m.get_string(2)], "soglia": 0, "mod": mod2, "tipo": "nega", "pos": m.get_start()}
	re.compile("\\(([+-]\\d+)?\\s*([\\x{f200}-\\x{f205}])\\s*([+-]\\d+)?\\)")
	m = re.search(t)
	if m:
		var mod3 = 0
		if m.get_string(1) != "":
			mod3 = int(m.get_string(1))
		if m.get_string(3) != "":
			mod3 = int(m.get_string(3))
		return {"abilita": GLIFI[m.get_string(2)], "soglia": 0, "mod": mod3, "tipo": "risultato", "pos": m.get_start()}
	return {}

## Divide un testo in parte "successo" e "fallimento" (se presenti)
static func esiti(t: String) -> Dictionary:
	var s = ""
	var f = ""
	var i = t.find("Se hai successo")
	var j = t.find("Se fallisci")
	if i >= 0 and j > i:
		s = t.substr(i, j - i)
		f = t.substr(j)
	elif j >= 0:
		f = t.substr(j)
	elif i >= 0:
		s = t.substr(i)
	var poi = ""
	var k = t.find("\n\nPoi")
	if k < 0:
		k = t.find("\\n\\nPoi")
	if k >= 0:
		poi = t.substr(k)
		if f.find(poi) >= 0:
			f = f.replace(poi, "")
	return {"successo": s, "fallimento": f, "poi": poi}

static func _num(s: String) -> int:
	const PAROLE = {"un": 1, "uno": 1, "una": 1, "due": 2, "tre": 3, "quattro": 4, "cinque": 5}
	if s.is_valid_int():
		return int(s)
	return PAROLE.get(s.to_lower(), 1)

## Effetti per l'investigatore che legge il testo (seconda persona o {0})
static func effetti(t: String) -> Dictionary:
	var e = {"danni": 0, "danni_giu": 0, "orrori": 0, "orrori_giu": 0, "condizioni": [], "indizi": 0,
		"perdi_indizi": 0, "gira_su_danni": 0, "gira_su_orrori": 0, "cura_orrori": 0, "cura_danni": 0,
		"danni_mostro": -1, "danni_mostro_formula": "", "lascia_cadere": false}
	var low = t.to_lower()
	var re = RegEx.new()
	# subisci N danni (a faccia in giù) [e M orrori (a faccia in giù)]
	re.compile("subisc[eio]\\w*\\s+(\\d+|un|uno|una|due|tre)\\s+(dann[oi]|orror[ei])(\\s+a\\s+faccia\\s+in\\s+gi[uù])?(\\s+e\\s+(\\d+|un|uno|una|due|tre)\\s+(dann[oi]|orror[ei])(\\s+a\\s+faccia\\s+in\\s+gi[uù])?)?")
	for m in re.search_all(low):
		if low.substr(max(0, m.get_start() - 14), 14).find("mostro") >= 0:
			continue
		_aggiungi(e, _num(m.get_string(1)), m.get_string(2), m.get_string(3) != "")
		if m.get_string(4) != "":
			_aggiungi(e, _num(m.get_string(5)), m.get_string(6), m.get_string(7) != "")
	re.compile("gira\\s+a\\s+faccia\\s+in\\s+su\\s+(\\d+|un|uno|una|due|tre|tutti\\s+i\\s+tuoi)\\s+(dann|orror)")
	for m in re.search_all(low):
		var n = 9 if m.get_string(1).begins_with("tutti") else _num(m.get_string(1))
		if m.get_string(2) == "dann":
			e["gira_su_danni"] += n
		else:
			e["gira_su_orrori"] += n
	re.compile("(gira\\s+a\\s+faccia\\s+in\\s+gi[uù]|scarta)\\s+(\\d+|un|uno|una|due|tre)\\s+(dann|orror)")
	for m in re.search_all(low):
		if m.get_string(3) == "dann":
			e["cura_danni"] += _num(m.get_string(2))
		else:
			e["cura_orrori"] += _num(m.get_string(2))
	re.compile("ottien[ie]\\s+(\\d+|un|uno|una|due|tre)\\s+indizi?")
	for m in re.search_all(low):
		e["indizi"] += _num(m.get_string(1))
	re.compile("scarta\\s+(\\d+|un|uno|una|due|tre)\\s+indizi?")
	for m in re.search_all(low):
		e["perdi_indizi"] += _num(m.get_string(1))
	re.compile("divent\\w*\\s+([a-zà ]+)")
	for m in re.search_all(low):
		var w = m.get_string(1)
		for k in CONDIZIONI:
			if w.begins_with(k):
				e["condizioni"].append(CONDIZIONI[k])
				break
	if low.find("lascia cadere") >= 0:
		e["lascia_cadere"] = true
	e["sopprimi"] = low.find("sopprimi la tua azione") >= 0 or low.find("sopprimi l") >= 0
	# danni al mostro
	re.compile("(il\\s+)?mostro\\s+subisce\\s+(\\d+)\\s+dann")
	var mm = re.search(low)
	if mm:
		e["danni_mostro"] = int(mm.get_string(2))
	if low.find("pari ai danni dell") >= 0 and low.find("più il risultato") >= 0:
		e["danni_mostro_formula"] = "arma+risultato"
	elif low.find("pari al risultato della tua prova") >= 0:
		e["danni_mostro_formula"] = "risultato"
		re.compile("pari al risultato della tua prova\\s*\\+\\s*(\\d+)")
		var m2 = re.search(low)
		if m2:
			e["danni_mostro_formula"] = "risultato+" + m2.get_string(1)
	elif low.find("pari ai danni dell") >= 0:
		e["danni_mostro_formula"] = "arma"
		re.compile("pari ai danni dell\\S*\\s+\\S+\\s*\\+\\s*(\\d+)")
		var m3 = re.search(low)
		if m3:
			e["danni_mostro_formula"] = "arma+" + m3.get_string(1)
	return e

static func _aggiungi(e: Dictionary, n: int, cosa: String, giu: bool) -> void:
	if cosa.begins_with("dann"):
		e["danni_giu" if giu else "danni"] += n
	else:
		e["orrori_giu" if giu else "orrori"] += n

## Bersaglio dei movimenti dei mostri: "attacca l'investigatore con meno/più X"
static func bersaglio_mostro(t: String) -> Dictionary:
	var low = t.to_lower()
	var r = {"passi": 2, "criterio": "vicino", "attacca": low.find("attacca") >= 0}
	var re = RegEx.new()
	re.compile("si muove\\w*\\s+di\\s+(\\d+)\\s+casell")
	var m = re.search(low)
	if m:
		r["passi"] = int(m.get_string(1))
	elif low.find("non si muove") >= 0 or low.find("rimane") >= 0:
		r["passi"] = 0
	re.compile("investigatore con (più|meno)\\s+([^\\s.,]+)")
	m = re.search(t.to_lower())
	if m:
		var cosa = m.get_string(2)
		for g in GLIFI:
			if cosa.find(g) >= 0:
				cosa = GLIFI[g]
		r["criterio"] = m.get_string(1) + ":" + cosa
	else:
		# il simbolo dell'abilità può comparire subito dopo "meno"
		re.compile("investigatore con (più|meno)\\s*([\\x{f200}-\\x{f205}])")
		m = re.search(t)
		if m:
			r["criterio"] = m.get_string(1) + ":" + GLIFI[m.get_string(2)]
	return r

## Mythos generico: a chi si applica ("Questo evento dei miti ha effetto su ...")
static func bersaglio_mito(t: String) -> Dictionary:
	var low = t.to_lower()
	var r = {"tutti": false, "criterio": "", "luogo": ""}
	if low.find("ogni investigatore") >= 0 or low.find("ha effetto su ogni") >= 0:
		r["tutti"] = true
	var re = RegEx.new()
	re.compile("investigatore con (più|meno)\\s*([\\x{f200}-\\x{f205}]|[a-zà]+)")
	var m = re.search(t.to_lower())
	if m:
		var cosa = m.get_string(2)
		if GLIFI.has(cosa):
			cosa = GLIFI[cosa]
		r["criterio"] = m.get_string(1) + ":" + cosa
	if low.find("casella esterna") >= 0:
		r["luogo"] = "esterna"
	re.compile("in una stanza ([^.]+?)\\.")
	m = re.search(t)
	if m:
		r["luogo"] = m.get_string(1)
	return r
