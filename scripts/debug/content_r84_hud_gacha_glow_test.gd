extends SceneTree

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
	var save_path := "user://r84_hud_gacha_glow_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. HUD exposes HudGachaButton in top menu & glows when independent gacha_limited quota > 0
	var hud_scene: PackedScene = load("res://scenes/ui/HUD.tscn")
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	var gbtn := hud.find_child("HudGachaButton", true, false) as Button
	_check(gbtn != null, "HUD creates top-menu HudGachaButton")
	meta.ad_channel_today_counts["gacha_limited"] = 0
	hud._update_hud_gacha_glow(0.3)
	_check(gbtn.text == "★抽卡" and gbtn.self_modulate != Color.WHITE, "HudGachaButton glows with star badge when free limited ad pulls remain")

	# 2. Clicking HudGachaButton opens pause village board directly on gacha tab
	gbtn.pressed.emit()
	await process_frame
	_check(hud.pause_village_board != null and hud.pause_village_board.active_tab == "gacha", "Clicking HudGachaButton jumps directly to gacha tab")
	paused = false

	# 3. Exhausting daily gacha_limited quota turns off glow and reverts label
	meta.ad_channel_today_counts["gacha_limited"] = 3
	hud._update_hud_gacha_glow(0.3)
	_check(gbtn.text == "抽卡" and gbtn.self_modulate == Color.WHITE, "HudGachaButton stops glowing when 0 free limited ad pulls remain")
	hud.queue_free()

	# 4. MainMenu QuickGachaBtn also displays remaining free ad count & glows
	meta.ad_channel_today_counts["gacha_limited"] = 0
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	if menu.get("mobile_home") != null and menu.mobile_home.visible:
		var qg: Button = menu.mobile_home.buttons.get("gacha") as Button
		menu.mobile_home.refresh()
		_check(qg != null and qg.is_visible_in_tree(), "Visible menu entry")
	else:
		_check(not menu.get("quick_hub_grid").visible, "Gacha is secondary on first entry")
		var more: Button = menu.get("other_modes") as Button
		_check(more != null and more.is_visible_in_tree(), "Visible menu entry")
		if more != null:
			more.pressed.emit()
		menu._process(0.2)
		var qg := (menu.get("quick_hub_grid") as Control).get_node_or_null("QuickGachaBtn") as Button
		_check(qg != null and qg.is_visible_in_tree() and qg.text.contains("自選3次") and qg.self_modulate != Color.WHITE, "Expanded menu shows optional limited pulls without a free-ad claim")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R84_HUD_GACHA_GLOW_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
