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
	var save_path := "user://r59_ad_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Verify catalog multiplier, emblem asset, and native admob config
	_check(AD_REWARDS.REWARD_MULTIPLIER == 100, "ad reward multiplier is 100x")
	_check(AD_REWARDS.all_offers().size() == 4, "4 hundred-x rewarded offers configured")
	var emb := load("res://assets/art/r58/emblem_ad100x.svg") as Texture2D
	_check(emb != null and emb.get_width() > 0, "emblem_ad100x.svg loads cleanly")
	var cfg_text := FileAccess.get_file_as_string("res://native/admob-config.json")
	_check(cfg_text.contains("\"rewardMultiplier\": 100") and cfg_text.contains("\"interstitialEnabled\": false"), "native admob-config.json has 100x optional-only config")

	# 2. Claim each 100x offer and verify huge grants
	var r1: Dictionary = meta.claim_ad_reward("ad_shards_100x")
	_check(bool(r1.ok) and int(r1.shards) == 10000 and meta.shards >= 10000, "ad_shards_100x grants 10000 shards")
	var r2: Dictionary = meta.claim_ad_reward("ad_tickets_100x")
	_check(bool(r2.ok) and int(r2.tickets) == 100 and meta.summon_tickets >= 103, "ad_tickets_100x grants 100 summon tickets")
	var r3: Dictionary = meta.claim_ad_reward("ad_cores_100x")
	_check(bool(r3.ok) and int(r3.cores) == 100 and meta.forge_cores >= 102, "ad_cores_100x grants 100 forge cores")
	var r4: Dictionary = meta.claim_ad_reward("ad_mega_bundle_100x")
	_check(bool(r4.ok) and int(r4.shards) == 5000 and int(r4.tickets) == 50 and int(r4.cores) == 50 and int(r4.season_xp) == 500, "ad_mega_bundle_100x grants mega bundle")
	_check(meta.ad_rewards_claimed == 4, "ad_rewards_claimed counter tracks all 4 claims")

	# 3. Persistence round-trip
	meta.load_progress()
	_check(meta.ad_rewards_claimed == 4 and meta.shards >= 15000 and meta.summon_tickets >= 153 and meta.forge_cores >= 152, "r59 100x ad rewards survive save/load")

	# 4. RealmHubBoard ads tab UI across 320x568, 844x390, 1366x600
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("ads")
	await process_frame
	_check(menu.realm_board.active_tab == "ads", "RealmHubBoard switches to ads tab")
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "RealmHub Ads tab fits horizontally at %s" % str(vp))

	menu.queue_free()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R59_AD_REWARDS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
