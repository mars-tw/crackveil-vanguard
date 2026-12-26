extends Node

## R93.2：防誤觸。結算和出擊整備共用。
## 戰敗時玩家常還在連按技能鍵：畫面一出現，連按的點擊就落在「免費整備」「依此出擊」上，
## 結算、復活機會一下就被跳過。
## 1. arm() 之後 seconds 秒內，點擊與觸控在進到按鈕之前就吃掉（暫停中也照算；開頁卡住的時間不算，見 second_tap.gd 的 steady）。
## 2. arm() 當下還按著的那根手指（或滑鼠鍵），放開之前一律不算，就算已經過了 seconds 秒。
## 3. 被擋下的點擊如果還在連按（兩下間隔不到 QUIET_MSEC），就再往後擋，停手之後才接受點擊。
## protect 是空的就擋整個畫面；有放按鈕時只擋落在這些按鈕上的點擊。

const CLOCK := preload("res://scripts/ui/second_tap.gd")
const DEFAULT_SECONDS := 1.2
const QUIET_MSEC := 350

## 這個畫面看不見時不擋。
var watch: Control
var protect: Array = []
## R94.2：也可以只擋畫面上的幾個範圍（視窗座標）。升級卡出現時戰鬥按鈕已經藏起來，按鈕本身量不到位置，
## 所以升級畫面先把按鈕的位置記下來放在這裡。protect 和 protect_rects 都是空的才擋整個畫面。
var protect_rects: Array[Rect2] = []
var until_msec := 0
# 現在按著的指頭："m" 是滑鼠左鍵（觸控模擬出來的滑鼠也算），"t0"、"t1"… 是各根手指。
var held: Dictionary = {}
# arm() 當下就按著、還沒放開的指頭。
var blocked: Dictionary = {}


func _init() -> void:
	name = "TapGuard"
	process_mode = Node.PROCESS_MODE_ALWAYS


func arm(seconds: float = DEFAULT_SECONDS) -> void:
	until_msec = CLOCK.steady() + int(seconds * 1000.0)
	blocked = held.duplicate()
	# 畫面剛建好時還沒收過按下的事件（例如換場景後才建出的整備頁），改問引擎滑鼠左鍵是否按著。
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		blocked["m"] = true


func disarm() -> void:
	until_msec = 0
	blocked.clear()


func is_watching() -> bool:
	return watch != null and is_instance_valid(watch) and watch.is_visible_in_tree()


func is_time_guard_active() -> bool:
	return is_watching() and CLOCK.steady() < until_msec


## 還在擋：秒數未到，或畫面出現時按著的指頭還沒放開。
func is_active() -> bool:
	return is_watching() and (CLOCK.steady() < until_msec or not blocked.is_empty())


func _input(event: InputEvent) -> void:
	var key := ""
	var pressed := false
	var position := Vector2.ZERO
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			return
		key = "m" if mb.button_index == MOUSE_BUTTON_LEFT else "b%d" % int(mb.button_index)
		pressed = mb.pressed
		position = mb.position
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		key = "t%d" % touch.index
		pressed = touch.pressed
		position = touch.position
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if is_watching() and (blocked.has("t%d" % drag.index) or (is_time_guard_active() and _covers(drag.position))):
			get_viewport().set_input_as_handled()
		return
	else:
		return
	if pressed:
		held[key] = true
	else:
		held.erase(key)
	if not is_watching():
		blocked.clear()
		return
	if blocked.has(key):
		blocked.erase(key)
		# 放開：這根手指是畫面出現前就按著的，整段都不算。
		# 又按下：上一次放開沒收到（例如視窗失焦），改照秒數判斷。
		if not pressed:
			get_viewport().set_input_as_handled()
			return
	if is_time_guard_active() and _covers(position):
		get_viewport().set_input_as_handled()
		if pressed:
			until_msec = maxi(until_msec, CLOCK.steady() + QUIET_MSEC)


func _covers(position: Vector2) -> bool:
	if protect.is_empty() and protect_rects.is_empty():
		return true
	for rect in protect_rects:
		if rect.grow(8.0).has_point(position):
			return true
	for control in protect:
		if not is_instance_valid(control) or not (control is Control) or not control.is_visible_in_tree():
			continue
		# 手機與網頁版會把整層 CanvasLayer 放大，事件座標要先換回按鈕自己的座標再比。
		var local: Vector2 = (control as Control).get_global_transform_with_canvas().affine_inverse() * position
		if Rect2(Vector2.ZERO, (control as Control).size).grow(8.0).has_point(local):
			return true
	return false
