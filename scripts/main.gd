extends Node2D
## Scène principale : ciel, fumée, étincelles, ville éclairée, eau, interface.
## Ordre de dessin : ciel → fumée → étincelles (vue persistante) → ville → eau (reflète tout).

const VILLE_BAS := 80.0        # ligne du quai dans textures/ville.png
const HAUTEUR_EAU := 46.0
const DEMI_VIE_TRAINEE := 0.02  # persistance des étincelles (s)

var sim: SimFeux
var taille := Vector2(384, 216)
var ligne_eau := 182.0
var type_choisi := "pivoine"
var auto := false
var prochain_auto := 0.0

var ciel: ColorRect
var mat_ciel: ShaderMaterial
var fumee: Node2D
var vue: SubViewport
var fondu: ColorRect
var etincelles: Node2D
var affichage: TextureRect
var ville: Sprite2D
var tex_ville: Texture2D
var eau: ColorRect
var mat_eau: ShaderMaterial
var lampes: Array[PointLight2D] = []
var sons: Node

# Spectacle (étape 4)
var spectacle := Spectacle.new()
var lecture := false
var enregistre := false
var boucle := false
var t_spec := 0.0
var frise: Control
var etat: Label
var panneau: PanelContainer
var champ_nom: LineEdit
var liste_box: VBoxContainer

var _capture := false   # outil de vérification (tools/capture.sh)
var _capture_t := 0.0


func _ready() -> void:
	var texte := FileAccess.get_file_as_string("res://data/bombes.json")
	sim = SimFeux.new(JSON.parse_string(texte))
	_capture = "--capture" in OS.get_cmdline_user_args()
	if _capture:
		sim.rng.seed = 7

	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for k in 6:
		env.set_glow_level(k, k <= 4)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	ciel = ColorRect.new()
	mat_ciel = ShaderMaterial.new()
	mat_ciel.shader = load("res://shaders/ciel.gdshader")
	ciel.material = mat_ciel
	add_child(ciel)

	fumee = Node2D.new()
	fumee.set_script(load("res://scripts/couche_fumee.gd"))
	fumee.sim = sim
	add_child(fumee)

	# Vue persistante : chaque image, l'ancien contenu est multiplié (fondu), puis les étincelles s'ajoutent.
	vue = SubViewport.new()
	vue.transparent_bg = true
	vue.use_hdr_2d = true
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vue.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	vue.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(vue)
	fondu = ColorRect.new()
	var mat_mul := CanvasItemMaterial.new()
	mat_mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	fondu.material = mat_mul
	vue.add_child(fondu)
	etincelles = Node2D.new()
	etincelles.set_script(load("res://scripts/couche_etincelles.gd"))
	etincelles.sim = sim
	var mat_add := CanvasItemMaterial.new()
	mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	etincelles.material = mat_add
	vue.add_child(etincelles)
	affichage = TextureRect.new()
	affichage.texture = vue.get_texture()
	affichage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat_aff := ShaderMaterial.new()
	mat_aff.shader = load("res://shaders/affichage_add.gdshader")
	affichage.material = mat_aff
	affichage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(affichage)

	# Ville : texture PixelLab + carte de relief, éclairée par les éclats.
	tex_ville = load("res://textures/ville.png")
	var ct := CanvasTexture.new()
	ct.diffuse_texture = tex_ville
	ct.normal_texture = load("res://textures/ville_n.png")
	ville = Sprite2D.new()
	ville.texture = ct
	ville.centered = false
	ville.light_mask = 2
	ville.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ville)

	eau = ColorRect.new()
	mat_eau = ShaderMaterial.new()
	mat_eau.shader = load("res://shaders/eau.gdshader")
	mat_eau.set_shader_parameter("ville", tex_ville)
	mat_eau.set_shader_parameter("ville_taille", tex_ville.get_size())
	eau.material = mat_eau
	eau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(eau)
	ciel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.35, Color(1, 1, 1, 0.45))
	var tex_lum := GradientTexture2D.new()
	tex_lum.gradient = grad
	tex_lum.fill = GradientTexture2D.FILL_RADIAL
	tex_lum.fill_from = Vector2(0.5, 0.5)
	tex_lum.fill_to = Vector2(1.0, 0.5)
	tex_lum.width = 256
	tex_lum.height = 256
	for k in SimFeux.NB_LUMIERES:
		var l := PointLight2D.new()
		l.texture = tex_lum
		l.range_item_cull_mask = 2
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.height = 35.0
		l.enabled = false
		add_child(l)
		lampes.append(l)

	sons = Node.new()
	sons.set_script(load("res://scripts/sons.gd"))
	add_child(sons)
	sons.preparer(sim.d)

	_interface()
	get_viewport().size_changed.connect(_placer)
	_placer()


