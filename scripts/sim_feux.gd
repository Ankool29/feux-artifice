class_name SimFeux
extends RefCounted
## Simulation des feux d'artifice, sans aucun affichage.
## Unités : pixels du jeu et secondes, y vers le bas. Réglages dans data/bombes.json.

const MAX_PARTICULES := 5000
const NB_LUMIERES := 8
enum { ETOILE, ESCARBILLE, BOMBE, ECLAIR }

const BLANC := Color(1.0, 1.0, 1.0)
const CHAUD := Color(1.0, 0.78, 0.45)   # escarbille fraîche (~2200 K)
const BRAISE := Color(0.9, 0.28, 0.05)  # escarbille qui refroidit
const FLAMME := Color(1.0, 0.55, 0.2)   # éclair de départ du mortier

var d: Dictionary
var noms: Array = []          # noms des bombes, dans l'ordre du fichier
var vent := 0.0               # px/s, horizontal
var temps := 0.0
var rng := RandomNumberGenerator.new()

# Particules (tableaux parallèles)
var p_pos := PackedVector2Array()
var p_prec := PackedVector2Array()   # position au pas précédent (traits)
var p_vit := PackedVector2Array()
var p_age := PackedFloat32Array()
var p_vie := PackedFloat32Array()
var p_coul := PackedColorArray()     # couleur de la composition
var p_coul2 := PackedColorArray()    # couleur après virage (= p_coul si l'étoile ne vire pas)
var p_int := PackedFloat32Array()    # intensité nominale
var p_frein := PackedFloat32Array()
var p_trainee := PackedFloat32Array()  # escarbilles émises par seconde
var p_type := PackedInt32Array()
var p_bombe := PackedInt32Array()    # index dans noms
var p_eclat := PackedInt32Array()    # identifiant de l'éclat (lumière), -1 sinon
var p_gros := PackedByteArray()
var p_graine := PackedInt32Array()  # (bombes) graine des couleurs, pour rejouer un spectacle à l'identique
var p_lueur := PackedColorArray()    # couleur affichée (HDR), calculée à chaque pas

# Éclats : sources de lumière. {id, pos, coul, flash, age, somme, pos_somme, coul_somme, energie, rayon}
var eclats: Array = []
var _id_eclat := 0
var lumieres: Array = []   # les NB_LUMIERES éclats les plus lumineux
var evenements: Array = [] # départs, éclatements, crépitements (pour le son), vidés par l'affichage

# Fumée
var f_pos := PackedVector2Array()
var f_vit := PackedVector2Array()
var f_rayon := PackedFloat32Array()
var f_dens := PackedFloat32Array()
var f_age := PackedFloat32Array()
var f_alpha := PackedFloat32Array()


func _init(donnees: Dictionary, graine := 0) -> void:
	d = donnees
	noms = d.bombes.keys()
	if graine:
		rng.seed = graine
	else:
		rng.randomize()


## Tire une bombe depuis depart ; elle éclate à la hauteur cible_y (sommet de sa course).
func tirer(nom: String, depart: Vector2, cible_y: float, graine := 0) -> void:
	var b: Dictionary = d.bombes[nom]
	var h: float = max(depart.y - cible_y, 10.0)
	if b.motif == "comete":
		_cometes(b, nom, depart, h)
		return
	var v0: float = sqrt(2.0 * d.physique.gravite_bombe * h)
	_ajouter(BOMBE, depart, Vector2(rng.randf_range(-3.0, 3.0), -v0), 99.0, CHAUD, 1.5,
		0.0, b.trainee_montee, noms.find(nom), -1, false)
	p_graine[p_graine.size() - 1] = graine if graine else rng.randi() & 0x7fffffff
	var e := _nouvel_eclat(depart, FLAMME, d.lumiere.flash_depart)
	e.flash_duree = d.lumiere.flash_depart_duree
	_fumee_ajouter(depart, 4.0, d.fumee.densite, Vector2(0, -6))
	evenements.append({"type": "depart", "pos": depart, "bombe": nom, "montee": v0 / d.physique.gravite_bombe})


