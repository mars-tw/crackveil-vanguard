extends RefCounted

## R93.2：放在捲動清單裡的卡片按鈕用。手指按下後移動超過 DRAG_CANCEL_PX，這一次放開就不算點選
## （那是在捲動清單）。卡片要設成 MOUSE_FILTER_PASS，拖動才會傳到外層的捲動區。
##
## R93.3：觸控裝置點一下會同時送出觸控事件和引擎模擬的滑鼠事件（emulate_mouse_from_touch）。
## 原本觸控用按鈕內座標、滑鼠用畫面座標放在一起比，兩者差距遠超過 12px，每一下都被當成滑動作廢，
## 卡片完全選不到。現在兩種事件都換成同一個畫面座標（按鈕內座標經按鈕目前的變換換算），
## 而且觸控和滑鼠各記各的起點，只跟同一種事件比。用畫面座標而不是按鈕內座標，
## 是因為清單捲動時按鈕跟著手指移動，按鈕內座標幾乎不變，會漏掉「其實在捲動」。

const DRAG_CANCEL_PX := 12.0
const META_START := "r93_2_drag_start"
const META_DRAGGED := "r93_2_dragged"


static func watch(button: BaseButton) -> void:
	if button == null or button.has_meta(META_START):
		return
	button.set_meta(META_START, {})
	button.set_meta(META_DRAGGED, false)
	button.gui_input.connect(func(event: InputEvent) -> void: _on_input(button, event))


static func _on_input(button: BaseButton, event: InputEvent) -> void:
	if not is_instance_valid(button):
		return
	var family := ""
	var local := Vector2.ZERO
	var pressed := false
	var released := false
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		family = "mouse"
		local = (event as InputEventMouseButton).position
		pressed = (event as InputEventMouseButton).pressed
		released = not pressed
	elif event is InputEventScreenTouch:
		family = "touch%d" % (event as InputEventScreenTouch).index
		local = (event as InputEventScreenTouch).position
		pressed = (event as InputEventScreenTouch).pressed
		released = not pressed
	elif event is InputEventMouseMotion and ((event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		family = "mouse"
		local = (event as InputEventMouseMotion).position
	elif event is InputEventScreenDrag:
		family = "touch%d" % (event as InputEventScreenDrag).index
		local = (event as InputEventScreenDrag).position
	else:
		return
	# gui_input 收到的座標都是按鈕內座標；換回畫面座標再比。
	var point: Vector2 = button.get_global_transform_with_canvas() * local
	var starts: Dictionary = button.get_meta(META_START, {})
	if pressed:
		if starts.is_empty() or starts.has(family):
			# 新的一次按下（觸控先到、模擬滑鼠後到，兩個都算同一次；同一種又按下表示上次的放開沒收到）
			button.set_meta(META_DRAGGED, false)
		starts[family] = point
		button.set_meta(META_START, starts)
		return
	if starts.has(family) and point.distance_to(starts[family]) > DRAG_CANCEL_PX:
		button.set_meta(META_DRAGGED, true)
	if released:
		starts.erase(family)
		button.set_meta(META_START, starts)


## 這次放開前手指移動過（是在捲動），就回傳 true，並重設狀態。
static func was_dragged(button: BaseButton) -> bool:
	if button == null or not is_instance_valid(button):
		return false
	var dragged := bool(button.get_meta(META_DRAGGED, false))
	button.set_meta(META_DRAGGED, false)
	return dragged
