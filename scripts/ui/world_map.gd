extends CanvasLayer

const CATALOG := preload("res://scripts/services/stage_catalog.gd")
const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const ANIMATION := preload("res://scripts/animation/true_animation_library.gd")
const MAP_PATH := "res://assets/art/r34/world_map.png"
const FALLBACK_MAP_PATH := "res://assets/art/r34/map_moon.png"
const INK := Color("101b30")
const GOLD := Color("e8c87e")
const TEXT := Color("eef2ff")
const TAB_STYLE := preload("res://scripts/ui/tab_style.gd")
const PROGRESS_PLATE := Color(0.025, 0.045, 0.085, 0.92)
const PROGRESS_PAD := 8.0

class RouteCanvas extends Control:
	var points: Array[Vector2] = []
	var cleared: Array[bool] = []
	var selected: int = -1
	# R53: the route is drawn between the cards, never through them: each leg
	# is a polyline from one card's edge to the next card's edge, ending in an
	# arrowhead that points at the next stage.
	var legs: Array = []
	const ARROW := 8.0
	func _draw() -> void:
		for index in range(legs.size()):
			var leg: PackedVector2Array = legs[index]
			if leg.size() < 2:
				continue
			var color := Color(0.86, 0.73, 0.44, 0.75)
			if index < cleared.size() and cleared[index]:
				color = Color(0.99, 0.86, 0.55, 0.95)
			draw_polyline(leg, Color(0.025, 0.035, 0.065, 0.85), 7.0, true)
			draw_polyline(leg, color, 2.4, true)
			var tip: Vector2 = leg[leg.size() - 1]
			var along := (tip - leg[leg.size() - 2]).normalized()
			var side := Vector2(-along.y, along.x)
			var head := PackedVector2Array([tip, tip - along * ARROW * 1.4 + side * ARROW * 0.8, tip - along * ARROW * 1.4 - side * ARROW * 0.8])
			draw_colored_polygon(head, Color(0.025, 0.035, 0.065, 0.85))
			draw_colored_polygon(PackedVector2Array([tip - along * 1.5, tip - along * ARROW * 1.2 + side * ARROW * 0.6, tip - along * ARROW * 1.2 - side * ARROW * 0.6]), color)
		for index in range(points.size()):
			if index == selected:
				draw_arc(points[index], 29.0, 0.0, TAU, 32, Color(1.0, 0.87, 0.52, 0.85), 2.0, true)

var root: Control
var map_texture: TextureRect
var map_source: String = ""
var header: Control
var title: Label
var subtitle: Label
var progress: Label
var graph: Control
var route: RouteCanvas
var portrait_scroll: ScrollContainer
var portrait_grid: GridContainer
var detail_panel: PanelContainer
var detail_title: Label
var detail_boss: Label
var detail_description: Label
var detail_scroll: ScrollContainer
var detail_status: Label
var footer: HBoxContainer
var back_button: Button
var start_button: Button
var endless_button: Button
var stages: Array[Dictionary] = []
var node_buttons: Array[Button] = []
var selected_id: String = ""
var portrait: bool = false
var compact: bool = false
var layout_size := Vector2(1280, 720)
var starting: bool = false
var probe_enabled: bool = false
const CHAPTER_SIZE := 6
var chapter_row: HBoxContainer
var chapter_buttons: Array[Button] = []
var chapter_index: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	stages = CATALOG.get_stages()
	selected_id = str(GameManager.get("selected_stage_id"))
	if CATALOG.get_stage(selected_id).is_empty() and not stages.is_empty():
		selected_id = str(stages[0].get("id", "moon"))
	for index in range(stages.size()):
		if str(stages[index].get("id", "")) == selected_id:
			chapter_index = index / CHAPTER_SIZE
	_build_ui()
	_apply_layout()
	get_viewport().size_changed.connect(_apply_layout)
	probe_enabled = preload("res://scripts/services/qa_bridge.gd").world_map_enabled()
	call_deferred("_publish_probe")