func pas(dt: float) -> void:
	temps += dt
	var pv: Array = d.physique.vent
	vent = pv[0] + pv[1] * sin(temps * 0.07) + pv[2] * sin(temps * 0.19 + 1.3)
	for e in eclats:
		e.somme = 0.0
		e.pos_somme = Vector2.ZERO
		e.coul_somme = Color(0, 0, 0, 0)

	var g: float = d.physique.gravite
	var gb: float = d.physique.gravite_bombe
	var i := p_pos.size() - 1
	while i >= 0:
		var t := p_type[i]
		p_age[i] += dt
		p_prec[i] = p_pos[i]
		var v := p_vit[i]
		if t == BOMBE:
			v.y += gb * dt
			v.x += (vent - v.x) * 0.1 * dt
			p_vit[i] = v
			p_pos[i] += v * dt
			_emettre(i, dt, [0.3, 0.6])
			if rng.randf() < d.fumee.proba_montee:
				_fumee_ajouter(p_pos[i], 2.0, d.fumee.densite * 0.5, Vector2.ZERO)
			if v.y >= 0.0:
				_eclater(i)
				_retirer(i)
				i -= 1
				continue
		else:
			# traînée quadratique (stable), gravité, vent
			v /= 1.0 + p_frein[i] * v.length() * dt
			v.y += g * dt
			var suivi: float = d.physique.suivi_vent_etoile if t == ETOILE else d.physique.suivi_vent_escarbille
			v.x += (vent - v.x) * suivi * dt
			p_vit[i] = v
			p_pos[i] += v * dt
			if p_trainee[i] > 0.0:
				var b: Dictionary = d.bombes[noms[p_bombe[i]]]
				_emettre(i, dt, b.escarbille_vie)
			if p_age[i] >= p_vie[i]:
				if t == ETOILE:
					var bm: Dictionary = d.bombes[noms[p_bombe[i]]]
					if bm.has("crepite"):
						_crepiter(i, bm.crepite)
				if t == ETOILE and rng.randf() < d.fumee.proba_etoile:
					_fumee_ajouter(p_pos[i], 3.0, d.fumee.densite * 0.7, p_vit[i] * 0.2)
				_retirer(i)
				i -= 1
				continue
		var c := _lueur(i)
		p_lueur[i] = c
		var ie := p_eclat[i]
		if ie >= 0:
			var e = _eclat_par_id(ie)
			if e != null:
				var l: float = c.r + c.g + c.b
				e.somme += l
				e.pos_somme += p_pos[i] * l
				e.coul_somme += c
		i -= 1

	_maj_eclats(dt)
	_maj_fumee(dt)


# --- Particules ---

func _ajouter(t: int, pos: Vector2, vit: Vector2, vie: float, coul: Color, intensite: float,
		frein: float, trainee: float, bombe: int, eclat: int, gros: bool) -> void:
	if p_pos.size() >= MAX_PARTICULES:
		return
	p_pos.push_back(pos)
	p_prec.push_back(pos)
	p_vit.push_back(vit)
	p_age.push_back(0.0)
	p_vie.push_back(vie)
	p_coul.push_back(coul)
	p_coul2.push_back(coul)
	p_int.push_back(intensite)
	p_frein.push_back(frein)
	p_trainee.push_back(trainee)
	p_type.push_back(t)
	p_bombe.push_back(bombe)
	p_eclat.push_back(eclat)
	p_gros.push_back(1 if gros else 0)
	p_graine.push_back(0)
	p_lueur.push_back(Color(0, 0, 0))


func _retirer(i: int) -> void:
	var n := p_pos.size() - 1
	if i != n:
		p_pos[i] = p_pos[n]
		p_prec[i] = p_prec[n]
		p_vit[i] = p_vit[n]
		p_age[i] = p_age[n]
		p_vie[i] = p_vie[n]
		p_coul[i] = p_coul[n]
		p_coul2[i] = p_coul2[n]
		p_int[i] = p_int[n]
		p_frein[i] = p_frein[n]
		p_trainee[i] = p_trainee[n]
		p_type[i] = p_type[n]
		p_bombe[i] = p_bombe[n]
		p_eclat[i] = p_eclat[n]
		p_gros[i] = p_gros[n]
		p_graine[i] = p_graine[n]
		p_lueur[i] = p_lueur[n]
	p_pos.resize(n)
	p_prec.resize(n)
	p_vit.resize(n)
	p_age.resize(n)
	p_vie.resize(n)
	p_coul.resize(n)
	p_coul2.resize(n)
	p_int.resize(n)
	p_frein.resize(n)
	p_trainee.resize(n)
	p_type.resize(n)
	p_bombe.resize(n)
	p_eclat.resize(n)
	p_gros.resize(n)
	p_graine.resize(n)
	p_lueur.resize(n)


