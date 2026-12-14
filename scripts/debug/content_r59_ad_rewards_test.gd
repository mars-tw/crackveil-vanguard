extends SceneTree

const AD_REWARDS := preload("res://scripts/services/ad_reward_catalog.gd")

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
	var save_path := "user://r59_ad_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	var saved_clears: Array = gm.campaign_clears.duplicate()
	var saved_gold := int(gm.wallet_gold)
	gm.campaign_clears.clear()
	gm.wallet_gold = 0

	# 1. Verify Scheme A dynamic tiered catalog, 6 independent channels, milestones, and emblem asset
	_check(AD_REWARDS.all_offers().size() == 3, "3 dynamic tiered daily supply boxes configured")
	_check(AD_REWARDS.DAILY_SUPPLY_CAP == 3, "daily supply box cap is 3")
	_check(AD_REWARDS.DAILY_MILESTONES.size() == 4, "4 daily cumulative ad watch milestones configured")
	_check(is_equal_approx(AD_REWARDS.progress_multiplier(0), 1.0), "0 clears multiplier is 1.0x")
	_check(is_equal_approx(AD_REWARDS.progress_multiplier(4), 2.0), "4 clears multiplier is 2.0x")
	_check(is_equal_approx(AD_REWARDS.progress_multiplier(10), 3.5), "10 clears multiplier is 3.5x")
	var emb := load("res://assets/art/r58/emblem_ad100x.svg") as Texture2D
	_check(emb != null and emb.get_width() > 0, "emblem_ad100x.svg loads cleanly")
	var cfg_text := FileAccess.get_file_as_string("res://native/admob-config.json")
	_check(cfg_text.contains("\"interstitialEnabled\": false"), "native admob-config.json keeps optional-only rewarded config")

	# 2. Claim each of the 3 dynamic daily supply boxes at 0 clears (1.0x)
	var r1: Dictionary = meta.claim_ad_reward("ad_supply_gold")
	_check(bool(r1.ok) and int(r1.gold) == 300 and int(gm.wallet_gold) >= 300, "ad_supply_gold grants 300 gold at 1.0x")
	var r2: Dictionary = meta.claim_ad_reward("ad_supply_shards")
	_check(bool(r2.ok) and int(r2.shards) == 200 and int(r2.cores) == 1 and meta.shards >= 200, "ad_supply_shards grants 200 shards + 1 core at 1.0x")
	var r3: Dictionary = meta.claim_ad_reward("ad_supply_tickets")
	_check(bool(r3.ok) and int(r3.tickets) == 2 and meta.summon_tickets >= 5, "ad_supply_tickets grants 2 tickets at 1.0x")
	_check(meta.ad_rewards_claimed == 3 and meta.ad_watch_today_total == 3, "ad counters track all 3 supply claims")
	_check(meta.remaining_supply_boxes_today() == 0, "supply_box quota exhausted after 3 boxes")
	_check(meta.remaining_ad_quota("revive") == 5 and meta.remaining_ad_quota("gacha_limited") == 3, "independent ad channels remain unblocked after supply boxes")

	# 3. Daily cumulative watch milestone (2 watches) claimable & grants bonus
	_check(meta.can_claim_daily_ad_milestone(2), "2-watch daily ad milestone unlocked after 3 watches")
	var ms: Dictionary = meta.claim_daily_ad_milestone(2)
	_check(bool(ms.ok) and int(ms.tickets) == 2 and int(ms.gold) == 300, "2-watch milestone grants +2 tickets and +300 gold")

	# 4. Persistence round-trip
	meta.load_progress()
	_check(meta.ad_rewards_claimed == 3 and meta.ad_watch_today_total == 3 and meta.ad_milestones_claimed_today.has(2), "dynamic supply and daily milestones survive save/load")

	# 5. RealmHubBoard ads tab UI across 320x568, 844x390, 1366x600
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("ads")
	await process_frame
	_check(menu.realm_board.active_tab == "ads", "RealmHubBoard switches to ads tab")
	_check(menu.realm_board.find_child("AdMilestoneCard", true, false) != null, "AdMilestoneCard renders in ads tab")
	_check(menu.realm_board.find_child("AdChannelsOverviewCard", true, false) != null, "AdChannelsOverviewCard renders in ads tab")
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "RealmHub Ads tab fits horizontally at %s" % str(vp))

	menu.queue_free()
	gm.campaign_clears.clear()
	for sid in saved_clears:
		gm.campaign_clears.append(sid)
	gm.wallet_gold = saved_gold
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R59_AD_REWARDS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
