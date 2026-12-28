extends RefCounted
## 在 game._spawn 的 setup 與倍率結算之後 attach。每幀於 f.tick 後、
## r11.after_tick 前呼叫 tick。沿用原本圍攻名額、逐格 tell / strike 與硬直。

const KEY := &"r26_combat"
const NAMES := ["落閂", "穿巷三釘", "追影雷", "燼花開"]
const REACH := [3.0, 6.6, 7.0, 7.6]
const RADII := [3.25, 1.28, 1.75, 1.48]
const WINDUP := [1.05, 0.92, 1.10, 1.18]
const REST := [2.35, 2.85, 3.10, 2.25]
const POWER := [1.40, 1.25, 1.30, 1.75]
const HEIGHT := 0.150 * 2.1

static func skill_name(index: int) -> String:
	return NAMES[index] if index >= 0 and index < NAMES.size() else ""

func attach(game, foe, spec: Dictionary) -> void:
	if foe.has_meta(KEY):
		return
	var k := int(spec.skill)
	assert(not skill_name(k).is_empty())
	# FOE.book 會共用怪物資料。只調整這一隻，避免其他怪也帶鑰匙或變大。
	foe.data = foe.data.duplicate(true)
	for trait_key in ["leap", "ram", "far"]:
		foe.data.erase(trait_key)
	foe.data.name = str(spec.name)
	foe.data.reach = REACH[k]
	foe.data.tell = WINDUP[k]
	foe.data.rest = REST[k]
	foe.data.tall = float(foe.data.tall) * 2.1
	foe.radius = clampf(float(foe.radius) * 2.1, 0.76, 1.28)
	foe.data.radius = foe.radius
	foe.look.foot_r = foe.radius
	foe.look.gild = 0.52
	foe.look.framing = 0 # SheetView.Framing.ORIGINAL，MOB 會把身高壓回 15%。
	_size(foe)
	var hp_scale := float(spec.get("hp_scale", 4.2))
	foe.hp_max *= hp_scale
	foe.hp *= hp_scale
	var state := {"id": str(spec.id), "role": str(spec.get("role", "守鑰者")),
			"skill": k, "entered": false, "centers": [], "marks": []}
	foe.set_meta(KEY, state)
	_enter(game, foe, state)

func _size(foe) -> void:
	var pixels := float(foe.room.standard_height) * HEIGHT
	var scale_per_meter := float(foe.look.book.ppm) / maxf(0.01, foe.room.metre(foe.spot))
	foe.look.size_k = pixels * scale_per_meter / maxf(1.0, foe.look.idle_px)

func _enter(game, foe, state: Dictionary) -> void:
	if state.entered or foe.spot.distance_squared_to(game.hero.spot) > 64.0:
		return
	state.entered = true
	foe.rest = maxf(1.35, foe.rest)
	game.fx.reveal_pillar(foe.spot, Color(1.0, 0.61, 0.19), 2.3, 0.85)
	game.fx.burst(foe.spot, Vector2.ZERO, "stone", 12, 1.1)
	game.fervor.message("%s・%s" % [state.role, foe.data.name], 1.35)

func _telegraph(game, foe, state: Dictionary) -> void:
	var k := int(state.skill)
	var axis: Vector2 = foe.face.normalized()
	if axis == Vector2.ZERO:
		axis = Vector2.RIGHT
	match k:
		0: # 以守鑰者起手的位置為圓心，往外退。
			state.centers = [foe.spot]
		1: # 鎖住起手方向，往側邊走。交疊處只受一次傷。
			for meters in [1.30, 3.55, 5.80]:
				state.centers.append(foe.spot + axis * meters)
		2: # 只記下起手那一刻的腳印。
			state.centers = [game.hero.spot]
		3: # 地獄王在隊長腳下落火，朝前後左右開四瓣，斜角留活路。
			var center: Vector2 = game.hero.spot
			state.centers = [center]
			for offset in [axis, -axis, axis.orthogonal(), -axis.orthogonal()]:
				state.centers.append(center + offset * 2.85)
	var delay := float(foe.data.tell) * float(game.growth.val("foe.tell", 1.0)) + 0.10
	for p: Vector2 in state.centers:
		game.fx.crack(p, RADII[k], delay)
		state.marks.append(game.fx.items.back())
	game.fervor.message("%s使出%s" % [foe.data.name, skill_name(k)], delay)

func _cancel(state: Dictionary) -> void:
	# 只撤掉這一隻的裂紋，其他敵人的預警照常。
	for mark in state.marks:
		if is_instance_valid(mark.n):
			mark.n.hide()
		mark.t = mark.life
	state.marks.clear()
	state.centers.clear()

func _impact(game, foe, state: Dictionary) -> void:
	var k := int(state.skill)
	var radius := float(RADII[k])
	var hit := false
	for p: Vector2 in state.centers:
		if k == 0:
			game.fx.slam(p, radius)
		elif k == 3:
			game.fx.lick(p, radius * 1.7)
		else:
			game.fx.bolt(p)
		hit = hit or game.hero.spot.distance_squared_to(p) <= radius * radius
	state.centers.clear()
	state.marks.clear()
	if not hit or game.hero.dead() or game.hero.safe():
		return
	var mod_key := "take.near" if k == 0 else "take.far"
	var amount := float(foe.data.power) * float(POWER[k]) * float(game.growth.val(mod_key, 1.0))
	var before := float(game.hero.hp)
	game.hero.hurt(amount, foe.spot, weakref(foe))
	if game.hero.hp < before:
		game.effects.was_hurt(foe, k != 0)

func tick(game, foe, dt: float) -> void:
	if not foe.has_meta(KEY):
		return
	var state: Dictionary = foe.get_meta(KEY)
	# 取代原本的咬擊，不得再由同一個命中幀派出一般攻擊。
	if foe.has_meta("bite"):
		foe.remove_meta("bite")
	if not foe.alive or game.hero.dead() or (foe.state != "tell" and foe.state != "strike"):
		if not state.centers.is_empty():
			_cancel(state)
		if not foe.alive or game.hero.dead():
			return
	if dt <= 0.0:
		return
	_size(foe)
	_enter(game, foe, state)
	if foe.state == "tell" and state.centers.is_empty():
		_telegraph(game, foe, state)
	elif foe.state == "strike" and foe.t >= 0.10 and not state.centers.is_empty():
		_impact(game, foe, state)
