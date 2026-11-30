extends SceneTree

const VILLAGE := preload("res://scripts/services/village_progression_catalog.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var meta := root.get_node("MetaProgress")
	var save_path := "user://r64_village_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Village progression level starts at Lv.1 and unlocks tower/boss at Lv.2
	var p1: Dictionary = VILLAGE.compute_level(meta)
	_check(int(p1.level) == 1, "fresh save starts at Village Lv.1")
	_check(not VILLAGE.is_portal_unlocked("tower", int(p1.level)), "high-tier tower locked at Lv.1")
	_check(VILLAGE.next_objective(meta).station == "altar", "first objective directs player to Altar 100-pull pack")

	meta.claim_newbie_100_pack()
	var p2: Dictionary = VILLAGE.compute_level(meta)
	_check(int(p2.level) >= 2 and VILLAGE.is_portal_unlocked("tower", int(p2.level)), "claiming starter pack advances Village to Lv.2+ and unlocks tower/boss")

	# 2. Unified 4-station hub inside MainMenu
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	for st in ["village", "portal", "altar", "honor"]:
		menu.realm_board.set_tab(st)
		await process_frame
		_check(menu.realm_board.active_tab == st, "Village Hub switches cleanly to station " + st)
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "Village Hub fits horizontally at %s" % str(vp))
	menu.queue_free()

	# 3. In-game HUD Pause Menu mounts the unified Village Hub directly
	var hud_scene: PackedScene = load("res://scenes/ui/HUD.tscn")
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	_check(hud.get("pause_village_tab_button") != null, "in-game HUD pause menu exposes Village tab button")
	_check(hud.get("pause_village_board") != null, "in-game HUD pause menu mounts InGameVillageHub board")
	hud._show_pause_tab("village")
	await process_frame
	_check(hud.pause_village_page.visible, "in-game HUD pause menu switches to Village page cleanly")
	hud.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R64_VILLAGE_UX_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