func _build_ui() -> void:
	root = Control.new()
	root.name = "WorldMapRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	map_texture = TextureRect.new()
	map_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_source = MAP_PATH if ResourceLoader.exists(MAP_PATH) else FALLBACK_MAP_PATH
	if ResourceLoader.exists(map_source):
		map_texture.texture = load(map_source)
	root.add_child(map_texture)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.025, 0.04, 0.085, 0.36)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	header = Control.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(header)
	title = _label("世界地圖", 32, TEXT)
	subtitle = _label("選擇戰場，挑戰六位守關者", 14, Color("c7d3e8"))
	progress = _label("", 14, GOLD)
	progress.name = "ClearProgress"
	# R52: the gold count sat straight on the bright map art (low contrast, read
	# as cut off); it now has its own dark plate, sized to the words.
	var plate := StyleBoxFlat.new()
	plate.bg_color = PROGRESS_PLATE
	plate.border_color = Color(GOLD, 0.7)
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(6)
	plate.content_margin_left = PROGRESS_PAD
	plate.content_margin_right = PROGRESS_PAD
	plate.content_margin_top = 2
	plate.content_margin_bottom = 2
	progress.add_theme_stylebox_override("normal", plate)
	progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	header.add_child(subtitle)
	header.add_child(progress)

	graph = Control.new()
	graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(graph)
	chapter_row = HBoxContainer.new()
	chapter_row.add_theme_constant_override("separation", 10)
	root.add_child(chapter_row)
	for chapter in range(ceili(float(stages.size()) / CHAPTER_SIZE)):
		var tab := Button.new()
		tab.text = "裂帷群島 · 1–6" if chapter == 0 else "遠征新境 · 7–10"
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_on_chapter_pressed.bind(chapter))
		chapter_row.add_child(tab)
		chapter_buttons.append(tab)
	route = RouteCanvas.new()
	route.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	route.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graph.add_child(route)
	portrait_scroll = ScrollContainer.new()
	portrait_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	portrait_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	graph.add_child(portrait_scroll)
	portrait_grid = GridContainer.new()
	portrait_grid.columns = 2
	portrait_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_grid.add_theme_constant_override("h_separation", 12)
	portrait_grid.add_theme_constant_override("v_separation", 12)
	portrait_scroll.add_child(portrait_grid)
	for index in range(stages.size()):
		var button := Button.new()
		button.name = "Stage_" + str(stages[index].get("id", ""))
		button.text = ""
		button.clip_contents = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.set_meta("stage_id", str(stages[index].get("id", "")))
		# R51: no hover hint. The card already shows name, boss and difficulty
		# (the details panel repeats them), and on a phone the browser leaves
		# its emulated pointer on the tapped card, so the hint stayed over the
		# details panel after every touch.
		button.pressed.connect(_on_stage_pressed.bind(str(stages[index].get("id", ""))))
		_build_node_content(button, stages[index], index)
		graph.add_child(button)
		node_buttons.append(button)

	detail_panel = PanelContainer.new()
	detail_panel.name = "StageDetails"
	detail_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.06, 0.11, 0.94), Color(0.65, 0.55, 0.33, 0.65), 1))
	root.add_child(detail_panel)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 4)
	detail_panel.add_child(details)
	var detail_heading := HBoxContainer.new()
	details.add_child(detail_heading)
	detail_title = _label("", 23, TEXT)
	detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_heading.add_child(detail_title)
	detail_status = _label("", 13, GOLD)
	detail_heading.add_child(detail_status)
	detail_boss = _label("", 14, Color("cdd9ef"))
	details.add_child(detail_boss)
	detail_scroll = ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(detail_scroll)
	detail_description = _label("", 15, Color("dbe2ef"))
	detail_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(detail_description)

	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)
	back_button = Button.new()
	back_button.text = "返回主選單"
	back_button.pressed.connect(_on_back_pressed)
	footer.add_child(back_button)
	start_button = Button.new()
	start_button.text = "正式出擊"
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.pressed.connect(_on_start_pressed)
	footer.add_child(start_button)
	endless_button = Button.new()
	endless_button.text = "無盡遠征"
	endless_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	endless_button.pressed.connect(_on_endless_pressed)
	footer.add_child(endless_button)
	endless_button.add_theme_stylebox_override("normal", _panel_style(Color("39316c"), Color("bba2ff"), 2))
	endless_button.add_theme_color_override("font_disabled_color", Color("b3bbca"))
	back_button.add_theme_stylebox_override("normal", _panel_style(Color(0.035, 0.06, 0.11, 0.88), Color(0.45, 0.55, 0.70), 1))
	start_button.add_theme_stylebox_override("normal", _panel_style(Color("b99546"), GOLD, 2))
	start_button.add_theme_color_override("font_color", INK)
	start_button.add_theme_color_override("font_hover_color", INK)
	start_button.add_theme_color_override("font_pressed_color", INK)
	for button in [back_button, start_button, endless_button]:
		button.add_theme_stylebox_override("focus", _panel_style(Color(0, 0, 0, 0), Color("fff0ba"), 3))
		button.add_theme_font_size_override("font_size", 19)


