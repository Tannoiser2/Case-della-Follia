extends Node3D
## Foto di tutte le miniature 3D in griglia (per controllo)
func _ready() -> void:
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.25, 0.22, 0.2)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.78, 0.68)
	e.ambient_light_energy = 0.55
	env.environment = e
	add_child(env)
	var sole = DirectionalLight3D.new()
	sole.light_energy = 0.55
	sole.rotation_degrees = Vector3(-50, 20, 0)
	add_child(sole)
	var t = load("res://scripts/tavolo3d.gd").new()
	var fs = []
	for f in (OS.get_environment("SOLO").split(",") if OS.has_environment("SOLO") else DirAccess.get_files_at("res://assets/miniature")):
		if f.ends_with(".glb"):
			fs.append(f.get_basename())
	fs.sort()
	var i = 0
	for f in fs:
		var n = t._miniatura(f, 1.0, 0.8)
		if n:
			n.position = Vector3((i % 10) * 1.0, 0, (i / 10) * 1.3)
			add_child(n)
			var l = Label3D.new()
			l.text = f.substr(0, 14)
			l.font_size = 40
			l.pixel_size = 0.004
			l.position = n.position + Vector3(0, 0.02, 0.45)
			l.rotation_degrees.x = -60
			add_child(l)
		i += 1
	var cam = Camera3D.new()
	add_child(cam)
	cam.position = Vector3(4.5, 5.5, 9.5)
	cam.look_at(Vector3(4.5, 0.3, 3.2))
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png("res://build/minis.png")
	get_tree().quit()
