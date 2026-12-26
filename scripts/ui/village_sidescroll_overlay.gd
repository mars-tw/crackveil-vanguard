extends CanvasLayer

# R83: Playable Side-Scrolling Outpost Village with Walkable Captain, Camera Follow, and 5 Quest NPCs.

const FIELD := preload("res://scripts/services/field_art.gd")
const ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
const NPC_CATALOG := preload("res://scripts/services/village_npc_catalog.gd")
const VILLAGE_STORY := preload("res://scripts/services/village_story_link_catalog.gd")
const PET_CATALOG := preload("res://scripts/services/pet_catalog.gd")
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const TRUE_ANIM := preload("res://scripts/animation/true_animation_library.gd")
const VILLAGE_BG_PATH := "res://assets/art/r85/village_panorama.webp"
const DEFAULT_PET_SAVE_PATH := "user://coin_summon_pets.cfg"
const DEFAULT_META_SAVE_PATH := "user://veil_echo.cfg"

const PET_PATROL_LANES: Array[Dictionary] = [
	{"home_x": 250.0, "amp": 76.0, "speed": 0.62, "phase": 0.35, "y_offset": 10.0, "bob": 4.0},
	{"home_x": 560.0, "amp": 88.0, "speed": 0.74, "phase": 1.85, "y_offset": 4.0, "bob": 6.0},
	{"home_x": 900.0, "amp": 82.0, "speed": 0.86, "phase": 3.25, "y_offset": 12.0, "bob": 8.0},
]

const PET_BUBBLE_LINES := {
	"fire_fox": ["（尾巴掃過你的手，假裝是風吹的。）", "誰跟著你了。我要去顧火，剛好同一邊。", "營火是我點的，記得謝我。"],
	"thunder_bird": ["報告，屋頂巡過三圈，沒有狀況。", "那隻鴿子很可疑，我繼續盯。", "（翅膀一張，你的頭髮全站起來了。）"],
	"spirit_rabbit": ["（把啃一半的菜葉推到你面前。）", "坐下。你有黑眼圈，我幫你補一點。", "耳朵不能摸。好啦，三秒。"],
}

const PET_BUBBLE_FALLBACK := "（跟著你巡村，聞到湯的味道就先跑了。）"

const NPC_SPRITE_IDS := {
	"npc_chief": "hero_orbit_guard",
	"npc_oracle": "hero_echo_singer",
	"npc_blacksmith": "hero_ember_grenadier",
	"npc_merchant": "hero_shepherd",
	"npc_commander": "hero_rift_sniper",
}

signal feature_requested(target_id: String)

var _bg_tex: Texture2D = null
var _sprite_frames_cache: Dictionary = {}
var _pet_frames_cache: Dictionary = {}
var _owned_pet_stars: Dictionary = {}
var pet_save_path: String = DEFAULT_PET_SAVE_PATH
var _dlg_portrait: TextureRect
var _is_moving: bool = false

var player_x: float = 220.0
var target_walk_x: float = -1.0
var pending_interact_npc_id: String = ""
var facing_dir: float = 1.0
var walk_phase: float = 0.0
var anim_time: float = 0.0
var camera_x: float = 0.0
var move_left_held: bool = false
var move_right_held: bool = false
var active_npc_id: String = ""
var active_pet_bubble_id: String = ""
var active_pet_bubble_text: String = ""
var active_pet_bubble_timer: float = 0.0
# 每隻戰寵輪到第幾句，連點會換話講。
var _pet_bubble_turn: Dictionary = {}

var _root_ctrl: Control
var _world_canvas: Control
var _wallet_lbl: Label
var _hint_lbl: Label
var _interact_btn: Button
var _dlg_panel: PanelContainer
var _dlg_title: Label
var _dlg_body: Label
var _dlg_quest_lbl: Label
var _dlg_claim_btn: Button
var _dlg_side_quest_btn: Button
var _dlg_action_btn: Button
var _campfire_panel: PanelContainer
var _campfire_box: VBoxContainer
# R93：頂部改成「右上角固定的營火＋返回鍵」與「資源列」兩塊，直向時資源列換到第二行。
var _top_buttons: HBoxContainer
var _wallet_panel: PanelContainer
var _exit_btn: Button
const TOP_MARGIN := 12.0
const SIDE_MARGIN := 14.0
const TOP_BUTTON_H := 48.0

const WALK_SPEED := 340.0
const INTERACT_RANGE := 96.0

