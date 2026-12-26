extends Node2D

# Local campaign only. The online arena keeps equal stats and its own input rules.
const PATHS := {
	"captain": ["先鋒隊長", "hero_captain", "帶隊連斬。選用傳說裝備的主印，冷卻時間縮短 35%。"],
	"necromancer": ["死靈法師", "hero_void_weaver", "召喚一名守靈。取得史詩裝備增至兩名，傳說增至三名。可在裝備頁下達集火指令。"],
	"storm": ["雷鳴術士", "hero_tide_oracle", "連鎖閃電每兩秒最多擊中四名敵人。傳說主印可連鎖六名。"]
}
const MASTERY := preload("res://scripts/services/path_mastery.gd")
const SPIRIT := preload("res://scripts/arena/veil_spirit.gd")
const SPARKS := preload("res://scripts/vfx/newskill_fx_catalog.gd")
const BURST := preload("res://assets/art/r95/vfx_light_burst.webp")
const GLOW := preload("res://assets/art/radial_glow.png")
const OFFSETS := [Vector2(-82, -28), Vector2(82, -28), Vector2(0, 86), Vector2(-72, 72), Vector2(72, 72)]
var build: Dictionary
var ranks: Array
var next_ward := 0.0
var next_slash := 0.0
var rings: Array[Dictionary] = []
var pulses := 0
var shades: Array[AnimatedSprite2D] = []
var cooldowns: Array[float] = []
var locks: Array[Dictionary] = []
var arcs: Array[Dictionary] = []
var path_id := "captain"
var next_cast := 0.0
var impacts := 0
var leader: Node2D
var hero_id := "spirit_guard"
var display_name := "守靈"
var is_leader := false
var equipment: Node
var next_mark := 0.0
var mark_casts := 0
var mark_hits := 0
var shields := 0
var focus_target: WeakRef
var focus_token := -1


func setup(actor: Node2D, loot: Node, selected: String) -> void:
	leader = actor
	equipment = loot
	var visual: Node = actor.get("visual")
	visual.connect("attack_impact", _trigger_mark)
	z_index = 3
	path_id = selected if PATHS.has(selected) else "captain"
	build = MASTERY.loadout(MetaProgress.mastery, path_id)
	ranks = build.ranks
	visual.connect("attack_impact", _captain_impact)
	var style := MetaProgress.current_suit()
	var form := str(PATHS[path_id][1])
	if style.hero>=0:
		form=preload("res://scripts/services/oath_book.gd").FORMS[style.hero]
	if path_id!="captain" or style.hero>=0:
		visual.call("configure_visual", "res://assets/sprites/%s.png" % form,
			visual.get("sprite_scale"), visual.get("body_radius"), visual.get("body_color"), visual.get("core_color"))
	visual.call("refresh_equipment_visuals")
	if style.hero>=0 or style.pet>=3:
		var partner := preload("res://scripts/arena/oath_partner.gd").new()
		partner.name="OathPartner"
		add_child(partner)
		partner.setup(actor,style)
	if path_id=="captain":
		GameManager.gear_effects.bind_path(self)
		return
	if actor.has_signal("spell_impact"):
		actor.connect("spell_impact",_flash)
	if path_id == "storm":
		visual.connect("attack_impact", _on_strike)
	else:
		loot.connect("loot_collected", _on_loot)
		_on_loot({"rarity": loot.best_rarity}, {}, false)
	GameManager.gear_effects.bind_path(self)


func _on_loot(item: Dictionary, _old: Dictionary, _equipped: bool) -> void:
	var rarity := int(item.get("rarity", 0))
	var extra := int(ranks[0] >= 1) + int(ranks[0] >= 3)
	while shades.size() < clampi(rarity, 1, 3) + extra:
		_summon()


func _summon() -> void:
	var i := shades.size()
	var unit := AnimatedSprite2D.new()
	unit.name = "Spirit%d" % (i + 1)
	SPIRIT.new().bind(unit, 4 if i == 2 and ranks[0] == 3 else 2 if i == 4 else i)
	add_child(unit)
	unit.global_position = leader.global_position + OFFSETS[i]
	shades.append(unit)
	cooldowns.append(0.25 + 0.2 * i)
	locks.append({})
	unit.frame_changed.connect(_on_frame.bind(i))
	unit.animation_finished.connect(_recover.bind(i))
	# 站在隊長前面的守靈畫在隊長上層，後面的畫在下層。
	unit.z_index = 1 if OFFSETS[i].y > 0.0 else -4
	unit.play(&"rise")
	_ring(unit.global_position, Color("73ffd0"), 54.0)
	_flash(unit.global_position, unit.global_position, true)


