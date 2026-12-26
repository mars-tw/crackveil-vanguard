extends CanvasLayer

const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const EQUIP_ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const PRIZES := preload("res://scripts/services/summon_prizes.gd")
const HEADLINE_SIZE := 20
const HEADLINE_MIN_SIZE := 14

var _results: Array = []
var _note: String = ""
## R94C：非抽卡的領獎（例如新手登入禮）可以換標題與光環中間的字，例如「新手登入禮・第 1 天」「第 1 天」。
var _options: Dictionary = {}
var _revealed_all: bool = false
var _close_unlock_msec: int = 0
var _failsafe_timer: float = 0.0
var _active_tween: Tween = null
var _root_ctrl: Control
var _vbox: VBoxContainer
var _phase_label: Label
# R94.1：標題與括號說明分開記，排行時放不下就把說明放到第二行。
var _headline_parts: Array[String] = []
var _portal_ring: PanelContainer
var _cards_grid: GridContainer
var _cards_scroll: ScrollContainer
var _auto_equip_btn: Button
var _action_btn: Button
var _card_nodes: Array[Control] = []
## R94B：抽到寵物（小廢物寵物、限定神寵）時，卡片出現前先播一段寵物揭曉：光柱、放射光、粒子、
## 剪影轉亮、名牌與星數。有逐格動畫的寵物（限定神寵對應的英雄）播真格；只有靜態圖的不做整張圖縮放冒充動作。
const PET_STAGE_SECONDS := 1.5
var _spotlight: Dictionary = {}
var _pet_stage: Control
var _pet_portrait: TextureRect
var _pet_rays: Control
var _pet_beam: ColorRect
var _pet_sparks: CPUParticles2D
var _pet_plate: Label
var _pet_frames: SpriteFrames
var _pet_frame_index := 0
var _pet_frame_clock := 0.0

static func present(tree: SceneTree, results: Array, note: String = "", options: Dictionary = {}) -> CanvasLayer:
	if tree == null or tree.root == null or results.is_empty():
		return null
	var existing := tree.root.get_node_or_null("GachaRevealOverlay")
	if existing != null:
		existing.queue_free()
	var script_res: GDScript = load("res://scripts/ui/gacha_reveal_overlay.gd")
	var overlay: CanvasLayer = script_res.new()
	overlay.name = "GachaRevealOverlay"
	overlay._results = results.duplicate(true)
	overlay._note = note
	overlay._options = options.duplicate(true)
	tree.root.add_child(overlay)
	return overlay

## R94.1：一行放得下就一行；放不下時標題一行、括號說明一行；還放不下就縮字（最小 14px），
## 最後才照寬度斷行（數字和量詞不拆、標點不放行首，見 text_fit.gd）。
func _fit_headline() -> void:
	if _phase_label == null or _headline_parts.is_empty():
		return
	var width := _phase_label.size.x
	var font := _phase_label.get_theme_font("font")
	if width <= 1.0 or font == null:
		return
	var one_line := "".join(_headline_parts)
	if font.get_string_size(one_line, HORIZONTAL_ALIGNMENT_LEFT, -1, HEADLINE_SIZE).x <= width:
		_set_headline(one_line, HEADLINE_SIZE)
		return
	var lines: Array[String] = []
	for part in _headline_parts:
		if part != "":
			lines.append(part)
	var size := HEADLINE_SIZE
	while size > HEADLINE_MIN_SIZE and _widest(font, lines, size) > width:
		size -= 1
	var out := PackedStringArray()
	for line in lines:
		out.append(TEXT_FIT.wrap_text(font, size, line, width - 1.0))
	_set_headline("\n".join(out), size)


func _widest(font: Font, lines: Array[String], size: int) -> float:
	var widest := 0.0
	for line in lines:
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return widest


func _set_headline(text: String, size: int) -> void:
	if _phase_label.text != text:
		_phase_label.text = text
	_phase_label.add_theme_font_size_override("font_size", size)


