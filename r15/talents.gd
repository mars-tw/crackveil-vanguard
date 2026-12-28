extends RefCounted
## 養成資料與戰鬥接點。常駐存檔只記節點 ID；本場冷卻留在 combat。
const TABLE := "res://r15/talents.json"
const SLOTS := 3
var _book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
var _by_id: Dictionary = {}

func _init() -> void:
	for job in _book:
		_by_id[job] = {}
		for node in _book[job]:
			_by_id[job][node.id] = node

func nodes(job: String) -> Array:
	return _book.get(job, [])

func _node(job: String, i: int) -> Dictionary:
	var group := nodes(job)
	return group[i] if i >= 0 and i < group.size() else {}

func fresh() -> Dictionary:
	var s := {"version": 1, "jobs": {}}
	for job in _book:
		s.jobs[job] = {"learned": {}, "slot": 0, "sets": [{}, {}, {}]}
		learn(s, job, 0, 1)
		for k in SLOTS:
			select(s, job, k)
			equip(s, job, 0, k)
		select(s, job, 0)
	return s

## 舊資料不含本模組時可傳 {}。只讀回已學、同職且存在的節點。
func restore(raw: Dictionary, level: int) -> Dictionary:
	var out := fresh()
	if not raw.get("jobs") is Dictionary:
		return out
	for job in _book:
		var data: Variant = raw.jobs.get(job)
		if not data is Dictionary or not data.get("learned") is Dictionary:
			continue
		var group := nodes(job)
		for i in group.size():
			if data.learned.get(group[i].id, false) == true:
				learn(out, job, i, level)
		if data.get("sets") is Array:
			for k in mini(SLOTS, data.sets.size()):
				var saved: Variant = data.sets[k]
				if not saved is Dictionary:
					continue
				select(out, job, k)
				for i in group.size():
					var pick: Variant = saved.get(group[i].event)
					if not pick is Dictionary or pick.get("id") != group[i].id:
						continue
					var v: Variant = pick.get("v")
					if (v is float or v is int) and int(v) == v:
						equip(out, job, i, int(v))
		var active: Variant = data.get("slot", 0)
		select(out, job, clampi(int(active), 0, SLOTS - 1) if active is int or active is float else 0)
	return out

func slot(s: Dictionary, job: String) -> int:
	return int(s.get("jobs", {}).get(job, {}).get("slot", -1))

func select(s: Dictionary, job: String, k: int) -> bool:
	if not _book.has(job) or k < 0 or k >= SLOTS or not s.get("jobs", {}).has(job):
		return false
	s.jobs[job].slot = k
	return true

func known(s: Dictionary, job: String, i: int) -> bool:
	var node := _node(job, i)
	return not node.is_empty() and bool(s.get("jobs", {}).get(job, {}).get("learned", {}).get(node.id, false))

func learn(s: Dictionary, job: String, i: int, level: int) -> bool:
	var node := _node(job, i)
	if node.is_empty() or not s.get("jobs", {}).has(job) or level < int(node.level):
		return false
	s.jobs[job].learned[node.id] = true
	return true

func equip(s: Dictionary, job: String, i: int, v: int) -> bool:
	var k := slot(s, job)
	if k < 0 or k >= SLOTS or not known(s, job, i) or v < 0 or v >= 4:
		return false
	var node := _node(job, i)
	s.jobs[job].sets[k][node.event] = {"id": node.id, "v": v}
	return true

func _pick(s: Dictionary, job: String, event: String) -> Dictionary:
	var k := slot(s, job)
	if k < 0 or k >= SLOTS or not _by_id.has(job):
		return {}
	var choice: Dictionary = s.jobs[job].sets[k].get(event, {})
	var node: Dictionary = _by_id[job].get(choice.get("id", ""), {})
	var v := int(choice.get("v", -1))
	if node.is_empty() or node.event != event or v < 0 or v >= 4 or not s.jobs[job].learned.has(node.id):
		return {}
	return choice

func selected(s: Dictionary, job: String, i: int) -> int:
	var node := _node(job, i)
	if node.is_empty():
		return -1
	var choice := _pick(s, job, node.event)
	return int(choice.v) if choice.get("id") == node.id else -1