## Escarbilles (charbon qui brûle) détachées par une étoile ou une bombe qui monte.
func _emettre(i: int, dt: float, vie: Array) -> void:
	var taux := p_trainee[i] * dt
	var n := int(taux)
	if rng.randf() < taux - n:
		n += 1
	for k in n:
		var vit := p_vit[i] * 0.15 + Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5))
		var pos := p_pos[i].lerp(p_prec[i], rng.randf())
		_ajouter(ESCARBILLE, pos, vit, rng.randf_range(vie[0], vie[1]), CHAUD,
			d.escarbille.intensite, d.escarbille.frein, 0.0, p_bombe[i], p_eclat[i], false)


## Couleur émise (HDR) : allumage blanc, combustion, puis braise.
func _lueur(i: int) -> Color:
	var a := p_age[i]
	var t := a / p_vie[i]
	var c := p_coul[i]
	var force := p_int[i]
	match p_type[i]:
		ESCARBILLE:
			var chaud := 1.0 - t
			c = BRAISE.lerp(CHAUD, chaud * chaud)
			force *= chaud * (0.55 + 0.45 * rng.randf())
		ECLAIR:
			c = BLANC
			force *= 1.0 - t
		ETOILE:
			if p_coul2[i] != c:
				c = c.lerp(p_coul2[i], smoothstep(0.35, 0.5, t))
			var al: float = d.physique.allumage
			if a < al:
				c = BLANC.lerp(c, a / al)
				force *= 1.7 - 0.7 * (a / al)
			var fin := smoothstep(0.65, 1.0, t)
			c = c.lerp(BRAISE, fin * 0.7)
			force *= (1.0 - fin) * (0.82 + 0.36 * rng.randf())
		BOMBE:
			force *= 0.7 + 0.3 * rng.randf()
	return Color(c.r * force, c.g * force, c.b * force, 1.0)


func _eclater(i: int) -> void:
	var nom: String = noms[p_bombe[i]]
	var b: Dictionary = d.bombes[nom]
	var ch := choix(b, p_graine[i])
	var comp1: Dictionary = ch.c1
	var comp2: Dictionary = ch.c2
	var centre := p_pos[i]
	var e := _nouvel_eclat(centre, _couleur(comp1), d.lumiere.flash)
	evenements.append({"type": "eclatement", "pos": centre, "bombe": nom})
	var n: int = b.etoiles
	var vie: Array = b.vie
	var gros: bool = b.get("gros", false)
	var phase := rng.randf() * TAU
	_plan_anneau()
	var vire: bool = ch.vire
	var comp_vire: Dictionary = ch.cv
	for k in n:
		var dir: Vector2
		if b.motif == "anneau":
			dir = _anneau(k, n, phase)
		elif b.motif == "plan":
			var ang := phase + TAU * k / n + rng.randf_range(-0.12, 0.12)
			dir = Vector2(cos(ang), sin(ang)) * rng.randf_range(0.75, 1.0)
		else:
			# direction uniforme sur la sphère, vue de face : bord plus dense, comme en vrai
			var z := rng.randf_range(-1.0, 1.0)
			var phi := rng.randf() * TAU
			var r := sqrt(1.0 - z * z)
			dir = Vector2(cos(phi) * r, sin(phi) * r)
		var comp := comp1 if k % 2 == 0 else comp2
		var vit: Vector2 = p_vit[i] * 0.3 + dir * b.vitesse * rng.randf_range(0.92, 1.05)
		_ajouter(ETOILE, centre, vit, rng.randf_range(vie[0], vie[1]), _couleur(comp), comp.intensite,
			b.frein, b.trainee, p_bombe[i], e.id, gros)
		if vire:
			p_coul2[p_coul2.size() - 1] = _couleur(comp_vire)
	if b.has("pistil"):
		var P: Dictionary = b.pistil
		var compp: Dictionary = ch.pistil
		for k in int(P.etoiles):
			var z := rng.randf_range(-1.0, 1.0)
			var phi := rng.randf() * TAU
			var r := sqrt(1.0 - z * z)
			var vit: Vector2 = p_vit[i] * 0.3 + Vector2(cos(phi) * r, sin(phi) * r) * b.vitesse * P.vitesse
			_ajouter(ETOILE, centre, vit, rng.randf_range(vie[0], vie[1]) * P.vie, _couleur(compp), compp.intensite,
				b.frein, 0.0, p_bombe[i], e.id, false)
	for k in int(d.fumee.par_eclat):
		var o := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 8.0
		_fumee_ajouter(centre + o, rng.randf_range(4.0, 7.0), d.fumee.densite, o * 0.8)