func _active() -> bool:
	return GameManager.game_running and not get_tree().paused and is_instance_valid(leader) and bool(leader.get("is_alive"))


func _nearest(origin: Vector2, radius: float, excluded: Array = []) -> Node2D:
	var closest: Node2D
	var best := radius * radius
	for enemy in EntityFactory.get_enemies_in_radius(origin, radius):
		if not is_instance_valid(enemy) or not bool(enemy.get("is_active")) or enemy in excluded:
			continue
		var distance := origin.distance_squared_to(enemy.global_position)
		if distance < best:
			closest = enemy
			best = distance
	return closest


func _process(delta: float) -> void:
	if not _active():
		return
	for i in range(rings.size()-1, -1, -1):
		rings[i].age += delta
		if rings[i].age >= 0.52:
			rings.remove_at(i)
		queue_redraw()
	for i in range(arcs.size() - 1, -1, -1):
		arcs[i].time -= delta
		if arcs[i].time <= 0.0:
			arcs.remove_at(i)
		queue_redraw()
	for i in shades.size():
		var unit := shades[i]
		var destination: Vector2 = leader.global_position + OFFSETS[i]
		var gap := destination - unit.global_position
		if gap.length_squared() > 640.0 * 640.0:
			unit.global_position = destination
			locks[i].clear()
			unit.play(&"idle")
		if unit.animation == &"attack":
			continue
		if gap.length_squared() > 4.0:
			unit.global_position = unit.global_position.move_toward(destination, delta * 430.0)
			unit.flip_h = gap.x < 0.0
			_pose(unit, &"walk")
		else:
			_pose(unit, &"idle")
		cooldowns[i] -= delta
		if cooldowns[i] <= 0.0:
			cooldowns[i] = 0.16
			var foe := _spirit_target(unit.global_position)
			if foe != null:
				_begin_cast(i, foe)


## 現身的三格演完才換待機或走路，出招可以隨時接上。
func _pose(unit: AnimatedSprite2D, state: StringName) -> void:
	if unit.animation == &"rise" and unit.is_playing():
		return
	unit.play(state)


func _spirit_target(origin: Vector2) -> Node2D:
	var radius := 335.0 * GameManager.gear_effects.companion_range(true)
	var focused := GameManager.gear_effects.marked("leg_08")
	if is_instance_valid(focused) and origin.distance_squared_to(focused.global_position)<=radius*radius:
		return focused
	if not equipment.hunt_elites:
		return _nearest(origin, radius)
	var current: Node2D = focus_target.get_ref() if focus_target != null else null
	if is_instance_valid(current) and current.get("is_active") and current.get("spawn_token") == focus_token and current.global_position.distance_squared_to(origin) <= radius * radius:
		return current
	var target: Node2D
	var best := -INF
	for enemy in EntityFactory.get_enemies_in_radius(origin, radius):
		if not is_instance_valid(enemy) or not enemy.get("is_active"):
			continue
		var order := 2 if enemy.get("is_boss") else 1 if enemy.get("is_elite") else 0
		var score := float(order) * maxf(400.0,radius+1) - enemy.global_position.distance_to(origin)
		if score > best:
			target = enemy
			best = score
	# Normal enemies never block switching to a newly arrived elite.
	if target != null and best > 0.0:
		focus_target = weakref(target)
		focus_token = int(target.get("spawn_token"))
	return target


func _legendary() -> bool:
	return int(equipment.slots.get(equipment.focus, {}).get("rarity", -1)) == 3


func _begin_cast(i: int, foe: Node2D) -> void:
	var unit := shades[i]
	unit.flip_h = foe.global_position.x < unit.global_position.x
	# Clear before changing animation so a walk frame cannot count as a hit.
	locks[i].clear()
	unit.play(&"attack")
	locks[i] = {"ref": weakref(foe), "token": foe.get("spawn_token")}
	cooldowns[i] = GameManager.gear_effects.cooldown("spirit",(0.60 if _legendary() else 0.90) * (0.75 if ranks[0] >= 2 else 1.0))


