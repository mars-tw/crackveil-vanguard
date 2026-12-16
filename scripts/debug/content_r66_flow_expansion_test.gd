extends SceneTree

const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const CELESTIAL := preload("res://scripts/services/celestial_gacha_catalog.gd")
const ASCENSION := preload("res://scripts/services/ascension_catalog.gd")
const GUILD_RAID := preload("res://scripts/services/guild_raid_catalog.gd")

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
	var save_path := "user://r66_flow_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. 200-card Ultimate Codex with unique IDs
	var cel_items := CELESTIAL.all_items()
	var ult_items := GACHA.all_200_codex_items()
	_check(cel_items.size() == 40, "Celestial pool has 40 items (got %d)" % cel_items.size())
	_check(ult_items.size() == 200, "Ultimate Codex has 200 items (got %d)" % ult_items.size())
	var ids := {}
	for it in ult_items:
		ids[str(it.id)] = true
	_check(ids.size() == 200, "All 200 Ultimate Codex IDs are unique")

	# 2. Celestial 10% SSR UP + 10-pull SSR pity + Auto-Equip Best Loadout
	meta.claim_newbie_100_pack()
	var rng := RandomNumberGenerator.new()
	rng.seed = 66001
	var cel_ssr := 0
	for _i in range(4):
		var batch: Dictionary = meta.pull_gacha(10, rng, "celestial")
		_check(bool(batch.ok), "Celestial 10-pull succeeded")
		for r in batch.results:
			if str(r.rarity) == "SSR":
				cel_ssr += 1
	_check(cel_ssr >= 4, "40 Celestial pulls with 10-pity yield >= 4 SSRs (got %d)" % cel_ssr)
	var cel_sum: Dictionary = meta.get_celestial_collection_summary()
	_check(int(cel_sum.owned) >= 12 and int(cel_sum.total) == 40, "Celestial collection tracked (%d/40)" % int(cel_sum.owned))

	var eq_res: Dictionary = meta.auto_equip_best_loadout()
	_check(bool(eq_res.ok) and int(eq_res.followers) >= 1 and int(eq_res.gear) >= 1, "Auto-equip best loadout equips top followers & gear")

	# 3. Vanguard Ascension (Lv.0 -> Lv.1) + soft-cap compliance
	var dmg_before: float = meta.get_damage_multiplier()
	var asc_res: Dictionary = meta.perform_ascension()
	_check(bool(asc_res.ok) and int(asc_res.rank) == 1 and int(asc_res.tickets) == 5, "Ascension Lv.1 succeeded & granted tickets")
	_check(meta.get_damage_multiplier() >= dmg_before and meta.get_damage_multiplier() <= 9.5, "Ascension boosts damage within 9.5x soft-decay asymptote")
	_check(meta._apply_damage_soft_decay(7.5) > meta._apply_damage_soft_decay(5.5) and meta._apply_damage_soft_decay(50.0) <= 9.5, "Damage soft-decay stays monotonic above raw 5.5")

	# 4. Guild Co-op Raid (v2.0 Decision A3: 1/day assist cap + real combat damage) + Badges + One-Click Claim All
	var s1: Dictionary = meta.strike_guild_raid()
	var s2: Dictionary = meta.strike_guild_raid()
	_check(bool(s1.ok) and not bool(s2.ok), "Guild raid daily assist caps at 1/day (no infinite click-farm)")
	meta.record_real_combat_raid_damage(12000)
	_check(int(meta.guild_raid_damage) >= 3000, "Real combat raid damage + daily assist cross Stage 1 threshold (%d)" % int(meta.guild_raid_damage))
	var badges_before: Dictionary = meta.get_village_badges()
	_check(int(badges_before.total_claimable) >= 2, "Village smart badges detect ready rewards (%d)" % int(badges_before.total_claimable))
	var ca_res: Dictionary = meta.claim_all_ready_rewards()
	_check(bool(ca_res.ok) and int(ca_res.claimed) >= 2 and int(ca_res.shards) > 0, "One-click Claim All claimed ready rewards (%d)" % int(ca_res.claimed))

	# 5. Persistence round-trip
	meta.load_progress()
	_check(int(meta.ascension_rank) == 1, "Ascension rank persists")
	_check(int(meta.guild_raid_strikes) == 2 and meta.guild_raid_claimed.has("guild_stage_1"), "Guild raid state persists")

	# 6. UI smoke across mobile/desktop viewports
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("altar")
	menu.realm_board.gacha_pool_filter = "celestial"
	menu.realm_board.refresh()
	await process_frame
	_check(menu.realm_board.find_child("ClaimAllRewards", true, false) != null, "Quick ClaimAllRewards button rendered")
	_check(menu.realm_board.find_child("AutoEquipBest", true, false) != null, "Quick AutoEquipBest button rendered")
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= menu.root.size.x + 1.0, "R66 Village Hub fits at %s" % str(vp))

	print("R66_FLOW_EXPANSION_TEST checks=%d failures=%s" % [checks, str(failures)])
	quit(0 if failures.is_empty() else 1)