func _build_node_content(button: Button, stage: Dictionary, index: int) -> void:
	var icon := TextureRect.new()
	icon.name = "BossPortrait"
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sprite_path := "res://assets/sprites/%s.png" % str(stage.get("boss_sprite", "enemy_boss"))
	var frames := ANIMATION.get_sprite_frames(sprite_path)
	if frames != null and frames.has_animation(&"idle"):
		icon.texture = frames.get_frame_texture(&"idle", 0)
	button.add_child(icon)
	var name_label := _label("%02d  %s" % [index + 1, str(stage.get("name", ""))], 16, TEXT)
	name_label.name = "StageName"
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_child(name_label)
	var boss_label := _label(str(stage.get("boss_name", "")), 13, Color("c7d3e8"))
	boss_label.name = "BossName"
	boss_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_child(boss_label)
	var difficulty := _label("", 12, GOLD)
	difficulty.name = "Difficulty"
	button.add_child(difficulty)


func _label(text_value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.035, 0.065, 0.9))
	label.add_theme_constant_override("outline_size", 2)
	return label


func _panel_style(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	style.shadow_color = Color(0, 0, 0, 0.25)
	style.shadow_size = 5
	return style


func _apply_layout() -> void:
	if root == null:
		return
	layout_size = MOBILE.apply_web_canvas_scale(self, get_viewport().get_visible_rect().size, root)
	portrait = layout_size.y > layout_size.x
	compact = layout_size.x < 1100 or layout_size.y < 580
	var compact_landscape := compact and not portrait
	var margin := 14.0 if compact else 28.0
	var header_height := 40.0 if compact_landscape else 58.0 if compact else 72.0
	var footer_height := 50.0 if compact else 56.0
	var detail_height := 150.0 if portrait else 104.0 if compact else 136.0
	var gap := 12.0 if compact else 18.0
	# R93.2：四邊各讓開系統安全區（瀏海、動態島、手勢條）。
	var insets := MOBILE.safe_insets(layout_size)
	# 取原本的邊距和安全區的較大值（不疊加），沒有瀏海的手機版面不變。
	var m_left := maxf(margin, float(insets.left))
	var m_right := maxf(margin, float(insets.right))
	var m_top := maxf(margin, float(insets.top))
	var m_bottom := maxf(margin, float(insets.bottom))
	var inner_w := layout_size.x - m_left - m_right
	header.position = Vector2(m_left, m_top)
	header.size = Vector2(inner_w, header_height)
	title.position = Vector2.ZERO
	# R51: the 34 px title is 50 px tall; the subtitle starts below it.
	title.size = Vector2(header.size.x * 0.65, 38 if compact else 50)
	title.add_theme_font_size_override("font_size", 25 if compact else 34)
	subtitle.position = Vector2(0, 38 if compact else 50)
	subtitle.visible = not compact_landscape
	subtitle.size = Vector2(header.size.x, 19)
	subtitle.add_theme_font_size_override("font_size", 12 if compact else 15)
	progress.position = Vector2(header.size.x - (122.0 if compact else 160.0), 10)
	progress.size = Vector2(122 if compact else 160, 24)
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress.add_theme_font_size_override("font_size", 13 if compact else 15)
	footer.position = Vector2(m_left, layout_size.y - m_bottom - footer_height)
	footer.size = Vector2(inner_w, footer_height)
	back_button.custom_minimum_size = Vector2(82 if layout_size.x < 800 else 142 if compact else 170, footer_height)
	back_button.text = "返回" if layout_size.x < 800 else "返回主選單"
	start_button.text = "出擊" if layout_size.x < 360 else "關卡出擊"
	start_button.custom_minimum_size = Vector2(80 if layout_size.x < 360 else 102, footer_height)
	endless_button.custom_minimum_size = Vector2(92 if layout_size.x < 360 else 102, footer_height)
	for button in [back_button, start_button, endless_button]:
		button.add_theme_font_size_override("font_size", 17 if compact else 20)
	detail_title.add_theme_font_size_override("font_size", 18 if compact else 25)
	detail_boss.add_theme_font_size_override("font_size", 12 if compact else 15)
	detail_description.add_theme_font_size_override("font_size", 13 if compact else 16)
	detail_status.add_theme_font_size_override("font_size", 12 if compact else 14)
	_update_selection()
	# R52: the clear count's plate fits its words (set by _update_selection)
	# and sits right-aligned at the top of the header.
	var progress_font := progress.get_theme_font("font")
	var progress_size := progress.get_theme_font_size("font_size")
	var progress_w := progress_font.get_string_size(progress.text, HORIZONTAL_ALIGNMENT_LEFT, -1, progress_size).x + PROGRESS_PAD * 2.0 + 6.0
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.size = Vector2(progress_w, progress_font.get_height(progress_size) + 8.0)
	progress.position = Vector2(header.size.x - progress_w, 6)
	# R51: the footer was sized while its buttons still held the wider
	# opening texts and fonts, so on a 320 px phone it kept a 355 px width
	# until the first tap and 「無盡」 sat off the screen. Size it again now.
	footer.size = Vector2(inner_w, footer_height)
	var panel_width := inner_w
	var panel_margins := detail_panel.get_theme_stylebox("panel").get_minimum_size()
	var font := detail_description.get_theme_font("font")
	var font_size := detail_description.get_theme_font_size("font_size")
	var wrap := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var body_height := font.get_multiline_string_size(detail_description.text, HORIZONTAL_ALIGNMENT_LEFT, panel_width - panel_margins.x, font_size, -1, wrap).y
	var lines := ceili(body_height / maxf(1.0, font.get_height(font_size)))
	body_height += maxi(0, lines - 1) * detail_description.get_theme_constant("line_spacing")
	var heading_height := maxf(detail_title.get_combined_minimum_size().y, detail_status.get_combined_minimum_size().y)
	var content_height := panel_margins.y + heading_height + detail_boss.get_combined_minimum_size().y + 8.0 + body_height
	# Preserve the map and footer on short screens (keep >=108px graph height on compact landscape for 2 non-overlapping node rows).
	# Extra-long records scroll cleanly inside detail_scroll.
	var max_detail_h := maxf(detail_height, layout_size.y * (0.28 if compact_landscape else 0.4))
	detail_height = clampf(ceilf(content_height), detail_height, max_detail_h)
	detail_panel.size = Vector2(panel_width, detail_height)
	detail_panel.position = Vector2(m_left, footer.position.y - gap - detail_panel.size.y)
	graph.position = Vector2(m_left, header.position.y + header_height + gap)
	chapter_row.visible = chapter_buttons.size() > 1
	if chapter_row.visible:
		chapter_row.position = graph.position if portrait else Vector2(m_left + inner_w * 0.25, m_top + 3.0)
		chapter_row.size = Vector2(inner_w if portrait else inner_w * 0.52, 40 if compact else 44)
		for tab in chapter_buttons:
			tab.custom_minimum_size.y = chapter_row.size.y
			tab.add_theme_font_size_override("font_size", 15 if compact else 18)
		if portrait:
			graph.position.y += chapter_row.size.y + 8.0
	graph.size = Vector2(inner_w, maxf(80, detail_panel.position.y - gap - graph.position.y))
	portrait_scroll.visible = portrait
	route.visible = not portrait
	for button in node_buttons:
		var wanted_parent: Node = portrait_grid if portrait else graph
		if button.get_parent() != wanted_parent:
			button.reparent(wanted_parent, false)
	var visible_indices: Array[int] = []
	for index in range(node_buttons.size()):
		node_buttons[index].visible = button_in_chapter(index)
		if node_buttons[index].visible:
			visible_indices.append(index)
	if portrait:
		portrait_grid.custom_minimum_size.x = graph.size.x - 12
		var width := (graph.size.x - 24) * 0.5
		var height := maxf(96, minf(142, (graph.size.y - 24) / 3.0))
		for index in visible_indices:
			var button := node_buttons[index]
			button.custom_minimum_size = Vector2(width, height)
			_layout_node_content(button, Vector2(width, height))
	else:
		var node_size := Vector2(170, 98) if not compact else Vector2(146, minf(64.0, maxf(48.0, graph.size.y * 0.5 - 6.0)))
		var positions: Array[Vector2] = []
		for index in visible_indices:
			var stage: Dictionary = stages[index]
			var norm: Vector2 = stage.get("node_position", Vector2(0.5, 0.5))
			positions.append(Vector2(clampf(norm.x * graph.size.x, node_size.x * 0.5, graph.size.x - node_size.x * 0.5), clampf(norm.y * graph.size.y, node_size.y * 0.5, graph.size.y - node_size.y * 0.5)))
		var legs := route_legs(positions, node_size)
		# R53: when the designed spots overlap, or a leg of the route would cross
		# a card, the stages wind from the bottom row (left to right) up to the
		# top row (right to left), so 01 sits bottom left and the next stage is
		# always the neighbour the arrow points at. (R52 stacked them in columns
		# with 02 above 01, and the route ran through the cards.)
		if _positions_overlap(positions, node_size) or legs.is_empty() and positions.size() > 1:
			positions = snake_positions(visible_indices.size(), graph.size, node_size)
			legs = route_legs(positions, node_size, true)
		route.points = positions
		route.legs = legs
		for local_index in range(visible_indices.size()):
			var index := visible_indices[local_index]
			var button := node_buttons[index]
			button.custom_minimum_size = node_size
			button.size = node_size
			button.position = positions[local_index] - node_size * 0.5
			_layout_node_content(button, node_size)
	call_deferred("_publish_probe")


# R53: two rows from the bottom up: the bottom row left to right, then the top
# row right to left. Rows sit at the graph's top and bottom edges.
static func snake_positions(count: int, area: Vector2, node_size: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var columns := maxi(1, ceili(float(count) / 2.0))
	var bottom_y := area.y - node_size.y * 0.5
	var top_y := node_size.y * 0.5
	for index in range(count):
		var column := index if index < columns else columns - 1 - (index - columns)
		var y := bottom_y if index < columns else top_y
		out.append(Vector2(area.x * (float(column) + 0.5) / float(columns), y))
	return out


# R53: one leg per pair of stages, from the edge of a card to the edge of the
# next one. A straight leg is used when it crosses no other card; otherwise
# (or for the turn of the snake) the leg steps out beside the cards. Returns
# [] when some leg cannot avoid a card (the caller then winds the stages).
static func route_legs(positions: Array[Vector2], node_size: Vector2, allow_elbow: bool = false) -> Array:
	var rects: Array[Rect2] = []
	for point in positions:
		rects.append(Rect2(point - node_size * 0.5, node_size))
	var legs: Array = []
	for index in range(positions.size() - 1):
		var from := rects[index]
		var to := rects[index + 1]
		var leg := PackedVector2Array()
		var start := _edge_point(from, to.get_center(), 4.0)
		var finish := _edge_point(to, from.get_center(), 4.0)
		if start.distance_to(finish) >= 18.0 and not _leg_hits(PackedVector2Array([start, finish]), rects, [index, index + 1]):
			leg = PackedVector2Array([start, finish])
		elif allow_elbow:
			# Out of the right edges (the turn of the snake), up, and back in.
			var side := maxf(from.end.x, to.end.x) + 22.0
			var a := Vector2(from.end.x + 4.0, from.get_center().y)
			var d := Vector2(to.end.x + 4.0, to.get_center().y)
			leg = PackedVector2Array([a, Vector2(side, a.y), Vector2(side, d.y), d])
			if _leg_hits(leg, rects, [index, index + 1]):
				return []
		else:
			return []
		legs.append(leg)
	return legs


# Where the line from the card's centre toward `target` leaves the card,
# `gap` px outside its edge.
static func _edge_point(rect: Rect2, target: Vector2, gap: float) -> Vector2:
	var center := rect.get_center()
	var direction := target - center
	if direction.length() < 0.001:
		return center
	var half := rect.size * 0.5 + Vector2(gap, gap)
	var scale := minf(half.x / maxf(0.0001, absf(direction.x)), half.y / maxf(0.0001, absf(direction.y)))
	return center + direction * scale


static func _leg_hits(leg: PackedVector2Array, rects: Array[Rect2], _skip: Array) -> bool:
	for index in range(rects.size()):
		var rect := rects[index].grow(-1.0)
		for part in range(leg.size() - 1):
			if _segment_hits_rect(leg[part], leg[part + 1], rect):
				return true
	return false


static func _segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if rect.has_point(a) or rect.has_point(b):
		return true
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for side in range(4):
		if Geometry2D.segment_intersects_segment(a, b, corners[side], corners[(side + 1) % 4]) != null:
			return true
	return false


func _positions_overlap(points: Array[Vector2], node_size: Vector2) -> bool:
	for first in range(points.size()):
		for second in range(first + 1, points.size()):
			if Rect2(points[first] - node_size * 0.5, node_size + Vector2(8, 8)).intersects(Rect2(points[second] - node_size * 0.5, node_size)):
				return true
	return false


func _layout_node_content(button: Button, box: Vector2) -> void:
	var icon := button.get_node("BossPortrait") as TextureRect
	var name_label := button.get_node("StageName") as Label
	var boss_label := button.get_node("BossName") as Label
	var difficulty := button.get_node("Difficulty") as Label
	var icon_size := 44.0 if compact else 60.0
	icon.position = Vector2(6, (box.y - icon_size) * 0.5)
	icon.size = Vector2(icon_size, icon_size)
	var text_x := icon_size + 9
	name_label.position = Vector2(text_x, maxf(5, box.y * 0.5 - 28))
	name_label.size = Vector2(box.x - text_x - 7, 20)
	name_label.add_theme_font_size_override("font_size", 13 if compact else 16)
	boss_label.position = name_label.position + Vector2(0, 23)
	boss_label.size = Vector2(name_label.size.x, 18)
	# R93.2：字級不小於 12px。
	boss_label.add_theme_font_size_override("font_size", 12 if compact else 13)
	difficulty.position = boss_label.position + Vector2(0, 20)
	difficulty.size = Vector2(name_label.size.x, 16)
	difficulty.add_theme_font_size_override("font_size", 12)
	# R51: a short card has no room for the difficulty line, which was drawn
	# cut by the card edge; the details panel below states it.
	difficulty.visible = difficulty.position.y + difficulty.get_theme_font("font").get_height(12) <= box.y - 2.0


func _update_selection() -> void:
	if detail_title == null:
		return
	var cleared: Array = GameManager.get("campaign_clears")
	var frontier_id := CATALOG.frontier_stage_id(cleared)
	var clear_count := 0
	var selected_index := -1
	route.cleared.clear()
	for index in range(node_buttons.size()):
		var stage: Dictionary = stages[index]
		var sid := str(stage.get("id", ""))
		var is_clear := cleared.has(sid)
		var unlocked := CATALOG.is_stage_unlocked(sid, cleared)
		var is_frontier := sid == frontier_id
		var chosen := sid == selected_id
		if is_clear:
			clear_count += 1
		if chosen and button_in_chapter(index):
			selected_index = index % CHAPTER_SIZE
		var accent: Color = stage.get("color", GOLD)
		var button := node_buttons[index]
		var card_fill := Color(0.025, 0.045, 0.085, 0.87 if chosen else (0.72 if unlocked else 0.45))
		var card_border := GOLD if chosen else (Color("ffcf5c") if is_frontier else (Color(accent, 0.72) if unlocked else Color(0.32, 0.38, 0.46, 0.65)))
		button.add_theme_stylebox_override("normal", _panel_style(card_fill, card_border, 3 if chosen else (2 if is_frontier else 1)))
		button.add_theme_stylebox_override("hover", _panel_style(Color(0.05, 0.08, 0.15, 0.92), accent.lightened(0.25) if unlocked else Color(0.55, 0.62, 0.72), 2))
		button.add_theme_stylebox_override("pressed", _panel_style(Color(0.10, 0.13, 0.20, 0.98), GOLD, 3))
		button.add_theme_stylebox_override("focus", _panel_style(Color(0, 0, 0, 0), Color("fff0ba"), 3))
		button.modulate = Color.WHITE if unlocked else Color(0.76, 0.80, 0.86, 0.90)
		var difficulty := button.get_node("Difficulty") as Label
		if is_clear:
			difficulty.text = "難度 %s　已通關" % str(stage.get("difficulty", 1))
			difficulty.add_theme_color_override("font_color", Color("8ae0b2"))
		elif is_frontier:
			difficulty.text = "難度 %s　推薦" % str(stage.get("difficulty", 1))
			difficulty.add_theme_color_override("font_color", Color("ffcf5c"))
		elif unlocked:
			difficulty.text = "難度 %s　可挑戰" % str(stage.get("difficulty", 1))
			difficulty.add_theme_color_override("font_color", GOLD)
		else:
			difficulty.text = "鎖　未解鎖" if compact else "鎖　通關前關解鎖"
			difficulty.add_theme_color_override("font_color", Color("9aa8ba"))
		if button_in_chapter(index):
			route.cleared.append(is_clear)
	progress.text = "已通關 %d／%d" % [clear_count, stages.size()]
	var selected := CATALOG.get_stage(selected_id)
	var selected_unlocked := CATALOG.is_stage_unlocked(selected_id, cleared)
	detail_title.text = str(selected.get("name", "選擇戰場"))
	detail_status.text = "已通關" if cleared.has(selected_id) else ("推薦出擊" if selected_id == frontier_id else ("可挑戰" if selected_unlocked else "未解鎖"))
	endless_button.disabled = not cleared.has(selected_id) or starting
	endless_button.text = ("無盡" if layout_size.x < 360 else "無盡遠征") if cleared.has(selected_id) else "未解鎖"
	detail_boss.text = "守關者：%s  ·  難度 %s" % [str(selected.get("boss_name", "")), str(selected.get("difficulty", 1))]
	detail_description.text = str(selected.get("description", "選擇一個節點，準備出擊。"))
	if not cleared.has(selected_id):
		var fc_text := CATALOG.first_clear_summary_text(selected_id)
		var unlock_feat := str(selected.get("unlock_feature_label", ""))
		if fc_text != "":
			detail_description.text += "\n首通賞：%s" % fc_text
		if unlock_feat != "":
			detail_description.text += "\n通關解鎖：%s" % unlock_feat
	if cleared.has(selected_id):
		var best: Dictionary = GameManager.endless_best.get(selected_id, {})
		var practice := GameManager.ENDLESS_ROTATION.practice_text(GameManager.endless_last_practice.get(selected_id))
		if not practice.is_empty():
			detail_description.text = practice + "\n" + detail_description.text
		else:
			detail_description.text += "\n無盡遠征已解鎖"
		if not best.is_empty():
			# R51: endless_best keeps the endless part of the kills; the result
			# screen labels the same number 無盡段.
			detail_description.text += "\n無盡最高 %d 波／%d 擊殺（無盡段）" % [int(best.get("wave", 0)), int(best.get("kills", 0))]
	elif not selected_unlocked:
		detail_description.text += "\n解鎖條件：%s" % CATALOG.unlock_requirement_text(selected_id)
	else:
		detail_description.text += "\n擊敗此關守關者，解鎖下一關與無盡地圖。"
	start_button.disabled = selected.is_empty() or starting or not selected_unlocked
	start_button.text = ("出擊" if layout_size.x < 360 else "關卡出擊") if selected_unlocked else ("未解鎖" if layout_size.x < 360 else "通關前關解鎖")
	route.selected = selected_index
	route.queue_redraw()
	# R51: the open chapter is lit, not drawn as a disabled (locked) button.
	for index in range(chapter_buttons.size()):
		TAB_STYLE.apply(chapter_buttons[index], index == chapter_index)
	call_deferred("_publish_probe")


func _on_stage_pressed(stage_id: String) -> void:
	if starting or CATALOG.get_stage(stage_id).is_empty():
		return
	if not bool(GameManager.select_stage(stage_id)):
		return
	selected_id = stage_id
	detail_scroll.scroll_vertical = 0
	var selected_chapter := 0
	for index in range(stages.size()):
		if str(stages[index].get("id", "")) == stage_id:
			selected_chapter = index / CHAPTER_SIZE
	chapter_index = selected_chapter
	_apply_layout()
	AudioManager.play_sfx("pickup", false, -7.0, 1.04)


func _on_start_pressed() -> void:
	if start_button.disabled or starting:
		return
	starting = true
	_update_selection()
	if not GameManager.start_selected_stage():
		starting = false
		_update_selection()


func button_in_chapter(index: int) -> bool:
	return index / CHAPTER_SIZE == chapter_index


func _on_chapter_pressed(index: int) -> void:
	if starting or index == chapter_index:
		return
	chapter_index = index
	detail_scroll.scroll_vertical = 0
	var first := chapter_index * CHAPTER_SIZE
	if first < stages.size():
		selected_id = str(stages[first].get("id", ""))
		GameManager.select_stage(selected_id)
	_apply_layout()


func _on_endless_pressed() -> void:
	if endless_button.disabled or starting:
		return
	starting = true
	_update_selection()
	if not GameManager.start_endless_stage(selected_id):
		starting = false
		_update_selection()


func _on_back_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		_on_back_pressed()
		get_viewport().set_input_as_handled()
	var index := int(event.keycode) - KEY_1
	if index >= 0 and index < stages.size():
		_on_stage_pressed(str(stages[index].get("id", "")))
		get_viewport().set_input_as_handled()


func _control_state(control: Control) -> Dictionary:
	var box := control.get_global_rect()
	return {"x": box.position.x, "y": box.position.y, "width": box.size.x, "height": box.size.y, "center_x": box.get_center().x, "center_y": box.get_center().y, "visible": control.is_visible_in_tree(), "disabled": control.disabled if control is BaseButton else false}


func get_debug_state() -> Dictionary:
	var nodes: Array[Dictionary] = []
	var cleared: Array = GameManager.get("campaign_clears")
	for button in node_buttons:
		var stage_id := str(button.get_meta("stage_id", ""))
		var entry := _control_state(button)
		entry.merge({
			"id": stage_id,
			"selected": stage_id == selected_id,
			"cleared": cleared.has(stage_id),
			"unlocked": CATALOG.is_stage_unlocked(stage_id, cleared),
			"disabled": button.disabled,
		})
		nodes.append(entry)
	var chapters: Array[Dictionary] = []
	for button in chapter_buttons:
		chapters.append(_control_state(button))
	return {"chapter": chapter_index, "chapters": chapters, "stage_count": stages.size(), "endless": _control_state(endless_button), "selected_stage_id": selected_id, "viewport_width": layout_size.x, "viewport_height": layout_size.y, "portrait": portrait, "compact": compact, "map_source": map_source, "nodes": nodes, "start": _control_state(start_button) if start_button != null else {}, "back": _control_state(back_button) if back_button != null else {}, "details": _control_state(detail_panel) if detail_panel != null else {}, "boss_name": detail_boss.text if detail_boss != null else "", "description": detail_description.text if detail_description != null else ""}


func _publish_probe() -> void:
	if probe_enabled and root != null:
		preload("res://scripts/services/qa_bridge.gd").world_map_publish(get_debug_state())