func _highest_rarity() -> String:
	var best := "N"
	var order := {"N": 1, "R": 2, "SR": 3, "SSR": 4, "SSS": 5}
	for it in _results:
		var r := str(it.get("rarity", "N"))
		if int(order.get(r, 1)) > int(order.get(best, 1)):
			best = r
	return best

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 55
	var best_r := _highest_rarity()
	var accent := GACHA.rarity_color(best_r)
	var prize:=PRIZES.best(_results)
	if not prize.is_empty():accent=PRIZES.color(prize.grade)

	_root_ctrl = Control.new()
	_root_ctrl.name = "RevealRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	# R94.2（第三次體驗試玩手 056、062：底下面板的標題和「關閉」鈕從半透明的底透出來疊字）：底色改成不透明。
	bg.color = Color(0.02, 0.04, 0.09, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_on_action_pressed())
	_root_ctrl.add_child(bg)

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 10)
	_root_ctrl.add_child(_vbox)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	var headline := "★ 神話 SSS 降臨！ ★" if best_r == "SSS" else ("★ 傳說金光降臨！ ★" if best_r == "SSR" else ("◆ 史詩紫光覺醒！ ◆" if best_r == "SR" else "◇ 星輝祈願召喚 ◇"))
	_phase_label = Label.new()
	if _options.has("headline"):
		headline = str(_options.headline)
	elif not prize.is_empty():
		headline="額外裝備　"+PRIZES.title(prize)
	_phase_label.name = "RevealHeadline"
	_headline_parts = [headline, ("（%s）" % _note) if _note != "" else ""]
	_phase_label.text = "".join(_headline_parts)
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# R94.1：不交給引擎自動換行（網頁版斷成「★（10／連抽）」「史詩紫光覺醒！／◆（星紋召喚）」，體驗試玩
	# 手 053、105），改由 _fit_headline 照實際寬度排；clip_text 讓標籤寬度跟著上方那一列，不被字撐開。
	_phase_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_phase_label.clip_text = true
	_phase_label.resized.connect(_fit_headline)
	_phase_label.add_theme_font_size_override("font_size", HEADLINE_SIZE)
	_phase_label.add_theme_color_override("font_color", accent)
	top_bar.add_child(_phase_label)
	var close_top := Button.new()
	close_top.name = "RevealCloseTopBtn"
	# R93：原本是「✕」，字型裡沒有這個字，畫成約 35px 的方塊。改成看得懂的「關閉」，至少 88×48。
	close_top.text = "關閉"
	close_top.add_theme_font_size_override("font_size", 18)
	close_top.custom_minimum_size = Vector2(88.0, 48.0)
	close_top.pressed.connect(queue_free)
	top_bar.add_child(close_top)
	_vbox.add_child(top_bar)

	# Glowing Arcane Portal Ring (Phase 1 Summon Animation)
	_portal_ring = PanelContainer.new()
	_portal_ring.name = "SummonPortalRing"
	_portal_ring.custom_minimum_size = Vector2(132.0, 132.0)
	_portal_ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_portal_ring.pivot_offset = Vector2(66.0, 66.0)
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(accent.r, accent.g, accent.b, 0.16)
	pstyle.border_color = accent
	pstyle.set_border_width_all(4)
	pstyle.set_corner_radius_all(66)
	_portal_ring.add_theme_stylebox_override("panel", pstyle)
	var portal_txt := Label.new()
	portal_txt.text = str(_options.get("portal_text", "SSR" if best_r == "SSR" else best_r))
	if not prize.is_empty():portal_txt.text=PRIZES.LABELS[prize.grade]
	portal_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portal_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portal_txt.add_theme_font_size_override("font_size", 32)
	portal_txt.add_theme_color_override("font_color", accent)
	_portal_ring.add_child(portal_txt)
	_vbox.add_child(_portal_ring)

	# Scrollable Cards Reveal Grid (Phase 2)
	_cards_scroll = ScrollContainer.new()
	_cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cards_scroll.scroll_deadzone = 12
	_cards_scroll.visible = false
	_vbox.add_child(_cards_scroll)

	_cards_grid = GridContainer.new()
	_cards_grid.name = "RevealCardsGrid"
	_cards_grid.columns = 2
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 8)
	_cards_grid.add_theme_constant_override("v_separation", 8)
	if prize.is_empty():
		_cards_scroll.add_child(_cards_grid)
	else:
		var stack:=VBoxContainer.new()
		stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation",8)
		_cards_scroll.add_child(stack)
		for item in _results:
			var extra:=PRIZES.from_card(item)
			if not extra.is_empty():PRIZES.present(stack,extra)
		stack.add_child(_cards_grid)

	for item in _results:
		var r := str(item.get("rarity", "N"))
		var col := GACHA.rarity_color(r)
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.06, 0.12, 0.20, 0.96)
		st.border_color = col
		st.set_border_width_all(2 if r in ["SSS", "SSR", "SR"] else 1)
		st.set_corner_radius_all(8)
		st.content_margin_left = 8
		st.content_margin_right = 8
		st.content_margin_top = 8
		st.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", st)
		var tag := "★ 新獲得" if bool(item.get("is_new", false)) else ("升星 Lv.%d" % int(item.get("level", 1)))
		# R94C：領獎卡（契約券、殘響、核心）自己帶說明字和圖，不顯示稀有度與「升星」。
		if item.has("tag"):
			tag = str(item.tag)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		var icon_rect := TextureRect.new()
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_rect.custom_minimum_size = Vector2(44.0, 44.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# R94B：每張卡用自己的圖（原本小廢物與小廢物寵物全是同一張綠色小怪頭，手 072）。
		icon_rect.texture = EQUIP_ICONS.get_item_icon_for(item)
		if not EQUIP_ICONS.WEARABLES.has(str(item.get("id",""))) and str(item.get("icon_path", "")) != "" and ResourceLoader.exists(str(item.icon_path)):
			icon_rect.texture = load(str(item.icon_path)) as Texture2D
		row.add_child(icon_rect)
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "[%s・%s]\n%s\n%s" % [r, str(item.get("category_label", "聖物")), str(item.get("name", "")), tag]
		if bool(item.get("hide_rarity", false)):
			lbl.text = "[%s]\n%s\n%s" % [str(item.get("category_label", "")), str(item.get("name", "")), tag]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", col)
		row.add_child(lbl)
		card.add_child(row)
		card.modulate.a = 0.0
		card.scale = Vector2(0.82, 0.82)
		_cards_grid.add_child(card)
		_card_nodes.append(card)

	_auto_equip_btn = Button.new()
	_auto_equip_btn.name = "AutoEquipRevealBtn"
	_auto_equip_btn.text = "一鍵配裝"
	_auto_equip_btn.custom_minimum_size = Vector2(0.0, 46.0)
	_auto_equip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auto_equip_btn.add_theme_font_size_override("font_size", 16)
	var eq_style := StyleBoxFlat.new()
	eq_style.bg_color = Color(0.18, 0.14, 0.04, 0.96)
	eq_style.border_color = Color("ffd97d")
	eq_style.set_border_width_all(2)
	eq_style.set_corner_radius_all(8)
	_auto_equip_btn.add_theme_stylebox_override("normal", eq_style)
	_auto_equip_btn.add_theme_color_override("font_color", Color("fff2c4"))
	_auto_equip_btn.visible = false
	_auto_equip_btn.pressed.connect(_on_auto_equip_pressed)
	_vbox.add_child(_auto_equip_btn)

	_action_btn = Button.new()
	_action_btn.name = "RevealActionBtn"
	_action_btn.text = "跳過動畫"
	_action_btn.custom_minimum_size = Vector2(0.0, 50.0)
	_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_btn.add_theme_font_size_override("font_size", 17)
	_action_btn.pressed.connect(_on_action_pressed)
	_vbox.add_child(_action_btn)

	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_layout):
		get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	# R93.2：第一次排版時標題（自動換行）還沒有寬度，會被算成很多行，整欄被撐得比畫面高，
	# 之後不會自己縮回去：橫向十連抽第 10 張卡被切掉、「收下全部」按鈕跑到畫面外。等一格再排一次。
	call_deferred("_apply_layout")
	_spotlight = _pick_spotlight_pet()
	if not _spotlight.is_empty():
		_build_pet_stage(_spotlight)
	_play_summon_sequence(best_r)


