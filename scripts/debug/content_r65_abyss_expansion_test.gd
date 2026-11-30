extends SceneTree

const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const ABYSS_GACHA := preload("res://scripts/services/abyss_gacha_catalog.gd")
const ABYSS_EXP := preload("res://scripts/services/abyss_expedition_catalog.gd")
const DAILY_RIFT := preload("res://scripts/services/daily_rift_catalog.gd")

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
	var save_path := "user://r65_abyss_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Verify 40-card Abyss Mythic pool + 160-card Grand Codex with unique IDs
	var abyss_items := ABYSS_GACHA.all_items()
	var grand_items := GACHA.grand_pool_items()
	_check(abyss_items.size() == 40, "Abyss Mythic pool has 40 items (got %d)" % abyss_items.size())
	_check(grand_items.size() == 160, "Grand Codex has 160 total items (got %d)" % grand_items.size())
	var ids := {}
	for it in grand_items:
		ids[str(it.id)] = true
	_check(ids.size() == 160, "All 160 Grand Codex item IDs are unique")

	# 2. Pull Abyss Mythic pool (50 pulls) -> verify SSRs, Abyss items, and Codex milestone claim
	meta.claim_newbie_100_pack()
	var rng := RandomNumberGenerator.new()
	rng.seed = 65001
	var abyss_ssr := 0
	for _i in range(5):
		var batch: Dictionary = meta.pull_gacha(10, rng, "abyss")
		_check(bool(batch.ok), "Abyss 10-pull succeeded")
		for r in batch.results:
			if str(r.rarity) == "SSR":
				abyss_ssr += 1
	var ab_sum: Dictionary = meta.get_abyss_collection_summary()
	var grand_sum: Dictionary = meta.get_grand_collection_summary()
	_check(abyss_ssr >= 3, "50 Abyss pulls with 8%% SSR rate & 15-pity yield >= 3 SSRs (got %d)" % abyss_ssr)
	_check(int(ab_sum.owned) >= 15 and int(ab_sum.total) == 40, "Abyss collection tracked (%d/40)" % int(ab_sum.owned))
	_check(int(grand_sum.owned) >= 15 and int(grand_sum.total) == 160, "Grand Codex tracked (%d/160)" % int(grand_sum.owned))

	var m_res: Dictionary = meta.claim_codex_milestone("codex_15")
	_check(bool(m_res.ok) and int(m_res.tickets) == 5, "Codex 15-card milestone claimable")
	var m_dup: Dictionary = meta.claim_codex_milestone("codex_15")
	_check(not bool(m_dup.ok), "Codex milestone cannot be claimed twice")

	# 3. Abyss Expedition dispatch & scaling
	var exp_res: Dictionary = meta.dispatch_abyss_expedition("exp_star_escort")
	_check(bool(exp_res.ok) and int(exp_res.shards) >= 180 and int(exp_res.tickets) == 1, "Lv.1 Abyss Expedition succeeds")
	_check(int(meta.expedition_clears) == 1, "Expedition clears incremented")

	# 4. Daily Affix Rift modifiers & clear rewards
	var gm := root.get_node("GameManager")
	gm.special_mode = "daily_rift"
	gm.daily_rift_id = "rift_overdrive"
	_check(float(gm.get_special_mode_damage_multiplier()) >= 1.35, "Overdrive rift boosts player damage")
	_check(float(gm.get_special_mode_enemy_hp_multiplier()) >= 1.70, "Overdrive rift scales enemy HP")
	var dr_res: Dictionary = meta.record_daily_rift_clear("rift_overdrive", 40)
	_check(bool(dr_res.ok) and bool(dr_res.first_clear) and int(dr_res.shards) > 900, "Daily Affix Rift first-clear grants 1.5x bonus")
	gm.special_mode = ""

	# 5. Persistence round-trip
	meta.load_progress()
	_check(meta.codex_milestones_claimed.has("codex_15"), "Codex milestone survives save/load")
	_check(int(meta.expedition_clears) == 1, "Expedition clears survive save/load")
	_check(int(meta.daily_rift_clears) == 1 and meta.daily_rift_cleared_ids.has("rift_overdrive"), "Daily rift clears survive save/load")

	# 6. UI smoke across mobile/desktop viewports
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("altar")
	menu.realm_board.gacha_pool_filter = "abyss"
	menu.realm_board.refresh()
	await process_frame
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= menu.root.size.x + 1.0, "R65 Abyss Altar fits at %s" % str(vp))

	print("R65_ABYSS_EXPANSION_TEST checks=%d failures=%s" % [checks, str(failures)])
	quit(0 if failures.is_empty() else 1)
