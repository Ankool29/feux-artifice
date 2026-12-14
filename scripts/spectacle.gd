class_name Spectacle
extends RefCounted
## Un spectacle : liste de tirs {t, bombe, fx, fy, graine}, sauvegardée dans user://spectacles/.
## fx = x / largeur de l'écran, fy = hauteur visée / ligne d'eau : le spectacle s'adapte à l'écran.

const DOSSIER := "user://spectacles/"

var nom := ""
var tirs: Array = []


func ajouter(t: float, bombe: String, fx: float, fy: float, graine: int) -> void:
	tirs.append({"t": t, "bombe": bombe, "fx": fx, "fy": fy, "graine": graine})
	trier()


func trier() -> void:
	tirs.sort_custom(func(a, b): return a.t < b.t)


func duree() -> float:
	return tirs[-1].t if tirs.size() > 0 else 0.0


## Rafale serrée à la fin du spectacle.
func bouquet_final(bombes: Array, rng: RandomNumberGenerator, nb := 20) -> void:
	var debut := duree() + 1.0
	for k in nb:
		ajouter(debut + k * 0.14 + rng.randf_range(0.0, 0.08), bombes[rng.randi() % bombes.size()],
			rng.randf_range(0.08, 0.92), rng.randf_range(0.12, 0.6), rng.randi() & 0x7fffffff)


static func nom_fichier(n: String) -> String:
	var propre := ""
	for c in n.strip_edges():
		propre += c if (c.is_valid_identifier() or c.is_valid_int() or c in " -_") else "_"
	return propre if propre != "" else "sans_nom"


func sauver() -> bool:
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	var f := FileAccess.open(DOSSIER + nom_fichier(nom) + ".json", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"nom": nom, "tirs": tirs}))
	return true


static func charger(fichier: String) -> Spectacle:
	var s := Spectacle.new()
	var d = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + fichier + ".json"))
	if d is Dictionary:
		s.nom = d.get("nom", fichier)
		for t in d.get("tirs", []):
			s.tirs.append({"t": float(t.t), "bombe": t.bombe, "fx": float(t.fx), "fy": float(t.fy), "graine": int(t.graine)})
		s.trier()
	return s


static func liste() -> PackedStringArray:
	var l := PackedStringArray()
	for f in DirAccess.get_files_at(DOSSIER):
		if f.ends_with(".json"):
			l.append(f.trim_suffix(".json"))
	l.sort()
	return l


static func effacer(fichier: String) -> void:
	DirAccess.remove_absolute(DOSSIER + fichier + ".json")