## Anneau : cercle dans un plan incliné au hasard, vu de face (ellipse).
var _u := Vector3.RIGHT
var _v := Vector3.UP

func _plan_anneau() -> void:
	var nrm := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
	if nrm.length() < 0.5:
		nrm = Vector3.BACK
	_u = nrm.cross(Vector3.UP if abs(nrm.y) < 0.9 else Vector3.RIGHT).normalized()
	_v = nrm.cross(_u)


func _anneau(k: int, n: int, phase: float) -> Vector2:
	var a := phase + TAU * k / n
	var p := _u * cos(a) + _v * sin(a)
	return Vector2(p.x, p.y) * rng.randf_range(0.96, 1.0)


## Crépitant : l'étoile se brise en petits éclats blancs très brefs.
func _crepiter(i: int, C: Dictionary) -> void:
	var vie: Array = C.vie
	evenements.append({"type": "crepite", "pos": p_pos[i]})
	for k in int(C.eclats):
		var ang := rng.randf() * TAU
		var vit: Vector2 = p_vit[i] * 0.3 + Vector2(cos(ang), sin(ang)) * C.vitesse * rng.randf_range(0.5, 1.0)
		_ajouter(ECLAIR, p_pos[i], vit, rng.randf_range(vie[0], vie[1]), BLANC, C.intensite,
			d.escarbille.frein, 0.0, p_bombe[i], p_eclat[i], false)


## Comètes : grosses étoiles tirées du sol en éventail, longue queue, sans éclatement.
func _cometes(b: Dictionary, nom: String, depart: Vector2, h: float) -> void:
	var comp: Dictionary = d.compositions[b.compositions[0]]
	var e := _nouvel_eclat(depart, FLAMME, d.lumiere.flash_depart)
	e.flash_duree = d.lumiere.flash_depart_duree
	evenements.append({"type": "comete", "pos": depart, "bombe": nom})
	var n := rng.randi_range(int(b.etoiles[0]), int(b.etoiles[1]))
	var v0: float = b.vitesse * sqrt(h / 120.0)
	var vie: Array = b.vie
	for k in n:
		var ang := -PI / 2.0 + deg_to_rad(b.eventail) * ((k + 0.5) / n - 0.5) + rng.randf_range(-0.05, 0.05)
		var dep := depart + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-2.0, 2.0))
		_ajouter(ETOILE, dep, Vector2(cos(ang), sin(ang)) * v0 * rng.randf_range(0.93, 1.05),
			rng.randf_range(vie[0], vie[1]), _couleur(comp), comp.intensite, b.frein, b.trainee,
			noms.find(nom), e.id, true)
	_fumee_ajouter(depart, 4.0, d.fumee.densite, Vector2(0, -6))


