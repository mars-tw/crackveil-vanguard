extends Node

# R52 C line evidence for the Web build (tools/r52_layout_capture.py). Opens
# one screen chosen by ?r52=<mode> (optional &ui=<0..2> UI size), so headless
# Chrome with software rendering can photograph it, and publishes the text
# and button audit measured with the browser's own fonts as window.__cvR52.
# Only exported in the capture copy of the project; the release export
# excludes scripts/debug.
const FIXTURES := preload("res://scripts/debug/content_r51_fixtures.gd")
const AUDIT := preload("res://scripts/debug/content_r51_text_audit.gd")
var mode := ""
var screen: Node = null

func _ready() -> void:
	mode = _query("r52")
	var ui := _query("ui")
	if ui.is_valid_int():
		PlayerSettings.ui_scale_index = clampi(int(ui), 0, 2)
	await get_tree().process_frame
	match mode:
		"result-defeat":
			await _result("res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat(), 0, false)
		"result-escort":
			await _result("res://scripts/ui/stage_victory_screen.gd", FIXTURES.escort_victory(), 0, false)
		"result-records":
			await _result("res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat(), 2, true)
		"missions":
			await _missions()
		"prep-crew":
			await _preparation(1, 3)
		"prep-spec":
			await _preparation(3, 4)
		"worldmap":
			await _world_map()
		_:
			_publish({"error": "unknown mode " + mode})
			return
	for i in range(6):
		await get_tree().process_frame
	_publish_audit()

func _query(key: String) -> String:
	if not OS.has_feature("web"):
		return OS.get_environment("CV_R52_" + key.to_upper())
	return str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s')||''" % key, true))

func _result(path: String, summary: Dictionary, tab: int, details: bool) -> void:
	screen = load(path).new()
	add_child(screen)
	await get_tree().process_frame
	screen.show_summary(summary)
	await get_tree().process_frame
	screen.tab = tab
	screen.page = 0
	screen._refresh()
	# 紀錄: open the page holding the first 本局細項 card.
	if details:
		for page in range(screen._page_count()):
			screen.page = page
			screen._refresh()
			if str(screen.cards[0].text).begins_with("本局細項"):
				break

func _missions() -> void:
	var stages: Array = preload("res://scripts/services/stage_catalog.gd").get_stages()
	GameManager.selected_stage_id = str(stages[stages.size() - 1].id)
	screen = load("res://scenes/ui/MainMenu.tscn").instantiate()
	add_child(screen)
	for i in range(3):
		await get_tree().process_frame
	screen.journal_section = "expeditions"
	screen._show_panel("achievements")

func _preparation(tab: int, index: int) -> void:
	screen = load("res://scripts/ui/build_preparation.gd").new()
	add_child(screen)
	await get_tree().process_frame
	screen.open()
	screen.tab = tab
	screen.index = index
	screen._refresh()

func _world_map() -> void:
	GameManager.campaign_clears.clear()
	GameManager.campaign_clears.append("moon")
	GameManager.endless_best = {"moon": {"wave": 9, "kills": 7384, "seconds": 270.0}}
	GameManager.endless_last_practice = {"moon": {"total": 22, "handled": 2, "rule": "ember_ring", "cast": 3, "ok": 2}}
	GameManager.selected_stage_id = "moon"
	screen = load("res://scripts/ui/world_map.gd").new()
	add_child(screen)

func _publish_audit() -> void:
	var view := MobileTuning.ui_layout_size(get_viewport().get_visible_rect().size)
	var audit: RefCounted = AUDIT.new()
	if mode == "missions":
		audit.audit([screen.side_panel, screen.version_label], view, mode, [screen])
		audit.exposure([screen.side_panel], view, mode, [screen])
	else:
		audit.audit([screen], view, mode)
		audit.exposure([screen], view, mode)
	var smallest := 99
	for node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if (control is Label or control is Button) and control.is_visible_in_tree() and str(control.get("text")).strip_edges() != "":
			smallest = mini(smallest, control.get_theme_font_size("font_size"))
	var state := {"ready": true, "mode": mode, "ui_scale_index": PlayerSettings.ui_scale_index, "view": [view.x, view.y], "text_boxes": audit.boxes, "buttons": audit.buttons, "issues": audit.issues, "smallest_px": smallest, "renderer": RenderingServer.get_video_adapter_name()}
	if mode.begins_with("result"):
		state["title"] = screen.title_label.text
		state["summary"] = screen.summary_label.text
		state["pages"] = screen._page_count()
		state["page"] = screen.page + 1
		state["previous_disabled"] = screen.controls.previous.disabled
		state["next_disabled"] = screen.controls.next.disabled
		state["footer"] = [screen.copy_seed_button.text, screen.main_menu_button.text, screen.controls.primary.text]
	if mode == "worldmap":
		state["progress"] = screen.progress.text
		state["description"] = screen.detail_description.text
	if mode.begins_with("prep"):
		state["same_roster"] = screen.same_roster()
		state["final"] = screen.final_label.text
	_publish(state)

func _publish(state: Dictionary) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__cvR52=%s;" % JSON.stringify(state), true)
	else:
		print("R52_SHOWCASE ", JSON.stringify(state))
