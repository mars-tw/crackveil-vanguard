extends RefCounted
signal resolved(summary: String)

const MAX_ENERGY := 100.0
const REGEN := 10.0
const ACT := "cast_r25"
const CONTACT := {"atk1":7, "atk2":7, "atk3":12, "skill":15, "dodge":9, "guard":3}
const CUES := {
	"vanguard": [
		["atk1", 4, 9, "swing_light", "oil_fire", "fire", "wave"],
		["atk3", 9, 16, "swing_heavy", "heavy_bronze", "blood", "shards"],
		["atk2", 4, 10, "swing_light", "dash_cut", "blood", "fork"],
		["atk2", 6, 13, "equip", "bell_break", "ice", "fork"],
		["atk1", 3, 9, "equip", "swing_light", "holy", "wave"],
		["atk3", 11, 21, "swing_heavy", "heavy_stone", "fire", "slam"],
		["guard", 4, 11, "block", "bell_big", "holy", "ward"],
		["guard", 5, 12, "block", "hit_bronze", "ice", "shards"],
		["guard", 6, 14, "equip", "spin_land", "poison", "ward"],
		["skill", 8, 17, "spin_start", "block", "electric", "ring"],
		["guard", 7, 14, "lamp_throw", "seal_done", "holy", "pillar"],
		["guard", 9, 18, "heavy_stone", "bell_big", "ice", "ward"],
		["run", 5, 10, "dash_start", "dash_cut", "fire", "trail"],
		["atk1", 6, 13, "lamp_throw", "hit_bronze", "electric", "tether"],
		["run", 7, 14, "dash_start", "heavy_bronze", "fire", "shards"],
		["atk3", 10, 20, "swing_heavy", "floor_crack", "blood", "slam"],
		["dodge", 5, 11, "dodge", "swing_light", "shadow", "trail"],
		["run", 8, 17, "dash_start", "wall_break", "holy", "slam"],
		["atk2", 6, 14, "lamp_throw", "lamp_burst", "fire", "pillar"],
		["guard", 6, 15, "bell_mid", "spin_start", "holy", "ring"],
		["guard", 8, 16, "swing_light", "bell_mid", "blood", "pillar"],
		["atk1", 5, 13, "oil_fire", "brazier", "fire", "tether"],
		["skill", 8, 18, "heavy_bronze", "bell_small", "fire", "ring"],
		["skill", 11, 23, "spin_start", "seal_done", "holy", "sun"]
	],
	"necromancer": [
		["skill_1", 16, 25, "floor_crack", "hit_stone", "shadow", "stake"],
		["skill_3", 13, 20, "block", "heavy_stone", "shadow", "ward"],
		["attack_1", 6, 12, "dash_start", "hit_stone", "blood", "trail"],
		["attack_2", 8, 16, "spin_start", "swing_light", "shadow", "fan"],
		["skill_1", 16, 27, "bell_mid", "heavy_bronze", "blood", "stake"],
		["skill_4", 12, 28, "bell_big", "wall_break", "shadow", "sun"],
		["skill_2", 9, 15, "swing_light", "floor_crack", "ice", "stake"],
		["attack_1", 6, 11, "dash_cut", "hit_stone", "ice", "trail"],
		["attack_2", 8, 14, "swing_heavy", "dash_cut", "blood", "tether"],
		["attack_3", 11, 20, "heavy_stone", "bell_break", "shadow", "shards"],
		["skill_2", 9, 17, "floor_crack", "spin_land", "blood", "fan"],
		["skill_1", 16, 29, "bell_small", "pillar_break", "ice", "pillar"],
		["skill_3", 13, 24, "brazier", "oil_fire", "poison", "tether"],
		["attack_2", 8, 13, "lamp_throw", "bell_break", "poison", "shards"],
		["skill_1", 16, 24, "spin_start", "lamp_throw", "poison", "fan"],
		["skill_3", 13, 22, "floor_crack", "swing_heavy", "blood", "cage"],
		["skill_3", 13, 25, "oil_fire", "floor_crack", "poison", "ring"],
		["attack_3", 11, 23, "bell_warn", "bell_big", "poison", "sun"],
		["skill_4", 12, 26, "swing_light", "seal_done", "shadow", "drain"],
		["skill_1", 16, 26, "brazier", "lamp_burst", "shadow", "pillar"],
		["attack_1", 6, 13, "bell_small", "block", "shadow", "twin"],
		["attack_2", 8, 15, "dash_cut", "swing_heavy", "shadow", "fork"],
		["skill_3", 13, 23, "pillar_break", "heavy_stone", "ice", "cage"],
		["skill_4", 12, 29, "bell_big", "bell_break", "blood", "drain"]
	],
	"storm": [
		["skill_1", 8, 15, "bell_small", "dash_cut", "electric", "chain"],
		["attack_1", 6, 11, "lamp_throw", "bell_small", "electric", "stake"],
		["attack_2", 8, 14, "dash_cut", "spin_land", "electric", "fork"],
		["skill_1", 8, 17, "spin_start", "bell_small", "electric", "cage"],
		["attack_2", 8, 16, "bell_small", "bell_mid", "electric", "twin"],
		["skill_1", 8, 20, "dash_start", "spin_land", "ice", "chain"],
		["skill_2", 15, 24, "bell_mid", "floor_crack", "electric", "bolt"],
		["attack_3", 11, 19, "swing_heavy", "bell_big", "ice", "slam"],
		["attack_3", 11, 22, "heavy_bronze", "floor_crack", "electric", "slam"],
		["skill_2", 15, 28, "bell_mid", "seal_done", "electric", "pillar"],
		["skill_3", 11, 21, "spin_start", "bell_mid", "ice", "ring"],
		["skill_2", 15, 29, "bell_big", "pillar_break", "holy", "bolt"],
		["skill_3", 11, 18, "lamp_throw", "spin_land", "electric", "orb"],
		["skill_3", 11, 20, "spin_start", "bell_big", "holy", "orbit"],
		["skill_1", 8, 18, "bell_small", "heavy_bronze", "holy", "cage"],
		["skill_3", 11, 22, "bell_mid", "bell_break", "ice", "prism"],
		["skill_2", 15, 26, "spin_start", "lamp_burst", "holy", "fan"],
		["skill_3", 11, 23, "bell_big", "seal_done", "electric", "sun"],
		["skill_4", 6, 10, "dodge", "bell_small", "electric", "trail"],
		["skill_4", 6, 13, "dash_start", "swing_light", "electric", "fan"],
		["attack_2", 8, 17, "spin_start", "wall_break", "ice", "twin"],
		["skill_4", 6, 14, "dodge", "spin_start", "shadow", "orb"],
		["attack_3", 11, 21, "dash_cut", "bell_break", "electric", "shards"],
		["skill_4", 6, 11, "dash_start", "bell_mid", "holy", "trail"]
	]
}