func _apply_layout() -> void:
	if not is_instance_valid(_root_ctrl) or not is_instance_valid(_vbox):
		return
	var raw_vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(393.0, 852.0)
	if raw_vp.x <= 0.0 or raw_vp.y <= 0.0:
		raw_vp = Vector2(393.0, 852.0)
	var vp_size := MOBILE_TUNING.apply_web_canvas_scale(self, raw_vp, _root_ctrl)
	var insets := MOBILE_TUNING.safe_insets(vp_size)
	var margin_l := maxf(16.0, float(insets.left) + 12.0)
	var margin_r := maxf(16.0, float(insets.right) + 12.0)
	var margin_t := maxf(16.0, float(insets.top) + 12.0)
	var margin_b := maxf(18.0, float(insets.bottom) + 14.0)
	_vbox.position = Vector2(margin_l, margin_t)
	_vbox.size = Vector2(maxf(200.0, vp_size.x - margin_l - margin_r), maxf(240.0, vp_size.y - margin_t - margin_b))
	if is_instance_valid(_cards_grid):
		var is_portrait := vp_size.y > vp_size.x
		var is_mobile := MOBILE_TUNING.use_mobile_ui(vp_size)
		_cards_grid.columns = 2 if (is_portrait or vp_size.x < 760.0) else (3 if is_mobile else (5 if _results.size() >= 5 else maxi(1, _results.size())))

