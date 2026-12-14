extends Control
## Frise du temps : un repère par tir (couleur de sa bombe), tête de lecture.
## Toucher un repère sans le bouger = le supprimer ; le glisser = changer son moment.

var spectacle: Spectacle
var sim: SimFeux
var temps := 0.0          # tête de lecture (s)
var _saisi := -1
var _x0 := 0.0
var _bouge := false


func echelle() -> float:
	return max(spectacle.duree() + 3.0, 20.0) / size.x


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	var e := echelle()
	var s := 0
	while s * 5.0 / e < size.x:     # graduations toutes les 5 s
		draw_rect(Rect2(s * 5.0 / e, size.y - 2.0, 1.0, 2.0), Color(1, 1, 1, 0.3))
		s += 1
	for k in spectacle.tirs.size():
		var t: Dictionary = spectacle.tirs[k]
		var c: Color = sim.couleur_tir(t.bombe, t.graine) if sim.d.bombes[t.bombe].motif != "comete" else Color(1.0, 0.55, 0.18)
		var h: float = 3.0 + 5.0 * (1.0 - t.fy)
		draw_rect(Rect2(floor(t.t / e), size.y - 2.0 - h, 1.0 if k != _saisi else 2.0, h), c)
	draw_rect(Rect2(floor(temps / e), 0.0, 1.0, size.y), Color(1, 1, 1, 0.8))


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_saisi = _proche(ev.position.x)
			_x0 = ev.position.x
			_bouge = false
		elif _saisi >= 0:
			if not _bouge:
				spectacle.tirs.remove_at(_saisi)
			spectacle.trier()
			_saisi = -1
		accept_event()
	elif ev is InputEventMouseMotion and _saisi >= 0:
		if abs(ev.position.x - _x0) > 2.0:
			_bouge = true
		if _bouge:
			spectacle.tirs[_saisi].t = clampf(ev.position.x, 0.0, size.x) * echelle()
		accept_event()


func _proche(x: float) -> int:
	var e := echelle()
	var meilleur := -1
	var d := 4.0
	for k in spectacle.tirs.size():
		var dx: float = abs(spectacle.tirs[k].t / e - x)
		if dx < d:
			d = dx
			meilleur = k
	return meilleur
