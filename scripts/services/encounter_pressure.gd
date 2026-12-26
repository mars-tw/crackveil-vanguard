extends Node2D

# 封印石開著的時候，守衛會一波一波打過來：正面一條、左右兩片、或往人身上砸。
# 會被打到的地先裂開、燒紅，兩秒後竄火；走開就不會受傷，跟現在用哪個陣形無關。
const KINDS := ["front", "pincer", "artillery"]
const NAMES := {"front": "正面衝撞", "pincer": "左右夾擊", "artillery": "遠處砲擊"}
const WARNING := 2.0
const ACTIVE := 0.55
const RECOVERY := 4.95
const LANE_HALF := 34.0
const WING_HALF := 85.0
const SHELL_RADIUS := 47.0
const FIELD := preload("res://scripts/services/field_art.gd")
const DAMAGE_NUMBER_SCRIPT := preload("res://scripts/vfx/damage_number.gd")
var kind := "front"
var anchor := Vector2.ZERO
var clock := 0.0
var cycles := 0
var impacts := 0
var hits := 0
var avoided := 0
var started := false
var phase := "waiting"
var targets: Array[Vector2] = []
var hit_registry: Dictionary = {}
var enemies: Array[WeakRef] = []
var events: Array[Dictionary] = []
var enabled := true
# 整場打過幾波、有幾波隊長沒被打到，結算和無盡模式會用到。
var waves_resolved := 0
var waves_answered := 0
var ground: Node2D
var props: Node2D


func _ready() -> void:
	ground = FIELD.layer(self, FIELD.Z_GROUND, _draw_ground)
	props = FIELD.layer(self, FIELD.Z_PROP, _draw_fire)


func configure(point: Vector2, index: int) -> void:
	anchor = point
	var offset: int = {"moon": 0, "garden": 1, "ember": 2}.get(GameManager.selected_stage_id, 0)
	kind = KINDS[(index + offset) % 3]
	clock = 0.0
	cycles = 0
	started = false
	phase = "waiting"
	targets.clear()
	hit_registry.clear()
	for ref in enemies:
		var enemy: Object = ref.get_ref()
		if is_instance_valid(enemy):
			enemy.set_meta("seal_guard", false)
	enemies.clear()
	_redraw()


func begin() -> void:
	if started:
		return
	started = true
	_spawn_threats()
	_lock_warning()


func _spawn_threats() -> void:
	var spawner := GameManager.arena.get_node_or_null("EnemySpawner") if is_instance_valid(GameManager.arena) else null
	if spawner == null:
		return
	var profile: String = {"front": "shield", "pincer": "charge", "artillery": "frost"}[kind]
	var offsets: Array[Vector2] = []
	offsets.assign([Vector2(155, -35)] if kind == "front" else [Vector2(-150, 20), Vector2(150, 20)] if kind == "pincer" else [Vector2(-150, -95), Vector2(150, -95)])
	for offset in offsets:
		var enemy: Node = spawner.spawn_tactical_guard(profile)
		if is_instance_valid(enemy):
			enemy.global_position = anchor + offset
			enemy.set_meta("seal_guard", true)
			enemies.append(weakref(enemy))


func _lock_warning() -> void:
	phase = "warning"
	hit_registry.clear()
	targets.clear()
	if kind == "artillery" and is_instance_valid(GameManager.squad_manager):
		for member in GameManager.squad_manager.get_members():
			if member.is_alive and targets.size() < 3:
				targets.append(member.global_position)
	events.append({"phase": "warning", "kind": kind, "time": GameManager.elapsed_time, "cycle": cycles + 1})


func _exit_tree() -> void:
	DAMAGE_NUMBER_SCRIPT.focus_dim = false


func _process(delta: float) -> void:
	DAMAGE_NUMBER_SCRIPT.focus_dim = enabled and started and GameManager.game_running and phase in ["warning", "active"]
	if enabled and started and GameManager.game_running and not get_tree().paused:
		advance(delta)
	_redraw()


func _redraw() -> void:
	for sheet_layer in [ground, props]:
		if is_instance_valid(sheet_layer):
			sheet_layer.queue_redraw()