func _play_sfx(sfx_id: String, gain_db: float = -4.0) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.play_sfx(sfx_id, false, gain_db)

func _process(delta: float) -> void:
	if _revealed_all:
		return
	_failsafe_timer += delta
	_advance_pet_frames(delta)
	if _failsafe_timer >= 1.6 + (PET_STAGE_SECONDS if not _spotlight.is_empty() else 0.0):
		_finish_reveal()

func _play_summon_sequence(best_r: String) -> void:
	_play_sfx("gacha_roll", -4.0)
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_tween = tw
	tw.tween_property(_portal_ring, "scale", Vector2(1.22, 1.22), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_portal_ring, "scale", Vector2(0.92, 0.92), 0.14).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		if _revealed_all:
			return
		_portal_ring.visible = false
		_cards_scroll.visible = true
		if best_r in ["SSS", "SSR"] or not PRIZES.best(_results).is_empty():
			_play_sfx("gacha_ssr", -2.0)
		elif best_r == "SR":
			_play_sfx("gacha_sr", -3.0)
		else:
			_play_sfx("gacha_open", -4.0)
		if not _spotlight.is_empty():
			_play_pet_stage()
			return
		_reveal_cards_staggered())

func _reveal_cards_staggered() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	var ctw := create_tween()
	ctw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_tween = ctw
	for i in range(_card_nodes.size()):
		var node := _card_nodes[i]
		var r := str(_results[i].get("rarity", "N"))
		ctw.tween_callback(func():
			if _revealed_all or not is_instance_valid(node):
				return
			if i > 0:
				_play_sfx("gacha_ssr" if r == "SSR" else ("gacha_sr" if r == "SR" else "gacha_open"), -6.0))
		ctw.tween_property(node, "modulate:a", 1.0, 0.08)
		ctw.parallel().tween_property(node, "scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ctw.tween_callback(func():
		_finish_reveal())

