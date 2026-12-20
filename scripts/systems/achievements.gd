class_name Achievements
extends RefCounted
## Achievement definitions and evaluation (Phase 4, T18/S4). Conditions are
## evaluated over a run context dict: {kills:int, time:float, victoria:bool,
## stage:int, crypto_run:int, no_damage:bool}. Unlocked ids persist in
## SaveManager under "achievements".

const LISTA: Array = [
	{"id": "first_kill", "nombre_clave": "ACH_FIRST_KILL_NAME", "descripcion_clave": "ACH_FIRST_KILL_DESC", "cond": "kills >= 1"},
	{"id": "kills_100", "nombre_clave": "ACH_KILLS_100_NAME", "descripcion_clave": "ACH_KILLS_100_DESC", "cond": "kills >= 100"},
	{"id": "kills_500", "nombre_clave": "ACH_KILLS_500_NAME", "descripcion_clave": "ACH_KILLS_500_DESC", "cond": "kills >= 500"},
	{"id": "win_stage_0", "nombre_clave": "ACH_WIN_0_NAME", "descripcion_clave": "ACH_WIN_0_DESC", "cond": "victoria and stage == 0"},
	{"id": "boss_slayer", "nombre_clave": "ACH_BOSS_NAME", "descripcion_clave": "ACH_BOSS_DESC", "cond": "victoria and stage == 4"},
	{"id": "clean_run", "nombre_clave": "ACH_CLEAN_NAME", "descripcion_clave": "ACH_CLEAN_DESC", "cond": "victoria and no_damage"},
	{"id": "time_300", "nombre_clave": "ACH_TIME_300_NAME", "descripcion_clave": "ACH_TIME_300_DESC", "cond": "time >= 300.0"},
	{"id": "crypto_500", "nombre_clave": "ACH_CRYPTO_500_NAME", "descripcion_clave": "ACH_CRYPTO_500_DESC", "cond": "crypto_run >= 500"},
]


## Ids whose condition holds for `ctx` (dict with the keys above).
static func evaluados(ctx: Dictionary) -> Array:
	var out: Array = []
	for a in LISTA:
		var cond: String = str(a["cond"])
		if _eval(cond, ctx):
			out.append(str(a["id"]))
	return out


static func _eval(cond: String, ctx: Dictionary) -> bool:
	# Mini-evaluador: solo comparaciones "campo op número/bool" unidas por "and".
	for parte in cond.split(" and "):
		parte = parte.strip_edges()
		if " >= " in parte:
			var k := parte.split(" >= ")[0]
			var v := float(parte.split(" >= ")[1])
			if float(ctx.get(k, 0)) < v:
				return false
		elif " == " in parte:
			var k := parte.split(" == ")[0]
			var raw := parte.split(" == ")[1]
			if raw == "true":
				if not bool(ctx.get(k, false)):
					return false
			elif raw == "false":
				if bool(ctx.get(k, false)):
					return false
			else:
				if int(ctx.get(k, 0)) != int(raw):
					return false
		else:
			return false
	return true