const VOCAB := {
	"necromancer":{"skill_1":"summon", "skill_2":"bone_spear", "skill_3":"corrosion", "skill_4":"drain"},
	"storm":{"skill_1":"chain", "skill_2":"bolt", "skill_3":"orb", "skill_4":"blink"}
}

class Manual extends "res://r15/talents.gd":
	func _amount(foe: Dictionary, form: Dictionary, count: int, power: float) -> int:
		var base := super._amount(foe, form, count, power)
		var amount := maxi(1, roundi(base * float(foe.get("vulnerability", 1.0))))
		return foe.game.direct_damage(amount) if foe.has("game") else amount

var energy := MAX_ENERGY
var reason := ""
var channel_id := ""
var _rules := Manual.new()
var _cool := {}
var _mods := {}
var _pending := {}
var _channel := {}
var _spirits := []
var _room_id := 0
const BUFFER := 0.24
var _next := {}
var _durations := {}

func duration(id: String) -> float:
	return float(_durations.get(id, remaining(id)))

func cancel_input() -> void:
	_next.clear()
	release()

func lift(id: String, canceled: bool) -> void:
	if _next.get("id","") == id and (canceled or _next.node.mode == "channel"):
		_next.clear()
	if channel_id == id:
		release()

func request(node: Dictionary, v: int, mods: Dictionary, c: Dictionary, fx: Variant) -> Dictionary:
	if fx != null and _same_field(fx):
		var h: Variant = fx.game.hero
		var delay := remaining(node.id)
		if h.act == ACT and h.busy():
			delay = maxf(delay, (h.moves[ACT].free - h.act_t) / h.act_rate)
		if delay > 0.0 and delay <= BUFFER and not h.spell_buffered and energy >= node.cost \
				and (not h.busy() or h.act == ACT or h.act.begins_with("atk")) \
				and (_pending.is_empty() or _pending.n.id != node.id):
			reason = ""
			_next = {"node":node,"id":node.id,"v":v,"mods":mods,"aim":c.get("aim",Vector2.ZERO),"ttl":BUFFER}
			return {"summary":"接著施放%s" % node.name, "queued":true}
	var result := cast(node, v, mods, c, fx)
	if not result.is_empty():
		_next.clear()
	return result

