extends Node
## Partite automatiche senza grafica: tutti gli investigatori giocati dall'IA.
## Uso: godot --headless --path . res://tests/sim.tscn -- [scenario=NOME] [partite=N] [round=R] [corto]

class UiAuto:
	extends RefCounted
	var ia
	var m
	var log_msg = 0
	func automatico() -> bool:
		return true
	func messaggio(t: String, pulsanti: Array, opz: Dictionary) -> int:
		log_msg += 1
		return ia.scegli(t, pulsanti, opz)
	func tiro(info: Dictionary) -> Array:
		return m._tiro_automatico(m.investigatori[info["inv"]], info)
	func rompicapo(d: Dictionary) -> Dictionary:
		var p = clampf(0.25 + 0.1 * d["passi"], 0.2, 0.9)
		return {"risolto": m.rng.randf() < p, "indizi_usati": 0}

func _ready() -> void:
	call_deferred("_via")

func _via() -> void:
	var args = {}
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var dati = get_node("/root/Dati")
	var partite = int(args.get("partite", "1"))
	var max_round = int(args.get("round", "12"))
	var elenco = []
	for v in dati.catalogo:
		for var_id in v["varianti"]:
			if args.has("scenario") and var_id.find(args["scenario"].to_upper()) < 0 and v["nome"].to_lower().find(args["scenario"].to_lower()) < 0:
				continue
			elenco.append([v, var_id])
	if args.has("corto"):
		var scelti = []
		var visti = {}
		for e in elenco:
			if not visti.has(e[0]["nome"]):
				visti[e[0]["nome"]] = true
				scelti.append(e)
		elenco = scelti
	var errori = 0
	var risultati = []
	for e in elenco:
		for k in partite:
			var m = Motore.new()
			add_child(m)
			var ia = IA.new(m)
			var ui = UiAuto.new()
			ui.ia = ia
			ui.m = m
			m.ui = ui
			m.velocita = 0.0
			var scelti = []
			for i in 3:
				scelti.append({"dati": dati.investigatori[(k * 3 + i * 7 + e[1].length()) % dati.investigatori.size()], "umano": false})
			var t0 = Time.get_ticks_msec()
			await m.avvia(e[0], e[1], scelti, 1000 + k)
			var visibili = 0
			for g in m.tessere:
				if m.tessere[g]["visibile"]:
					visibili += 1
			var r = 0
			var salvata = false
			while not m.finita and m.round_n <= max_round:
				if args.has("salva") and not salvata and m.round_n == 3:
					# salva, butta via il motore e riprende da JSON (come dopo una chiusura del browser)
					salvata = true
					var testo_salv = JSON.stringify(m.serializza())
					var m2 = Motore.new()
					add_child(m2)
					m2.ui = ui
					m2.velocita = 0.0
					await m2.ripristina(JSON.parse_string(testo_salv))
					m.queue_free()
					m = m2
					ia = IA.new(m)
					ui.ia = ia
					ui.m = m
					print("   ripresa da salvataggio di %d caratteri, round %d, macchine %d" % [testo_salv.length(), m.round_n, m.macchine.size()])
				for inv in m.investigatori:
					if m.finita:
						break
					if not inv["eliminato"]:
						await ia.turno(inv)
				if m.finita:
					break
				await m.fine_fase_investigatori()
				r += 1
			var vis2 = 0
			for g in m.tessere:
				if m.tessere[g]["visibile"]:
					vis2 += 1
			var esito = "VITTORIA" if m.finita and m.vittoria else ("SCONFITTA" if m.finita else "in corso")
			var riga = "%-38s round %2d  %-9s  tessere %d→%d  mostri %d  minaccia %d  msg %d  %.1fs" % [e[1], m.round_n, esito, visibili, vis2, m.mostri.size(), m.minaccia_totale, ui.log_msg, (Time.get_ticks_msec() - t0) / 1000.0]
			print(riga)
			if args.has("diario"):
				print("   OBIETTIVO: ", Dati.piano(m.obiettivo).substr(0, 600))
				print("   MURI: ", m.muri.size(), " celle ", m.celle.size())
				print("   FLAG: ", m.flag)
				print("   CONT: ", m.cont)
				var vis_n = []
				for gn in m.nodi:
					if m.nodo_visibile(m.nodi[gn]) and m.nodi[gn]["clic"]:
						vis_n.append(gn.get_file())
				print("   NODI: ", vis_n)
				for x in m.registro:
					print("   · ", x.substr(0, 160))
			if vis2 == 0 or ui.log_msg < 3:
				errori += 1
				print("   !! partita sospetta")
			risultati.append(esito)
			m.queue_free()
			await get_tree().process_frame
	print("FINE: %d partite, %d vittorie, %d sconfitte, %d sospette" % [risultati.size(), risultati.count("VITTORIA"), risultati.count("SCONFITTA"), errori])
	get_tree().quit(1 if errori > 0 else 0)