func _recover(i: int) -> void:
	locks[i].clear()
	shades[i].play(&"idle")


func _on_frame(i: int) -> void:
	var unit := shades[i]
	if unit.animation != &"attack" or unit.frame != 2 or locks[i].is_empty():
		return
	var target := locks[i]
	locks[i] = {}
	var foe: Node2D = target.ref.get_ref()
	if not _active() or not is_instance_valid(foe) or not bool(foe.get("is_active")):
		return
	if foe.get("spawn_token") != target.token or foe.global_position.distance_to(unit.global_position) > 380.0*GameManager.gear_effects.companion_range(true):
		return
	var center := foe.global_position
	var damage := 14.0 + 1.5 * mini(GameManager.level, 20)
	var cast := GameManager.gear_effects.begin("spirit",i) if GameManager.gear_effects.enabled else {}
	_hit(foe, unit.global_position, damage, true,cast,unit.get_child(0).hit_point())
	GameManager.gear_effects.finish(cast)
	if i == 2 and ranks[0] >= 3:
		_burst(center, 100, damage * 0.55, Color("8acbff"), "reaper", foe)
	if ranks[1] >= 1 and impacts % (3 if ranks[1] == 3 else 4) == 0:
		leader.call("heal", float(leader.get("max_hp")) * 0.02)
		_ring(leader.global_position, Color("75ffd5"), 50)
		if ranks[1] >= 2:
			_burst(center, 138, damage * 0.8, Color("dba1ff"), "soul")
		if ranks[1] == 3:
			leader.call("add_temporary_shield", 12.0, 1.8)


func _on_strike() -> void:
	if not _active() or GameManager.elapsed_time < next_cast:
		return
	var origin := leader.global_position
	var struck: Array = []
	var damage := 24.0 + 2.0 * mini(GameManager.level, 20)
	var fx := GameManager.gear_effects
	var cast := fx.begin("storm") if fx.enabled else {}
	var first_range := 420.0*float(cast.get("first_range",1.0))
	var jump_range := (245.0 if ranks[0]>=2 else 185.0)*float(cast.get("jump",1.0))+float(cast.get("extra_range",0))
	var limit := (6 if _legendary() else 4) + int(ranks[0]>=1)
	var scatter := fx.live("leg_30")
	for i in (limit+int(cast.get("extra_jumps",0))):
		var foe := _nearest(origin, first_range if i==0 else jump_range, struck)
		if foe == null:
			break
		struck.append(foe)
		var end := foe.global_position
		if scatter and i==limit:
			fx._extra_hit(foe,cast.base*0.35,"leg_30",origin)
		else:
			_hit(foe, origin, damage * (1.4 if i == 0 and ranks[1] >= 2 else 1.0), false,cast)
		origin = end
		damage *= 0.90 if ranks[1] >= 3 else 0.74
	fx.finish(cast)
	if not struck.is_empty():
		next_cast = GameManager.elapsed_time + (1.6 if ranks[1] >= 1 else 2.0)
		if ranks[0] == 3:
			_burst(origin, 125, 22, Color("90aeff"), "thunder")