static func present(tree: SceneTree, on_feature: Callable = Callable()) -> CanvasLayer:
	if tree == null or tree.root == null:
		return null
	var existing := tree.root.get_node_or_null("VillageSideScrollOverlay")
	if existing != null:
		existing.queue_free()
	var script_res: GDScript = load("res://scripts/ui/village_sidescroll_overlay.gd")
	var ov: CanvasLayer = script_res.new()
	ov.name = "VillageSideScrollOverlay"
	if on_feature.is_valid():
		ov.feature_requested.connect(on_feature)
	tree.root.add_child(ov)
	return ov

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50

	_root_ctrl = Control.new()
	_root_ctrl.name = "VillageSideScrollRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	_world_canvas = Control.new()
	_world_canvas.name = "VillageWorldCanvas"
	_world_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_world_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_world_canvas.draw.connect(_draw_world)
	_world_canvas.gui_input.connect(_on_world_input)
	_root_ctrl.add_child(_world_canvas)

	# Top Bar
	# R93：原本資源列、營火、返回塞同一個 HBox，資源列 EXPAND_FILL 把兩顆鍵擠出直向螢幕右邊，
	# iPhone 直向出不去。現在返回鍵與營火固定在右上角（≥44px），資源列由 _apply_layout 放：
	# 橫向在同一列左邊，直向換到第二行。返回鍵用文字「返回」（字型沒有「✕」）。
	_top_buttons = HBoxContainer.new()
	_top_buttons.name = "VillageTopBar"
	_top_buttons.add_theme_constant_override("separation", 8)
	_root_ctrl.add_child(_top_buttons)

	_wallet_panel = PanelContainer.new()
	_wallet_panel.name = "VillageWalletPanel"
	_wallet_panel.clip_contents = true
	var wst := StyleBoxFlat.new()
	wst.bg_color = Color(0.05, 0.09, 0.16, 0.88)
	wst.border_color = Color("ffcf5c")
	wst.set_border_width_all(1)
	wst.set_corner_radius_all(8)
	wst.content_margin_left = 10
	wst.content_margin_right = 10
	_wallet_panel.add_theme_stylebox_override("panel", wst)
	_wallet_lbl = Label.new()
	_wallet_lbl.add_theme_font_size_override("font_size", 13)
	_wallet_lbl.add_theme_color_override("font_color", Color("ffe38a"))
	_wallet_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wallet_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wallet_panel.add_child(_wallet_lbl)
	_root_ctrl.add_child(_wallet_panel)

	var quick_list_btn := Button.new()
	quick_list_btn.name = "VillageQuickListBtn"
	quick_list_btn.text = "快速清單"
	quick_list_btn.custom_minimum_size = Vector2(82.0, TOP_BUTTON_H)
	quick_list_btn.pressed.connect(func():
		queue_free()
		feature_requested.emit("quick_list"))
	_top_buttons.add_child(quick_list_btn)

	var campfire_btn := Button.new()
	campfire_btn.name = "VillageCampfireBtn"
	campfire_btn.text = "營火祝福"
	campfire_btn.custom_minimum_size = Vector2(84.0, TOP_BUTTON_H)
	campfire_btn.pressed.connect(_open_campfire_panel)
	_top_buttons.add_child(campfire_btn)

	_exit_btn = Button.new()
	_exit_btn.name = "VillageExitBtn"
	_exit_btn.text = "返回"
	_exit_btn.custom_minimum_size = Vector2(70.0, TOP_BUTTON_H)
	_exit_btn.pressed.connect(queue_free)
	_top_buttons.add_child(_exit_btn)

	# Bottom Hint + Touch Controls
	var bottom_box := VBoxContainer.new()
	bottom_box.name = "VillageControlsBox"
	bottom_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_box.offset_left = 14.0
	bottom_box.offset_right = -14.0
	bottom_box.offset_top = -94.0
	bottom_box.offset_bottom = -12.0
	bottom_box.add_theme_constant_override("separation", 6)
	_root_ctrl.add_child(bottom_box)

	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.clip_text = true
	_hint_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", Color("d8efff"))
	_hint_lbl.text = "點地面或按左移、右移走動，村民和戰寵都可以點。"
	bottom_box.add_child(_hint_lbl)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	bottom_box.add_child(ctrl_row)

	var left_btn := Button.new()
	left_btn.name = "VillageMoveLeftBtn"
	left_btn.text = "◀ 左移"
	left_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_btn.clip_text = true
	left_btn.custom_minimum_size = Vector2(0.0, 48.0)
	left_btn.button_down.connect(func(): move_left_held = true; target_walk_x = -1.0)
	left_btn.button_up.connect(func(): move_left_held = false)
	ctrl_row.add_child(left_btn)

	_interact_btn = Button.new()
	_interact_btn.name = "VillageInteractBtn"
	_interact_btn.text = "對話互動"
	_interact_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_interact_btn.clip_text = true
	_interact_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_interact_btn.disabled = true
	_interact_btn.pressed.connect(_interact_nearest_npc)
	ctrl_row.add_child(_interact_btn)

	var right_btn := Button.new()
	right_btn.name = "VillageMoveRightBtn"
	right_btn.text = "右移 ▶"
	right_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_btn.clip_text = true
	right_btn.custom_minimum_size = Vector2(0.0, 48.0)
	right_btn.button_down.connect(func(): move_right_held = true; target_walk_x = -1.0)
	right_btn.button_up.connect(func(): move_right_held = false)
	ctrl_row.add_child(right_btn)

	# NPC Dialogue & Quest Modal Drawer
	_dlg_panel = PanelContainer.new()
	_dlg_panel.name = "NpcDialoguePanel"
	_dlg_panel.visible = false
	var dst := StyleBoxFlat.new()
	# R94.3B：對話框完全不透明，後面 NPC 名牌的字不透出來。
	dst.bg_color = Color(0.05, 0.10, 0.19, 1.0)
	dst.border_color = Color("ffcf5c")
	dst.set_border_width_all(2)
	dst.set_corner_radius_all(12)
	dst.content_margin_left = 16
	dst.content_margin_right = 16
	dst.content_margin_top = 14
	dst.content_margin_bottom = 14
	_dlg_panel.add_theme_stylebox_override("panel", dst)
	_root_ctrl.add_child(_dlg_panel)

	# R93：對話框內容太多時，橫向會超出畫面底部、直向右緣被長按鈕撐出螢幕。內容改放捲動區、
	# 標題與按鈕文字可換行；底部「前往／繼續逛村」一列固定在框內，不必捲動就按得到。
	var dlg_outer := VBoxContainer.new()
	dlg_outer.add_theme_constant_override("separation", 8)
	_dlg_panel.add_child(dlg_outer)
	var dlg_scroll := ScrollContainer.new()
	dlg_scroll.name = "NpcDialogueScroll"
	dlg_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dlg_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dlg_outer.add_child(dlg_scroll)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg_scroll.add_child(dv)

	var dhead := HBoxContainer.new()
	dhead.add_theme_constant_override("separation", 10)
	_dlg_portrait = TextureRect.new()
	_dlg_portrait.name = "NpcPortraitRect"
	_dlg_portrait.custom_minimum_size = Vector2(56.0, 56.0)
	_dlg_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dlg_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dhead.add_child(_dlg_portrait)
	_dlg_title = Label.new()
	_dlg_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dlg_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_title.add_theme_font_size_override("font_size", 17)
	_dlg_title.add_theme_color_override("font_color", Color("ffe38a"))
	dhead.add_child(_dlg_title)
	dv.add_child(dhead)

	_dlg_body = Label.new()
	_dlg_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body.add_theme_font_size_override("font_size", 14)
	_dlg_body.add_theme_color_override("font_color", Color("eef7ff"))
	dv.add_child(_dlg_body)

	_dlg_quest_lbl = Label.new()
	_dlg_quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_quest_lbl.add_theme_font_size_override("font_size", 13)
	_dlg_quest_lbl.add_theme_color_override("font_color", Color("8ae0b2"))
	dv.add_child(_dlg_quest_lbl)

	_dlg_claim_btn = Button.new()
	_dlg_claim_btn.name = "NpcQuestClaimBtn"
	_dlg_claim_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_dlg_claim_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_claim_btn.pressed.connect(_on_claim_npc_quest)
	dv.add_child(_dlg_claim_btn)

	_dlg_side_quest_btn = Button.new()
	_dlg_side_quest_btn.name = "NpcStorySideQuestBtn"
	_dlg_side_quest_btn.visible = false
	_dlg_side_quest_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_dlg_side_quest_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_side_quest_btn.pressed.connect(_on_claim_story_side_quest)
	dv.add_child(_dlg_side_quest_btn)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	_dlg_action_btn = Button.new()
	_dlg_action_btn.name = "NpcOpenFeatureBtn"
	_dlg_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_action_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_dlg_action_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_action_btn.pressed.connect(_on_npc_feature_action)
	btn_row.add_child(_dlg_action_btn)

	var close_dlg := Button.new()
	close_dlg.name = "NpcDialogueCloseBtn"
	close_dlg.text = "繼續逛村"
	close_dlg.custom_minimum_size = Vector2(96.0, 44.0)
	close_dlg.pressed.connect(func():
		active_npc_id = ""
		_dlg_panel.visible = false)
	btn_row.add_child(close_dlg)
	dlg_outer.add_child(btn_row)

	# R87: Campfire Pre-Battle Buff Drawer
	_campfire_panel = PanelContainer.new()
	_campfire_panel.name = "CampfireBuffPanel"
	_campfire_panel.visible = false
	_campfire_panel.add_theme_stylebox_override("panel", dst)
	_root_ctrl.add_child(_campfire_panel)
	_campfire_box = VBoxContainer.new()
	_campfire_box.add_theme_constant_override("separation", 6)
	_campfire_panel.add_child(_campfire_box)

	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_layout):
		get_viewport().size_changed.connect(_apply_layout)
	if ResourceLoader.exists(VILLAGE_BG_PATH):
		_bg_tex = load(VILLAGE_BG_PATH) as Texture2D
	_preload_character_sprites()
	_preload_pet_sprites()
	refresh_owned_pets()
	_apply_layout()
	_refresh_wallet()


