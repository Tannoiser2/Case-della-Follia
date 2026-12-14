extends Node
## Dati del gioco: catalogo degli scenari, testi dell'app in italiano, investigatori, mostri e carte.

var catalogo: Array = []
var modelli: Dictionary = {}
var bordi: Dictionary = {}
var mostri_scena: Dictionary = {}
var ferite: Dictionary = {}   # carte danno e orrore (effetti a faccia in su)  # scenario -> {oggetto mostro della scena: modello}   # tessera -> muri sui bordi (dove non c'è una porta), ricavati dalla grafica
var investigatori: Array = []
var mostri: Dictionary = {}          # statistiche per nome italiano
var mostro_da_modello: Dictionary = {}  # MONSTER_X -> nome italiano
var carte_tts: Array = []
var generale: Dictionary = {}
var pacchetto: Dictionary = {}       # testi dello scenario in corso
var font_titoli: Font
var font_testo: Font
var font_corsivo: Font

const ICONE = {
	"\uf200": "forza", "\uf201": "agilita", "\uf202": "osservazione", "\uf203": "sapienza",
	"\uf204": "influenza", "\uf205": "volonta", "\uf206": "successo", "\uf207": "lente", "\uf208": "azione",
}
const NOMI_ABILITA = {
	"forza": "Forza", "agilita": "Agilità", "osservazione": "Osservazione", "sapienza": "Sapienza",
	"influenza": "Influenza", "volonta": "Volontà",
}

func _ready() -> void:
	catalogo = _json("res://data/catalogo.json")
	modelli = _json("res://data/modelli.json")
	var b = _json("res://data/bordi.json")
	bordi = b if b is Dictionary else {}
	var ms = _json("res://data/mostri_scena.json")
	mostri_scena = ms if ms is Dictionary else {}
	var fe = _json("res://data/ferite.json")
	ferite = fe if fe is Dictionary else {}
	investigatori = _json("res://data/investigatori.json")
	mostri = _json("res://data/mostri.json")
	carte_tts = _json("res://data/carte_tts.json")
	for nome in mostri:
		for m in mostri[nome].get("modelli", []):
			mostro_da_modello[m] = nome
	generale = json_gz("res://data/testi/generale.json.gz")
	font_titoli = load("res://assets/font/IMFeENsc28P.ttf")
	font_testo = load("res://assets/font/EBGaramond.ttf")
	font_corsivo = load("res://assets/font/EBGaramond-Italic.ttf")

func _json(p: String):
	var f = FileAccess.open(p, FileAccess.READ)
	if f == null:
		push_error("manca " + p)
		return {}
	return JSON.parse_string(f.get_as_text())

func json_gz(p: String):
	var f = FileAccess.open(p, FileAccess.READ)
	if f == null:
		push_error("manca " + p)
		return {}
	var b = f.get_buffer(f.get_length())
	var t = b.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	return JSON.parse_string(t)

func carica_pacchetto(nome: String) -> void:
	pacchetto = {}
	if nome != "" and ResourceLoader.exists("res://data/testi/" + nome + ".json.gz") or FileAccess.file_exists("res://data/testi/" + nome + ".json.gz"):
		pacchetto = json_gz("res://data/testi/" + nome + ".json.gz")

func c(k: String) -> String:
	## testo grezzo di una chiave (scenario, poi generale); stringa vuota se manca
	if k == "":
		return ""
	if pacchetto.has(k):
		return str(pacchetto[k])
	if generale.has(k):
		return str(generale[k])
	return ""

func ha(k: String) -> bool:
	return pacchetto.has(k) or generale.has(k)

func pulisci(s: String) -> String:
	## toglie i marchi delle espansioni e sistema gli a capo
	var o = ""
	for ch in s:
		var u = ch.unicode_at(0)
		if u >= 0xF209 and u <= 0xF20F or u == 0xF480 or u == 0xF481:
			continue
		o += ch
	o = o.replace("\\n", "\n").replace("\u02d7", "-").replace("  ", " ").replace(" ,", ",").replace(" .", ".")
	return o.strip_edges()

func bb(s: String, dim = 26) -> String:
	## testo per RichTextLabel: icone disegnate al posto dei simboli del font dell'app
	s = pulisci(s)
	for g in ICONE:
		s = s.replace(g, "[img=%d]res://assets/icone/%s.png[/img]" % [dim, ICONE[g]])
	return s

func piano(s: String) -> String:
	## testo senza icone (per diario e IA): i simboli diventano parole
	s = pulisci(s)
	for g in ICONE:
		var n: String = ICONE[g]
		s = s.replace(g, NOMI_ABILITA.get(n, {"successo": "successo", "lente": "indizio", "azione": "azione"}.get(n, n)))
	var re = RegEx.new()
	re.compile("\\[/?[a-z]+[^\\]]*\\]")
	return re.sub(s, "", true)

func nome_mostro(modello: String) -> String:
	var m: Dictionary = modelli.get("mostri", {}).get(modello, {})
	var k: String = m.get("nome", modello)
	var t = c(k)
	return pulisci(t) if t != "" else modello.replace("MONSTER_", "").capitalize()

func nome_oggetto(modello: String) -> String:
	var m: Dictionary = modelli.get("oggetti", {}).get(modello, {})
	var t = c(m.get("nome", modello))
	return pulisci(t) if t != "" else modello.capitalize()

