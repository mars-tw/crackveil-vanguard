extends RefCounted
## Android 返回鍵（含從螢幕邊緣往內滑的返回手勢）。
## Godot 預設按返回就把整個遊戲關掉，連在戰鬥中滑到邊緣也算，那一局就沒了。這裡改成：
## 有視窗就關最上面那個；戰鬥中打開暫停選單；一定要選的視窗（升級、契約、地城祝福）不動；
## 只有在主選單、什麼都沒開的時候，連按兩次才離開遊戲。
const EXIT_WINDOW_MSEC := 2500
static var _asked_at := -EXIT_WINDOW_MSEC


static func press(tree: SceneTree) -> String:
	var gm := tree.root.get_node_or_null("GameManager")
	var ads := tree.root.get_node_or_null("AdMobService")
	if ads != null:
		if ads.is_showing():
			return "ad"
		if ads.cancel_waiting():
			return "ad_wait"
	if gm != null and must_choose(gm):
		return "must_choose"
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	tree.root.push_input(key)
	if tree.root.is_input_handled():
		return "closed"
	var scene := tree.current_scene
	if scene == null or scene.scene_file_path != "res://scenes/ui/MainMenu.tscn":
		return "none"
	var now := Time.get_ticks_msec()
	if now - _asked_at < EXIT_WINDOW_MSEC:
		var meta := tree.root.get_node_or_null("MetaProgress")
		if meta != null:
			meta.save_progress()
		tree.quit()
		return "quit"
	_asked_at = now
	preload("res://scripts/ui/screen_notice.gd").present(tree, "再按一次返回就離開遊戲")
	return "ask"


## Esc 在這幾個視窗代表「選第一個」，返回鍵不能替玩家亂選。
static func must_choose(gm: Node) -> bool:
	return bool(gm.waiting_for_upgrade) or bool(gm.waiting_for_contract) or gm.system_pause_owners.has("dungeon_blessing")