## 測試木樁使用相對座標（公尺），不碰玩家角色或存檔。
func arena() -> Dictionary:
	var targets := []
	for p: Vector2 in [Vector2(1, 0), Vector2(1.6, 1), Vector2(2.7, -0.2), Vector2(-1, 0), Vector2(4.5, 0)]:
		targets.append({"at": p, "hp": 200, "max_hp": 250, "boss": false})
	return {"enemies": targets, "clock": 0.0, "facing": Vector2.RIGHT, "power": 52.0,
		"hp": 65, "max_hp": 100, "shield": 0, "skill_cd": 4.0, "dodge_cd": 2.0}

func preview(job: String, i: int, v: int) -> Dictionary:
	var node := _node(job, i)
	if node.is_empty() or v < 0 or v >= 4:
		return {}
	return _cast(node, v, arena())

func trigger(s: Dictionary, job: String, event: String, combat: Dictionary) -> Dictionary:
	var pick := _pick(s, job, event)
	if pick.is_empty():
		return {}
	return _cast(_by_id[job][pick.id], int(pick.v), combat)

func _targets(enemies: Array, facing: Vector2, form: Dictionary) -> Array:
	var eligible := []
	for foe in enemies:
		var p: Vector2 = foe.at
		if foe.hp <= 0 or foe.get("immune", false) or p.length() > float(form.range):
			continue
		match form.shape:
			"sweep":
				if p.length_squared() > 0.0 and p.normalized().dot(facing) < 0.5:
					continue
			"pierce":
				if p.dot(facing) < 0.0 or absf(p.cross(facing)) > 0.75:
					continue
		eligible.append(foe)
	if form.shape == "drop":
		eligible.sort_custom(func(a, b): return a.hp > b.hp)
	else:
		eligible.sort_custom(func(a, b): return a.at.length_squared() < b.at.length_squared())
	return eligible

func _amount(foe: Dictionary, form: Dictionary, count: int, power: float) -> int:
	var pct := float(foe.hp) / maxf(1.0, float(foe.max_hp))
	var ratio := float(form.power) / 100.0
	match form.op:
		"slay":
			if pct < 0.3:
				ratio *= 1.8
		"open":
			if pct > 0.7:
				ratio *= 1.5
		"lone":
			if count == 1:
				ratio *= 1.6
	return maxi(1, roundi(power * ratio))

## 依共同命中規則挑敵，先讓實際目標檢查格擋，再決定是否套用狀態及開始冷卻。
func _cast(node: Dictionary, v: int, c: Dictionary, fx: Variant = null) -> Dictionary:
	var now := float(c.get("clock", 0.0))
	if float(c.get("ready", {}).get(node.event, -1.0)) > now or c.get("hp", 1) <= 0:
		return {}
	var form: Dictionary = node.variants[v]
	var facing: Vector2 = c.get("facing", Vector2.RIGHT)
	if facing.is_zero_approx():
		facing = Vector2.RIGHT
	var group := _targets(c.get("enemies", []), facing.normalized(), form)
	var damage := 0
	var count := 0
	for foe in group.slice(0, int(form.limit)):
		var hit := _amount(foe, form, group.size(), float(c.get("power", 52.0)))
		var old_hp := float(foe.hp)
		if fx != null:
			var actor: Variant = foe.actor
			if not is_instance_valid(actor) or not actor.alive or not actor.hurt(hit, fx.game.hero.spot, 2 if v == 1 else 1):
				continue
			foe.hp = actor.hp
		else:
			foe.hp = maxf(0.0, old_hp - hit)
		damage += roundi(old_hp - maxf(0.0, float(foe.hp)))
		count += 1
		if foe.hp > 0:
			_debuff(foe, form.op, now, fx)
		if fx != null:
			_flash(fx, foe.actor.spot, form, count)
	if count == 0:
		return {}
	if not c.has("ready"):
		c.ready = {}
	c.ready[node.event] = now + float(node.cd)
	var before_hp := float(c.get("hp", 0))
	var before_shield := float(c.get("shield", 0))
	_support(c, form.op, count, now, fx)
	var gain := roundi(float(c.get("shield", 0)) - before_shield)
	var heal := roundi(float(c.get("hp", 0)) - before_hp)
	var summary := "命中 %d 名，共 %d 點傷害" % [count, damage]
	if heal > 0:
		summary += "，回復 %d 點" % heal
	if gain > 0:
		summary += "，護盾 +%d" % gain
	return {"id": node.id, "v": v, "shape": form.shape, "color": form.color, "op": form.op,
		"damage": damage, "targets": count, "shield": gain, "heal": heal, "summary": summary, "cd": node.cd}

