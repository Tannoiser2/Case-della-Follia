extends Node2D
func _draw():
	var t1 = load("res://assets/tts/0377.webp")
	var t2 = load("res://assets/ritratti/circle_investigator_wilson_richards.webp")
	var t3 = Dati.immagine_mostro("MONSTER_DEEP_ONE_HYBRID")
	draw_texture_rect(t1, Rect2(20, 20, 200, 200), false)
	draw_texture_rect(t2, Rect2(240, 20, 200, 200), false)
	if t3:
		draw_texture_rect(t3, Rect2(460, 20, 200, 200), false)
	draw_set_transform(Vector2(200, 400), 0.3, Vector2(0.4, 0.4))
	draw_texture_rect(t1, Rect2(-100, -100, 200, 200), false)
func _process(_d):
	queue_redraw()
