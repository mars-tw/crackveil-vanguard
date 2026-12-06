extends RefCounted

## R93.2：放在捲動清單裡的卡片按鈕用。手指按下後移動超過 DRAG_CANCEL_PX，這一次放開就不算點選
## （那是在捲動清單）。卡片要設成 MOUSE_FILTER_PASS，拖動才會傳到外層的捲動區。

const DRAG_CANCEL_PX := 12.0
const META_START := "r93_2_drag_start"
const META_DRAGGED := "r93_2_dragged"


static func watch(button: BaseButton) -> void:
	if button == null or button.has_meta(META_START):
		return
	button.set_meta(META_START, Vector2.INF)
	button.set_meta(META_DRAGGED, false)
	button.gui_input.connect(func(event: InputEvent) -> void: _on_input(button, event))


static func _on_input(button: BaseButton, event: InputEvent) -> void:
	if not is_instance_valid(button):
		return
	var position := Vector2.INF
	var pressed := false
	var released := false
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		position = (event as InputEventMouseButton).global_position
		pressed = (event as InputEventMouseButton).pressed
		released = not pressed
	elif event is InputEventScreenTouch:
		position = (event as InputEventScreenTouch).position
		pressed = (event as InputEventScreenTouch).pressed
		released = not pressed
	elif event is InputEventMouseMotion and ((event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		position = (event as InputEventMouseMotion).global_position
	elif event is InputEventScreenDrag:
		position = (event as InputEventScreenDrag).position
	else:
		return
	if pressed:
		button.set_meta(META_START, position)
		button.set_meta(META_DRAGGED, false)
		return
	var start: Vector2 = button.get_meta(META_START, Vector2.INF)
	if start != Vector2.INF and position != Vector2.INF and position.distance_to(start) > DRAG_CANCEL_PX:
		button.set_meta(META_DRAGGED, true)
	if released:
		button.set_meta(META_START, Vector2.INF)


## 這次放開前手指移動過（是在捲動），就回傳 true，並重設狀態。
static func was_dragged(button: BaseButton) -> bool:
	if button == null or not is_instance_valid(button):
		return false
	var dragged := bool(button.get_meta(META_DRAGGED, false))
	button.set_meta(META_DRAGGED, false)
	return dragged