func _preload_character_sprites() -> void:
	for sid in ["hero_captain", "hero_orbit_guard", "hero_echo_singer", "hero_ember_grenadier", "hero_shepherd", "hero_rift_sniper"]:
		var sf: SpriteFrames = TRUE_ANIM.get_sprite_frames(sid)
		if sf != null:
			_sprite_frames_cache[sid] = sf


func _preload_pet_sprites() -> void:
	for pid in PET_CATALOG.IDS:
		var sf: SpriteFrames = PET_CATALOG.get_frames(pid)
		if sf != null:
			_pet_frames_cache[pid] = sf


func _get_pet_anim_frame(pet_id: String, anim_name: StringName, t: float) -> Texture2D:
	var sf: SpriteFrames = _pet_frames_cache.get(pet_id, null)
	if sf == null:
		sf = PET_CATALOG.get_frames(pet_id)
		if sf != null:
			_pet_frames_cache[pet_id] = sf
	if sf == null:
		return null
	var use_anim: StringName = anim_name if sf.has_animation(anim_name) else &"idle"
	if not sf.has_animation(use_anim):
		return null
	var cnt := sf.get_frame_count(use_anim)
	if cnt <= 0:
		return null
	var fps := maxf(1.0, sf.get_animation_speed(use_anim))
	var idx := int(floor(t * fps)) % cnt
	return sf.get_frame_texture(use_anim, idx)


func refresh_owned_pets() -> void:
	_owned_pet_stars.clear()
	var mp := get_node_or_null("/root/MetaProgress")
	var allow_default_cfg := mp == null or str(mp.get("save_path")) == DEFAULT_META_SAVE_PATH
	if pet_save_path != "" and (pet_save_path != DEFAULT_PET_SAVE_PATH or allow_default_cfg):
		var cfg := ConfigFile.new()
		if cfg.load(pet_save_path) == OK:
			var stored: Variant = cfg.get_value("pets", "collection", {})
			if stored is Dictionary:
				for pid in PET_CATALOG.IDS:
					var stars := clampi(int(stored.get(pid, 0)), 0, PET_CATALOG.MAX_STARS)
					if stars > 0:
						_owned_pet_stars[pid] = stars


func _collect_owned_pet_stars() -> Dictionary:
	var stars_map: Dictionary = _owned_pet_stars.duplicate(true)
	if is_inside_tree():
		var director := get_tree().get_first_node_in_group("coin_summon_director")
		if director != null:
			var live_col: Variant = director.get("collection")
			if live_col is Dictionary:
				for pid in PET_CATALOG.IDS:
					var st := clampi(int(live_col.get(pid, 0)), 0, PET_CATALOG.MAX_STARS)
					if st > int(stars_map.get(pid, 0)):
						stars_map[pid] = st
	var mp := get_node_or_null("/root/MetaProgress")
	if mp != null:
		var mp_stars: Variant = mp.get("pet_stars")
		if mp_stars is Dictionary:
			for pid in PET_CATALOG.IDS:
				var st := clampi(int(mp_stars.get(pid, 0)), 0, PET_CATALOG.MAX_STARS)
				if st > int(stars_map.get(pid, 0)):
					stars_map[pid] = st
		var mp_owned: Variant = mp.get("owned_pets")
		if mp_owned is Array:
			for pid_v in mp_owned:
				var pid := str(pid_v)
				if PET_CATALOG.IDS.has(pid) and int(stars_map.get(pid, 0)) <= 0:
					stars_map[pid] = 1
	return stars_map


func get_patrolling_pet_ids() -> Array[String]:
	var stars_map := _collect_owned_pet_stars()
	var owned_pets: Array[String] = []
	var mp := get_node_or_null("/root/MetaProgress")
	var equipped_id := str(mp.get("equipped_pet_id")) if mp != null and mp.get("equipped_pet_id") != null else ""
	if PET_CATALOG.IDS.has(equipped_id) and int(stars_map.get(equipped_id, 0)) > 0:
		owned_pets.append(equipped_id)
	for pid in PET_CATALOG.IDS:
		if int(stars_map.get(pid, 0)) > 0 and not owned_pets.has(pid):
			owned_pets.append(pid)
	var cleared_ch: Array = mp.story_chapters_cleared if mp != null else []
	var recon := VILLAGE_STORY.current_reconstruction_tier(cleared_ch)
	var recon_lv := int(recon.get("level", 1))
	var pet_count := clampi(maxi(owned_pets.size(), recon_lv), 1, PET_CATALOG.IDS.size())
	var result: Array[String] = []
	for pid in owned_pets:
		if result.size() >= pet_count:
			break
		result.append(pid)
	for pid in PET_CATALOG.IDS:
		if result.size() >= pet_count:
			break
		if not result.has(pid):
			result.append(pid)
	return result