func _try_next(dt: float, fx: Variant) -> void:
	if _next.is_empty():
		return
	var h: Variant = fx.game.hero
	if h.act in ["dodge","hurt","fall"] or h.spell_buffered:
		_next.clear()
		reason = "接技中斷，請再按一次。"
		resolved.emit(reason)
		return
	_next.ttl -= dt
	if (h.busy() and h.act == ACT) or remaining(_next.id) > 0.0 or not _pending.is_empty():
		if _next.ttl < -0.00001:
			_next.clear()
			reason = "接技中斷，請再按一次。"
			resolved.emit(reason)
		return
	var q := _next
	_next = {}
	var result := cast(q.node, q.v, q.mods, {"aim":q.aim}, fx)
	resolved.emit(result.get("summary", reason))

func remaining(id: String) -> float:
	return float(_cool.get(id, 0.0))

func configure(mods: Dictionary) -> void:
	_mods = mods.duplicate()

func release() -> void:
	channel_id = ""
	_channel.clear()

func clear_field() -> void:
	cancel_input()
	_pending.clear()
	_spirits.clear()
	_room_id = 0

func _refuse(msg: String) -> Dictionary:
	reason = msg
	return {}

func _same_field(fx: Variant) -> bool:
	var g: Variant = fx.game
	if not g.in_combat() or g.hero.dead() or not is_instance_valid(g.room):
		clear_field()
		return false
	var id: int = g.room.get_instance_id()
	if id != _room_id:
		clear_field()
		_room_id = id
	return true

