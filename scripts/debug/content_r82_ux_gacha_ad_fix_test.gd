extends SceneTree

const AD_REWARDS := preload("res://scripts/services/ad_reward_catalog.gd")
const GACHA_REVEAL := preload("res://scripts/ui/gacha_reveal_overlay.gd")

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
	var save_path := "user://r82_ux_gacha_ad_fix_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Mandatory Rewarded-Ad Countdown: cannot get free instant reward & early close gives nothing
	var ad_state := {"earned": false, "closed": false}
	AD_REWARDS.request_rewarded_ad(self, "ad_shards_100x", func(_id: String):
		ad_state.earned = true, func():
		ad_state.closed = true)
	await process_frame
	var ad_ov := root.get_node_or_null("AdWatchOverlay")
	_check(ad_ov != null and not bool(ad_state.earned), "Rewarded ad opens AdWatchOverlay and does NOT grant instant free reward")
	var claim_btn := ad_ov.find_child("AdClaimBtn", true, false) as Button
	var abandon_btn := ad_ov.find_child("AdAbandonBtn", true, false) as Button
	_check(claim_btn != null and claim_btn.disabled, "AdClaimBtn is disabled during countdown")
	abandon_btn.pressed.emit()
	await process_frame
	_check(not bool(ad_state.earned) and bool(ad_state.closed), "Abandoning ad early closes overlay with NO reward granted")

	# 2. Watching full 5s countdown unlocks AdClaimBtn and grants reward
	var ad_state2 := {"earned": false, "closed": false}
	AD_REWARDS.request_rewarded_ad(self, "ad_shards_100x", func(_id: String):
		ad_state2.earned = true, func():
		ad_state2.closed = true)
	await process_frame
	var ad_ov2 := root.get_node_or_null("AdWatchOverlay")
	ad_ov2.advance_time_for_test(5.2)
	var claim_btn2 := ad_ov2.find_child("AdClaimBtn", true, false) as Button
	_check(claim_btn2 != null and not claim_btn2.disabled, "AdClaimBtn unlocks after 5s countdown completes")
	claim_btn2.pressed.emit()
	await process_frame
	_check(bool(ad_state2.earned) and bool(ad_state2.closed), "Clicking unlocked AdClaimBtn grants reward")

	# 3. GachaRevealOverlay works cleanly even when SceneTree is paused (no freeze!) + top close button
	paused = true
	var g_ov := GACHA_REVEAL.present(self, [{"rarity": "SSR", "name": "測試神裝", "category_label": "神裝", "is_new": true}], "測試")
	await process_frame
	_check(is_instance_valid(g_ov) and g_ov.find_child("RevealCloseTopBtn", true, false) != null, "GachaRevealOverlay renders top-right instant close button")
	g_ov._process(2.0)
	_check(bool(g_ov._revealed_all), "GachaRevealOverlay failsafe auto-reveals even under pause")
	var close_top := g_ov.find_child("RevealCloseTopBtn", true, false) as Button
	close_top.pressed.emit()
	await process_frame
	paused = false
	_check(root.get_node_or_null("GachaRevealOverlay") == null, "GachaRevealOverlay closes cleanly without hanging")

	# 4. MainMenu exposes 1-Tap Quick-Access shortcuts for Gacha, Story, Talents, Ads & BottomRow
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	var q_gacha := menu.find_child("QuickGachaBtn", true, false) as Button
	var q_story := menu.find_child("QuickStoryBtn", true, false) as Button
	var q_talent := menu.find_child("QuickTalentBtn", true, false) as Button
	var q_ad := menu.find_child("QuickAdBtn", true, false) as Button
	_check(q_gacha != null and q_gacha.visible and q_story != null and q_story.visible, "MainMenu displays visible 1-tap Gacha & Story buttons")
	_check(q_talent != null and q_talent.visible and q_ad != null and q_ad.visible, "MainMenu displays visible 1-tap Talent & Ad Supply buttons")
	_check(menu.bottom_row.visible and menu.settings_button.visible, "MainMenu keeps Outpost Village & Settings buttons visible")
	q_gacha.pressed.emit()
	await process_frame
	_check(menu.realm_board != null and menu.realm_board.active_tab == "gacha", "1-tap QuickGachaBtn opens Gacha directly")
	_check(menu.realm_board.find_child("VillageStations", true, false) != null and menu.realm_board.find_child("VillageQuickBar", true, false) != null, "RealmHubBoard displays streamlined 2-row station + quick-action bar")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R82_UX_GACHA_AD_FIX_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
