extends SceneTree

const DAILY := preload("res://scripts/services/daily_checkin_catalog.gd")
const WORLD_BOSS := preload("res://scripts/services/world_boss_catalog.gd")
const REFORGE := preload("res://scripts/services/relic_reforge_catalog.gd")
const BREAKTHROUGH := preload("res://scripts/services/hero_breakthrough_catalog.gd")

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
	var save_path := "user://r57_systems_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Daily check-in 7-day rolling track + duplicate-day guard
	# R94.3B：新手 7 天登入禮領完前村莊簽到暫停（每天只有一個領獎入口）；這裡量簽到本身，先把登入禮設成領完。
	meta.login_gift_days = 7
	_check(meta.forge_cores == 2, "fresh save grants 2 starter forge cores")
	_check(meta.can_claim_daily_checkin("2026-11-30"), "daily checkin available on new date")
	var d1: Dictionary = meta.claim_daily_checkin("2026-11-30")
	_check(bool(d1.ok) and int(d1.day) == 1 and int(d1.cores) == 1, "day 1 checkin grants shards, ticket, and core")
	_check(not meta.can_claim_daily_checkin("2026-11-30"), "cannot double-claim checkin on same date")
	var d1_dup: Dictionary = meta.claim_daily_checkin("2026-11-30")
	_check(not bool(d1_dup.ok), "duplicate same-day checkin rejected")
	for day_i in range(2, 8):
		var res: Dictionary = meta.claim_daily_checkin("2026-12-%02d" % day_i)
		_check(bool(res.ok) and int(res.day) == day_i, "checkin day %d succeeds" % day_i)
	_check(meta.daily_streak == 7 and meta.total_checkins == 7, "7-day streak recorded")

	# 2. World Boss Raid scoring (C -> S), rewards, and GameManager banner
	var wb_s: Dictionary = meta.record_world_boss_clear("wb_astral_sovereign", 80, 4)
	_check(str(wb_s.rank) == "S" and int(wb_s.tickets) == 2 and int(wb_s.cores) == 6, "S-rank world boss grants 2 tickets and 6 cores")
	_check(meta.world_boss_clears == 1 and str(meta.world_boss_best_rank.get("wb_astral_sovereign", "")) == "S", "world boss best rank persisted")
	gm.special_mode = "world_boss"
	gm.world_boss_id = "wb_abyss_wyrm"
	_check(gm.get_special_mode_banner_text().contains("深淵蝕龍"), "GameManager formats world boss banner text")
	gm.special_mode = ""

	# 3. Relic Reforge using forge core + stat application + bounty tracking
	var rng := RandomNumberGenerator.new()
	rng.seed = 57001
	var pull_res: Dictionary = meta.pull_gacha(1, rng)
	_check(bool(pull_res.ok), "gacha pull grants relic for reforging")
	var rid := str(pull_res.results[0].id)
	var cores_before: int = meta.forge_cores
	var rf1: Dictionary = meta.reforge_relic(rid, rng)
	_check(bool(rf1.ok) and bool(rf1.used_core) and meta.forge_cores == cores_before - 1, "reforge consumes 1 forge core and rolls affix")
	_check(meta.relic_affixes.has(rid) and str(meta.relic_affixes[rid].get("label", "")) != "", "reforged affix stored with label")

	# 4. Hero Breakthrough Lv.0 -> Lv.5 + permanent stat scaling
	meta.shards = 3000
	meta.forge_cores = 50
	var dmg_before: float = meta.get_damage_multiplier()
	var hp_before: float = meta.get_max_hp_multiplier()
	for rank_i in range(1, BREAKTHROUGH.MAX_RANK + 1):
		var bt: Dictionary = meta.perform_breakthrough()
		_check(bool(bt.ok) and int(bt.rank) == rank_i, "breakthrough rank %d succeeds" % rank_i)
	_check(meta.breakthrough_rank == 5 and BREAKTHROUGH.current_title(meta.breakthrough_rank) == "裂隙主宰", "reaches max breakthrough title 裂隙主宰")
	_check(not meta.can_breakthrough(), "cannot breakthrough past max rank")
	_check(meta.get_damage_multiplier() > dmg_before + 0.25 and meta.get_max_hp_multiplier() > hp_before + 0.35, "breakthrough boosts damage and max hp multipliers")

	# 5. Persistence round-trip
	var cores_saved: int = meta.forge_cores
	meta.load_progress()
	_check(meta.breakthrough_rank == 5 and meta.daily_streak == 7 and meta.forge_cores == cores_saved and meta.relic_affixes.has(rid), "r57 state survives save/load round-trip")

	# 6. RealmHubBoard 6-tab UI across 320x568, 844x390, 1366x600
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	for tab in ["dungeon", "bonus", "boss", "bounty", "gacha", "growth"]:
		menu.realm_board.set_tab(tab)
		await process_frame
		_check(menu.realm_board.active_tab == tab, "RealmHubBoard switches to tab " + tab)
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "RealmHub 6-tab SidePanel fits horizontally at %s" % str(vp))

	menu.queue_free()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R57_SYSTEMS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