func _trigger_mark() -> void:
	if not _active() or GameManager.elapsed_time < next_mark:
		return
	var visual: Node = leader.get("visual")
	if not visual.is_attack_animation() or visual.animated_sprite.frame != 2:
		return
	var item: Dictionary = equipment.slots.get(equipment.focus, {})
	var mark := int(item.get("mark", -1))
	if mark < 0 or mark > 3:
		return
	var origin := leader.global_position
	var target := _nearest(origin, 500.0 if mark == 3 else 350.0)
	if target == null:
		return
	mark_casts += 1
	var interval := 1.6 if mark == 1 else 5.0 if mark == 2 else 3.0
	next_mark = GameManager.elapsed_time + interval * (0.65 if path_id == "captain" and _legendary() else 1.0)
	var damage := 12.0 + 5.0 * float(item.rarity) + float(item.item_level)
	var center := target.global_position
	if _has_set(1, 2):
		next_mark -= (next_mark - GameManager.elapsed_time) * 0.20
	GameManager.gear_effects.on_mark()
	next_mark = GameManager.elapsed_time+GameManager.gear_effects.cooldown("mark",next_mark-GameManager.elapsed_time)
	if _has_set(1, 3):
		_burst(center, 130, damage * 0.6, Color("ffb353"), "cinder", target)
	var tint: Color = [Color("ff873e"), Color("ffe679"), Color("84ffe5"), Color("a7cfff")][mark]
	if mark == 2:
		leader.call("add_temporary_shield", damage * 0.65, 2.5)
		shields += 1
		_flash(origin, origin, false, tint)
		return
	var chain: Array = [target]
	if mark == 0 or mark == 3:
		var radius := 132.0 if mark == 0 else 500.0
		var start := center if mark == 0 else origin
		var direction := origin.direction_to(center)
		for foe in EntityFactory.get_enemies_in_radius(start, radius):
			if chain.size() >= 5:
				break
			if not is_instance_valid(foe) or not foe.get("is_active") or foe == target:
				continue
			if mark == 3 and origin.direction_to(foe.global_position).dot(direction) < 0.72:
				continue
			chain.append(foe)
	var cast := GameManager.gear_effects.begin("mark") if GameManager.gear_effects.enabled else {}
	for foe: Node2D in chain:
		if not is_instance_valid(foe) or not foe.get("is_active"):
			continue
		var from := center if mark == 0 and foe != target else origin
		_flash(from, foe.global_position, false, tint)
		var amount := damage * _scale() * (1.7 if mark == 1 else 1.0) * GameManager.get_outgoing_damage_multiplier(leader,false)
		var actual := GameManager.gear_effects.strike(cast,foe,amount,origin)
		GameManager.record_weapon_damage(leader, "mark_%d" % mark, actual, "", foe)
		mark_hits += 1
		_moon_proc(foe.global_position)
	GameManager.gear_effects.finish(cast)


## muzzle 只影響畫面：守靈的幽火從手上或武器飛出去，傷害照舊由 origin 計算。
func _hit(foe: Node2D, origin: Vector2, damage: float, spirit: bool, cast := {}, muzzle := Vector2.INF) -> void:
	var source: Node = self if spirit else leader
	var amount := damage * _scale() * GameManager.get_outgoing_damage_multiplier(source,false)
	var point := foe.global_position
	_flash(muzzle if muzzle.is_finite() else origin, point, spirit)
	var actual := GameManager.gear_effects.strike(cast,foe,amount,origin)
	GameManager.record_weapon_damage(source, "spirit_guard" if spirit else "storm_arc", actual, "", foe)
	impacts += 1
	_moon_proc(point)


func _has_set(group: int, count: int) -> bool:
	return build.group == group and build.pieces >= count


func _scale() -> float:
	return float(build.power) * (1.15 if _has_set(0, 2) else 1.0)


func _moon_proc(point: Vector2) -> void:
	pulses += 1
	if _has_set(0, 3) and pulses % 4 == 0:
		_burst(point, 128, 21, Color("a5ffd5"), "moon_blade")


func _captain_impact() -> void:
	if not _active():
		return
	var origin := leader.global_position
	var guard: int = ranks[1] if path_id == "captain" else 0
	if (guard > 0 or _has_set(2, 2)) and GameManager.elapsed_time >= next_ward:
		next_ward = GameManager.elapsed_time + 6.0
		leader.call("add_temporary_shield", (18.0 if guard else 0.0) + (20.0 if _has_set(2, 2) else 0.0), 3.0)
		var ratio := (0.03 if guard >= 2 else 0.0) + (0.05 if _has_set(2, 3) else 0.0)
		if ratio > 0.0:
			leader.call("heal", float(leader.get("max_hp")) * ratio)
		_ring(origin, Color("83e5ff"), 62.0)
		if guard == 3:
			_burst(origin, 158, 28, Color("ffe190"), "counter")
	if path_id != "captain" or ranks[0] < 1 or GameManager.elapsed_time < next_slash:
		return
	var struck: Array = []
	for i in (3 if ranks[0] >= 2 else 1):
		var foe := _nearest(origin, 270, struck)
		if foe == null:
			break
		struck.append(foe)
		next_slash = GameManager.elapsed_time + 1.4
		var critical: bool = ranks[0] == 3 and (foe.get("is_elite") or foe.get("is_boss"))
		var point := foe.global_position
		_flash(origin, point, false, Color("fff19a"))
		var amount := (42.0 if critical else 21.0) * _scale() * GameManager.get_outgoing_damage_multiplier(leader,false)
		var slash := GameManager.gear_effects.begin("slash") if GameManager.gear_effects.enabled else {}
		var actual := GameManager.gear_effects.strike(slash,foe,amount,origin)
		GameManager.record_weapon_damage(leader, "sun_slash", actual, "", foe)
		_moon_proc(point)