func _finish_reveal() -> void:
	_revealed_all = true
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	if is_instance_valid(_portal_ring):
		_portal_ring.visible = false
	if is_instance_valid(_pet_stage):
		_pet_stage.visible = false
	if is_instance_valid(_cards_scroll):
		_cards_scroll.visible = true
	for node in _card_nodes:
		if is_instance_valid(node):
			node.modulate.a = 1.0
			node.scale = Vector2.ONE
	if is_instance_valid(_action_btn):
		_action_btn.text = "下一輪十連抽" if not _options.get("series_next", []).is_empty() else "收下全部（關閉）"
	if is_instance_valid(_auto_equip_btn) and not _options.has("headline"):
		var mp := get_node_or_null("/root/MetaProgress")
		if mp != null and mp.has_method("has_better_loadout_upgrade") and bool(mp.has_better_loadout_upgrade()):
			_auto_equip_btn.visible = true
			if mp.gear_loadout_locked():
				_auto_equip_btn.disabled = true
				_auto_equip_btn.text = "完成冒險後才能換裝"
	# R93.2：卡片區出現後重排一次，整欄維持在畫面內，卡片多出來的部分在卡片區裡捲動。
	call_deferred("_apply_layout")


func _on_auto_equip_pressed() -> void:
	var mp := get_node_or_null("/root/MetaProgress")
	if mp == null or not mp.has_method("auto_equip_best_loadout"):
		return
	var before_pwr: int = int(mp.get_squad_combat_power()) if mp.has_method("get_squad_combat_power") else 0
	var result: Dictionary = mp.auto_equip_best_loadout()
	if not result.ok:
		if is_instance_valid(_auto_equip_btn):
			_auto_equip_btn.disabled = result.reason == "run_locked"
			_auto_equip_btn.text = "完成冒險後才能換裝" if _auto_equip_btn.disabled else "未儲存，點此重試"
		return
	var after_pwr: int = int(mp.get_squad_combat_power()) if mp.has_method("get_squad_combat_power") else before_pwr
	var gain := maxi(0, after_pwr - before_pwr)
	if is_instance_valid(_auto_equip_btn):
		_auto_equip_btn.disabled = true
		_auto_equip_btn.text = "已配裝（戰力 +%d）" % gain if gain > 0 else "已配裝"
	_play_sfx("gacha_sr", -4.0)

func _on_action_pressed() -> void:
	if not _revealed_all:
		_close_unlock_msec = Time.get_ticks_msec() + 400
		_finish_reveal()
		return
	if Time.get_ticks_msec() < _close_unlock_msec:
		return
	if is_queued_for_deletion():
		return
	var more: Array = _options.get("series_next", [])
	if not more.is_empty():
		var part := int(_options.series_part)+1
		var tree := get_tree()
		name = "FinishedSeriesPart"
		root_next(tree, more, part)
	queue_free()


static func root_next(tree: SceneTree, more: Array, part: int) -> void:
	present(tree,more.slice(0,10),"特殊連抽 · %d / 3" % part,{"series_next":more.slice(10),"series_part":part})


# ---------- R94B：寵物揭曉 ----------
const RARITY_ORDER := {"N": 1, "R": 2, "SR": 3, "SSR": 4, "SSS": 5}


## 這次抽到的寵物裡稀有度最高的一隻（沒有寵物回傳空字典）。新寵物、SR 以上、局內召喚的寵物才播揭曉；
## 重複的 N／R 小廢物寵物只在卡片上顯示「升星」，不每次都擋一下。
func _pick_spotlight_pet() -> Dictionary:
	var best: Dictionary = {}
	for item in _results:
		if not EQUIP_ICONS.is_pet_item(item):
			continue
		var worth := bool(item.get("is_new", false)) or str(item.get("rarity", "N")) in ["SR", "SSR", "SSS"] or str(item.get("pet_id", "")) != ""
		if not worth:
			continue
		if best.is_empty() or int(RARITY_ORDER.get(str(item.get("rarity", "N")), 1)) > int(RARITY_ORDER.get(str(best.get("rarity", "N")), 1)):
			best = item
	return best


