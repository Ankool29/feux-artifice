extends SceneTree
## Vérification sans écran : charge chaque script, puis fait tourner la simulation 10 s.
## godot --headless --path . -s res://tools/verif.gd

func _init() -> void:
	var erreurs := 0
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			var s = load("res://scripts/" + f)
			if s == null or not s.can_instantiate():
				print("ERREUR script ", f)
				erreurs += 1
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/bombes.json"))
	if d == null:
		print("ERREUR data/bombes.json illisible")
		erreurs += 1
	else:
		var sim = load("res://scripts/sim_feux.gd").new(d, 42)
		for nom in d.bombes.keys():
			sim.tirer(nom, Vector2(200, 200), 60.0)
		var t0 := Time.get_ticks_usec()
		var maxp := 0
		var maxl := 0.0
		for k in 600:
			sim.pas(1.0 / 60.0)
			maxp = max(maxp, sim.p_pos.size())
			for L in sim.lumieres:
				maxl = max(maxl, L.energie)
		print("particules max : ", maxp, " | fumée : ", sim.f_pos.size(), " | énergie max : ", snappedf(maxl, 0.01),
			" | temps moyen par pas : ", (Time.get_ticks_usec() - t0) / 600, " µs")
		var sons = load("res://scripts/sons.gd").new()
		var t1 := Time.get_ticks_msec()
		sons.rng.seed = 1
		sons.generer()
		print("sons fabriqués en ", Time.get_ticks_msec() - t1, " ms : ", sons.sons.keys())
		sons.free()
		# Spectacle : sauvegarde puis relecture identique
		var Sp = load("res://scripts/spectacle.gd")
		var sp = Sp.new()
		sp.nom = "verif essai"
		sp.ajouter(1.0, "pivoine", 0.3, 0.4, 12345)
		sp.ajouter(0.5, "anneau", 0.6, 0.3, 678)
		sp.bouquet_final(["pivoine", "saule"], RandomNumberGenerator.new(), 5)
		sp.sauver()
		var sp2 = Sp.charger(Sp.nom_fichier("verif essai"))
		if sp2.tirs.size() != 7 or sp2.tirs[0].bombe != "anneau" or sp2.tirs[1].graine != 12345:
			print("ERREUR spectacle relu différent : ", sp2.tirs.size())
			erreurs += 1
		if sim.couleur_tir("pivoine", 12345) != sim.couleur_tir("pivoine", 12345):
			print("ERREUR couleurs non reproductibles")
			erreurs += 1
		Sp.effacer(Sp.nom_fichier("verif essai"))
		if maxp < 100:
			print("ERREUR : pas d'éclatement")
			erreurs += 1
	print("=== VERIF : ", erreurs, " erreur(s) ===")
	quit(1 if erreurs else 0)
