extends Node2D
## Fumée : taches en pixel art, éclairées par les éclats (de l'intérieur quand elles les enveloppent).

const AMBIANT := Color(0.035, 0.04, 0.075)
var sim: SimFeux
var taches: Array[Texture2D] = []


func _ready() -> void:
	for k in 4:
		taches.append(_tache(k))


func _tache(graine: int) -> Texture2D:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var bruit := FastNoiseLite.new()
	bruit.frequency = 0.11
	bruit.seed = graine * 17 + 3
	for y in n:
		for x in n:
			var dx := (x + 0.5 - n / 2.0) / (n / 2.0)
			var dy := (y + 0.5 - n / 2.0) / (n / 2.0)
			var r := sqrt(dx * dx + dy * dy) + bruit.get_noise_2d(x, y) * 0.35
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = floor(a * a * 5.0) / 4.0   # paliers francs, façon pixel art
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var lum := sim.lumieres
	for i in sim.f_pos.size():
		var p := sim.f_pos[i]
		var r := sim.f_rayon[i]
		var c := AMBIANT
		for L in lum:
			var dd: float = p.distance_squared_to(L.pos)
			var R: float = L.rayon
			c += L.coul * (L.energie * 0.35 / (1.0 + dd / (R * R * 0.15)))
		c.a = sim.f_alpha[i]
		draw_texture_rect(taches[i % 4], Rect2((p - Vector2(r, r)).floor(), Vector2(2 * r, 2 * r).floor()), false, c)