func cast(node: Dictionary, v: int, mods: Dictionary, c: Dictionary, fx: Variant = null) -> Dictionary:
	reason = ""
	var job := str(node.get("job", ""))
	var i := int(node.get("index", -1))
	if v < 0 or v >= 4 or i < 0 or i >= CUES.get(job, []).size() or node.get("variants", []).size() != 4:
		return _refuse("請先選一招和變化。")
	if (fx != null and not _same_field(fx)) or float(c.get("hp", 1)) <= 0:
		return _refuse("現在無法出招。")
	if not _pending.is_empty():
		return _refuse("上一招還沒打出去。")
	if remaining(node.id) > 0.0:
		return _refuse("再等 %.1f 秒。" % (ceilf(remaining(node.id) * 10.0) / 10.0))
	if energy < node.cost:
		return _refuse("技能能量不夠，還差 %d 點。" % ceili(node.cost - energy))
	var form: Dictionary = node.variants[v]
	var face: Vector2 = c.get("facing", Vector2.RIGHT)
	var enemies: Array = c.get("enemies", [])
	if fx != null:
		var hero: Variant = fx.game.hero
		if hero.class_id != job:
			return _refuse("請選目前職業的招式。")
		if hero.spell_buffered or (hero.busy() and not hero.act.begins_with("atk")):
			return _refuse("等動作結束再按。")
		enemies = _near(fx, hero.spot, maxf(3.0, float(form.range)))
		var stick: Vector2 = c.get("aim", Vector2.ZERO)
		face = stick.normalized() if stick.length() > .12 else hero.facing
		if stick.length() <= .12 or (node.mode not in ["dash","summon"] and _rules._targets(enemies, face, form).is_empty()):
			face = _aim(enemies, face, float(form.range))
	if face.is_zero_approx():
		face = Vector2.RIGHT
	face = face.normalized()
	if node.mode not in ["summon", "dash"] and _rules._targets(enemies, face, form).is_empty():
		if node.mode != "area" or _rules._targets(enemies, face, {"shape":"ring", "range":3.0}).is_empty():
			return _refuse("打不到敵人，靠近一點或換個方向。")
	configure(mods)
	release()
	if node.mode == "channel":
		channel_id = node.id
	var cue: Array = CUES[job][i]
	var move := {"n":node, "v":v, "face":face, "cue":cue, "mods":_mods}
	if fx == null:
		return _land(move, c, null)
	var h: Variant = fx.game.hero
	var speed := 1.0 + 0.045 * v
	if job != "vanguard":
		speed *= float({"dash":1.45, "area":1.2, "control":1.25, "summon":1.28}.get(node.mode, 1.0))
	var limit: float = {"dash":.125,"channel":.15,"area":.175,"control":.17,"summon":.20,"burst":.22}[node.mode]
	speed = maxf(speed, cue[1] / (30.0 * limit))
	var hit: float = cue[1] / (30.0 * speed)
	var playback := speed
	if job == "vanguard":
		playback *= float(CONTACT[cue[0]]) / cue[1] if CONTACT.has(cue[0]) else 1.7
	h.moves[ACT] = {"clip":cue[0], "speed":playback, "free":cue[2] / (30.0 * speed),
		"hit":[], "land":hit, "chain":99.0, "signature":str(node.id), "mode":node.mode}
	h._begin(ACT, face, minf(0.05, hit * .30))
	move.hit = hit
	_pending = move
	fx.game.fx.impact.prepare(move, h.spot, hit / h.act_rate)
	var ears: Node = fx.game.get_node_or_null("/root/Ears")
	var layered := false
	if ears and job=="vanguard":
		var onset:String={"dash":"dash_start","control":"atk2","burst":"atk3","area":"atk1","summon":"lamp_throw","channel":"skill"}[node.mode]
		layered=ears.extra.play("hero",job,onset,-6.0)
	elif ears and VOCAB.has(job) and VOCAB[job].has(cue[0]):
		layered = ears.extra.play("hero", job, VOCAB[job][cue[0]], -4.0)
	elif ears and str(cue[0]).begins_with("attack_"):
		layered=ears.extra.play("hero",job,"atk"+str(cue[0]).right(1),-6.0)
	_sound(fx, cue[3], -9.0 if layered else -4.0)
	return {"summary":"施放%s" % node.name, "pending":true, "id":node.id}

func tick(dt: float, c: Dictionary, fx: Variant = null) -> void:
	if dt <= 0.0:
		return
	if fx != null:
		if not _same_field(fx):
			return
	else:
		c.clock = float(c.get("clock", 0)) + dt
		if float(c.get("shield_end", INF)) <= c.clock:
			c.shield = 0
		if float(c.get("hp", 1)) <= 0:
			clear_field()
			return
	energy = minf(MAX_ENERGY, energy + REGEN * dt * float(_mods.get("regen", 1.0)))
	_cut(dt * (fx.game.growth.val("cool.rate", 1.0) if fx != null else 1.0))
	for s in _spirits.duplicate():
		s.wait -= dt
		while s.wait <= 0.00001 and s.left > 0:
			_spirit_hit(s, c, fx)
			s.wait += 0.8
			s.left -= 1
		if s.left <= 0:
			_spirits.erase(s)
	if fx != null and fx.game.hero.act in ["dodge", "hurt", "fall"]:
		release()
	if not _channel.is_empty():
		_channel.wait -= dt
		while _channel.wait <= 0.00001 and _channel.left > 0:
			_sustain(_channel, c, fx)
			_channel.wait += 0.4
			_channel.left -= 1
		if _channel.left <= 0:
			release()
	if fx != null:
		_try_next(dt, fx)
	if fx == null or _pending.is_empty():
		return
	var h: Variant = fx.game.hero
	if h.act != ACT:
		_pending.clear()
		release()
		reason = "動作中斷，沒扣能量。"
		resolved.emit(reason)
	elif h.act_t + dt * h.act_rate + 0.00001 >= _pending.hit:
		var move := _pending
		_pending = {}
		var result := _land(move, c, fx)
		resolved.emit(result.get("summary", reason))