## Couleurs d'une bombe, tirées d'après sa graine (même graine = mêmes couleurs).
func choix(b: Dictionary, graine: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = graine
	var comps: Array = b.compositions
	var c1: Dictionary = d.compositions[comps[r.randi() % comps.size()]]
	var c2 := c1
	if r.randf() < b.get("deux_couleurs", 0.0):
		c2 = d.compositions[comps[r.randi() % comps.size()]]
	var vire: bool = r.randf() < b.get("vire", 0.0)
	var cv: Dictionary = d.compositions[comps[r.randi() % comps.size()]]
	if vire and cv == c1:
		cv = d.compositions["baryum" if c1 != d.compositions["baryum"] else "strontium"]
	var autres := comps.filter(func(x): return d.compositions[x] != c1)
	var cp: Dictionary = d.compositions[autres[r.randi() % autres.size()]] if autres.size() > 0 else c1
	return {"c1": c1, "c2": c2, "vire": vire, "cv": cv, "pistil": cp}


func couleur_tir(nom: String, graine: int) -> Color:
	return _couleur(choix(d.bombes[nom], graine).c1)


func _couleur(comp: Dictionary) -> Color:
	var c: Array = comp.couleur
	return Color(c[0], c[1], c[2])


# --- Éclats et lumières ---

func _nouvel_eclat(pos: Vector2, coul: Color, flash: float) -> Dictionary:
	_id_eclat += 1
	var e := {
		"id": _id_eclat, "pos": pos, "coul": coul, "flash": flash, "flash_duree": d.lumiere.flash_duree,
		"age": 0.0, "somme": 0.0, "pos_somme": Vector2.ZERO, "coul_somme": Color(0, 0, 0, 0),
		"energie": flash, "rayon": d.lumiere.rayon_base,
	}
	eclats.append(e)
	return e


func _eclat_par_id(id: int):
	for e in eclats:
		if e.id == id:
			return e
	return null


func _maj_eclats(dt: float) -> void:
	var L: Dictionary = d.lumiere
	var k := eclats.size() - 1
	while k >= 0:
		var e: Dictionary = eclats[k]
		e.age += dt
		e.flash *= exp(-dt / e.flash_duree)
		if e.somme > 0.0:
			e.pos = e.pos_somme / e.somme
			var c: Color = e.coul_somme
			var m: float = max(c.r, max(c.g, c.b))
			e.coul = Color(c.r / m, c.g / m, c.b / m)
		var soutenu: float = L.energie_max * (1.0 - exp(-e.somme * L.par_etoile / L.energie_max))
		e.energie = e.flash + soutenu
		e.rayon = L.rayon_base + L.rayon_croissance * min(e.age, 1.5)
		if e.age > 0.3 and e.energie < 0.02:
			eclats.remove_at(k)
		k -= 1
	lumieres = eclats.duplicate()
	lumieres.sort_custom(func(a, b): return a.energie > b.energie)
	if lumieres.size() > NB_LUMIERES:
		lumieres.resize(NB_LUMIERES)


# --- Fumée ---

func _fumee_ajouter(pos: Vector2, rayon: float, dens: float, vit: Vector2) -> void:
	if f_pos.size() >= int(d.fumee.max):
		return
	f_pos.push_back(pos)
	f_vit.push_back(vit)
	f_rayon.push_back(rayon)
	f_dens.push_back(dens)
	f_age.push_back(0.0)
	f_alpha.push_back(0.0)


func _maj_fumee(dt: float) -> void:
	var F: Dictionary = d.fumee
	var duree: float = F.duree
	var i := f_pos.size() - 1
	while i >= 0:
		var a := f_age[i] + dt
		f_age[i] = a
		if a > duree * 3.0:
			var n := f_pos.size() - 1
			f_pos[i] = f_pos[n]
			f_vit[i] = f_vit[n]
			f_rayon[i] = f_rayon[n]
			f_dens[i] = f_dens[n]
			f_age[i] = f_age[n]
			f_alpha[i] = f_alpha[n]
			f_pos.resize(n)
			f_vit.resize(n)
			f_rayon.resize(n)
			f_dens.resize(n)
			f_age.resize(n)
			f_alpha.resize(n)
		else:
			var v := f_vit[i]
			v.x += (vent * 0.9 - v.x) * 0.3 * dt
			v.y += (-1.2 - v.y) * 0.3 * dt
			f_vit[i] = v
			f_pos[i] += v * dt
			f_rayon[i] += F.expansion * dt / (1.0 + a * 0.2)
			f_alpha[i] = f_dens[i] * min(1.0, a / 0.8) * exp(-a / duree)
		i -= 1