func _placer() -> void:
	taille = get_viewport_rect().size
	ligne_eau = floor(taille.y - HAUTEUR_EAU)
	ville.position = Vector2(floor(taille.x - tex_ville.get_width()), ligne_eau - VILLE_BAS)
	for r in [ciel, eau, fondu, affichage]:
		r.position = Vector2.ZERO
		r.size = taille
	vue.size = Vector2i(taille)
	for m in [mat_ciel, mat_eau]:
		m.set_shader_parameter("taille_jeu", taille)
		m.set_shader_parameter("ligne_eau", ligne_eau)
	mat_eau.set_shader_parameter("ville_pos", ville.position)
	if frise:
		frise.position = Vector2(0, taille.y - 12.0)
		frise.size = Vector2(taille.x, 12.0)
		etat.position = Vector2(3, taille.y - 26.0)
		panneau.position = Vector2(floor(taille.x / 2.0 - 110.0), 40.0)


func _interface() -> void:
	var couche := CanvasLayer.new()
	add_child(couche)
	var theme := Theme.new()
	theme.default_font_size = 11
	var lignes := VBoxContainer.new()
	lignes.theme = theme
	lignes.position = Vector2(3, 3)
	lignes.modulate = Color(1, 1, 1, 0.85)
	lignes.add_theme_constant_override("separation", 2)
	couche.add_child(lignes)
	var barre: HBoxContainer
	var groupe := ButtonGroup.new()
	for k in sim.noms.size():
		var nom: String = sim.noms[k]
		if k % 4 == 0:
			barre = HBoxContainer.new()
			barre.add_theme_constant_override("separation", 2)
			lignes.add_child(barre)
		var b := Button.new()
		b.text = sim.d.bombes[nom].nom
		b.toggle_mode = true
		b.button_group = groupe
		b.button_pressed = nom == type_choisi
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): type_choisi = nom)
		barre.add_child(b)
	var ba := Button.new()
	ba.text = "Auto"
	ba.toggle_mode = true
	ba.focus_mode = Control.FOCUS_NONE
	ba.toggled.connect(func(on: bool): auto = on)
	barre.add_child(ba)

	# Spectacle : enregistrer, lire, arrêter, boucle, bouquet final, liste
	var transport := HBoxContainer.new()
	transport.theme = theme
	transport.modulate = Color(1, 1, 1, 0.85)
	transport.add_theme_constant_override("separation", 2)
	lignes.add_child(transport)
	_bouton(transport, "Enr.", func():
		if not lecture:
			t_spec = -0.001
		lecture = true
		enregistre = true)
	_bouton(transport, "Lire", func():
		t_spec = -0.001
		lecture = true
		enregistre = false)
	_bouton(transport, "Stop", func():
		lecture = false
		enregistre = false
		t_spec = 0.0)
	var bb := _bouton(transport, "Boucle", func(): pass)
	bb.toggle_mode = true
	bb.toggled.connect(func(on: bool): boucle = on)
	_bouton(transport, "Final", func():
		var choix: Array = sim.noms.filter(func(n): return sim.d.bombes[n].motif != "comete")
		spectacle.bouquet_final(choix, sim.rng))
	_bouton(transport, "Spectacles", func():
		panneau.visible = not panneau.visible
		_remplir_liste())

	frise = Control.new()
	frise.set_script(load("res://scripts/frise.gd"))
	frise.spectacle = spectacle
	frise.sim = sim
	couche.add_child(frise)
	etat = Label.new()
	etat.theme = theme
	etat.modulate = Color(1, 0.85, 0.8, 0.9)
	couche.add_child(etat)

	panneau = PanelContainer.new()
	panneau.theme = theme
	panneau.visible = false
	panneau.custom_minimum_size = Vector2(220, 0)
	couche.add_child(panneau)
	var vb := VBoxContainer.new()
	panneau.add_child(vb)
	champ_nom = LineEdit.new()
	champ_nom.placeholder_text = "Nom du spectacle"
	vb.add_child(champ_nom)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	_bouton(hb, "Nouveau", func():
		spectacle.tirs.clear()
		spectacle.nom = ""
		champ_nom.text = ""
		lecture = false
		enregistre = false)
	_bouton(hb, "Sauver", func():
		if champ_nom.text.strip_edges() != "":
			spectacle.nom = champ_nom.text.strip_edges()
		if spectacle.nom == "":
			spectacle.nom = "Spectacle " + Time.get_datetime_string_from_system().replace("T", " ")
		spectacle.sauver()
		_remplir_liste())
	_bouton(hb, "Fermer", func(): panneau.visible = false)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 110)
	vb.add_child(sc)
	liste_box = VBoxContainer.new()
	liste_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(liste_box)


