extends SceneTree

const ELITE_BOUNTY := preload("res://scripts/services/elite_bounty_catalog.gd")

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
	var gm := root.get_node("GameManager")
	var save_path := "user://r89_hud_ad_bounty_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	_check(ELITE_BOUNTY.all_bounties().size() == 6, "6 Elite Combat Challenge Bounties configured")

	# 1. HUD exposes HudAdButton & HudGachaButton in top menu, both glow when ad charges > 0
	var hud_scene: PackedScene = load("res://scenes/ui/HUD.tscn")
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	var abtn := hud.find_child("HudAdButton", true, false) as Button
	var gbtn := hud.find_child("HudGachaButton", true, false) as Button
	_check(abtn != null and gbtn != null, "HUD creates both HudAdButton and HudGachaButton in top menu")
	meta.ad_channel_today_counts["supply_box"] = 0
	hud._update_hud_gacha_glow(0.3)
	_check(abtn.text == "★補給" and abtn.self_modulate != Color.WHITE, "HudAdButton glows with emerald star when supply boxes remain")
	abtn.pressed.emit()
	await process_frame
	_check(hud.pause_village_board != null and hud.pause_village_board.active_tab == "ads", "Clicking HudAdButton jumps directly to ads supply tab")
	paused = false
	meta.ad_channel_today_counts["supply_box"] = 3
	hud._update_hud_gacha_glow(0.3)
	_check(abtn.text == "補給" and abtn.self_modulate == Color.WHITE, "HudAdButton stops glowing when 0 supply boxes and 0 milestones remain")
	hud.queue_free()

	# 2. Elite Bounties track perfect dodges & combo streak, claim grants rewards & survives save/load
	meta.record_perfect_dodge()
	meta.record_perfect_dodge()
	meta.record_perfect_dodge()
	meta.record_combo_streak(35)
	_check(meta.is_elite_bounty_ready("eb_perfect_dodge") and meta.is_elite_bounty_ready("eb_combo_master"), "Perfect dodges & combo streak unlock elite bounties")
	var r1: Dictionary = meta.claim_elite_bounty("eb_perfect_dodge")
	_check(bool(r1.ok) and int(r1.tickets) == 3 and int(r1.shards) == 500, "Claiming eb_perfect_dodge grants 500 shards & 3 tickets")
	meta.load_progress()
	_check(meta.elite_bounties_claimed.has("eb_perfect_dodge") and int(meta.perfect_dodges_total) == 3, "Elite bounty claims & dodge count survive save/load")

	# 3. RealmHubBoard renders EliteBountyCard in Village quests tab
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	_check(menu.realm_board.find_child("EliteBountyCard", true, false) != null, "EliteBountyCard renders in Village quests tab")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R89_HUD_AD_AND_ELITE_BOUNTY_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
