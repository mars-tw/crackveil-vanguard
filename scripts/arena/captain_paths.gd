extends Node2D

# Local campaign only. The online arena keeps equal stats and its own input rules.
const FRAMES := preload("res://scripts/animation/true_animation_library.gd")
const PATHS := {
	"captain": ["先鋒隊長", "hero_captain", "保留原本的連斬與小隊戰術。"],
	"necromancer": ["死靈法師", "hero_void_weaver", "召喚一名守靈。拾取史詩、傳說裝備後，最多可帶三名。"],
	"storm": ["雷鳴術士", "hero_tide_oracle", "攻擊命中時放出連鎖閃電，最多擊中四名敵人。冷卻兩秒。"]
}
const SHADES := ["enemy_clockwork_reaper", "enemy_bloom_wisp", "enemy_sand_stalker"]
const OFFSETS := [Vector2(-82, -28), Vector2(82, -28), Vector2(0, 86)]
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


func setup(actor: Node2D, loot: Node, selected: String) -> void:
	leader = actor
	path_id = selected if PATHS.has(selected) else "captain"
	if path_id == "captain":
		set_process(false)
		return
	var visual: Node = actor.get("visual")
	visual.call("configure_visual", "res://assets/sprites/%s.png" % PATHS[path_id][1],
		visual.get("sprite_scale"), visual.get("body_radius"), visual.get("body_color"), visual.get("core_color"))
	z_index = 3
	if path_id == "storm":
		visual.connect("attack_impact", _on_strike)
	else:
		loot.connect("loot_collected", _on_loot)
		_on_loot({"rarity": loot.best_rarity}, {}, false)


func _on_loot(item: Dictionary, _old: Dictionary, _equipped: bool) -> void:
	var rarity := int(item.get("rarity", 0))
	while shades.size() < clampi(rarity, 1, 3):
		_summon()


func _summon() -> void:
	var i := shades.size()
	var unit := AnimatedSprite2D.new()
	unit.name = "Spirit%d" % (i + 1)
	unit.sprite_frames = FRAMES.get_sprite_frames(SHADES[i])
	unit.scale = Vector2.ONE * 0.56
	unit.modulate = Color(0.56, 1.0, 0.91, 0.90)
	var halo := Line2D.new()
	halo.width = 2.5
	halo.default_color = Color("76fbd9")
	halo.closed = true
	halo.show_behind_parent = true
	for n in 24:
		var angle := n * TAU / 24.0
		halo.add_point(Vector2(32 * cos(angle), 43 + 10 * sin(angle)))
	unit.add_child(halo)
	add_child(unit)
	unit.global_position = leader.global_position + OFFSETS[i]
	shades.append(unit)
	cooldowns.append(0.25 + 0.2 * i)
	locks.append({})
	unit.frame_changed.connect(_on_frame.bind(i))
	unit.animation_finished.connect(_recover.bind(i))
	unit.play(&"idle")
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
			unit.play(&"walk")
		else:
			unit.play(&"idle")
		cooldowns[i] -= delta
		if cooldowns[i] <= 0.0:
			cooldowns[i] = 0.16
			var foe := _nearest(unit.global_position, 335.0)
			if foe != null:
				_begin_cast(i, foe)


func _begin_cast(i: int, foe: Node2D) -> void:
	var unit := shades[i]
	unit.flip_h = foe.global_position.x < unit.global_position.x
	# Clear before changing animation so a walk frame cannot count as a hit.
	locks[i].clear()
	unit.play(&"attack")
	locks[i] = {"ref": weakref(foe), "token": foe.get("spawn_token")}
	cooldowns[i] = 0.90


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
	if foe.get("spawn_token") != target.token or foe.global_position.distance_to(unit.global_position) > 380.0:
		return
	_hit(foe, unit.global_position, 14.0 + 1.5 * mini(GameManager.level, 20), true)


func _on_strike() -> void:
	if not _active() or GameManager.elapsed_time < next_cast:
		return
	var origin := leader.global_position
	var struck: Array = []
	var damage := 24.0 + 2.0 * mini(GameManager.level, 20)
	for i in 4:
		var foe := _nearest(origin, 360.0 if i == 0 else 185.0, struck)
		if foe == null:
			break
		struck.append(foe)
		var end := foe.global_position
		_hit(foe, origin, damage, false)
		origin = end
		damage *= 0.74
	if not struck.is_empty():
		next_cast = GameManager.elapsed_time + 2.0


func _hit(foe: Node2D, origin: Vector2, damage: float, spirit: bool) -> void:
	var source: Node = self if spirit else leader
	var amount := damage * GameManager.get_outgoing_damage_multiplier(source)
	_flash(origin, foe.global_position, spirit)
	var actual := float(foe.call("take_damage", amount, origin))
	GameManager.record_weapon_damage(source, "spirit_guard" if spirit else "storm_arc", actual, "", foe)
	impacts += 1


func _flash(origin: Vector2, target: Vector2, spirit: bool) -> void:
	if arcs.size() >= 10:
		arcs.pop_front()
	arcs.append({"a": to_local(origin), "b": to_local(target), "spirit": spirit, "time": 0.28})
	queue_redraw()


func _draw() -> void:
	for fx in arcs:
		var alpha := clampf(float(fx.time) / 0.28, 0.0, 1.0)
		var tint := Color("74ffcf") if fx.spirit else Color("a8baff")
		tint.a = alpha
		var a: Vector2 = fx.a
		var b: Vector2 = fx.b
		var normal := (b - a).normalized().orthogonal()
		var points := PackedVector2Array([a])
		for j in range(1, 9):
			var t := float(j) / 9.0
			var bend := sin(t * PI) * alpha * 24.0 if fx.spirit else sin(j * 8.4 + alpha * 9.0) * 10.0
			points.append(a.lerp(b, t) + normal * bend)
		points.append(b)
		if a != b:
			draw_polyline(points, Color(tint, alpha * 0.28), 8.0)
			draw_polyline(points, tint, 2.5)
		draw_arc(b, 6.0 + 30.0 * (1.0 - alpha), 0, TAU, 24, tint, 2.0)
		for n in 6:
			var ray := Vector2.RIGHT.rotated(n * TAU / 6.0 + alpha)
			draw_line(b + ray * 13, b + ray * (15.0 + 19.0 * (1.0 - alpha)), tint, 2.0)
