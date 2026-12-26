extends CanvasLayer
## 蓋在任何畫面上的一行提示，兩三秒後自己消失，不擋點擊。
## 戰鬥提示只有戰鬥畫面看得到；廣告載入失敗、存不了檔、軍械庫滿了不能出擊這些話，在主選單、地圖、結算也要看得到。
const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const NAME := "ScreenNotice"
const SECONDS := 3.2

var text := ""
var _box: PanelContainer
var _root: Control


static func present(tree: SceneTree, message: String) -> void:
	if tree == null or tree.root == null or message.is_empty():
		return
	var old := tree.root.get_node_or_null(NAME)
	if old != null:
		old.name = NAME + "Old"
		old.queue_free()
	var notice: CanvasLayer = load("res://scripts/ui/screen_notice.gd").new()
	notice.name = NAME
	notice.text = message
	tree.root.add_child(notice)


func _ready() -> void:
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_box = PanelContainer.new()
	_box.name = "NoticeBox"
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.10, 0.18, 0.97)
	style.border_color = Color("ffcf5c")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_box.add_theme_stylebox_override("panel", style)
	_root.add_child(_box)
	var label := Label.new()
	label.name = "NoticeText"
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("fff1c4"))
	_box.add_child(label)
	get_viewport().size_changed.connect(_layout)
	_layout()
	var fade := create_tween()
	fade.tween_interval(SECONDS)
	fade.tween_property(_box, "modulate:a", 0.0, 0.35)
	fade.tween_callback(queue_free)


func _layout() -> void:
	var view := MOBILE.apply_web_canvas_scale(self, get_viewport().get_visible_rect().size, _root)
	var inset := MOBILE.safe_insets(view)
	var width := minf(440.0, view.x - float(inset.left) - float(inset.right) - 32.0)
	_box.custom_minimum_size = Vector2(width, 0.0)
	_box.reset_size()
	_box.position = Vector2(float(inset.left) + (view.x - float(inset.left) - float(inset.right) - width) * 0.5, float(inset.top) + 14.0)
