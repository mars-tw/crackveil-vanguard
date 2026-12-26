extends Node
## 連點誤觸：第一下換了頁面，同一個位置的第二下（多半隔 0.2～0.45 秒）會按到新頁面的按鈕，直接分解裝備、花資源或播廣告。
## 做法：整個遊戲共用一道。同一個位置的第二下，只要手指底下換了東西，HOLD 毫秒內不算。
## 從新的東西出現在手指底下那一刻起算；被擋的那幾下不會重新計算，所以一直點也會在 HOLD 後有反應。
## 時間用每一格累加的（steady），一格最多算 STEP 毫秒：開頁卡住一秒，第二下排在後面才處理，也還是擋得到。
## 換別的位置馬上有反應。同一顆按鈕（加減、升級、對話下一句）照常連按，意思變了（例如變成「再按一次確認」）才擋。
## 搖桿、職業技能、衝刺不管。升級卡、出擊整備、結算另外還有自己的保護（tap_guard.gd）。

const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const HOLD := 550
const STEP := 50
## 按下去以後，這麼久之內都留意手指底下有沒有換東西（進戰鬥、抽卡動畫會晚一點才出現）
const WATCH := 1200
## 同一根手指點兩下的距離，單位是手機上的點數
const NEAR := 56.0
## 不是選單的東西：打架時要連按
const FREE := ["ActiveAbilityButton", "DashButton"]
## 頁面重畫後，同一格放了另一顆同名的按鈕，這些字一律當成新的一顆
const CAREFUL := ["返回", "關閉", "確認", "確定", "繼續", "下一", "上一", "分解", "拆", "賣", "刪", "抽", "召喚", "看廣告", "出擊", "略過"]

## 測試會先關著，要驗的那支自己打開；clock 可以換成假的時鐘。
static var on := true
static var clock := Callable()
static var _steady := 0
var spot := Vector2(-9999, -9999)
var last := -99999
var under: Dictionary = {}
var changed := -99999
var seen: Dictionary = {}
var _real := Time.get_ticks_msec()
var _looked := -99999
var _judged_at := -1
var _judged_spot := Vector2.ZERO
var _judged_block := false
var _held := false


func _init() -> void:
	name = "SecondTap"
	process_mode = Node.PROCESS_MODE_ALWAYS


static func steady() -> int:
	return _steady


static func _now() -> int:
	return clock.call() if clock.is_valid() else _steady


func _process(_delta: float) -> void:
	var real := Time.get_ticks_msec()
	_steady += clampi(real - _real, 0, STEP)
	_real = real
	# 上一下按的是選單按鈕，才要留意底下換了什麼；打架時按搖桿和技能不用
	if not on or _held or under.is_empty() or under.free:
		return
	var now := _now()
	if now - last > WATCH or now - _looked < STEP and now >= _looked:
		return
	_looked = now
	var current := look(get_tree().root, spot)
	if not current.is_empty() and not _same(seen, current):
		changed = now
	seen = current


func _input(event: InputEvent) -> void:
	if not on or not (event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)):
		return
	var now := _now()
	if not event.pressed:
		if _held and not _judged_block:
			last = now
		_held = false
		return
	# 手機點一下會送來觸控和模擬滑鼠兩個事件，是同一下，判斷一次就好
	var echo: bool = event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION and now - _judged_at < 40 and event.position.distance_to(_judged_spot) < 2.0
	if not echo:
		_judged_at = now
		_judged_spot = event.position
		_judged_block = _is_second(event.position, now)
		if not _judged_block:
			spot = event.position
			last = now
	_held = true
	if _judged_block:
		get_viewport().set_input_as_handled()


func _is_second(at: Vector2, now: int) -> bool:
	var current := look(get_tree().root, at)
	var close := now - maxi(last, changed) < HOLD and at.distance_to(spot) < NEAR * _points()
	# 擋下來的這一下不算數，手指底下還是當成原來那顆
	if close and not current.is_empty() and not current.free and not _same(under, current):
		return true
	# 新頁面還沒畫出來、底下暫時是空的：原來那顆先記著，等新的出現再算
	if close and current.is_empty():
		seen = current
		return false
	under = current
	seen = current
	changed = -99999
	_looked = now
	return false


## 還是同一顆、意思也沒變，才可以連按。
static func _same(before: Dictionary, now: Dictionary) -> bool:
	if before.is_empty() or before.words != now.words or before.page != now.page:
		return false
	if before.id == now.id:
		return true
	if before.around != now.around or (before.box as Rect2).position.distance_to((now.box as Rect2).position) > 4.0 or (before.box as Rect2).size.distance_to((now.box as Rect2).size) > 4.0:
		return false
	return not CAREFUL.any(func(word: String) -> bool: return str(now.words).contains(word))


func _points() -> float:
	var view := get_viewport().get_visible_rect().size
	return maxf(0.5, view.x / maxf(1.0, MOBILE.ui_layout_size(view).x))


## 手指底下最上面、按了會有反應的東西。沒有就是空的。
static func look(root: Node, at: Vector2) -> Dictionary:
	var best := [null, -INF]
	_walk(root, at, best)
	var hit: Control = best[0]
	while hit != null and not hit is BaseButton and hit.gui_input.get_connections().is_empty():
		if hit.mouse_filter == Control.MOUSE_FILTER_STOP or not hit.get_parent() is Control:
			return {}
		hit = hit.get_parent()
	if hit == null or (hit is BaseButton and hit.disabled):
		return {}
	var around := ""
	var card := hit.get_parent()
	if card != null:
		for label in card.find_children("*", "Label", true, false):
			around += _plain(label.text)
	return {"id": hit.get_instance_id(), "words": _plain(str(hit.get("text")) if hit is Button else ""), "page": str(hit.get_meta("tap_page", "")), "around": around.left(300),
		"box": hit.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, hit.size), "free": str(hit.name) in FREE}


static func _plain(words: String) -> String:
	for digit in "0123456789,.%／/　 \n":
		words = words.replace(digit, "")
	return words


static func _walk(node: Node, at: Vector2, best: Array) -> void:
	for child in node.get_children():
		# 戰場上的角色、子彈底下沒有選單，不用找
		if child is SubViewport or child is CanvasLayer and not child.visible or child is Node2D and node != child.get_tree().root and child != child.get_tree().current_scene:
			continue
		if child is CanvasItem and not child.visible:
			continue
		if child is Control:
			var inside: bool = Rect2(Vector2.ZERO, child.size).has_point(child.get_global_transform_with_canvas().affine_inverse() * at)
			if not inside and child.clip_contents:
				continue
			if inside and child.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				var layer: CanvasLayer = child.get_canvas_layer_node()
				var height := float(layer.layer if layer != null else 0) * 10000.0 + _z(child)
				if height >= best[1]:
					best[0] = child
					best[1] = height
		_walk(child, at, best)


static func _z(control: Control) -> float:
	var z := 0
	var node: Node = control
	while node is CanvasItem:
		z += node.z_index
		if not node.z_as_relative or node.top_level:
			break
		node = node.get_parent()
	return z