func nome_tessera(modello: String) -> String:
	var m: Dictionary = modelli.get("tessere", {}).get(modello, {})
	var t = c(m.get("nome", modello))
	return pulisci(t) if t != "" else modello

func statistiche_mostro(modello: String) -> Dictionary:
	## consapevolezza, orrore, forza e tratto dalle tessere mostro; per i mostri unici si usa il modello base
	if mostro_da_modello.has(modello):
		return mostri[mostro_da_modello[modello]]
	var base = _base_unico(modello)
	if base != "" and mostro_da_modello.has(base):
		return mostri[mostro_da_modello[base]]
	return {"consapevolezza": 3, "orrore": 3, "forza": 3, "tratto": ""}

func _base_unico(modello: String) -> String:
	const BASI = {
		"UNIQUE_MONSTER_ITD_ANCIENT_BASILISK": "MONSTER_ANCIENT_BASILISK", "UNIQUE_MONSTER_INNSMOUTH_MOB": "MONSTER_RIOT",
		"UNIQUE_MONSTER_WLW_FORMLESS_SPAWN": "MONSTER_FORMLESS_SPAWN", "UNIQUE_MONSTER_DR_CULTIST": "MONSTER_CULTIST",
		"UNIQUE_MONSTER_DR_HUNTING_HORROR": "MONSTER_HUNTING_HORROR", "UNIQUE_MONSTER_WRAITH_TD": "MONSTER_WRAITH",
		"UNIQUE_MONSTER_ZOMBIE_HORDE": "MONSTER_ZOMBIE", "UNIQUE_MONSTER_WLW_DARK_YOUNG": "MONSTER_DARK_YOUNG",
		"UNIQUE_MONSTER_WLW_STAR_SPAWN": "MONSTER_STAR_SPAWN", "UNIQUE_MONSTER_WLW_SHOGGOTH": "MONSTER_SHOGGOTH",
		"UNIQUE_MONSTER_OBANNION_GANG": "MONSTER_HIRED_GUN", "UNIQUE_MONSTER_SHELDON_GANG": "MONSTER_HIRED_GUN",
		"UNIQUE_MONSTER_THRALLSUO": "MONSTER_THRALL", "UNIQUE_MONSTER_MOTSM_MURDERER": "MONSTER_MANIAC",
		"UNIQUE_MONSTER_CHILD_OF_DAGON": "MONSTER_CHILD_OF_DAGON",
	}
	if BASI.has(modello):
		return BASI[modello]
	var t = modello.replace("UNIQUE_", "")
	if mostro_da_modello.has(t):
		return t
	# personaggi umani unici: cultista
	return "MONSTER_CULTIST"

func tipo_mostro(modello: String) -> String:
	var m: Dictionary = modelli.get("mostri", {}).get(modello, {})
	var t: String = m.get("tipo", "")
	if t == "":
		var b = _base_unico(modello)
		t = modelli.get("mostri", {}).get(b, {}).get("tipo", "Humanoid")
	return t if t != "" else "Humanoid"

func chiave_testi_mostro(modello: String) -> String:
	## prefisso delle chiavi MOVE/ATTACK/EVADE/HORROR: per i mostri unici prima il loro, poi quello base
	var k: String = modello.replace("UNIQUE_", "")
	if ha(k + "_ATTACK_01") or ha(modello + "_ATTACK_01"):
		return modello if ha(modello + "_ATTACK_01") else k
	return _base_unico(modello)

var _cache_img: Dictionary = {}

## Le immagini restano in memoria: se una texture viene liberata subito dopo il disegno, nel browser resta un quadrato bianco
func immagine(percorso: String) -> Texture2D:
	if _cache_img.has(percorso):
		return _cache_img[percorso]
	if percorso == "" or not ResourceLoader.exists(percorso):
		return null
	var t = load(percorso)
	_cache_img[percorso] = t
	return t

## Sagoma in piedi (foto della miniatura dal modulo TTS) per investigatori e mostri, se c'è
func figura(nome: String) -> Texture2D:
	var re = RegEx.new()
	re.compile("[^a-z0-9]+")
	var s = re.sub(nome.to_lower(), "_", true).strip_edges().trim_prefix("_").trim_suffix("_")
	var p = "res://assets/figure/" + s + ".webp"
	return immagine(p) if ResourceLoader.exists(p) else null

func figura_mostro(modello: String) -> Texture2D:
	var nome: String = mostro_da_modello.get(modello, mostro_da_modello.get(_base_unico(modello), ""))
	return figura(nome) if nome != "" else null

func immagine_mostro(modello: String) -> Texture2D:
	var nome: String = mostro_da_modello.get(modello, mostro_da_modello.get(_base_unico(modello), ""))
	for c2 in carte_tts:
		if c2["gruppo"] == "Mostri" and c2["tipo"] == "Custom_Tile" and str(c2["nome"]).to_lower().replace("_", " ") == nome.to_lower():
			var g = "res://assets/gettoni/" + c2["file"]
			return immagine(g) if ResourceLoader.exists(g) else immagine("res://assets/tts/" + c2["file"])
	var img: String = modelli.get("mostri", {}).get(modello, {}).get("img", "")
	return immagine("res://assets/mostri/" + img.to_lower() + ".webp")
