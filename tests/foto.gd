extends Node
## Schermate di controllo dell'interfaccia vera (con Xvfb): menu, scelte, tavolo, messaggi, dadi.
## Uso: xvfb-run -s "-screen 0 1920x1080x24" godot --path . res://tests/foto.tscn -- [dim=1920x1080] [scenario=ESCAPE_FROM_INNSMOUTH_01A]

var main
var cartella := "res://build/foto/"
var pref := ""

func _ready() -> void:
	call_deferred("_via")

func _foto(nome: String) -> void:
	for i in 6:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cartella))
	img.save_png(ProjectSettings.globalize_path(cartella + pref + nome + ".png"))
	print("foto ", pref + nome)

func _clic_finestra(k := 0) -> void:
	for i in 300:
		if main.finestra != null:
			break
		await get_tree().process_frame
	await _foto("msg_%d" % _n)
	_n += 1
	main._risposta = k

var _n := 0

func _via() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("dim"):
		var d: PackedStringArray = args["dim"].split("x")
		get_window().size = Vector2i(int(d[0]), int(d[1]))
		pref = args["dim"] + "_"
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	if args.has("tutorial"):
		main.avvia_tutorial()
		for i in 25:
			await _clic_finestra(0)
		await _foto("tut_tavolo")
		main.regolamento_in_partita()
		await _foto("tut_regole")
		get_tree().quit()
		return
	await _foto("01_menu")
	main.scelta_scenario()
	await get_tree().process_frame
	main._scelto_scenario = Dati.catalogo[7]
	await _foto("02_scenari")
	main.scelta_investigatori()
	await _foto("03_investigatori")
	var scen: String = args.get("scenario", "ESCAPE_FROM_INNSMOUTH_01A")
	var voce = Dati.catalogo[0]
	for v in Dati.catalogo:
		if v["varianti"].has(scen):
			voce = v
	var sc := [
		{"dati": Dati.investigatori[0], "umano": true, "colore": main.COLORI_INV[0]},
		{"dati": Dati.investigatori[5], "umano": false, "colore": main.COLORI_INV[1]},
		{"dati": Dati.investigatori[21], "umano": false, "colore": main.COLORI_INV[2]}]
	main.avvia_partita(voce, scen, sc, 7)
	main.lettura_auto = false
	# risponde ai messaggi della preparazione fotografando i primi
	for i in 14:
		await _clic_finestra(0)
		if main.m != null and main.m.fase == "investigatori" and main.finestra == null and main.m.round_n >= 1 and main.tavolo != null and i > 2:
			var ok := true
			for k in 30:
				await get_tree().process_frame
				if main.finestra != null:
					ok = false
					break
			if ok:
				break
	await _foto("04_tavolo")
	if args.has("rompicapo"):
		main.lettura_auto = true
		for tp in ["lock", "slide", "pipe", "rotate", "tower"]:
			for k in 300:
				if main.finestra == null and not main._in_corso:
					break
				main._risposta = 0
				await get_tree().process_frame
			main.m.ui = null
			main.rompicapo({"tipo": tp, "inv": 0, "passi": 5, "abilita": "osservazione", "difficolta": 6, "difficolta_max": 7, "dim": 0, "indizi": 1, "stato": null})
			for k in 10:
				await get_tree().process_frame
			await _foto("10_" + tp)
			main._chiudi_finestra()
			for k in 5:
				await get_tree().process_frame
		get_tree().quit()
		return
	if args.has("turno"):
		main.lettura_auto = true
		for k in 3000:
			if main.finestra != null:
				main._risposta = 0
			if main.finestra == null and not main._in_corso and main._inv_sel()["umano"] and main.m.puo_agire(main._inv_sel()):
				break
			await get_tree().process_frame
		main._aggiorna()
		await _foto("11_turno")
		main.tavolo.imposta_3d(true)
		main._aggiorna()
		for k in 8:
			await get_tree().process_frame
		await _foto("12_turno_3d")
		var inv = main._inv_sel()
		var mete = main.tavolo.celle_evidenziate.keys()
		var meta = mete[0]
		for c in mete:
			if main.m.centro(c).distance_to(main.m.centro(inv["cella"])) > main.m.centro(meta).distance_to(main.m.centro(inv["cella"])):
				meta = c
		main._esegui(func(): await main.m.muovi(inv, meta))
		for k in 14:
			await get_tree().process_frame
			print("MOTO ", k, " ", main.tavolo._anim.get("i%d" % inv["i"], {}).get("p"), " ", main.tavolo.in_moto())
		await _foto("13_moto_3d")
		for k in 120:
			await get_tree().process_frame
		await _foto("14_arrivo_3d")
		get_tree().quit()
		return
	if args.has("muri"):
		for g in main.m.tessere:
			main.m.tessere[g]["visibile"] = true
		main.m._ricalcola_celle()
		main.tavolo.inquadra_tutto()
		main._aggiorna()
		if main.finestra:
			main.finestra.visible = false
		await _foto("09_muri")
		get_tree().quit()
		return
	main.modo = "muovi"
	main._aggiorna()
	await _foto("05_movimento")
	main.m._genera_mostro(main.m.macchine[0], {"Monster": "MONSTER_DEEP_ONE_HYBRID", "SpawnPoint": ""})
	main._aggiorna()
	await _foto("05a_mostro")
	main.m.subisci(main.m.investigatori[0], 1, 1)
	for k in 20:
		await get_tree().process_frame
	await _foto("05b_ferita")
	main.tavolo.imposta_3d(true)
	main._aggiorna()
	for k in 12:
		if main.finestra == null:
			break
		main._risposta = 0
		for f in 4:
			await get_tree().process_frame
	for k in 5:
		await get_tree().process_frame
	await _foto("07_3d")
	main.tavolo.vista3d.ruota(0.6)
	main.tavolo.vista3d.inclina(-60)
	main.tavolo.vista3d.zoom_a(Vector2.ZERO, 1.3)
	await _foto("08_3d_ruotata")
	var u = main.tavolo.a_unita(main.tavolo.size / 2.0)
	print("centro 3D in unità: ", u)
	main.tavolo.imposta_3d(false)
	main.modo = ""
	# un tiro di dadi di prova
	var inv = main.m.investigatori[0]
	main.m.prova(inv, "osservazione", 0, 2, "Prova di esempio")
	await _clic_finestra(0)
	await get_tree().process_frame
	await _foto("06_dadi")
	# chiude il tiro
	for i in 60:
		await get_tree().process_frame
	get_tree().quit()