func _cut(seconds: float) -> void:
	for id in _cool.keys():
		_cool[id] -= seconds
		if _cool[id] <= 0.00001:
			_cool.erase(id)

func _aim(enemies: Array, face: Vector2, reach: float) -> Vector2:
	var nearest := reach * reach
	for actor in enemies:
		var gap: Vector2 = actor.at
		if actor.hp > 0 and gap.length_squared() <= nearest and not gap.is_zero_approx():
			face = gap.normalized()
			nearest = gap.length_squared()
	return face

func _near(fx: Variant, origin: Vector2, reach: float) -> Array:
	var out := []
	for f in fx._near(origin, reach):
		out.append({"at":f.spot - origin, "hp":f.hp, "max_hp":f.hp_max,
			"boss":f == fx.game.boss, "actor":f, "game":fx.game, "vulnerability":fx.vuln(f)})
	return out

func _land(move: Dictionary, c: Dictionary, fx: Variant) -> Dictionary:
	var n: Dictionary = move.n
	var v: int = move.v
	var form: Dictionary = n.variants[v]
	var face: Vector2 = move.face
	var key := int(move.mods.get("key", -1))
	var world := c.duplicate()
	world.enemies = c.get("enemies", [])
	if fx != null:
		var g: Variant = fx.game
		var h: Variant = g.hero
		var base: float = maxf(1.0, float(h.moves.skill.power))
		world = {"clock":fx.clock, "hp":h.hp, "max_hp":h.hp_max, "shield":g.perks.shield,
			"enemies":_near(fx, h.spot, maxf(3.0, float(form.range))), "spot":h.spot,
			"power":fx.power() * g.growth.val("skill.power", base) / base * g.perks.skill_power()}
	elif world.get("fury", 0.0) > world.get("clock", 0.0):
		world.power = float(world.get("power", 52)) * 1.2
	var base_power := float(world.get("power", 52)) * float(move.mods.get("power", 1.0))
	world.power = base_power * (1.6 if n.mode == "burst" else 1.0)
	world.facing = face
	world.ready = {} # R15 舊自動技仍有自己的事件冷卻。
	var start: Vector2 = world.get("spot", Vector2.ZERO)
	var before := []
	for e in world.enemies:
		before.append(e.hp)
	var result: Dictionary = _rules._cast(n, v, world, fx)
	if fx!=null and move.cue[5]=="fire" and fx.game.journey.surface():
		fx.game.journey.note(fx.game.journey.quest.skill(fx.game,"fire",start))
	var hits := []
	var damage := int(result.get("damage", 0))
	var primary := not result.is_empty()
	for i in world.enemies.size():
		var row: Dictionary = world.enemies[i]
		if row.hp >= before[i]:
			continue
		hits.append(row)
		if n.mode == "control" and row.hp > 0 and not row.get("boss", false):
			row.stun = float(world.get("clock", 0.0)) + 1.0
			if fx != null:
				row.actor.stun = maxf(1.0, row.actor.stun)
	if n.mode == "area":
		for row in _rules._targets(world.enemies, face, {"shape":"ring", "range":3.0}).slice(0, 6):
			var dealt := _bonus(row, roundi(base_power * 0.30), start, fx)
			damage += dealt
			if dealt > 0 and not hits.has(row):
				hits.append(row)
	if key == 0:
		for i in world.enemies.size():
			var row: Dictionary = world.enemies[i]
			if row.hp > 0 and row.hp < before[i]:
				var echo := maxi(1, roundi((before[i] - row.hp) * 0.5))
				damage += _bonus(row, echo, start, fx)
	var to := start
	if n.mode == "dash":
		to = _dash(start, face, world.enemies, c, fx)
	if hits.is_empty() and n.mode != "summon" and to.is_equal_approx(start):
		release()
		return _refuse("前方有障礙，換個方向衝。" if n.mode == "dash" else "沒打中，能量和冷卻都保留。")
	if primary and fx == null:
		for field in ["hp","shield","shield_end","dodge_cd","skill_cd","haste","fury","ward","crit"]:
			if world.has(field):
				c[field] = world[field]
	if key == 1 and not hits.is_empty():
		if fx != null:
			fx._act(["shield", 12, 3.0], {}, "r25:guard")
		else:
			c.shield = maxf(12.0, float(c.get("shield", 0.0)))
			c.shield_end = float(c.get("clock", 0.0)) + 3.0
	var spirits := int(n.mode == "summon") + int(key == 2 and not hits.is_empty())
	for j in spirits:
		_summon(to, face, base_power, move, fx, j)
	if n.mode == "channel" and channel_id == n.id:
		_channel = {"wait":0.4, "left":4, "power":base_power, "form":form, "face":face, "cue":move.cue}
	energy = maxf(0.0, energy - float(n.cost))
	var cd := float(n.cd)
	if fx != null:
		cd = fx.game.growth.val("skill.cool", cd)
	_cool[n.id] = maxf(0.35, cd * float(move.mods.get("cooldown", 1.0)))
	_durations[n.id] = _cool[n.id]
	if primary and form.op == "skill":
		_cut(0.7)
	reason = ""
	if fx != null:
		for i in world.enemies.size():
			world.enemies[i].dealt = before[i] - maxf(0.0, world.enemies[i].hp)
		_feedback(move, hits, start, to, fx)
	var line := "%s命中 %d 名，造成 %d 點傷害。" % [n.name, hits.size(), damage]
	if hits.is_empty():
		line = "靈體會幫你追打 4 次。" if n.mode == "summon" else "衝了 %.1f 公尺。" % start.distance_to(to)
	result.merge({"id":n.id, "summary":line, "damage":damage, "targets":hits.size(),
		"cd":remaining(n.id), "sfx":move.cue.slice(3, 5), "vfx":move.cue.slice(5),
		"travel":start.distance_to(to)}, true)
	return result

