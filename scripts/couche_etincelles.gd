extends Node2D
## Dessine les étincelles en vrais pixels dans la vue persistante (voir main.gd).

var sim: SimFeux


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var pos := sim.p_pos
	var prec := sim.p_prec
	var lueur := sim.p_lueur
	var gros := sim.p_gros
	for i in pos.size():
		var c := lueur[i]
		var p := pos[i]
		var q := prec[i]
		if p.distance_squared_to(q) > 1.5:
			draw_line(q, p, c, -1.0)
		else:
			draw_rect(Rect2(p.floor(), Vector2.ONE), c)
		if gros[i]:
			draw_rect(Rect2(p.floor() - Vector2(0.0, 1.0), Vector2(2.0, 2.0)), c * 0.6)
