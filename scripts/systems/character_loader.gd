class_name CharacterDataLoader
extends RefCounted
## Loads the playable characters from resources/characters/*.tres sorted by
## id; sentinel first. Returns null for unknown ids.


static func all() -> Array:
	var out: Array = []
	var dir := DirAccess.open("res://resources/characters")
	if dir == null:
		return out
	var rutas: Array = []
	for f in dir.get_files():
		if f.ends_with(".tres"):
			rutas.append("res://resources/characters/" + f)
	rutas.sort()
	for r in rutas:
		var c: CharacterData = load(r)
		if c != null:
			out.append(c)
	out.sort_custom(func(a, b): return str(a.id) == "sentinel" or str(b.id) != "sentinel")
	return out


static func load_character(id: String) -> CharacterData:
	for c in all():
		if str(c.id) == id:
			return c
	return null