func snapshot() -> Dictionary:
	return {"energy":energy, "cool":_cool.duplicate()}

func resume(saved: Dictionary) -> void:
	clear_field()
	reason = ""
	_cool.clear()
	_durations.clear()
	var value: Variant = saved.get("energy", MAX_ENERGY)
	energy = clampf(float(value), 0.0, MAX_ENERGY) if _number(value) else MAX_ENERGY
	var cooldowns: Variant = saved.get("cool", {})
	if cooldowns is Dictionary:
		for job in CUES:
			for node in _rules.nodes(job):
				var left: Variant = cooldowns.get(node.id, 0)
				if _number(left) and left > 0:
					_cool[node.id] = minf(60.0, float(left))

func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))

func _dash(start: Vector2, face: Vector2, enemies: Array, c: Dictionary, fx: Variant) -> Vector2:
	var distance := 3.0
	for row in enemies:
		var gap: Vector2 = row.at
		if row.hp > 0 and gap.dot(face) > 0 and absf(gap.cross(face)) < 0.70:
			distance = minf(distance, maxf(0.0, gap.dot(face) - 0.75))
	if fx != null:
		var h: Variant = fx.game.hero
		var steps := maxi(1, ceili(distance / 0.12))
		var step := face * (distance / steps)
		for i in steps:
			var dest: Vector2 = h.spot + step
			if dest.distance_to(h.room.keep_inside(dest, h.radius)) > 0.001:
				break
			h.slide(step)
		return h.spot
	var offset := face * clampf(float(c.get("clearance", distance)), 0.0, distance)
	c.spot = start + offset
	for row in enemies:
		row.at -= offset
	return c.spot

func _bonus(row: Dictionary, amount: int, origin: Vector2, fx: Variant) -> int:
	if row.hp <= 0 or amount <= 0 or row.get("immune", false):
		return 0
	var before: float = row.hp
	if fx != null:
		var actor: Variant = row.actor
		if not is_instance_valid(actor) or not actor.alive or not actor.hurt(amount, origin, 1):
			return 0
		row.hp = actor.hp
		fx.game.fx.wave_at(actor.spot)
	else:
		row.hp = maxf(0.0, before - amount)
	return roundi(before - maxf(0.0, row.hp))

