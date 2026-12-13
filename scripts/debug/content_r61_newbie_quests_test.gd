extends SceneTree

const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const QUESTS := preload("res://scripts/services/quest_campaign_catalog.gd")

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
	var save_path := "user://r61_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Verify boosted gacha rates (SSR 6% / SR 20%) and faster pity (5 / 15)
	_check(int(GACHA.RARITY_RATES["SSR"]) == 6 and int(GACHA.RARITY_RATES["SR"]) == 20, "gacha rates boosted to SSR 6% and SR 20%")
	_check(GACHA.PITY_SR == 5 and GACHA.PITY_SSR == 15, "pity thresholds shortened to 5 SR+ and 15 SSR")

	# 2. Claim Newbie 100-Pull Pack once + guard double claim
	_check(not meta.newbie_pack_claimed, "newbie 100-pull pack available on fresh save")
	var nb: Dictionary = meta.claim_newbie_100_pack()
	_check(bool(nb.ok) and int(nb.tickets) == 100 and meta.summon_tickets == 103 and meta.shards >= 1000, "newbie pack grants 100 tickets, 1000 shards, 10 cores")
	var nb_dup: Dictionary = meta.claim_newbie_100_pack()
	_check(not bool(nb_dup.ok), "newbie pack cannot be claimed twice")

	# 3. Tutorial quests progression & claiming
	var t_rows: Array = meta.get_campaign_quest_rows("tutorial")
	_check(t_rows.size() == 5, "5 tutorial quests exist")
	var tut1: Dictionary = meta.claim_campaign_quest("tut_claim_newbie")
	# R94.3B：新手教學 1 不再送券（原本 10 張，等於領了登入禮又多一份），改送殘響 600。
	_check(bool(tut1.ok) and int(tut1.tickets) == 0 and int(tut1.shards) == 600, "tutorial step 1 claimable right after newbie pack")

	# Do 100 pulls using the 100 free newbie tickets!
	var rng := RandomNumberGenerator.new()
	rng.seed = 61001
	var ssr_hits := 0
	for _i in range(10):
		var batch: Dictionary = meta.pull_gacha(10, rng, "all")
		for it in batch.results:
			if str(it.rarity) == "SSR":
				ssr_hits += 1
	_check(ssr_hits >= 6, "100 pulls with boosted 6%% rate & 15-pity yield >= 6 SSRs (got %d)" % ssr_hits)

	var tut2: Dictionary = meta.claim_campaign_quest("tut_first_10pull")
	_check(bool(tut2.ok), "tutorial step 2 claimable after 10+ pulls")

	# 4. Long-term milestone quest claiming
	var l_rows: Array = meta.get_campaign_quest_rows("long")
	_check(l_rows.size() == 6, "6 long-term milestone quests exist")
	var lg100: Dictionary = meta.claim_campaign_quest("long_gacha_100")
	_check(bool(lg100.ok) and int(lg100.shards) == 2000 and int(lg100.tickets) == 30, "long_gacha_100 milestone grants 2000 shards and 30 tickets")
	var lg100_dup: Dictionary = meta.claim_campaign_quest("long_gacha_100")
	_check(not bool(lg100_dup.ok), "long quest cannot be double-claimed")

	# 5. Persistence round-trip
	meta.load_progress()
	_check(meta.newbie_pack_claimed and meta.campaign_quests_claimed.has("long_gacha_100"), "r61 newbie pack and quests survive save/load")

	# 6. UI check across 320x568, 844x390, 1366x600
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("bounty")
	await process_frame
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "RealmHub R61 Quests fit horizontally at %s" % str(vp))

	menu.queue_free()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R61_NEWBIE_QUESTS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
