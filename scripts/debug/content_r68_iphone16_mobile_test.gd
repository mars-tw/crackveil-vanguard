extends SceneTree

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Verify full portrait/landscape sensor rotation is enabled in ProjectSettings
	# R93：使用者 12/5 決定恢復雙向（直拿橫拿都可以），撤回 R91 的直向鎖定。
	var orient := int(ProjectSettings.get_setting("display/window/handheld/orientation", 0))
	_check(orient == 6, "handheld orientation set to 6 (SENSOR: portrait+landscape), got %d" % orient)

	var meta := root.get_node("MetaProgress")
	var save_path := "user://r68_iphone16_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# Simulate iPhone 16 touch device hints
	MOBILE_TUNING.set_device_hints_override_for_tests({
		"mobile_os": true,
		"native_form_factor": "phone",
		"ua_phone": true,
		"has_touch": true,
	})

	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame

	# 2. Test iPhone 16 Portrait (393x852) and Landscape (852x393) on MainMenu + Village Hub
	menu._show_panel("realm")
	await process_frame
	for vp in [Vector2i(393, 852), Vector2i(852, 393)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var sp: Control = menu.side_panel
		var lw: float = menu.root.size.x
		var lh: float = menu.root.size.y
		_check(sp.position.x >= 0.0 and sp.position.x + sp.size.x <= lw + 1.0, "SidePanel fits X at iPhone16 %s" % str(vp))
		_check(sp.position.y >= 0.0 and sp.position.y + sp.size.y <= lh + 1.0, "SidePanel fits Y at iPhone16 %s" % str(vp))
		_check(sp.size.x >= lw * 0.85, "SidePanel uses full modal sheet width at iPhone16 %s (w=%.0f/%.0f)" % [str(vp), sp.size.x, lw])
		_check(menu.side_scroll.scroll_deadzone >= 10, "SideScroll deadzone enabled for iOS touch drag")

	# 3. Verify Quests & 100x Ad Supply buttons are immediately visible & touch-scrollable
	menu.realm_board.set_tab("village")
	await process_frame
	_check(menu.realm_board.village_sub == "quests", "Village defaults directly to Quests sub-tab")
	var checkin_btn := menu.realm_board.find_child("ClaimDailyCheckin", true, false) as Button
	_check(checkin_btn != null and checkin_btn.mouse_filter == Control.MOUSE_FILTER_PASS and checkin_btn.custom_minimum_size.y >= 42.0, "Checkin/Quest button is touch-ready")
	var guide_card := menu.realm_board.find_child("VillageGuideCard", true, false) as Control
	_check(guide_card != null and guide_card.mouse_filter == Control.MOUSE_FILTER_PASS, "Cards use MOUSE_FILTER_PASS so iOS touch drag scrolls cleanly")

	menu.realm_board.set_tab("honor")
	await process_frame
	_check(menu.realm_board.honor_sub == "ads", "Honor & Supply defaults directly to Ad Supply Center at top")
	var ad_btn := menu.realm_board.find_child("AdBtn_ad_supply_shards", true, false) as Button
	_check(ad_btn != null and ad_btn.mouse_filter == Control.MOUSE_FILTER_PASS and ad_btn.custom_minimum_size.y >= 44.0, "Dynamic Supply Ad button is immediately visible and touch-ready")
	var shards_before := int(meta.shards)
	ad_btn.pressed.emit()
	await process_frame
	# R93：R82 起沒有原生廣告時要看完 5 秒倒數、按「領取」才發獎（不能按下就白拿）。
	# 這裡照現行規則走完：按鈕會開出倒數畫面、倒數前不發獎、看完領取後殘響增加。
	var ad_ov := root.get_node_or_null("AdWatchOverlay")
	_check(ad_ov != null and int(meta.shards) == shards_before, "Clicking 100x Ad button opens the ad countdown without an instant reward")
	if ad_ov != null:
		ad_ov.advance_time_for_test(5.2)
		var claim := ad_ov.find_child("AdClaimBtn", true, false) as Button
		if claim != null:
			claim.pressed.emit()
		await process_frame
	_check(int(meta.shards) > shards_before, "Clicking 100x Ad button awards shards after the ad countdown")

	menu.queue_free()
	await process_frame

	# 4. Verify In-Game HUD unified Village Quick-Switch & 4-tab PauseOverlay on iPhone 16
	var hud_scene: PackedScene = load("res://scenes/ui/HUD.tscn")
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	_check(hud.hud_village_button != null, "In-game HudVillageButton exists")
	hud.hud_village_button.pressed.emit()
	await process_frame
	_check(hud.pause_active_tab == "village", "Tapping HudVillageButton opens PauseOverlay directly to Village tab")

	for vp in [Vector2i(393, 852), Vector2i(852, 393)]:
		root.size = vp
		hud._apply_responsive_layout()
		await process_frame
		var ov: Control = hud.pause_overlay
		var tb: Control = hud.pause_tab_bar
		_check(tb.position.x + tb.size.x <= ov.size.x + 1.0, "All 4 PauseTabs fit inside PauseOverlay at iPhone16 %s" % str(vp))
		_check(hud.pause_scroll.size.y >= 160.0, "PauseScroll has ample touch height at iPhone16 %s (h=%.0f)" % [str(vp), hud.pause_scroll.size.y])

	MOBILE_TUNING.set_device_hints_override_for_tests({})
	print("R68_IPHONE16_MOBILE_TEST checks=%d failures=%s" % [checks, str(failures)])
	quit(0 if failures.is_empty() else 1)
