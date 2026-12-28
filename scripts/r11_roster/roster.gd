extends RefCounted
## 僅於進一般房時讀取配表。原版 SheetView 仍在單隻怪出生時才載入該圖集。
const DATA := "res://data/r11/"
var _extra: Dictionary = {}
var _stages: Dictionary = {}
var _variants: Dictionary = {}
var _epoch := 0
var active := false
var extra_ids: Array = []

func reset() -> void:
	_epoch += 1
	_variants = {}
	active = false
	extra_ids.clear()

static func _read(path: String) -> Dictionary:
	var obj = JSON.parse_string(FileAccess.get_file_as_string(path))
	return obj if obj is Dictionary else {}

func _has_sheet(species: String) -> bool:
	return FileAccess.file_exists("res://art/monsters/" + species + "/sheet.json")

func enter(n: int, index: int, base_room: Dictionary, book: Dictionary) -> Array:
	reset()
	var original: Array = base_room.waves
	if _stages.is_empty():
		_stages = _read(DATA + "stages.json")
		_extra = _read(DATA + "foes.json")
	var rooms: Array = _stages.get(str(n), {}).get("rooms", [])
	if index < 0 or index >= rooms.size():
		return original
	var config: Dictionary = rooms[index]
	if config.room != base_room.room or config.waves.size() != original.size():
		return original
	if book.is_empty():
		book.merge(_read("res://data/foes.json"))
	if book.is_empty():
		return original

	for j in original.size():
		var incoming: Dictionary = config.waves[j]
		var old: Dictionary = original[j]
		if incoming.at != old.at:
			return original
		var delta := 0
		for k in old:
			if k == "at":
				continue
			if k.begins_with("r9_e") and old[k] != incoming.get(k, 0):
				return original
			delta -= int(old[k])
		for k in incoming:
			if k == "at":
				continue
			if k.begins_with("r9_e") and incoming[k] != old.get(k, 0):
				return original
			delta += int(incoming[k])
			var d: Dictionary = _extra.get(k, book.get(k, {}))
			if d.is_empty():
				return original
			var child: String = config.variants.get(k, {}).get("spawn", d.get("spawn", ""))
			if child != "" and not (_extra.has(child) or book.has(child)):
				return original
		if delta != 0:
			return original
	for species in config.load:
		if species.begins_with("r11_") or species.begins_with("r9_"):
			if not _has_sheet(species):
				return original
	book.merge(_extra, true)
	_variants = config.variants
	for k in config.load:
		if _extra.has(k):
			extra_ids.append(k)
	active = true
	return config.waves

func configure(f) -> void:
	if not active or (not _extra.has(f.kind) and not _variants.has(f.kind)):
		return
	# 不改 FOE.book 或跨房共用的 Dictionary。
	f.data = f.data.merged(_variants.get(f.kind, {}), true)
	if _variants.has(f.kind):
		for field in ["leap", "block", "ram", "far"]:
			if not _variants[f.kind].has(field):
				f.data.erase(field)
	f.set_meta("r11", true)

func _projectile(game, f) -> void:
	var aim: Vector2 = game.hero.spot
	var origin: Vector2 = f.look.point("lamp") + f.position
	var damage := float(f.data.power)
	var mark := _epoch
	game.fx.lob(origin, aim, func():
		if mark != _epoch:
			return
		game.fx.slam(aim, 1.0)
		if game.hero.dead() or game.hero.safe() or game.hero.spot.distance_to(aim) > 1.0:
			return
		game.hero.hurt(damage * game.growth.val("take.far", 1.0), aim)
		game.effects.was_hurt(null, true)
	)

func _support(game, f) -> void:
	var target = null
	var lowest := 1.0
	for other in game.foes:
		if other == f or other == game.boss or not other.alive or other.hp_max <= 0:
			continue
		if f.spot.distance_to(other.spot) > f.data.aid_radius:
			continue
		var ratio: float = other.hp / float(other.hp_max)
		if ratio < lowest:
			lowest = ratio
			target = other
	if target == null:
		_projectile(game, f)
		return
	target.hp = minf(target.hp_max, target.hp + target.hp_max * f.data.heal_fraction)
	game.fx.mend(target.spot)

func _summon(game, f) -> void:
	var spent := int(f.get_meta("r11_children", 0))
	if spent >= int(f.data.limit) or game.alive() >= 24:
		_projectile(game, f)
		return
	var flank: Vector2 = f.face.orthogonal() * (1.25 if spent == 0 else -1.25)
	var at: Vector2 = game.room.keep_inside(f.spot + flank, 0.65)
	var before: int = game.foes.size()
	game._spawn([f.data.spawn, at, "rush", game.clock + 0.65])
	if game.foes.size() <= before:
		return
	var child = game.foes.back()
	# 召喚物要打倒才算清場，但不重複取得擊殺或掉落。
	child.set_meta("counted", true)
	child.set_meta("r11_minion", true)
	f.set_meta("r11_children", spent + 1)
	game.fx.slam(at, 0.9)

## 在 f.tick 後、舊版 bite 分支之前呼叫。動作進 strike 才結算；衝鋒仍交給原本的碰撞分支。
func after_tick(game, f) -> void:
	if not f.has_meta("r11"):
		return
	if not f.alive or f.state != "strike":
		f.dash = Vector2.ZERO
		if f.has_meta("bite"):
			f.remove_meta("bite")
		if not f.alive and f.state == "strike" and f.gone >= 0.20:
			f._go("death")
			f.gone = 0.0
		return
	if not f.has_meta("bite"):
		return
	f.remove_meta("bite")
	if game.hero.dead():
		return
	match f.data.role:
		"melee":
			var v: Vector2 = game.hero.spot - f.spot
			if v.length() < f.data.reach + 0.35 and v.normalized().dot(f.face) > 0.2:
				game._bitten(f)
		"ranged":
			_projectile(game, f)
		"charge":
			pass
		"support":
			if f.data.has("slow"):
				var v: Vector2 = game.hero.spot - f.spot
				if not game.hero.safe() and v.length() < f.data.reach + 0.35 and v.normalized().dot(f.face) > 0.2:
					game._bitten(f)
					game.hero.chill(f.data.slow[0], f.data.slow[1] * game.growth.val("slow.time", 1.0))
			else:
				_support(game, f)
		"burst":
			game.fx.slam(f.spot, f.data.blast_radius)
			if game.hero.spot.distance_to(f.spot) <= f.data.blast_radius:
				game._bitten(f)
			f.hp = 0.0
			f.alive = false
			f.gone = 0.0
		"summon":
			_summon(game, f)