func advance(delta: float) -> void:
	if not started:
		return
	clock += maxf(0, delta)
	if phase == "warning" and clock >= WARNING:
		phase = "active"
		impacts += 1
		events.append({"phase": "active", "kind": kind, "time": GameManager.elapsed_time, "cycle": cycles + 1})
	if phase == "active":
		# 隊長走開，隊員也會跟著閃掉；只有隊長自己站在火裡，附近的人才會一起被燒到。
		var captain_burns := is_instance_valid(GameManager.player) and contains_danger(GameManager.player.global_position)
		for member in GameManager.squad_manager.get_members():
			if not member.is_alive or hit_registry.has(member.get_instance_id()) or not captain_burns:
				continue
			if contains_danger(member.global_position):
				hit_registry[member.get_instance_id()] = true
				# 圓陣照舊替隊長身邊的人擋掉大半
				var sheltered: bool = kind == "pincer" and GameManager.squad_manager.get_formation_id() == "ring" and member.global_position.distance_to(GameManager.player.global_position) <= 96
				if member.take_damage(4.0 if sheltered else 14.0, anchor):
					hits += 1
		if clock >= WARNING + ACTIVE:
			phase = "recovery"
			cycles += 1
			waves_resolved += 1
			if not hit_registry.has(GameManager.player.get_instance_id()):
				avoided += 1
				waves_answered += 1
			events.append({"phase": "recovery", "kind": kind, "time": GameManager.elapsed_time, "cycle": cycles})
	if clock >= WARNING + ACTIVE + RECOVERY:
		clock = 0
		_lock_warning()


func contains_danger(point: Vector2) -> bool:
	var local := point - anchor
	match kind:
		"front": return local.x > -40 and local.x < 245 and absf(local.y) < LANE_HALF
		"pincer": return absf(local.x) > 28 and absf(local.x) < 230 and absf(local.y) < WING_HALF
		"artillery":
			for target in targets:
				if point.distance_to(target) < SHELL_RADIUS:
					return true
	return false


# 燒起來的地方：[起點, 終點, 半寬]，砸人的那種起點終點一樣。
func _burning() -> Array:
	match kind:
		"front": return [[anchor + Vector2(-40, 0), anchor + Vector2(245, 0), LANE_HALF]]
		"pincer": return [[anchor + Vector2(-230, 0), anchor + Vector2(-28, 0), WING_HALF], [anchor + Vector2(28, 0), anchor + Vector2(230, 0), WING_HALF]]
	return targets.map(func(at: Vector2) -> Array: return [at, at, SHELL_RADIUS])


func _showing() -> bool:
	return enabled and started and GameManager.game_running and clock < WARNING + ACTIVE + 0.35


func _fade() -> float:
	return clampf(1.0 - (clock - WARNING - 0.25) / (ACTIVE + 0.1), 0.0, 1.0)


func _draw_ground() -> void:
	if not _showing():
		return
	var heat := clampf(clock / WARNING, 0.0, 1.0)
	for row in _burning():
		if row[0] == row[1]:
			FIELD.crack(ground, "stone", row[0], row[2], heat, _fade())
		else:
			FIELD.crack_lane(ground, "stone", row[0], row[1], row[2], heat, _fade())


func _draw_fire() -> void:
	if not _showing():
		return
	var spots: Array[Vector2] = []
	for row in _burning():
		if row[0] == row[1]:
			spots.append_array(FIELD.disc_spots(row[0], row[2] * 0.8))
		elif float(row[2]) > 60.0:
			for at in FIELD.lane_spots(row[0], row[1], 34.0):
				for side in [-0.62, 0.0, 0.62]:
					spots.append(at + Vector2(12.0 * side, float(row[2]) * side))
		else:
			spots.append_array(FIELD.lane_spots(row[0], row[1], 26.0))
	if clock < WARNING:
		FIELD.simmer(props, "stone", spots, clock, clampf(clock / WARNING, 0.0, 1.0))
	else:
		FIELD.erupt(props, "stone", spots, clock - WARNING, _fade())
