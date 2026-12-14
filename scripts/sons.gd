extends Node
## Sons des feux, fabriqués par le jeu au démarrage (aucun fichier son).
## Chaque son part avec le retard de la distance (vitesse du son) et passe par le bus « Feux » (écho du port).

const FREQ := 22050
const NB_VOIX := 16

var reglages: Dictionary     # data/bombes.json → son
var bombes: Dictionary
var sons := {}               # nom → AudioStreamWAV
var voix: Array[AudioStreamPlayer] = []
var _prochaine := 0
var _attente: Array = []     # [temps restant, nom du son, volume dB, hauteur]
var rng := RandomNumberGenerator.new()


func preparer(donnees: Dictionary) -> void:
	reglages = donnees.son
	bombes = donnees.bombes
	rng.randomize()
	generer()
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Feux")
	var echo := AudioEffectReverb.new()
	echo.predelay_msec = 140.0
	echo.predelay_feedback = 0.35
	echo.room_size = 0.7
	echo.damping = 0.6
	echo.spread = 0.8
	echo.dry = 1.0
	echo.wet = reglages.echo
	AudioServer.add_bus_effect(bus, echo)
	for k in NB_VOIX:
		var v := AudioStreamPlayer.new()
		v.bus = "Feux"
		add_child(v)
		voix.append(v)


func generer() -> void:
	sons["boum"] = _wav(0.5, _boum)
	sons["sifflement"] = _wav(1.6, _sifflement)
	sons["detonation"] = _wav(2.6, _detonation.bind(1.0))
	sons["detonation_loin"] = _wav(2.6, _detonation.bind(0.0))
	sons["pop"] = _wav(0.05, _pop)
	sons["gresil"] = _wav(3.0, _gresil)
	sons["souffle"] = _wav(2.0, _souffle)


## Lit les événements de la simulation et programme les sons.
func evenements(evs: Array, ligne_eau: float) -> void:
	var pops := 0
	for ev in evs:
		var h: float = max(ligne_eau - ev.pos.y, 0.0) * reglages.metres_par_px
		var dist: float = sqrt(reglages.distance * reglages.distance + h * h)
		var retard: float = dist / reglages.vitesse_son
		var vol: float = reglages.volume_db - 20.0 * log(dist / reglages.distance) / log(10.0)
		var b: Dictionary = bombes.get(ev.get("bombe", ""), {})
		match ev.type:
			"depart":
				_programmer(retard, "boum", vol - 4.0, rng.randf_range(0.85, 1.15))
				if rng.randf() < b.get("siffle", 0.0):
					_programmer(retard, "sifflement", vol - 8.0, clampf(1.6 / ev.montee, 0.9, 1.25))
			"comete":
				_programmer(retard, "boum", vol - 6.0, rng.randf_range(1.1, 1.3))
				_programmer(retard, "souffle", vol - 5.0, rng.randf_range(0.9, 1.1))
			"eclatement":
				var loin: bool = dist > reglages.seuil_loin
				_programmer(retard, "detonation_loin" if loin else "detonation", vol, rng.randf_range(0.85, 1.12))
				if b.get("son_trainee", "") == "gresil":
					_programmer(retard + 0.15, "gresil", vol - 7.0, rng.randf_range(0.9, 1.1))
			"crepite":
				if pops < 3:
					pops += 1
					_programmer(retard + rng.randf_range(0.0, 0.04), "pop", vol - 9.0, rng.randf_range(0.7, 1.5))


func _programmer(retard: float, nom: String, vol: float, hauteur: float) -> void:
	_attente.append([retard, nom, vol, hauteur])


func _process(delta: float) -> void:
	var i := _attente.size() - 1
	while i >= 0:
		var a: Array = _attente[i]
		a[0] -= delta
		if a[0] <= 0.0:
			var v := voix[_prochaine]
			_prochaine = (_prochaine + 1) % NB_VOIX
			v.stream = sons[a[1]]
			v.volume_db = a[2]
			v.pitch_scale = a[3]
			v.play()
			_attente.remove_at(i)
		i -= 1


# --- Synthèse ---