func _ring(center: Vector2, color: Color, radius: float) -> void:
	if rings.size() >= 7:
		rings.pop_front()
	rings.append({"p": to_local(center), "color": color, "radius": radius, "age": 0.0})
	queue_redraw()


func _burst(center: Vector2, radius: float, damage: float, color: Color, skill: String, omit: Node = null) -> void:
	_ring(center, color, radius)
	var hits := 0
	for foe in EntityFactory.get_enemies_in_radius(center, radius):
		if hits >= 6:
			break
		if foe == omit or not is_instance_valid(foe) or not foe.get("is_active"):
			continue
		var amount := damage * _scale() * GameManager.get_outgoing_damage_multiplier(leader)
		var actual := float(foe.call("take_damage", amount, center))
		GameManager.record_weapon_damage(leader, skill, actual, "", foe)
		hits += 1


func _flash(origin: Vector2, target: Vector2, spirit: bool, tint: Color = Color.TRANSPARENT) -> void:
	if arcs.size() >= 10:
		arcs.pop_front()
	arcs.append({"a": to_local(origin), "b": to_local(target), "spirit": spirit, "time": 0.28, "color": tint})
	queue_redraw()


func _draw() -> void:
	for ring in rings:
		_pulse(ring.p, ring.color, float(ring.radius), clampf(float(ring.age) / 0.52, 0.0, 1.0))
	for fx in arcs:
		var alpha := clampf(float(fx.time) / 0.28, 0.0, 1.0)
		var tint := Color("74ffcf") if fx.spirit else Color("a8baff")
		if fx.color.a > 0.0:
			tint = fx.color
		tint.a = alpha
		var a: Vector2 = fx.a
		var b: Vector2 = fx.b
		if a != b:
			_ribbon(a, b, tint, alpha, bool(fx.spirit))
		_spark(b, tint, 1.0 - alpha)


## 技能發動時腳下炸開的光。
func _pulse(at: Vector2, tint: Color, radius: float, t: float) -> void:
	var size := radius * (1.1 + 1.3 * sqrt(t))
	draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, Color(tint, 0.55 * (1.0 - t)))
	draw_texture_rect(BURST, Rect2(at - Vector2.ONE * size * 0.7, Vector2.ONE * size * 1.4), false, Color(tint.lightened(0.35), 0.85 * (1.0 - t * t)))


## 一團幽火或電光順著路徑往前衝，後面拖兩小團，不畫連線。
func _ribbon(a: Vector2, b: Vector2, tint: Color, alpha: float, soul: bool) -> void:
	var normal := (b - a).normalized().orthogonal()
	var lead := clampf((1.0 - alpha) * 2.6, 0.12, 1.0)
	for k in range(3):
		var t := lead - 0.10 * float(k)
		if t <= 0.0:
			continue
		var at := a.lerp(b, t) + normal * (sin(t * PI) * 26.0 if soul else sin(t * 9.0) * 6.0)
		var size := (52.0 if soul else 40.0) * (1.0 - 0.26 * float(k))
		draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), false, Color(tint, alpha * (1.0 - 0.3 * float(k))))
		draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * size * 0.22, Vector2.ONE * size * 0.44), false, Color(tint.lightened(0.75), alpha))


## 打中時的手繪爆光，依顏色挑同色系的那一組。
func _spark(at: Vector2, tint: Color, progress: float) -> void:
	var kind := "monster_frost"
	if tint.h < 0.07 or tint.h > 0.94:
		kind = "monster_fire"
	elif tint.h < 0.20:
		kind = "critical_impact"
	elif tint.h > 0.68:
		kind = "monster_shadow"
	var frames: Array[Texture2D] = SPARKS.get_frame_textures(kind)
	if frames.is_empty():
		return
	var size := 96.0
	draw_texture_rect(frames[clampi(int(progress * frames.size()), 0, frames.size() - 1)], Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), false, Color(tint.lightened(0.55), 1.0))
