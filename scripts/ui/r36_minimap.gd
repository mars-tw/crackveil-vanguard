extends Control

# 右上角的小地圖：自己、封印石、精英和頭目各一個亮點。
const WORLD := preload("res://scripts/services/loop_world_topology.gd")
const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const LAYOUT := preload("res://scripts/ui/battle_layout.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
const STONE := preload("res://assets/art/r111/badge_seal.webp")
var clock := 0.0
var plate := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	plate.bg_color = Color(0.03, 0.05, 0.10, 0.82)
	plate.border_color = Color("8f7a52")
	plate.set_border_width_all(2)
	plate.anti_aliasing = true


func _process(delta: float) -> void:
	var view := MOBILE.ui_layout_size(get_viewport().get_visible_rect().size)
	var phone := MOBILE.layout_tier(view) == MOBILE.LayoutTier.PHONE
	LAYOUT.place(self, LAYOUT.regions(view, phone).minimap)
	# 第一次過關前不顯示小地圖與關卡名。
	visible = GameManager.game_running and is_instance_valid(GameManager.player) and not GameManager.manual_paused and not LAYOUT.novice_hud()
	clock += delta
	if clock >= 0.1:
		clock = 0.0
		queue_redraw()


# 自己永遠在中間，其他東西照離自己多遠擺，太遠的貼在邊緣。
func _point(world_position: Vector2, center: Vector2, radius: float) -> Vector2:
	var offset := WORLD.canonical(world_position - GameManager.player.global_position) / (WORLD.PERIOD.x * 0.32) * radius
	return center + offset.limit_length(radius * 0.86)


func _dot(at: Vector2, size: float, tone: Color) -> void:
	draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, tone)
	draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * size * 0.6, Vector2.ONE * size * 1.2), false, Color(tone.lightened(0.6), 1.0))


func _draw() -> void:
	if not visible or not is_instance_valid(GameManager.player):
		return
	var center := Vector2(size.x * 0.5, size.x * 0.5)
	var radius := size.x * 0.46
	plate.set_corner_radius_all(int(radius))
	draw_style_box(plate, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	var relay: Node = GameManager.tactical_director.relay if is_instance_valid(GameManager.tactical_director) else null
	if GameManager.run_mode == "campaign" and is_instance_valid(relay) and relay.is_open():
		var at := _point(relay.anchor, center, radius)
		draw_texture_rect(STONE, Rect2(at - Vector2.ONE * 9.0, Vector2.ONE * 18.0), false)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.get("is_active") == true and (enemy.get("is_boss") == true or enemy.get("is_elite") == true):
			_dot(_point(enemy.global_position, center, radius), 11.0 if enemy.get("is_boss") else 7.0, Color("ff5a5a"))
	_dot(center, 9.0, Color("7dffe9"))
	var name := _place_name()
	if name == "":
		return
	var font := get_theme_default_font()
	var text_w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var text_x := size.x - 2 - text_w if text_w > size.x - 8 else (size.x - text_w) * 0.5
	draw_string_outline(font, Vector2(text_x, size.x + 17), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 6, Color("08121f"))
	draw_string(font, Vector2(text_x, size.x + 17), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("e3ecf7"))


func _place_name() -> String:
	var stage_label := stage_label_for(str(GameManager.run_mode), str(GameManager.selected_stage_id))
	if stage_label != "" or not is_instance_valid(GameManager.arena):
		return stage_label
	var topology := GameManager.arena.get_node_or_null("LoopWorldTopology")
	var background := GameManager.arena.get_node_or_null("Background")
	if topology == null or background == null or not background.has_method("get_landmarks"):
		return ""
	var landmarks: Array = background.get_landmarks()
	var id := int(topology.get_debug_state().get("nearest_landmark", 0))
	return str(landmarks[id].get("name", "")) if id < landmarks.size() else ""


static func stage_label_for(run_mode: String, stage_id: String) -> String:
	if run_mode == "endless":
		return ""
	var stages: Array = GameManager.STAGE_CATALOG.get_stages()
	for index in range(stages.size()):
		if str(stages[index].get("id", "")) == stage_id:
			return "第%d關・%s" % [index + 1, str(stages[index].get("name", ""))]
	return ""
