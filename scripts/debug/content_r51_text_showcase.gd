extends Node

# R51 A line evidence for the Web build (tools/r51_text_capture.py). Opens one
# screen with the R51 fixtures, chosen by ?r51=<mode>, so headless Chrome with
# software rendering can photograph it, and publishes the text audit measured
# by the browser's own fonts as window.__cvR51. Only exported in the capture
# copy of the project; the release export excludes scripts/debug.
const FIXTURES := preload("res://scripts/debug/content_r51_fixtures.gd")
const AUDIT := preload("res://scripts/debug/content_r51_text_audit.gd")
var mode := ""
var screen: Node = null
var targets: Dictionary = {}

func _ready() -> void:
	mode = _query("r51")
	await get_tree().process_frame
	match mode:
		"result-defeat":
			await _result("res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat(), 0)
		"result-escort":
			await _result("res://scripts/ui/stage_victory_screen.gd", FIXTURES.escort_victory(), 1)
		"result-single":
			await _result("res://scripts/ui/stage_victory_screen.gd", FIXTURES.one_page_victory(), 1)
		"result-records":
			await _result("res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat(), 2)
		"hud-endless":
			await _hud()
		"missions":
			await _missions()
		"prep-spec":
			await _preparation()
		"worldmap":
			await _world_map()
		_:
			_publish({"error": "unknown mode " + mode})
			return
	for i in range(6):
		await get_tree().process_frame
	_publish_audit()
	# Keep measuring: the world map is photographed again after a real touch.
	var timer := Timer.new()
	timer.wait_time = 0.4
	timer.autostart = true
	timer.timeout.connect(_publish_audit)
	add_child(timer)

func _query(key: String) -> String:
	if not OS.has_feature("web"):
		return OS.get_environment("CV_R51_MODE")
	return str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s')||''" % key, true))

func _result(path: String, summary: Dictionary, tab: int) -> void:
	screen = load(path).new()
	add_child(screen)
	await get_tree().process_frame
	screen.show_summary(summary)
	await get_tree().process_frame
	screen.tab = tab
	screen.page = 0
	screen._refresh()
	# 紀錄: open the page holding the 本局細項 card when the build has one.
	if tab == 2:
		for page in range(screen._page_count()):
			screen.page = page
			screen._refresh()
			if str(screen.cards[0].text).begins_with("本局細項") or str(screen.cards[1].text).begins_with("本局細項"):
				break
		if not (str(screen.cards[0].text).begins_with("本局細項") or str(screen.cards[1].text).begins_with("本局細項")):
			screen.page = 0
			screen._refresh()

func _hud() -> void:
	GameManager.selected_stage_id = "moon"
	GameManager.forced_run_seed = 51007
	GameManager.tactical_launch = false
	GameManager.run_mode = "campaign"
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	add_child(arena)
	for i in range(4):
		await get_tree().process_frame
	arena.get_node("EnemySpawner").set_process(false)
	GameManager.elapsed_time = 474.0
	GameManager.stage_victory_pending = true
	GameManager.continue_after_stage_victory()
	GameManager.elapsed_time = 754.0
	GameManager.set_process(false)
	GameManager.emit_stats()
	screen = arena.get_node("HUD")
	screen._update_tactical_hint()
	targets["timer"] = screen.time_label

func _missions() -> void:
	var stages: Array = preload("res://scripts/services/stage_catalog.gd").get_stages()
	GameManager.selected_stage_id = str(stages[stages.size() - 1].id)
	screen = load("res://scenes/ui/MainMenu.tscn").instantiate()
	add_child(screen)
	for i in range(3):
		await get_tree().process_frame
	screen.journal_section = "expeditions"
	screen._show_panel("achievements")

func _preparation() -> void:
	screen = load("res://scripts/ui/build_preparation.gd").new()
	add_child(screen)
	await get_tree().process_frame
	screen.open()
	screen.tab = 3
	screen.index = 4
	screen._refresh()

func _world_map() -> void:
	GameManager.campaign_clears.clear()
	GameManager.campaign_clears.append("moon")
	GameManager.endless_best = {"moon": {"wave": 17, "kills": 15748, "seconds": 598.0}}
	GameManager.endless_last_practice = {"moon": {"total": 2, "rule": "tide_sigil", "cast": 2, "ok": 0}}
	GameManager.selected_stage_id = "moon"
	screen = load("res://scripts/ui/world_map.gd").new()
	add_child(screen)
	for i in range(2):
		await get_tree().process_frame
	for button: Button in screen.node_buttons:
		if button.get_meta("stage_id") == "moon":
			targets["card"] = button

func _publish_audit() -> void:
	var view := MobileTuning.ui_layout_size(get_viewport().get_visible_rect().size)
	var audit: RefCounted = AUDIT.new()
	if mode == "missions":
		# The menu behind the modal page is meant to be covered; measure the
		# page and the version string against everything drawn on the menu.
		audit.audit([screen.side_panel, screen.version_label], view, mode, [screen])
	else:
		audit.audit([screen], view, mode)
	var rects := {}
	for key in targets:
		var control: Control = targets[key]
		var box := control.get_global_rect()
		rects[key] = [box.position.x, box.position.y, box.size.x, box.size.y]
	var popup := _tooltip(get_tree().root)
	var state := {"ready": true, "mode": mode, "view": [view.x, view.y], "text_boxes": audit.boxes, "issues": audit.issues, "targets": rects, "tooltip": popup.get_class() if popup != null else "", "renderer": RenderingServer.get_video_adapter_name()}
	if screen != null and screen.get("selected_id") != null:
		state["selected"] = screen.get("selected_id")
	if mode.begins_with("result"):
		state["gold_font"] = screen.gain_label.get_theme_font_size("font_size")
		state["gold"] = screen.gain_label.text
		state["pages"] = screen._page_count()
		state["pager_disabled"] = screen.controls.next.disabled
	if mode == "hud-endless":
		state["timer"] = screen.time_label.text
	_publish(state)

func _tooltip(node: Node) -> Node:
	for child in node.get_children(true):
		if child is Window and (child as Window).visible and child != get_tree().root:
			return child
		var found := _tooltip(child)
		if found != null:
			return found
	return null

func _publish(state: Dictionary) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__cvR51=%s;" % JSON.stringify(state), true)
	else:
		print("R51_SHOWCASE ", JSON.stringify(state))