class PetRays extends Control:
	const BURST := preload("res://assets/art/r95/vfx_light_burst.webp")
	var color := Color.WHITE
	var spin := 0.0
	var strength := 0.0

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.5
		draw_set_transform(center, spin)
		draw_texture_rect(BURST, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(color.lerp(Color.WHITE, 0.4), 0.8 * strength))
		draw_set_transform(Vector2.ZERO)


func _build_pet_stage(item: Dictionary) -> void:
	var rarity := str(item.get("rarity", "N"))
	var accent := GACHA.rarity_color(rarity)
	_pet_stage = Control.new()
	_pet_stage.name = "PetRevealStage"
	_pet_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pet_stage.visible = false
	_root_ctrl.add_child(_pet_stage)
	var veil := ColorRect.new()
	veil.name = "PetRevealVeil"
	veil.color = Color(0.015, 0.03, 0.07, 1.0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pet_stage.add_child(veil)
	_pet_beam = ColorRect.new()
	_pet_beam.name = "PetRevealBeam"
	_pet_beam.color = Color(accent, 0.0)
	_pet_beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pet_stage.add_child(_pet_beam)
	var rays := PetRays.new()
	rays.name = "PetRevealRays"
	rays.color = accent
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pet_rays = rays
	_pet_stage.add_child(rays)
	_pet_sparks = CPUParticles2D.new()
	_pet_sparks.name = "PetRevealSparks"
	_pet_sparks.emitting = false
	_pet_sparks.one_shot = true
	_pet_sparks.explosiveness = 0.85
	_pet_sparks.amount = 36
	_pet_sparks.lifetime = 0.9
	_pet_sparks.direction = Vector2.UP
	_pet_sparks.spread = 180.0
	_pet_sparks.initial_velocity_min = 90.0
	_pet_sparks.initial_velocity_max = 220.0
	_pet_sparks.gravity = Vector2(0.0, 160.0)
	_pet_sparks.scale_amount_min = 2.0
	_pet_sparks.scale_amount_max = 4.0
	_pet_sparks.color = accent.lightened(0.3)
	_pet_stage.add_child(_pet_sparks)
	_pet_portrait = TextureRect.new()
	_pet_portrait.name = "PetRevealPortrait"
	_pet_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pet_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pet_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pet_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_pet_frames = EQUIP_ICONS.get_item_frames(item)
	if _pet_frames != null and _pet_frames.has_animation(&"idle") and _pet_frames.get_frame_count(&"idle") > 0:
		_pet_portrait.texture = _pet_frames.get_frame_texture(&"idle", 0)
	else:
		_pet_frames = null
		_pet_portrait.texture = EQUIP_ICONS.get_item_icon_for(item)
	# 先是一團剪影（黑色、看不出是誰），揭曉時才轉成原色。
	_pet_portrait.modulate = Color(0.0, 0.0, 0.0, 0.0)
	_pet_stage.add_child(_pet_portrait)
	_pet_plate = Label.new()
	_pet_plate.name = "PetRevealName"
	_pet_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pet_plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pet_plate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var stars := clampi(int(item.get("level", 1)), 1, 5)
	_pet_plate.text = "%s\n%s\n%s" % ["新夥伴" if bool(item.get("is_new", false)) else "寵物升星", str(item.get("name", "")), "★".repeat(stars)]
	_pet_plate.add_theme_font_size_override("font_size", 22)
	_pet_plate.add_theme_color_override("font_color", accent.lightened(0.2))
	_pet_plate.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_pet_plate.add_theme_constant_override("outline_size", 4)
	_pet_plate.modulate.a = 0.0
	_pet_stage.add_child(_pet_plate)
	_layout_pet_stage()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_layout_pet_stage):
		get_viewport().size_changed.connect(_layout_pet_stage)