func _debuff(foe: Dictionary, op: String, now: float, fx: Variant) -> void:
	if foe.get("boss", false) and op in ["stun", "push", "pull", "slow"]:
		return
	match op:
		"burn", "rot":
			foe[op] = now + 2.0
			if fx != null:
				fx._act(["burn" if op == "burn" else "poison", 0, 2.0], {"foe": foe.actor}, "r15:" + op)
		"mark":
			foe.mark = now + 3.0
			if fx != null:
				fx._act(["mark", 1.2, 3.0], {"foe": foe.actor}, "r15:mark")
		"stun":
			foe.stun = now + 0.7
			if fx != null:
				foe.actor.stun = maxf(float(foe.actor.stun), 0.7)
		"slow":
			foe.slow = now + 2.0
			if fx != null and foe.actor.has_method("chill"):
				foe.actor.chill(0.4, 2.0)
		"push", "pull":
			var p: Vector2 = foe.at
			foe.push = p.normalized() * (9.0 if op == "push" else -8.0)
			if fx != null:
				foe.actor.push = foe.push

func _support(c: Dictionary, op: String, count: int, now: float, fx: Variant) -> void:
	var action := []
	match op:
		"guard":
			c.shield = maxf(float(c.get("shield", 0)), 8.0)
			c.shield_end = now + 3.0
			action = ["shield", 8, 3.0]
		"heal", "leech":
			var amount := 5 if op == "heal" else mini(6, 2 * count)
			c.hp = minf(float(c.get("max_hp", 100)), float(c.get("hp", 0)) + amount)
			action = ["heal", amount]
		"dodge", "skill":
			var cut := 0.5 if op == "dodge" else 0.7
			c[op + "_cd"] = maxf(0.0, float(c.get(op + "_cd", 0.0)) - cut)
			action = ["cool", op, cut]
		"haste", "fury":
			var duration := 2.0 if op == "haste" else 3.0
			c[op] = now + duration
			var stat := "run" if op == "haste" else "skill.power"
			action = ["buff", {stat: ["x", 1.2]}, duration]
		"ward", "crit":
			c[op] = maxi(1, int(c.get(op, 0)))
			action = [op, 1]
	if fx != null and not action.is_empty():
		fx._act(action, {}, "r15:" + op)
		c.hp = fx.game.hero.hp
		c.shield = fx.game.perks.shield

## 直接放在 effects.gd 的 fire(on, x) 開頭，無需接管主遊戲類別或改動裝備規則。
## combat 是每趟全新的 {}，僅留下冷卻，不可混入永久存檔。
func on_fire(s: Dictionary, job: String, on: String, x: Dictionary, fx: Variant, combat: Dictionary) -> Dictionary:
	var pick := _pick(s, job, on)
	if pick.is_empty() or (on.begins_with("land") and int(x.get("n", 0)) <= 0):
		return {}
	if float(combat.get("ready", {}).get(on, -1.0)) > float(fx.clock):
		return {}
	var node: Dictionary = _by_id[job][pick.id]
	var v := int(pick.v)
	var g: Variant = fx.game
	var h: Variant = g.hero
	var foes := []
	for actor in fx._near(h.spot, float(node.variants[v].range)):
		foes.append({"at": actor.spot - h.spot, "hp": actor.hp, "max_hp": actor.hp_max,
			"boss": actor == g.boss, "actor": actor})
	var c := {"enemies": foes, "clock": fx.clock, "power": fx.power(),
		"facing": h.act_dir if on.begins_with("land") else h.facing,
		"hp": h.hp, "max_hp": h.hp_max, "shield": g.perks.shield, "ready": combat.get("ready", {})}
	var result := _cast(node, v, c, fx)
	if not result.is_empty():
		combat.ready = c.ready
	return result

func _flash(fx: Variant, at: Vector2, form: Dictionary, n: int) -> void:
	var scene: Variant = fx.game.fx
	var origin: Vector2 = fx.game.hero.spot
	var color := Color.from_string(form.color, Color.WHITE)
	match form.shape:
		"sweep":
			scene.wave_at(at)
			scene.pool(at, 0.22, color, 0.38)
		"drop":
			scene.reveal_pillar(at, color, 0.95, 0.38)
		"ring":
			if n == 1:
				scene.pool(origin, 0.46, color, float(form.range) / 1.7)
				scene.ring(origin, float(form.range))
		"pierce":
			scene.arc(origin, at, color)