func get_patrolling_pet_states() -> Array[Dictionary]:
	var sz := _world_canvas.size if is_instance_valid(_world_canvas) and _world_canvas.size.y > 0.0 else Vector2(1280.0, 720.0)
	var ground_y := sz.y * NPC_CATALOG.GROUND_Y_RATIO
	var stars_map := _collect_owned_pet_stars()
	var ids := get_patrolling_pet_ids()
	var states: Array[Dictionary] = []
	for slot_idx in range(ids.size()):
		var pid := ids[slot_idx]
		var lane: Dictionary = PET_PATROL_LANES[slot_idx % PET_PATROL_LANES.size()]
		var theta := anim_time * float(lane.speed) + float(lane.phase)
		var world_x := float(lane.home_x) + sin(theta) * float(lane.amp)
		var vel_x := cos(theta) * float(lane.amp) * float(lane.speed)
		var is_pausing := absf(cos(theta)) < 0.22
		var anim_name: StringName = &"idle" if is_pausing else &"walk"
		var bob_y := 0.0 if is_pausing else absf(sin(anim_time * 7.5 + float(slot_idx) * 1.3)) * float(lane.bob)
		var pdef := PET_CATALOG.get_pet(pid)
		var draw_size := clampf(124.0 * float(pdef.get("visual_scale", 0.6)), 58.0, 82.0)
		var pet_ground_y := ground_y + float(lane.y_offset)
		var screen_x := world_x - camera_x
		var center_y := pet_ground_y - draw_size * 0.45 - bob_y
		states.append({
			"id": pid,
			"name": str(pdef.get("name", pid)),
			"color": pdef.get("color", Color("ffcf5c")),
			"stars": int(stars_map.get(pid, 0)),
			"slot": slot_idx,
			"world_x": world_x,
			"screen_x": screen_x,
			"ground_y": pet_ground_y,
			"center_y": center_y,
			"draw_size": draw_size,
			"bob_y": bob_y,
			"anim": anim_name,
			"facing_left": vel_x < 0.0,
		})
	return states


func interact_with_pet(pet_id: String) -> String:
	var target_id := pet_id
	if not PET_CATALOG.IDS.has(target_id):
		var patrolling := get_patrolling_pet_ids()
		target_id = patrolling[0] if not patrolling.is_empty() else "fire_fox"
	active_pet_bubble_id = target_id
	var lines: Array = PET_BUBBLE_LINES.get(target_id, [PET_BUBBLE_FALLBACK])
	var turn := int(_pet_bubble_turn.get(target_id, 0))
	_pet_bubble_turn[target_id] = turn + 1
	active_pet_bubble_text = str(lines[turn % lines.size()])
	active_pet_bubble_timer = 3.2
	if is_instance_valid(_world_canvas):
		_world_canvas.queue_redraw()
	return active_pet_bubble_text


func _get_anim_frame(sid: String, anim_name: StringName, t: float) -> Texture2D:
	var sf: SpriteFrames = _sprite_frames_cache.get(sid, null)
	if sf == null or not sf.has_animation(anim_name):
		return null
	var cnt := sf.get_frame_count(anim_name)
	if cnt <= 0:
		return null
	var fps := maxf(1.0, sf.get_animation_speed(anim_name))
	var idx := int(floor(t * fps)) % cnt
	return sf.get_frame_texture(anim_name, idx)

func _apply_layout() -> void:
	if not is_instance_valid(_root_ctrl):
		return
	var raw_vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(393.0, 852.0)
	if raw_vp.x <= 0.0:
		raw_vp = Vector2(393.0, 852.0)
	var full_vp := MOBILE_TUNING.apply_web_canvas_scale(self, raw_vp, _root_ctrl)
	# R93.2：按鈕與資訊框都放在系統安全區內（橫拿 iPhone 的瀏海側、底部手勢條）；背景照樣畫滿整個畫面。
	var insets := MOBILE_TUNING.safe_insets(full_vp)
	var origin := Vector2(float(insets.left), float(insets.top))
	var vp := full_vp - Vector2(float(insets.left) + float(insets.right), float(insets.top) + float(insets.bottom))
	var header_bottom := _layout_top_bar(vp, origin)
	var controls_box := _root_ctrl.get_node_or_null("VillageControlsBox") as Control
	if controls_box != null:
		# 窄手機（不到 400 寬）左右邊距收到 8，三顆移動鍵才放得下。
		var side := 8.0 if vp.x < 400.0 else 14.0
		controls_box.offset_left = side + float(insets.left)
		controls_box.offset_right = -side - float(insets.right)
		controls_box.offset_top = -94.0 - float(insets.bottom)
		controls_box.offset_bottom = -12.0 - float(insets.bottom)
	var dw := minf(vp.x - 28.0, 500.0)
	var dh := minf(vp.y - 170.0, 320.0)
	_dlg_panel.size = Vector2(maxf(240.0, dw), maxf(240.0, dh + 36.0))
	_dlg_panel.position = origin + Vector2((vp.x - _dlg_panel.size.x) * 0.5, maxf(header_bottom - origin.y + 8.0, (vp.y - _dlg_panel.size.y) * 0.45))
	if is_instance_valid(_campfire_panel):
		_campfire_panel.size = Vector2(maxf(240.0, dw), maxf(240.0, dh))
		_campfire_panel.position = origin + Vector2((vp.x - _campfire_panel.size.x) * 0.5, maxf(header_bottom - origin.y + 8.0, (vp.y - _campfire_panel.size.y) * 0.45))
	# 窄手機直拿時底部「左移／對話互動／右移」放不下：字縮小（不小於 12px），還不夠就換行。
	_fit_texts_later()