func _layout_pet_stage() -> void:
	if not is_instance_valid(_pet_stage) or not is_instance_valid(_root_ctrl):
		return
	var area := _root_ctrl.size if _root_ctrl.size.x > 1.0 else (get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(393.0, 852.0))
	_pet_stage.position = Vector2.ZERO
	_pet_stage.size = area
	var side := clampf(minf(area.x, area.y) * 0.46, 150.0, 360.0)
	var center := Vector2(area.x * 0.5, area.y * 0.42)
	_pet_beam.size = Vector2(side * 0.62, area.y)
	_pet_beam.position = Vector2(center.x - _pet_beam.size.x * 0.5, 0.0)
	_pet_rays.size = Vector2.ONE * side * 1.9
	_pet_rays.position = center - _pet_rays.size * 0.5
	_pet_portrait.size = Vector2.ONE * side
	_pet_portrait.position = center - _pet_portrait.size * 0.5
	_pet_sparks.position = center
	_pet_plate.size = Vector2(minf(area.x - 32.0, 420.0), 0.0)
	_pet_plate.position = Vector2(center.x - _pet_plate.size.x * 0.5, center.y + side * 0.58)


func _play_pet_stage() -> void:
	if _revealed_all or not is_instance_valid(_pet_stage):
		_reveal_cards_staggered()
		return
	_pet_stage.visible = true
	_layout_pet_stage()
	var rarity := str(_spotlight.get("rarity", "N"))
	_play_sfx("gacha_ssr" if rarity in ["SSS", "SSR"] else ("gacha_sr" if rarity == "SR" else "gacha_open"), -3.0)
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_tween = tw
	var accent := GACHA.rarity_color(rarity)
	# 1. 光柱亮起、剪影浮現
	tw.tween_property(_pet_beam, "color", Color(accent, 0.30), 0.25)
	tw.parallel().tween_property(_pet_portrait, "modulate", Color(0.0, 0.0, 0.0, 1.0), 0.25)
	tw.parallel().tween_method(_set_ray_strength, 0.0, 0.6, 0.25)
	# 2. 粒子散開、剪影轉成原色、放射光轉一圈
	tw.tween_callback(func():
		if is_instance_valid(_pet_sparks):
			_pet_sparks.restart()
			_pet_sparks.emitting = true)
	tw.tween_property(_pet_portrait, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(_set_ray_strength, 0.6, 1.0, 0.45)
	tw.parallel().tween_method(_set_ray_spin, 0.0, PI * 0.5, 1.1)
	# 3. 名牌與星數淡入
	tw.parallel().tween_property(_pet_plate, "modulate:a", 1.0, 0.3).set_delay(0.3)
	tw.tween_interval(0.45)
	tw.tween_callback(func():
		if _revealed_all:
			return
		if is_instance_valid(_pet_stage):
			_pet_stage.visible = false
		_reveal_cards_staggered())


func _set_ray_strength(value: float) -> void:
	if is_instance_valid(_pet_rays):
		(_pet_rays as PetRays).strength = value
		_pet_rays.queue_redraw()


func _set_ray_spin(value: float) -> void:
	if is_instance_valid(_pet_rays):
		(_pet_rays as PetRays).spin = value
		_pet_rays.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_action_pressed()


## 有逐格動畫的寵物照它自己的待機格數與速度換格（真格，不是整張圖晃動）。
func _advance_pet_frames(delta: float) -> void:
	if _pet_frames == null or not is_instance_valid(_pet_portrait) or not is_instance_valid(_pet_stage) or not _pet_stage.visible:
		return
	var fps := maxf(1.0, _pet_frames.get_animation_speed(&"idle"))
	_pet_frame_clock += delta
	while _pet_frame_clock >= 1.0 / fps:
		_pet_frame_clock -= 1.0 / fps
		_pet_frame_index = (_pet_frame_index + 1) % _pet_frames.get_frame_count(&"idle")
		_pet_portrait.texture = _pet_frames.get_frame_texture(&"idle", _pet_frame_index)
