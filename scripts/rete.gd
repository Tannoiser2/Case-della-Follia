class_name Rete
extends Node
## Ponte tra Godot e la pagina web (web/js/ponte.js): stanza su Firebase per i telefoni e salvataggi.
## Fuori dal browser (editor, test) la stanza non c'è e i salvataggi vanno in un file locale.

signal evento(e: Dictionary)

var web = false
var fr = null
var codice = ""
var url = ""
const FILE_SALV = "user://partita.json"

func _ready() -> void:
	web = OS.has_feature("web")
	if web:
		fr = JavaScriptBridge.get_interface("FR")
		if fr == null:
			web = false

func _process(_d: float) -> void:
	if fr == null:
		return
	var s = fr.preleva()
	if s == null or str(s) == "" or str(s) == "[]":
		return
	var l = JSON.parse_string(str(s))
	if l is Array:
		for e in l:
			if e is Dictionary:
				if e.get("e") == "stanza":
					codice = e.get("codice", "")
					url = e.get("url", "")
				evento.emit(e)

func avvia(riprendi = "") -> void:
	if fr:
		fr.avvia(riprendi)

func stato(d: Dictionary) -> void:
	if fr and codice != "":
		fr.stato(JSON.stringify(d))

func fase(s: String) -> void:
	if fr and codice != "":
		fr.fase(s)

func salva_partita(d: Dictionary) -> void:
	var j = "" if d.is_empty() else JSON.stringify(d)
	if fr:
		fr.salvaPartita(j)
	else:
		var f = FileAccess.open(FILE_SALV, FileAccess.WRITE)
		if f:
			f.store_string(j)

func cerca_partita() -> void:
	if fr:
		fr.cercaPartita()
	else:
		var j = ""
		if FileAccess.file_exists(FILE_SALV):
			j = FileAccess.get_file_as_string(FILE_SALV)
		evento.emit.call_deferred({"e": "salvata", "stato": j})

func qr(testo: String) -> Texture2D:
	if fr == null:
		return null
	var bits = str(fr.qr(testo))
	var n = int(sqrt(bits.length()))
	if n <= 0:
		return null
	var img = Image.create(n + 8, n + 8, false, Image.FORMAT_L8)
	img.fill(Color.WHITE)
	for y in n:
		for x in n:
			if bits[y * n + x] == "1":
				img.set_pixel(x + 4, y + 4, Color.BLACK)
	img.resize((n + 8) * 8, (n + 8) * 8, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

func schermo_intero() -> void:
	if fr:
		fr.schermoIntero()
	else:
		var w = get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