## 放右上角的營火＋返回鍵與資源列，回傳頂部區塊的下緣。
func _layout_top_bar(vp: Vector2, origin: Vector2 = Vector2.ZERO) -> float:
	if not is_instance_valid(_top_buttons) or not is_instance_valid(_wallet_panel):
		return origin.y + TOP_MARGIN + TOP_BUTTON_H
	var buttons_size := _top_buttons.get_combined_minimum_size()
	_top_buttons.position = origin + Vector2(vp.x - SIDE_MARGIN - buttons_size.x, TOP_MARGIN)
	_top_buttons.size = buttons_size
	var row_room := _top_buttons.position.x - 8.0 - SIDE_MARGIN
	var portrait := vp.y > vp.x
	var label_pad := 20.0
	if portrait or row_room < 260.0:
		var full := vp.x - SIDE_MARGIN * 2.0
		# 自動換行的字要先給定寬度，不然最小高度會照「一字一行」算，整塊撐到幾百 px 高。
		_wallet_lbl.custom_minimum_size = Vector2(full - label_pad, 0.0)
		_wallet_panel.position = origin + Vector2(SIDE_MARGIN, TOP_MARGIN + buttons_size.y + 8.0)
		_wallet_panel.size = Vector2(full, 0.0)
		_wallet_panel.reset_size()
		_wallet_panel.size = Vector2(full, maxf(_wallet_panel.get_combined_minimum_size().y, 40.0))
		return _wallet_panel.position.y + _wallet_panel.size.y
	_wallet_lbl.custom_minimum_size = Vector2(row_room - label_pad, 0.0)
	_wallet_panel.position = origin + Vector2(SIDE_MARGIN, TOP_MARGIN)
	_wallet_panel.size = Vector2(row_room, maxf(buttons_size.y, _wallet_panel.get_combined_minimum_size().y))
	return origin.y + TOP_MARGIN + _wallet_panel.size.y

func _fit_texts_later() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_inside_tree() and is_instance_valid(_root_ctrl):
		preload("res://scripts/ui/text_fit.gd").fit_tree(_root_ctrl)


func _refresh_wallet() -> void:
	if not is_instance_valid(_wallet_lbl):
		return
	var mp := get_node_or_null("/root/MetaProgress")
	if mp != null:
		var tier := VILLAGE_STORY.current_reconstruction_tier(mp.story_chapters_cleared)
		var cb: Dictionary = mp.get_active_campfire_buff_def() if mp.has_method("get_active_campfire_buff_def") else {}
		var buff_txt := "｜祝福:%s" % str(cb.get("name", "")) if not cb.is_empty() else ""
		_wallet_lbl.text = "村莊復興 Lv.%d/4 %s（主線 %d/10）｜殘響 %d｜券 %d%s" % [int(tier.level), str(tier.name), mp.story_chapters_cleared.size(), int(mp.shards), int(mp.summon_tickets), buff_txt]
		# R93：直向時資源列在第二行，字數變了高度也會變，重新排一次頂部。
		_apply_layout()


func _open_campfire_panel() -> void:
	if not is_instance_valid(_campfire_panel) or not is_instance_valid(_campfire_box):
		return
	_dlg_panel.visible = false
	for ch in _campfire_box.get_children():
		_campfire_box.remove_child(ch)
		ch.queue_free()
	var mp := get_node_or_null("/root/MetaProgress")
	var cleared: Array = mp.story_chapters_cleared if mp != null else []
	var tier := VILLAGE_STORY.current_reconstruction_tier(cleared)
	var title := Label.new()
	title.text = "★ 營火祝福（村莊復興 Lv.%d/4・%s）" % [int(tier.level), str(tier.name)]
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("ffe38a"))
	_campfire_box.add_child(title)
	var sub := Label.new()
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.text = str(tier.desc)
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color("c9e3f5"))
	_campfire_box.add_child(sub)
	for b in VILLAGE_STORY.all_campfire_buffs():
		var bid := str(b.id)
		var unlocked := VILLAGE_STORY.is_campfire_buff_unlocked(bid, cleared)
		var active := mp != null and str(mp.active_campfire_buff) == bid
		var btn := Button.new()
		btn.name = "CampfireBuff_" + bid
		btn.custom_minimum_size = Vector2(0.0, 42.0)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = not unlocked
		btn.text = ("✓ 生效中：%s" % str(b.name)) if active else ("%s：%s" % [str(b.name), str(b.desc)])
		btn.pressed.connect(func():
			if mp != null and mp.has_method("select_campfire_buff"):
				mp.select_campfire_buff(bid)
			_refresh_wallet()
			_open_campfire_panel())
		_campfire_box.add_child(btn)
	var cbtn := Button.new()
	cbtn.name = "CampfireCloseBtn"
	cbtn.text = "關閉營火"
	cbtn.custom_minimum_size = Vector2(0.0, 38.0)
	cbtn.pressed.connect(func(): _campfire_panel.visible = false)
	_campfire_box.add_child(cbtn)
	_campfire_panel.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _campfire_panel != null and _campfire_panel.visible:
			_campfire_panel.visible = false
		elif _dlg_panel != null and _dlg_panel.visible:
			active_npc_id = ""
			_dlg_panel.visible = false
		else:
			queue_free()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_P:
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_E or kc == KEY_SPACE or kc == KEY_ENTER:
			if not _dlg_panel.visible and (_campfire_panel == null or not _campfire_panel.visible):
				_interact_nearest_npc()
				get_viewport().set_input_as_handled()

func _on_world_input(event: InputEvent) -> void:
	if _dlg_panel.visible or (_campfire_panel != null and _campfire_panel.visible):
		return
	var tap_pos := Vector2(-1.0, -1.0)
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		tap_pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		tap_pos = (event as InputEventScreenTouch).position
	if tap_pos.x < 0.0:
		return
	for pstate in get_patrolling_pet_states():
		var psx := float(pstate.screen_x)
		var pcy := float(pstate.center_y)
		if absf(tap_pos.x - psx) <= 44.0 and absf(tap_pos.y - pcy) <= 46.0:
			interact_with_pet(str(pstate.id))
			return
	var world_tap_x := clampf(tap_pos.x + camera_x, 80.0, NPC_CATALOG.WORLD_WIDTH - 80.0)
	target_walk_x = world_tap_x
	pending_interact_npc_id = ""
	for npc in NPC_CATALOG.all_npcs():
		if absf(world_tap_x - float(npc.x)) <= 56.0:
			pending_interact_npc_id = str(npc.id)
			target_walk_x = float(npc.x) - 36.0 if player_x < float(npc.x) else float(npc.x) + 36.0
			break

