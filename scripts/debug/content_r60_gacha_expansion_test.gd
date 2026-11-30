extends SceneTree

const GACHA := preload("res://scripts/services/gacha_catalog.gd")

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
	var save_path := "user://r60_gacha_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Verify all 4 categories exist in expanded 36-card gacha pool
	_check(GACHA.all_relics().size() == 36, "expanded gacha pool has 36 items across 4 categories")
	_check(GACHA.by_category("follower").size() == 8, "8 awakened gacha followers in pool")
	_check(GACHA.by_category("skill").size() == 6, "6 gacha skills in pool")
	_check(GACHA.by_category("gear").size() == 6, "6 permanent gacha gear items in pool")

	# 2. Dedicated pulls for follower, skill, and gear + auto-equip into separate slots
	meta.summon_tickets = 100
	var rng := RandomNumberGenerator.new()
	rng.seed = 60001
	var pf: Dictionary = meta.pull_gacha(10, rng, "follower")
	_check(bool(pf.ok) and meta.gacha_followers_equipped.size() >= 1, "follower pool pull auto-equips awakened followers")
	var all_followers := true
	for it in pf.results:
		if str(it.category) != "follower":
			all_followers = false
	_check(all_followers, "follower pool filter returns only followers")

	var ps: Dictionary = meta.pull_gacha(10, rng, "skill")
	_check(bool(ps.ok) and meta.gacha_skills_equipped.size() >= 1, "skill pool pull auto-equips gacha skills")
	var pg: Dictionary = meta.pull_gacha(10, rng, "gear")
	_check(bool(pg.ok) and meta.gacha_gear_equipped.size() >= 1, "gear pool pull auto-equips permanent gear")

	# 3. Verify gacha follower + skill + gear stats stack cleanly into MetaProgress multipliers
	_check(meta.get_equipped_gacha_hero_ids().size() >= 1, "equipped gacha followers resolve to real hero IDs")
	_check(meta.get_equipped_gacha_skill_ids().size() >= 1, "equipped gacha skills resolve to real skill IDs")
	_check(meta.get_damage_multiplier() > 1.15, "gacha follower/skill/gear loadout significantly boosts damage multiplier")

	# 4. Persistence round-trip
	var f_cnt: int = meta.gacha_followers_equipped.size()
	var s_cnt: int = meta.gacha_skills_equipped.size()
	var g_cnt: int = meta.gacha_gear_equipped.size()
	meta.load_progress()
	_check(meta.gacha_followers_equipped.size() == f_cnt and meta.gacha_skills_equipped.size() == s_cnt and meta.gacha_gear_equipped.size() == g_cnt, "r60 equipped follower/skill/gear slots survive save/load")

	# 5. UI 4-pool switcher across 320x568, 844x390, 1366x600
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("gacha")
	await process_frame
	for pf_id in ["all", "follower", "skill", "gear"]:
		menu.realm_board.gacha_pool_filter = pf_id
		menu.realm_board.refresh()
		await process_frame
		_check(menu.realm_board.gacha_pool_filter == pf_id, "Gacha pool switches to " + pf_id)
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "RealmHub R60 Gacha fits horizontally at %s" % str(vp))

	menu.queue_free()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R60_GACHA_EXPANSION_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