func _summon(at: Vector2, face: Vector2, power: float, move: Dictionary, fx: Variant, j: int) -> void:
	if _spirits.size() >= 4:
		_spirits.pop_front()
	var p := at + face.orthogonal() * (0.58 if j == 0 else -0.58)
	if fx != null:
		if p.distance_to(fx.game.room.keep_inside(p, 0.2)) > 0.001:
			p = at
		fx.game.fx.pool(p, 3.2, Color.from_string(move.n.variants[move.v].color, Color.WHITE), 0.48)
		fx.game.fx.reveal_pillar(p, Color.from_string(move.n.variants[move.v].color, Color.WHITE), 0.40, 3.2)
	_spirits.append({"at":p, "wait":0.8, "left":4, "power":power, "cue":move.cue})

func _spirit_hit(s: Dictionary, c: Dictionary, fx: Variant) -> void:
	var foes: Array = _near(fx, s.at, 5.0) if fx != null else c.get("enemies", [])
	var best := 5.0
	var target := {}
	for row in foes:
		if row.hp <= 0 or row.get("immune", false):
			continue
		var gap: Vector2 = row.at if fx != null else row.at + c.get("spot", Vector2.ZERO) - s.at
		if gap.length() <= best:
			best = gap.length()
			target = row
	if target.is_empty():
		return
	if _bonus(target, roundi(s.power * 0.45), s.at, fx) > 0 and fx != null:
		fx.game.fx.arc(s.at, target.actor.spot, Color(0.52, 1.0, 0.94))
		fx.game.fx.ability_hit(s.at, s.cue[5], 0.46)
		_sound(fx, s.cue[4], -10.0)

func _sustain(ch: Dictionary, c: Dictionary, fx: Variant) -> void:
	var origin: Vector2 = fx.game.hero.spot if fx != null else c.get("spot", Vector2.ZERO)
	var foes: Array = _near(fx, origin, ch.form.range) if fx != null else c.get("enemies", [])
	var targets := _rules._targets(foes, ch.face, ch.form)
	var hit := false
	for row in targets.slice(0, int(ch.form.limit)):
		var power := _rules._amount(row, ch.form, targets.size(), ch.power)
		var dealt := _bonus(row, maxi(1, roundi(power * 0.5)), origin, fx)
		if dealt > 0:
			hit = true
			if fx != null:
				fx.game.fx.arc(origin, row.actor.spot, Color.from_string(ch.form.color, Color.WHITE))
				if not row.actor.alive:
					fx.hit("skill", row.actor, false, dealt)
	if fx != null and hit:
		fx.game.fx.ability_hit(origin, ch.cue[5], 0.5)
		_sound(fx, ch.cue[4], -8.0)

func _sound(fx: Variant, id: String, db: float) -> void:
	var director: Node = fx.game.get_node_or_null("/root/AudioDirector")
	if director:
		director.play(id, db)

func _feedback(move: Dictionary, rows: Array, start: Vector2, dest: Vector2, fx: Variant) -> void:
	var g: Variant = fx.game
	var visual: Variant = g.fx
	var cue: Array = move.cue
	var face: Vector2 = move.face
	_sound(fx, cue[4], -2.0)
	if not visual.impact.perform(g,move,rows,start,dest):
		var p: Vector2 = rows[0].actor.spot if not rows.is_empty() else dest
		visual.ability_hit(p, cue[5], 0.73 + 0.09 * move.v)
	if move.n.mode == "dash" and not start.is_equal_approx(dest):
		visual.puff(dest, -face, 5, 0.66)
	var actors := []
	var kills := 0
	var events: Node = g.get_node_or_null("/root/E")
	for row in rows:
		var actor: Variant = row.actor
		if not is_instance_valid(actor) or actor in actors:
			continue
		actors.append(actor)
		if is_instance_valid(g.trail.field):g.trail.field.map.land.splash(actor.spot,1.65)
		if not actor.alive:
			kills += 1
		if events and actors.size() == 1:
			events.emit_signal("hit", actor.spot, start, actor.data.stuff, 2 if move.v == 1 else 1, 0)
		fx.hit("skill", actor, false, roundi(row.get("dealt", 0)))
	g.wardrobe.track_hidden("skills_cast", 1)
	if actors.size() >= 5:
		g.wardrobe.track_hidden("skill_multi5", 1)
	fx.landed("skill", actors.size(), kills, actors)
