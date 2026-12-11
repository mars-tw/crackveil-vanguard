extends Control

const WORLD := preload("res://scripts/services/loop_world_topology.gd")
const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const LAYOUT := preload("res://scripts/ui/battle_layout.gd")
var clock := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	var view := MOBILE.ui_layout_size(get_viewport().get_visible_rect().size)
	var phone := MOBILE.layout_tier(view) == MOBILE.LayoutTier.PHONE
	LAYOUT.place(self, LAYOUT.regions(view, phone).minimap)
	# R94：新手期（第一次過關前）不顯示小地圖與關卡名。
	# 手機橫拿的「選單」展開時讓位（hud.gd 在 root 記 menu_open）。
	var menu_open: bool = get_parent() != null and bool(get_parent().get_meta("menu_open", false))
	visible = GameManager.game_running and is_instance_valid(GameManager.player) and not GameManager.manual_paused and not LAYOUT.novice_hud() and not menu_open
	clock += delta
	if clock >= 0.1:
		clock = 0.0
		queue_redraw()

func _point(world_position: Vector2, center: Vector2, radius: float) -> Vector2:
	var canonical := WORLD.canonical(world_position)
	return center + canonical / (WORLD.PERIOD * 0.5) * radius

func _draw() -> void:
	if not visible or not is_instance_valid(GameManager.player):
		return
	var center := Vector2(size.x * 0.5, size.x * 0.5)
	var radius := size.x * 0.43
	draw_circle(center, radius + 4, Color(0.015, 0.025, 0.055, 0.88))
	draw_arc(center, radius + 4, 0, TAU, 40, Color("aebfcd"), 1.5, true)
	var points := WORLD.ring_points()
	for index in range(points.size()):
		var a := _point(points[index], center, radius)
		var b := _point(points[(index + 1) % points.size()], center, radius)
		draw_line(a, b, Color(0.89, 0.72, 0.40, 0.64), 2, true)
		draw_circle(a, 3, Color("efce89"))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.get("is_active") == true and (enemy.get("is_boss") == true or enemy.get("is_elite") == true):
			draw_circle(_point(enemy.global_position, center, radius), 4 if enemy.get("is_boss") else 2.5, Color("ff8088"))
	draw_circle(_point(GameManager.player.global_position, center, radius), 4, Color("a0fff2"))
	var topology := GameManager.arena.get_node_or_null("LoopWorldTopology") if is_instance_valid(GameManager.arena) else null
	if topology != null:
		var name := str(topology.get_debug_state().get("area_name", "環狀世界"))
		var background := GameManager.arena.get_node_or_null("Background")
		if background != null and background.has_method("get_landmarks"):
			var landmarks: Array = background.get_landmarks()
			var id := int(topology.get_debug_state().get("nearest_landmark", 0))
			if id < landmarks.size():
				name = str(landmarks[id].get("name", name))
		# R24: a campaign stage names itself under the minimap (第2關・翠晶花園),
		# so a second stage on the same loop world reads as a different stage.
		var stage_label := stage_label_for(str(GameManager.run_mode), str(GameManager.selected_stage_id))
		if stage_label != "":
			name = stage_label
		# A label wider than the minimap (第2關・翠晶花園) keeps its full width and
		# extends left from the minimap's right edge instead of being clipped.
		var font := get_theme_default_font()
		# R25: the name sits on a dark plate at 13 px so it reads over effects.
		var font_size := 13
		var text_w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var text_x := size.x - 2 - text_w if text_w > size.x - 8 else (size.x - text_w) * 0.5
		draw_rect(Rect2(text_x - 4, size.x + 3, text_w + 8, 18), Color("08121f", 0.86), true)
		draw_rect(Rect2(text_x - 4, size.x + 3, text_w + 8, 18), Color("8fd8ff", 0.55), false, 1.0)
		draw_string(font, Vector2(text_x, size.x + 17), name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("e3ecf7"))

static func stage_label_for(run_mode: String, stage_id: String) -> String:
	if run_mode == "endless":
		return ""
	var stages: Array = GameManager.STAGE_CATALOG.get_stages()
	for index in range(stages.size()):
		if str(stages[index].get("id", "")) == stage_id:
			return "第%d關・%s" % [index + 1, str(stages[index].get("name", ""))]
	return ""
