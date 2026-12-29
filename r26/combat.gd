extends RefCounted

const KEY := &"r26_combat"
enum { TITLE, EVADE, REACH, RADIUS, WINDUP, REST, POWER, IMPACT, ORIGIN, ZONES }
const SKILLS := [
	["落閂","往外退",3.,3.25,1.05,2.35,1.40,"stone","foe",[[0,0]]],
	["穿巷三釘","往側邊閃",6.6,1.28,.92,2.85,1.25,"bolt","foe",[[1.3,0],[3.55,0],[5.8,0]]],
	["追影雷","離開腳下裂紋",7.,1.75,1.1,3.1,1.3,"bolt","hero",[[0,0]]],
	["燼花開","往斜角閃",7.6,1.48,1.18,2.25,1.75,"fire","hero",[[0,0],[2.85,0],[-2.85,0],[0,2.85],[0,-2.85]]],
	["剪影","往前鑽",6.,1.33,.94,2.35,1.3,"stone","hero",[[0,0],[.9,2],[.9,-2]]],
	["棺門","站在兩扇門中間",5.6,1.42,1.18,2.3,1.45,"stone","foe",[[2,1.95],[2,-1.95],[4.4,1.95],[4.4,-1.95]]],
	["紙傘雨","離開這排雨點",6.,1.18,1.15,2.4,1.28,"bolt","hero",[[0,0],[0,2.12],[0,-2.12]]],
	["碎晶巢","退到外側",3.6,1.64,1.12,2.6,1.36,"stone","foe",[[1.3,0],[3,1.15],[3,-1.15]]],
	["撞晶角","往斜後方閃",5.6,1.38,1.,2.3,1.41,"stone","foe",[[1.8,0],[4.2,0],[6,1.42],[6,-1.42]]],
	["泉眼","往兩側閃",6.,1.48,1.12,2.24,1.33,"bolt","hero",[[0,0],[-2.35,0]]],
	["斷流","留在水道中間",6.5,1.54,1.08,2.52,1.4,"stone","hero",[[0,2.1],[0,-2.1],[2.25,0]]],
	["火砧","繞到背後",3.25,1.74,1.05,2.3,1.42,"fire","foe",[[1.45,0],[1.15,-2],[1.15,2]]],
	["蜂火","別踩進火堆",6.,1.1,1.12,2.4,1.34,"fire","hero",[[0,0],[-1.55,1.65],[1.55,1.65],[1.55,-1.65],[-1.55,-1.65]]],
	["熱鍋","往前跑",4.6,1.78,1.2,2.48,1.36,"fire","hero",[[0,0],[2.6,1.5],[2.6,-1.5],[3.35,0]]],
	["扯帆","往後退",6.2,1.32,1.04,2.52,1.3,"bolt","hero",[[0,0],[-1.5,1.72],[-1.5,-1.72],[-3.2,0]]],
	["羊角雷","穿過雙角空隙",5.5,1.34,1.14,2.34,1.4,"bolt","foe",[[1.48,0],[3.52,1.8],[3.52,-1.8],[5.6,2.4],[5.6,-2.4]]],
	["錯星","往側邊閃",6.6,1.28,1.08,2.3,1.41,"bolt","hero",[[0,0],[1.6,1.5],[-1.6,-1.5]]],
	["勾魂鐮","靠近鐮柄",4.4,1.55,1.16,2.5,1.36,"stone","foe",[[3.7,0],[3,2.3],[3,-2.3]]],
	["蛇行","離開彎路",6.8,1.36,1.04,2.33,1.36,"bolt","foe",[[1.6,-.8],[3.33,.8],[5.06,-.8],[6.79,.8]]],
	["冰刺","斜著穿過去",5.6,1.14,1.08,2.4,1.41,"stone","hero",[[0,0],[-2.05,0],[2.05,0],[0,-2.05],[0,2.05]]],
	["縫雪","向兩旁閃",6.,1.52,1.2,2.45,1.42,"bolt","hero",[[0,0],[2.6,0],[-2.6,0]]],
	["冷息","退開扇面",4.5,1.42,1.15,2.33,1.4,"stone","foe",[[1.75,0],[3.8,0],[3.25,2.3],[3.25,-2.3]]],
	["斷獄","躲過兩道鎖鏈",6.5,1.24,1.18,2.35,1.45,"stone","hero",[[0,0],[-2,0],[2,0],[2,-2],[0,-2]]],
	["離席曲","退到後排",6.5,1.3,1.26,2.48,1.45,"bolt","hero",[[0,0],[0,-2.2],[0,2.2],[-2.2,-1.1],[-2.2,1.1]]],
	["王冠焚城","往兩側的缺口閃",5.4,1.58,1.3,2.45,1.5,"fire","foe",[[1.7,0],[4.45,0],[5.25,2.4],[5.25,-2.4],[1.15,3.65],[1.15,-3.65]]]
]
const HEIGHT := 0.150 * 2.1