func _wav(duree: float, f: Callable) -> AudioStreamWAV:
	var n := int(duree * FREQ)
	var ech: PackedFloat32Array = f.call(n)
	var data := PackedByteArray()
	data.resize(n * 2)
	for k in n:
		data.encode_s16(k * 2, int(clampf(ech[k], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.stereo = false
	w.data = data
	return w


## Départ du mortier : coup sourd (sinus qui descend) + souffle bref.
func _boum(n: int) -> PackedFloat32Array:
	var e := PackedFloat32Array()
	e.resize(n)
	var ph := 0.0
	var lp := 0.0
	for k in n:
		var t := float(k) / FREQ
		ph += TAU * (45.0 + 80.0 * exp(-t * 18.0)) / FREQ
		lp += 0.08 * (rng.randf_range(-1, 1) - lp)
		e[k] = sin(ph) * exp(-t * 11.0) * 0.8 + lp * exp(-t * 25.0) * 2.0
	return e


## Sifflement : comme une vraie composition sifflante, note riche en harmoniques
## qui descend vers le grave (choix du joueur), avec un frémissement irrégulier (pas de vibrato régulier).
func _sifflement(n: int) -> PackedFloat32Array:
	var e := PackedFloat32Array()
	e.resize(n)
	var duree := float(n) / FREQ
	var ph := 0.0
	var tremble := 0.0
	var souffle := 0.0
	for k in n:
		var t := float(k) / FREQ
		var u := t / duree
		tremble += 0.002 * (rng.randf_range(-1, 1) - tremble)
		var f := 2200.0 - 1300.0 * sqrt(u) + tremble * 900.0
		ph += TAU * f / FREQ
		var ton := sin(ph) + 0.45 * sin(2.0 * ph) + 0.2 * sin(3.0 * ph)
		souffle += 0.3 * (rng.randf_range(-1, 1) - souffle)
		var env := minf(t / 0.06, 1.0) * minf((duree - t) / 0.12, 1.0) * (0.85 + 0.15 * sin(t * 23.0 + tremble * 40.0))
		e[k] = (ton * 0.22 + souffle * 0.12) * env
	return e


## Détonation : claquement (si proche), grondement de bruit filtré qui s'assombrit, fond grave.
func _detonation(n: int, clarte: float) -> PackedFloat32Array:
	var e := PackedFloat32Array()
	e.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for k in n:
		var t := float(k) / FREQ
		var x := rng.randf_range(-1, 1)
		var a := lerpf(0.04, 0.25, clarte) * exp(-t * 2.0) + 0.02
		lp += a * (x - lp)
		lp2 += 0.03 * (lp - lp2)
		var claque := x * exp(-t * 70.0) * 0.9 * clarte
		var grave := sin(TAU * 48.0 * t) * exp(-t * 4.0) * 0.5
		e[k] = (claque + (lp * 1.4 + lp2 * 3.0) * exp(-t * 2.2) + grave) * 0.75
	return e


## Pop du crépitant : clic très court.
func _pop(n: int) -> PackedFloat32Array:
	var e := PackedFloat32Array()
	e.resize(n)
	var hp := 0.0
	for k in n:
		var t := float(k) / FREQ
		var x := rng.randf_range(-1, 1)
		hp += 0.3 * (x - hp)
		e[k] = (x - hp) * exp(-t * 140.0)
	return e


## Grésillement (saule, palmier) : petits craquements clairsemés qui s'éteignent.
func _gresil(n: int) -> PackedFloat32Array:
	var e := PackedFloat32Array()
	e.resize(n)
	var lp := 0.0
	var crac := 0.0
	for k in n:
		var t := float(k) / FREQ
		var x := rng.randf_range(-1, 1)
		lp += 0.2 * (x - lp)
		if rng.randf() < 0.004:
			crac = rng.randf_range(0.3, 1.0)
		crac *= 0.993
		e[k] = ((x - lp) * 0.12 + x * crac * 0.5) * exp(-t * 0.9) * minf(t / 0.3, 1.0)
	return e


## Souffle de comète : bruit filtré qui monte puis s'éteint.
func _souffle(n: int) -> PackedFloat32Array:
	var e := PackedFloat32Array()
	e.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for k in n:
		var t := float(k) / FREQ
		lp += 0.15 * (rng.randf_range(-1, 1) - lp)
		lp2 += 0.04 * (lp - lp2)
		e[k] = (lp - lp2) * 1.6 * minf(t / 0.1, 1.0) * exp(-t * 1.6)
	return e
