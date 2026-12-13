class_name BattleLayout
extends RefCounted

const FIRST_RUN_FLAGS := preload("res://scripts/services/first_run_flags.gd")

# R94：新手期（第一次過關前）戰鬥上方只留血量、時間、一行目標；連斬框與小地圖過關後再顯示。
static func novice_hud() -> bool:
	var ml := Engine.get_main_loop()
	var gm: Node = (ml as SceneTree).root.get_node_or_null("GameManager") if ml is SceneTree else null
	if gm == null:
		return false
	return str(gm.get("run_mode")) == "campaign" and FIRST_RUN_FLAGS.novice_hud()

# One CSS-space contract shared by HUD, combo, notices and minimap.
static func regions(full_view: Vector2, phone: bool) -> Dictionary:
	# R93.2：讓開系統安全區。頂部取「原本寫死的留白」和安全區頂部的較大值；左右照安全區內縮
	# （橫拿 iPhone 的瀏海那側約 47～59pt，原本暫停、戰報、小地圖都落在那裡）。
	var insets := MobileTuning.safe_insets(full_view)
	var top := float(insets.top) if phone else maxf(0.0, float(insets.top))
	var left := float(insets.left)
	var view := Vector2(full_view.x - left - float(insets.right), full_view.y)
	var out := _regions_in(view, phone, top)
	if left > 0.0:
		for key in out:
			var rect: Rect2 = out[key]
			rect.position.x += left
			out[key] = rect
	return out


static func _regions_in(view: Vector2, phone: bool, top: float) -> Dictionary:
	var portrait := view.y > view.x
	if portrait:
		# R94：擊殺／金幣框至少 80 寬（344 寬時金幣三位數被切）；血量框讓出一點。
		var score_width := clampf(view.x - 260.0, 80.0, 100.0) if phone else 140.0
		var stats_width := minf(minf(190, view.x - 148), view.x - score_width - 64.0 - 18.0)
		return {
			"stats": Rect2(10, top + 8, stats_width, 52),
			"score": Rect2(view.x - score_width - 64, top + 8, score_width, 44 if phone else 52),
			"pause": Rect2(view.x - 56, top + 8, 44, 44),
			"time": Rect2(10, top + 70, 80, 36),
			"mission": Rect2(100, top + 68, view.x - 110, 56),
			"combo": Rect2(10, top + 132, minf(260, view.x - 100), 56),
			"notice": Rect2(10, top + 190, view.x - 100, 72),
			"minimap": Rect2(view.x - 80, top + 132, 68, 88)
		}
	var status_width := 202.0 if view.x < 1000 else 250.0
	var mission_x := status_width + 110.0
	var tail_width := 100.0 if phone else 140.0
	var mission_width := view.x - mission_x - (184 if phone else 214)
	if phone and mission_width < 220.0:
		# R93.2：窄的橫拿畫面（667 寬，或讓開瀏海後只剩 550～680）頂排放不下任務列，原本被擠到 50～180px，
		# 文字撐開後蓋住擊殺框和暫停鍵。改放第二排（計時下方），提示列再往下一排。
		var lane_x := status_width + 20.0
		var lane_width := view.x - lane_x - 92.0
		return {
			"stats": Rect2(10, top + 8, status_width, 52),
			"score": Rect2(view.x - tail_width - 64, top + 8, tail_width, 44),
			"pause": Rect2(view.x - 56, top + 8, 44, 44),
			"time": Rect2(lane_x, top + 10, 80, 36),
			"mission": Rect2(lane_x, top + 68, lane_width, 52),
			"combo": Rect2(10, top + 68, status_width, 56),
			"notice": Rect2(lane_x, top + 126, minf(460, lane_width), 64),
			"minimap": Rect2(view.x - 80, top + 70, 68, 88)
		}
	return {
		"stats": Rect2(10, top + 8, status_width, 52),
		"score": Rect2(view.x - tail_width - 64, top + 8, tail_width, 44 if phone else 52),
		"pause": Rect2(view.x - 56, top + 8, 44, 44),
		"time": Rect2(status_width + 20, top + 10, 80, 36),
		"mission": Rect2(mission_x, top + 8, view.x - mission_x - (184 if phone else 214), 52),
		"combo": Rect2(10, top + 68, status_width, 56),
		"notice": Rect2(status_width + 20, top + 68, minf(460, view.x - status_width - 112), 64),
		"minimap": Rect2(view.x - 80, top + 70, 68, 88)
	}

# R94.3：很矮的直拿手機（排版高度不到 SHORT_PORTRAIT_HEIGHT：320×568、360×640、375×667 這類）。
# 上方空間只有 30% 線（568 高是 170px）減掉血量列（到 86px），任務列用短的目標、連斬數不佔一格（見 hud.gd）。
const SHORT_PORTRAIT_HEIGHT := 700.0
static func short_portrait(full_view: Vector2) -> bool:
	var layout := MobileTuning.ui_layout_size(full_view)
	return layout.y > layout.x and layout.y < SHORT_PORTRAIT_HEIGHT and MobileTuning.use_mobile_ui(layout)

static func compact_battle(view: Vector2) -> bool:
	var layout := MobileTuning.ui_layout_size(view)
	return layout.x > layout.y and MobileTuning.use_mobile_ui(layout)

static func place(control: Control, rect: Rect2) -> void:
	# Reset all anchors before assigning coordinates; portrait score anchors
	# previously survived into the compact layout and covered the HP number.
	control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	control.position = rect.position
	control.size = rect.size
