extends Node2D

# 場上的建築：封印石旁邊一座，頭目出場時一座。位置只在擺下去的那一刻決定，
# 之後固定在原地，不跟著隊長、頭目或鏡頭走。擺的時候避開人、頭目、封印石和其他建築。
const ATLAS := preload("res://assets/art/r36/landmarks.png")
const RISE_SECONDS := 0.9
const FAR_AWAY := 2400.0
const FOOT := 0.82
# 每種攻勢配一座：圖集第幾格、寬度。
const STONE_SIDE := {"front": [0, 250.0], "pincer": [2, 200.0], "artillery": [5, 210.0]}
const BOSS_SIDE := [6, 300.0]
const STONE_SPOTS: Array[Vector2] = [Vector2(0, -150), Vector2(-200, -80), Vector2(200, -80), Vector2(-140, -130), Vector2(140, -130)]
const PEOPLE_ROOM := 230.0
const STONE_ROOM := 135.0
const BUILDING_ROOM := 330.0
var buildings: Array[Dictionary] = []
var _stones_seen := 0
var _boss_seen := false


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	for i in range(buildings.size() - 1, -1, -1):
		var row: Dictionary = buildings[i]
		row.age = float(row.age) + delta
		var up := smoothstep(0.0, 1.0, clampf(float(row.age) / RISE_SECONDS, 0.0, 1.0))
		var sprite: Sprite2D = row.sprite
		sprite.modulate.a = up
		sprite.scale = Vector2(1.0, 0.72 + 0.28 * up) * float(row.zoom)
		if is_instance_valid(GameManager.player) and GameManager.player.global_position.distance_to(row.at) > FAR_AWAY:
			sprite.queue_free()
			buildings.remove_at(i)
	if not GameManager.game_running or GameManager.run_mode != "campaign" or not is_instance_valid(GameManager.player):
		return
	var relay: Node = GameManager.tactical_director.get("relay") if is_instance_valid(GameManager.tactical_director) else null
	if is_instance_valid(relay) and int(relay.placed) != _stones_seen:
		_stones_seen = int(relay.placed)
		var pick: Array = STONE_SIDE[str(relay.pressure.kind)]
		var spots: Array[Vector2] = []
		for offset in STONE_SPOTS:
			spots.append(relay.anchor + offset)
		_build(pick, spots, [GameManager.player.global_position])
	if GameManager.boss_active and not _boss_seen:
		var boss := _boss()
		if boss != null:
			_boss_seen = true
			_build(BOSS_SIDE, _boss_spots(boss.global_position), [GameManager.player.global_position, boss.global_position])
	elif not GameManager.boss_active:
		_boss_seen = false


func _boss() -> Node2D:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_boss") == true and enemy.get("is_active") == true and enemy.get("is_dying") != true:
			return enemy
	return null


# 頭目和隊長中間往外找，上方優先，一定離兩邊都有一段距離。
func _boss_spots(boss_at: Vector2) -> Array[Vector2]:
	var middle: Vector2 = (boss_at + GameManager.player.global_position) * 0.5
	var out: Array[Vector2] = []
	for reach: float in [300.0, 400.0, 520.0]:
		for angle: float in [-90.0, -60.0, -120.0, -30.0, -150.0, 0.0, 180.0, 60.0, 120.0, 90.0]:
			out.append(middle + Vector2.from_angle(deg_to_rad(angle)) * reach)
	return out


func _build(pick: Array, spots: Array[Vector2], people: Array) -> void:
	for at in spots:
		if _clear(at, people):
			_place(int(pick[0]), at, float(pick[1]))
			return


func _clear(at: Vector2, people: Array) -> bool:
	for person in people:
		# 建築是往上長的，人站在腳底上方也會被蓋到
		if (person as Vector2).distance_to(at + Vector2(0, -60)) < PEOPLE_ROOM:
			return false
	var relay: Node = GameManager.tactical_director.get("relay") if is_instance_valid(GameManager.tactical_director) else null
	if is_instance_valid(relay):
		for stone in [relay.anchor] + relay.closed:
			if at.distance_to(stone) < STONE_ROOM:
				return false
	for row in buildings:
		if at.distance_to(row.at) < BUILDING_ROOM:
			return false
	var background := GameManager.arena.get_node_or_null("Background") if is_instance_valid(GameManager.arena) else null
	if background != null and background.has_method("get_landmarks"):
		for landmark in background.get_landmarks():
			if at.distance_to(background._nearest_image(landmark.visual_position, at)) < BUILDING_ROOM:
				return false
	return true


func _place(index: int, at: Vector2, span: float) -> void:
	var cell := ATLAS.get_size() / Vector2(4, 2)
	var region := AtlasTexture.new()
	region.atlas = ATLAS
	region.region = Rect2(Vector2(index % 4, index / 4) * cell, cell)
	var sprite := Sprite2D.new()
	sprite.texture = region
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.centered = false
	sprite.offset = Vector2(-cell.x * 0.5, -cell.y * FOOT)
	sprite.modulate.a = 0.0
	add_child(sprite)
	sprite.global_position = at
	buildings.append({"sprite": sprite, "at": at, "age": 0.0, "zoom": span / maxf(cell.x, cell.y)})