func _process(delta: float) -> void:
	anim_time += delta
	if active_pet_bubble_timer > 0.0:
		active_pet_bubble_timer = maxf(0.0, active_pet_bubble_timer - delta)
		if active_pet_bubble_timer <= 0.0:
			active_pet_bubble_id = ""
			active_pet_bubble_text = ""
	var dir := 0.0
	var modal_open := _dlg_panel.visible or (_campfire_panel != null and _campfire_panel.visible)
	if not modal_open:
		if move_left_held or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			dir -= 1.0
			target_walk_x = -1.0
			pending_interact_npc_id = ""
		if move_right_held or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			dir += 1.0
			target_walk_x = -1.0
			pending_interact_npc_id = ""
		if dir == 0.0 and target_walk_x >= 0.0:
			var diff := target_walk_x - player_x
			if absf(diff) <= 8.0:
				player_x = target_walk_x
				target_walk_x = -1.0
				if pending_interact_npc_id != "":
					var nid := pending_interact_npc_id
					pending_interact_npc_id = ""
					open_npc_dialogue(nid)
			else:
				dir = signf(diff)
	_is_moving = dir != 0.0
	if _is_moving:
		facing_dir = dir
		player_x = clampf(player_x + dir * WALK_SPEED * delta, 70.0, NPC_CATALOG.WORLD_WIDTH - 70.0)
		walk_phase += delta * 11.0
	var view_w := _world_canvas.size.x if _world_canvas.size.x > 0.0 else 400.0
	var desired_cam := clampf(player_x - view_w * 0.5, 0.0, maxf(0.0, NPC_CATALOG.WORLD_WIDTH - view_w))
	camera_x = lerpf(camera_x, desired_cam, minf(1.0, delta * 9.0))
	var nearest := _find_nearest_npc()
	if not nearest.is_empty():
		_interact_btn.disabled = false
		_interact_btn.text = "對話：%s" % str(nearest.name)
		_hint_lbl.text = "【%s】%s，點「對話」聊聊。" % [str(nearest.name), str(nearest.role)]
	else:
		_interact_btn.disabled = true
		_interact_btn.text = "對話互動"
		if active_pet_bubble_timer > 0.0 and active_pet_bubble_text != "":
			_hint_lbl.text = active_pet_bubble_text
		else:
			_hint_lbl.text = "點地面或按左移、右移走動，村民和戰寵都可以點。"
	_world_canvas.queue_redraw()

func _find_nearest_npc() -> Dictionary:
	var best: Dictionary = {}
	var best_d := INTERACT_RANGE
	for npc in NPC_CATALOG.all_npcs():
		var d := absf(player_x - float(npc.x))
		if d <= best_d:
			best_d = d
			best = npc
	return best

func _interact_nearest_npc() -> void:
	var nearest := _find_nearest_npc()
	if not nearest.is_empty():
		open_npc_dialogue(str(nearest.id))

func open_npc_dialogue(npc_id: String) -> void:
	var npc := NPC_CATALOG.npc_by_id(npc_id)
	active_npc_id = str(npc.id)
	var mp := get_node_or_null("/root/MetaProgress")
	if mp != null and mp.has_method("mark_village_npc_talked"):
		mp.mark_village_npc_talked(active_npc_id)
	var q: Dictionary = npc.get("quest", {})
	var qid := str(q.get("id", ""))
	var claimed: bool = mp != null and mp.village_npc_quests_claimed.has(qid)
	var ready: bool = mp != null and mp.has_method("is_village_npc_quest_ready") and bool(mp.is_village_npc_quest_ready(qid))
	_dlg_title.text = "【%s】%s" % [str(npc.name), str(npc.role)]
	if is_instance_valid(_dlg_portrait):
		var p_sid := str(NPC_SPRITE_IDS.get(active_npc_id, "hero_captain"))
		_dlg_portrait.texture = _get_anim_frame(p_sid, &"idle", 0.0)
	var cleared_ch: Array = mp.story_chapters_cleared if mp != null else []
	_dlg_body.text = VILLAGE_STORY.dynamic_npc_greeting(active_npc_id, str(npc.greeting), cleared_ch)
	var rw_txt := "獎勵：殘響+%d・券+%d・核+%d" % [int(q.get("shards", 0)), int(q.get("tickets", 0)), int(q.get("cores", 0))]
	var status_txt := "✓ 任務已完成（獎勵已領取）" if claimed else ("★ 做完了！按下面領獎勵" if ready else "進行中：%s" % str(q.get("desc", "")))
	_dlg_quest_lbl.text = "%s\n%s\n%s" % [str(q.get("title", "")), status_txt, rw_txt]
	_dlg_claim_btn.visible = not claimed
	_dlg_claim_btn.disabled = not ready
	_dlg_claim_btn.text = "✓ 完成任務・領取獎勵" if ready else "任務進行中（做完就能領）"
	# R87: Story-Linked Side Quest per NPC (supports multiple chapters per NPC)
	var sq_claimed_arr: Array = mp.story_side_quests_claimed if mp != null else []
	var sq := VILLAGE_STORY.side_quest_for_npc(active_npc_id, sq_claimed_arr, cleared_ch)
	if is_instance_valid(_dlg_side_quest_btn):
		if sq.is_empty():
			_dlg_side_quest_btn.visible = false
		else:
			var sqid := str(sq.id)
			var sq_claimed: bool = mp != null and mp.story_side_quests_claimed.has(sqid)
			var sq_ready: bool = mp != null and mp.has_method("is_story_side_quest_ready") and bool(mp.is_story_side_quest_ready(sqid))
			_dlg_side_quest_btn.visible = not sq_claimed
			_dlg_side_quest_btn.disabled = not sq_ready
			_dlg_side_quest_btn.text = "★ 領取「%s」（殘響+%d・券+%d）" % [str(sq.title), int(sq.shards), int(sq.tickets)] if sq_ready else "%s（打完這章就能領）" % str(sq.title)
	_dlg_action_btn.text = str(npc.get("action_label", "前往功能 ▶"))
	if is_instance_valid(_campfire_panel):
		_campfire_panel.visible = false
	_dlg_panel.visible = true
	_refresh_wallet()