func _bouton(parent: Control, texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _remplir_liste() -> void:
	for c in liste_box.get_children():
		c.queue_free()
	for f in Spectacle.liste():
		var ligne := HBoxContainer.new()
		liste_box.add_child(ligne)
		var l := Label.new()
		l.text = f
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		ligne.add_child(l)
		_bouton(ligne, "Ouvrir", func():
			_ouvrir(Spectacle.charger(f)))
		_bouton(ligne, "Renommer", func():
			var n := champ_nom.text.strip_edges()
			if n != "" and Spectacle.nom_fichier(n) != f:
				var sp := Spectacle.charger(f)
				sp.nom = n
				sp.sauver()
				Spectacle.effacer(f)
				if spectacle.nom != "" and Spectacle.nom_fichier(spectacle.nom) == f:
					spectacle.nom = n
				_remplir_liste())
		_bouton(ligne, "Effacer", func():
			Spectacle.effacer(f)
			_remplir_liste())


func _ouvrir(sp: Spectacle) -> void:
	spectacle.nom = sp.nom
	spectacle.tirs = sp.tirs
	champ_nom.text = sp.nom
	lecture = false
	enregistre = false
	t_spec = 0.0
	panneau.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		var graine := sim.rng.randi() & 0x7fffffff
		var y := _tirer(type_choisi, event.position.x, event.position.y, graine)
		if lecture and enregistre:
			spectacle.ajouter(t_spec, type_choisi, event.position.x / taille.x, y / ligne_eau, graine)


## Tire une bombe ; la graine fixe ses couleurs et son point de départ. Renvoie la hauteur visée.
func _tirer(nom: String, x: float, y: float, graine := 0) -> float:
	y = min(y, ligne_eau - 40.0)
	var ecart := float(graine % 9) - 4.0 if graine else sim.rng.randf_range(-4, 4)
	sim.tirer(nom, Vector2(x + ecart, ligne_eau - 6.0), y, graine)
	return y


func _process(delta: float) -> void:
	var dt: float = min(delta, 1.0 / 20.0)
	if _capture:
		dt = 1.0 / 60.0
		_capturer(dt)
	if auto:
		prochain_auto -= dt
		if prochain_auto <= 0.0:
			var salve := 3 if sim.rng.randf() < 0.15 else 1
			for k in salve:
				_tirer(sim.noms[sim.rng.randi() % sim.noms.size()],
					sim.rng.randf_range(20.0, taille.x - 20.0), sim.rng.randf_range(25.0, ligne_eau * 0.55))
			prochain_auto = sim.rng.randf_range(0.3, 2.0)
	if lecture:
		var avant := t_spec
		t_spec += dt
		for t in spectacle.tirs:
			if t.t > avant and t.t <= t_spec:
				_tirer(t.bombe, t.fx * taille.x, t.fy * ligne_eau, t.graine)
		if not enregistre and t_spec > spectacle.duree() + 4.0:
			if boucle:
				t_spec = -0.001
			else:
				lecture = false
	frise.temps = max(t_spec, 0.0)
	etat.text = ("● Enr. " if enregistre else ("▶ " if lecture else "")) + ("%.1f s" % max(t_spec, 0.0) if lecture else "") \
		+ ("  " + spectacle.nom if spectacle.nom != "" else "")
	sim.pas(dt)
	if not sim.evenements.is_empty():
		sons.evenements(sim.evenements, ligne_eau)
		sim.evenements.clear()

	var f := pow(0.5, dt / DEMI_VIE_TRAINEE)
	fondu.color = Color(f, f, f, f)

	var pos := PackedVector4Array()
	var coul := PackedVector3Array()
	var k_ville: float = sim.d.lumiere.ville
	for k in SimFeux.NB_LUMIERES:
		var l := lampes[k]
		if k < sim.lumieres.size():
			var L: Dictionary = sim.lumieres[k]
			var c: Color = L.coul
			pos.append(Vector4(L.pos.x, L.pos.y, L.rayon, L.energie))
			coul.append(Vector3(c.r, c.g, c.b))
			l.enabled = true
			l.position = L.pos
			l.color = c
			l.energy = L.energie * k_ville
			l.texture_scale = L.rayon * 2.6 / 256.0
		else:
			pos.append(Vector4.ZERO)
			coul.append(Vector3.ZERO)
			l.enabled = false
	mat_ciel.set_shader_parameter("lum_pos", pos)
	mat_ciel.set_shader_parameter("lum_coul", coul)
	mat_ciel.set_shader_parameter("temps", sim.temps)
	mat_eau.set_shader_parameter("temps", sim.temps)


## Vérification hors téléphone : tire une séquence fixe et enregistre des images (user://captures).
func _capturer(dt: float) -> void:
	var avant := _capture_t
	_capture_t += dt
	var tirs := [[0.1, "crepitant", 0.25, 0.25], [0.1, "anneau", 0.70, 0.22], [0.9, "pistil", 0.50, 0.30],
		[1.2, "comete", 0.85, 0.30], [2.2, "anneau", 0.15, 0.35]]
	for t in tirs:
		if avant < t[0] and _capture_t >= t[0]:
			_tirer(t[1], taille.x * t[2], taille.y * t[3])
	for t in [1.9, 2.6, 3.4, 5.0]:
		if avant < t and _capture_t >= t:
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute("user://captures")
			get_viewport().get_texture().get_image().save_png("user://captures/t%.1f.png" % t)
	if _capture_t > 5.2:
		get_tree().quit()
