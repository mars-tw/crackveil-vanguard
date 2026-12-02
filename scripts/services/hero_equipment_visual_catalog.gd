extends RefCounted

# R75: Resolves the Captain's equipped gear, SSS cards, and pets into live visual styling
# for the Hero Equipment Visual Rig (weapon blade, armor wings/shield, boots trail, spirit companions)
# and blade-wave attack colors.

const GACHA := preload("res://scripts/services/gacha_catalog.gd")

static func resolve_from_meta(meta: Node) -> Dictionary:
	var profile := {
		"has_core": false,
		"core_id": "",
		"core_color": Color(0.45, 0.92, 1.0),
		"core_accent": Color(1.0, 0.98, 0.88),
		"core_rarity": "N",
		"core_element": "default",
		"core_scale": 1.0,
		"has_guard": false,
		"guard_id": "",
		"guard_color": Color(0.42, 0.86, 1.0),
		"guard_rarity": "N",
		"guard_element": "default",
		"guard_style": "none",
		"has_boots": false,
		"boots_id": "",
		"boots_color": Color(0.55, 0.95, 1.0),
		"boots_rarity": "N",
		"companions": [],
	}
	if meta == null:
		return profile

	var equipped_gear: Array = meta.get("gacha_gear_equipped") if meta.get("gacha_gear_equipped") is Array else []
	for gid_v in equipped_gear:
		var gid := str(gid_v)
		var def := GACHA.relic(gid)
		if def.is_empty():
			continue
		var slot := str(def.get("slot", "core"))
		var rarity := str(def.get("rarity", "R"))
		var elem := _infer_element(gid, def)
		var col := _element_or_rarity_color(elem, rarity)
		match slot:
			"core":
				profile["has_core"] = true
				profile["core_id"] = gid
				profile["core_color"] = col
				profile["core_accent"] = Color(1.0, 0.88, 0.96) if elem == "dark" else Color(1.0, 0.98, 0.82)
				profile["core_rarity"] = rarity
				profile["core_element"] = elem
				profile["core_scale"] = 1.38 if rarity == "SSS" else (1.24 if rarity == "SSR" else (1.12 if rarity == "SR" else 1.0))
			"guard":
				profile["has_guard"] = true
				profile["guard_id"] = gid
				profile["guard_color"] = col
				profile["guard_rarity"] = rarity
				profile["guard_element"] = elem
				if elem == "dark" or rarity == "SSS" and elem == "dark":
					profile["guard_style"] = "dark_wings"
				elif elem == "light" or rarity in ["SSS", "SSR"]:
					profile["guard_style"] = "angel_wings"
				else:
					profile["guard_style"] = "shield_ring"
			"boots":
				profile["has_boots"] = true
				profile["boots_id"] = gid
				profile["boots_color"] = col
				profile["boots_rarity"] = rarity

	# Also check SSS/Limited followers so they appear as orbiting spirit companions + tint blade if no core equipped
	var equipped_followers: Array = meta.get("gacha_followers_equipped") if meta.get("gacha_followers_equipped") is Array else []
	var comps: Array[Dictionary] = []
	for fid_v in equipped_followers:
		var fid := str(fid_v)
		var def := GACHA.relic(fid)
		if def.is_empty():
			continue
		var rarity := str(def.get("rarity", "R"))
		var elem := _infer_element(fid, def)
		var col := _element_or_rarity_color(elem, rarity)
		comps.append({
			"id": fid,
			"name": str(def.get("name", "")),
			"rarity": rarity,
			"element": elem,
			"color": col,
		})
		if not bool(profile["has_core"]) and rarity in ["SSS", "SSR"]:
			profile["core_color"] = col
			profile["core_element"] = elem
			profile["core_scale"] = 1.25 if rarity == "SSS" else 1.12
	profile["companions"] = comps
	return profile


static func _infer_element(item_id: String, def: Dictionary) -> String:
	var explicit := str(def.get("element", ""))
	if explicit != "":
		return explicit
	if item_id.contains("dark") or item_id.contains("abyss") or item_id.contains("void") or item_id.contains("eclipse"):
		return "dark"
	if item_id.contains("light") or item_id.contains("celestial") or item_id.contains("star") or item_id.contains("crown"):
		return "light"
	if item_id.contains("ember") or item_id.contains("fire") or item_id.contains("phoenix"):
		return "fire"
	if item_id.contains("frost") or item_id.contains("ice"):
		return "frost"
	if item_id.contains("thunder") or item_id.contains("storm"):
		return "storm"
	return "default"


static func _element_or_rarity_color(elem: String, rarity: String) -> Color:
	match elem:
		"dark":
			return Color(0.84, 0.36, 1.0)
		"light":
			return Color(1.0, 0.88, 0.36)
		"fire":
			return Color(1.0, 0.46, 0.22)
		"frost":
			return Color(0.42, 0.88, 1.0)
		"storm":
			return Color(0.55, 0.78, 1.0)
	match rarity:
		"SSS":
			return Color(1.0, 0.42, 0.62)
		"SSR":
			return Color(1.0, 0.82, 0.32)
		"SR":
			return Color(0.78, 0.54, 1.0)
		"R":
			return Color(0.38, 0.82, 1.0)
		_:
			return Color(0.58, 0.92, 1.0)