func _on_claim_story_side_quest() -> void:
	var mp := get_node_or_null("/root/MetaProgress")
	var sq_claimed_arr: Array = mp.story_side_quests_claimed if mp != null else []
	var cleared_ch: Array = mp.story_chapters_cleared if mp != null else []
	var sq := VILLAGE_STORY.side_quest_for_npc(active_npc_id, sq_claimed_arr, cleared_ch)
	if sq.is_empty():
		return
	if mp != null and mp.has_method("claim_story_side_quest"):
		mp.claim_story_side_quest(str(sq.id))
	open_npc_dialogue(active_npc_id)

func _on_claim_npc_quest() -> void:
	var npc := NPC_CATALOG.npc_by_id(active_npc_id)
	var q: Dictionary = npc.get("quest", {})
	var qid := str(q.get("id", ""))
	var mp := get_node_or_null("/root/MetaProgress")
	if mp != null and mp.has_method("claim_village_npc_quest"):
		mp.claim_village_npc_quest(qid)
	open_npc_dialogue(active_npc_id)

func _on_npc_feature_action() -> void:
	var npc := NPC_CATALOG.npc_by_id(active_npc_id)
	var target := str(npc.get("action_target", ""))
	queue_free()
	if target != "":
		feature_requested.emit(target)

func _draw_world() -> void:
	var sz := _world_canvas.size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var ground_y := sz.y * NPC_CATALOG.GROUND_Y_RATIO
	# 1. Painted Panoramic Side-Scrolling Village Backdrop (R85 — zero ugly SVG/flat boxes!)
	if _bg_tex != null:
		var bg_rect := Rect2(Vector2(-camera_x, 0.0), Vector2(NPC_CATALOG.WORLD_WIDTH, sz.y))
		_world_canvas.draw_texture_rect(_bg_tex, bg_rect, false)
	else:
		_world_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.08, 0.16))
	# Soft bottom vignette for readable touch controls
	_world_canvas.draw_rect(Rect2(Vector2(0.0, sz.y - 108.0), Vector2(sz.x, 108.0)), Color(0.03, 0.05, 0.10, 0.72))

	var mp := get_node_or_null("/root/MetaProgress")
	var cleared_ch: Array = mp.story_chapters_cleared if mp != null else []
	var recon := VILLAGE_STORY.current_reconstruction_tier(cleared_ch)
	var recon_lv := int(recon.get("level", 1))
	# Living Village Reconstruction ambiance & strolling allied heroes
	if recon_lv >= 2:
		var lantern_glow := 0.14 + float(recon_lv - 2) * 0.06 + sin(anim_time * 3.0) * 0.03
		for lx in [340.0, 740.0, 1140.0, 1540.0]:
			var sx: float = float(lx) - camera_x
			if sx > -120.0 and sx < sz.x + 120.0:
				_world_canvas.draw_texture_rect(FIELD.GLOW, Rect2(sx - 90.0, ground_y - 186.0, 180.0, 180.0), false, Color(1.0, 0.78, 0.36, lantern_glow * 2.4))
	var ally_pool: Array[String] = ["hero_blade_dancer", "hero_rail_lancer", "hero_prism_mage", "hero_frost_warden"]
	var ally_count := clampi(1 + cleared_ch.size() / 2, 1, ally_pool.size())
	for ai in range(ally_count):
		var home_x := 460.0 + float(ai) * 340.0
		var patrol_x := home_x + sin(anim_time * (0.45 + float(ai) * 0.12) + float(ai) * 1.7) * 58.0
		var ax := patrol_x - camera_x
		if ax < -100.0 or ax > sz.x + 100.0:
			continue
		FIELD.shadow(_world_canvas, Vector2(ax, ground_y + 2.0), 46.0, 1.2)
		var atex := _get_anim_frame(ally_pool[ai], &"walk", anim_time * 0.8 + float(ai))
		if atex != null:
			_world_canvas.draw_texture_rect(atex, Rect2(Vector2(ax - 36.0, ground_y - 72.0 + 8.0), Vector2(72.0, 72.0)), false)

	# 2. Interactive Painted Animated NPCs (TrueAnimationLibrary frame-by-frame sprites!)
	for npc in NPC_CATALOG.all_npcs():
		var nx := float(npc.x) - camera_x
		if nx < -140.0 or nx > sz.x + 140.0:
			continue
		var col := Color(str(npc.color))
		var near := absf(player_x - float(npc.x)) <= INTERACT_RANGE
		# Soft ground shadow & proximity glow ring
		FIELD.shadow(_world_canvas, Vector2(nx, ground_y + 4.0), 64.0, 1.4)
		if near:
			var halo := 150.0 + sin(anim_time * 5.0) * 8.0
			_world_canvas.draw_texture_rect(GLOW, Rect2(Vector2(nx - halo * 0.5, ground_y - 34.0 - halo * 0.5), Vector2.ONE * halo), false, Color(col.r, col.g, col.b, 0.5))
		# Painted animated NPC sprite
		var nid := str(npc.id)
		var sid := str(NPC_SPRITE_IDS.get(nid, "hero_orbit_guard"))
		var ntex := _get_anim_frame(sid, &"idle", anim_time + float(npc.x) * 0.01)
		if ntex != null:
			var sprite_w := 92.0
			var sprite_h := 92.0
			_world_canvas.draw_texture_rect(ntex, Rect2(Vector2(nx - sprite_w * 0.5, ground_y - sprite_h + 10.0), Vector2(sprite_w, sprite_h)), false)
		# Floating Quest Marker (! if base OR story side-quest ready, ? if base in-progress)
		var q: Dictionary = npc.get("quest", {})
		var qid := str(q.get("id", ""))
		var claimed: bool = mp != null and mp.village_npc_quests_claimed.has(qid)
		var ready: bool = mp != null and mp.has_method("is_village_npc_quest_ready") and bool(mp.is_village_npc_quest_ready(qid))
		var sq_ready := false
		if mp != null and mp.has_method("is_story_side_quest_ready"):
			for sq_item in VILLAGE_STORY.STORY_SIDE_QUESTS:
				if str(sq_item.npc_id) == nid and bool(mp.is_story_side_quest_ready(str(sq_item.id))):
					sq_ready = true
					break
		if (not claimed) or sq_ready:
			var any_ready := ready or sq_ready
			var bob := sin(anim_time * 4.5) * 4.0
			# 金色驚嘆號＝可以領了，藍水晶問號＝任務還在進行
			var mark: Texture2D = ICONS.painted("mark_ready" if any_ready else "mark_quest")
			var tall := 36.0
			var wide := tall * mark.get_width() / mark.get_height()
			_world_canvas.draw_texture_rect(mark, Rect2(Vector2(nx - wide * 0.5, ground_y - 170.0 + bob), Vector2(wide, tall)), false)
		# Readable Nameplate pill
		_world_canvas.draw_texture_rect(ICONS.painted("name_wood"), Rect2(Vector2(nx - 58.0, ground_y - 131.0), Vector2(116.0, 30.0)), false)
		_world_canvas.draw_string(FONT, Vector2(nx - 48.0, ground_y - 112.0), str(npc.name), HORIZONTAL_ALIGNMENT_CENTER, 96.0, 12, Color("ffe38a"))

	# 3. Walkable Captain Avatar (TrueAnimationLibrary 8-frame walk / 4-frame idle sprite!)
	var px := player_x - camera_x
	FIELD.shadow(_world_canvas, Vector2(px, ground_y + 4.0), 66.0, 1.4)
	var cap_anim: StringName = &"walk" if _is_moving else &"idle"
	var cap_tex := _get_anim_frame("hero_captain", cap_anim, anim_time)
	if cap_tex != null:
		var cw := 98.0
		var ch := 98.0
		var dst_rect := Rect2(Vector2(px - cw * 0.5, ground_y - ch + 10.0), Vector2(cw, ch))
		if facing_dir < 0.0:
			_world_canvas.draw_set_transform(Vector2(px, 0.0), 0.0, Vector2(-1.0, 1.0))
			_world_canvas.draw_texture_rect(cap_tex, Rect2(Vector2(-cw * 0.5, ground_y - ch + 10.0), Vector2(cw, ch)), false)
			_world_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_world_canvas.draw_texture_rect(cap_tex, dst_rect, false)
	_world_canvas.draw_texture_rect(ICONS.painted("name_ribbon"), Rect2(Vector2(px - 66.0, ground_y - 129.0), Vector2(132.0, 41.0)), false)
	_world_canvas.draw_string(FONT, Vector2(px - 44.0, ground_y - 103.0), "先鋒隊長", HORIZONTAL_ALIGNMENT_CENTER, 88.0, 12, Color("ffffff"))

	# 4. Patrolling Combat Pets (real high-res atlas via PET_CATALOG.get_frames, zero SVG)
	var bubble_anchor := Vector2.ZERO
	var bubble_color := Color("ffcf5c")
	var draw_bubble := false
	for pstate in get_patrolling_pet_states():
		var psx := float(pstate.screen_x)
		if psx < -110.0 or psx > sz.x + 110.0:
			continue
		var pid := str(pstate.id)
		var p_ground_y := float(pstate.ground_y)
		var draw_size := float(pstate.draw_size)
		var bob_y := float(pstate.bob_y)
		var pcol: Color = pstate.color
		var slot_idx := int(pstate.slot)
		# Soft ground shadow ellipse
		FIELD.shadow(_world_canvas, Vector2(psx, p_ground_y + 2.0), draw_size * 0.56, 1.0)
		# Animated combat pet sprite frame
		var ptex := _get_pet_anim_frame(pid, StringName(pstate.get("anim", &"walk")), anim_time + float(slot_idx) * 0.7)
		var sprite_top := p_ground_y - draw_size + 10.0 - bob_y
		if ptex != null:
			if bool(pstate.facing_left):
				_world_canvas.draw_set_transform(Vector2(psx, 0.0), 0.0, Vector2(-1.0, 1.0))
				_world_canvas.draw_texture_rect(ptex, Rect2(Vector2(-draw_size * 0.5, sprite_top), Vector2(draw_size, draw_size)), false)
				_world_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				_world_canvas.draw_texture_rect(ptex, Rect2(Vector2(psx - draw_size * 0.5, sprite_top), Vector2(draw_size, draw_size)), false)
		# Compact nameplate when captain is close or pet is tapped
		var pet_near := absf(player_x - float(pstate.world_x)) <= 115.0
		var pet_tapped := active_pet_bubble_id == pid and active_pet_bubble_timer > 0.0
		if pet_near or pet_tapped:
			var stars := int(pstate.stars)
			var tag_txt := "%s ★%d" % [str(pstate.name), stars] if stars > 0 else str(pstate.name)
			var tag_w := clampf(FONT.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 14.0, 66.0, 116.0)
			var tag_x := clampf(psx - tag_w * 0.5, 8.0, maxf(8.0, sz.x - tag_w - 8.0))
			var tag_y := sprite_top - 18.0
			_world_canvas.draw_rect(Rect2(Vector2(tag_x, tag_y), Vector2(tag_w, 17.0)), Color(0.05, 0.09, 0.16, 0.86))
			_world_canvas.draw_rect(Rect2(Vector2(tag_x, tag_y), Vector2(tag_w, 17.0)), Color(pcol.r, pcol.g, pcol.b, 0.72), false, 1.0)
			_world_canvas.draw_string(FONT, Vector2(tag_x + 4.0, tag_y + 12.5), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_w - 8.0, 11, pcol)
		if pet_tapped and active_pet_bubble_text != "":
			draw_bubble = true
			bubble_anchor = Vector2(psx, sprite_top - 24.0)
			bubble_color = pcol
	# Floating speech bubble above tapped pet
	if draw_bubble:
		var bw := clampf(FONT.get_string_size(active_pet_bubble_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20.0, 120.0, maxf(120.0, sz.x - 24.0))
		var bh := 26.0
		var bx := clampf(bubble_anchor.x - bw * 0.5, 12.0, maxf(12.0, sz.x - bw - 12.0))
		var by := maxf(86.0, bubble_anchor.y - bh)
		_world_canvas.draw_rect(Rect2(Vector2(bx, by), Vector2(bw, bh)), Color(0.05, 0.10, 0.19, 0.96))
		_world_canvas.draw_rect(Rect2(Vector2(bx, by), Vector2(bw, bh)), bubble_color, false, 1.5)
		_world_canvas.draw_string(FONT, Vector2(bx + 8.0, by + 17.5), active_pet_bubble_text, HORIZONTAL_ALIGNMENT_CENTER, bw - 16.0, 12, Color("fff3c4"))