static func skill_name(index: int) -> String:
	return SKILLS[index][TITLE] if index >= 0 and index < SKILLS.size() else ""

func attach(game, foe, spec: Dictionary) -> void:
	if foe.has_meta(KEY):
		return
	var k := int(spec.skill)
	assert(not skill_name(k).is_empty())
	var skill: Array = SKILLS[k]
	foe.data = foe.data.duplicate(true)
	for trait_key in ["leap", "ram", "far"]:
		foe.data.erase(trait_key)
	foe.data.name = str(spec.name)
	foe.data.reach = skill[REACH]
	foe.data.tell = skill[WINDUP]
	foe.data.rest = skill[REST]
	foe.data.tall = float(foe.data.tall) * 2.1
	foe.radius = clampf(float(foe.radius) * 2.1, 0.76, 1.28)
	foe.data.radius = foe.radius
	foe.look.foot_r = foe.radius
	foe.look.gild = 0.52
	foe.look.framing = 0 # SheetView.Framing.ORIGINAL，MOB 會把身高壓回 15%。
	_size(foe)
	var hp_scale := float(spec.get("hp_scale", 4.2))
	if k >= 4:
		var base: Dictionary = game.FOE.book[foe.kind]
		hp_scale *= 420.0 / maxf(1., float(base.hp))
		foe.data.power *= 12.0 / maxf(1., float(base.power))
		foe.set_meta("r24_rank","elite")
	if game.iron.active:
		foe.data.rest *= .78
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
	var skill: Array = SKILLS[k]
	var origin: Vector2 = game.hero.spot if skill[ORIGIN]=="hero" else foe.spot
	for offset in skill[ZONES]:
		var point: Vector2 = origin + axis * float(offset[0]) + axis.orthogonal() * float(offset[1])
		if k<4 or not foe.room.blocked(point, .1):
			state.centers.append(point)
	if state.centers.is_empty():state.centers.append(foe.spot)
	var delay := float(foe.data.tell) * float(game.FOE.tell_k) + .10
	foe.look.rate = foe.look.length("tell") / maxf(.01,delay-.1)
	for p: Vector2 in state.centers:
		game.fx.crack(p, skill[RADIUS], delay)
		state.marks.append(game.fx.items.back())
	game.fervor.warn("%s　%s" % [skill_name(k), skill[EVADE]], delay)

func _cancel(state: Dictionary) -> void:
	for mark in state.marks:
		if is_instance_valid(mark.n):
			mark.n.hide()
		mark.t = mark.life
	state.marks.clear()
	state.centers.clear()

func _impact(game, foe, state: Dictionary) -> void:
	var k := int(state.skill)
	var skill: Array = SKILLS[k]
	var radius := float(skill[RADIUS])
	var hit := false
	for p: Vector2 in state.centers:
		if skill[IMPACT] == "stone":
			game.fx.slam(p, radius)
		elif skill[IMPACT] == "fire":
			game.fx.lick(p, radius * 1.7)
		else:
			game.fx.bolt(p)
		hit = hit or game.hero.spot.distance_squared_to(p) <= radius * radius
	state.centers.clear()
	state.marks.clear()
	if not hit or game.hero.dead() or game.hero.safe():
		return
	var mod_key := "take.near" if k == 0 else "take.far"
	var amount := float(foe.data.power) * float(skill[POWER]) * float(game.growth.val(mod_key, 1.0))
	var before := float(game.hero.hp)
	game.hero.hurt(amount, foe.spot, weakref(foe))
	if game.hero.hp < before:
		game.effects.was_hurt(foe, k != 0)

func tick(game, foe, dt: float) -> void:
	if not foe.has_meta(KEY):
		return
	var state: Dictionary = foe.get_meta(KEY)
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
