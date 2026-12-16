extends SceneTree

const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const TRASH := preload("res://scripts/services/gacha_trash_catalog.gd")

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
	var save_path := "user://r62_pool_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Verify 120-card expanded pool (36 core + 84 trash) and unique IDs
	var all_items := GACHA.all_pool_items()
	_check(all_items.size() == 120, "expanded pool contains 120 total items")
	_check(TRASH.all_items().size() == 84, "84 filler trash items added (60 N + 24 R)")
	var ids := {}
	for it in all_items:
		ids[str(it.id)] = true
	_check(ids.size() == 120, "all 120 pool item IDs are unique")

	# 2. Do 100 pulls -> verify player gets plenty of trash AND cannot complete all 120 items in 100 pulls
	meta.claim_newbie_100_pack()
	var rng := RandomNumberGenerator.new()
	rng.seed = 62001
	var trash_pulled := 0
	for _i in range(10):
		var batch: Dictionary = meta.pull_gacha(10, rng, "all")
		for it in batch.results:
			if str(it.category) == "trash":
				trash_pulled += 1
	var summary: Dictionary = meta.get_collection_summary()
	_check(trash_pulled >= 35, "100 pulls yield plenty of filler trash items (got %d)" % trash_pulled)
	_check(int(summary.owned) < 100 and int(summary.total) == 120, "100 pulls cannot complete full 120-card collection (owned=%d/120)" % int(summary.owned))
	for rid in meta.relic_equipped:
		_check(GACHA.category_of(str(rid)) != "trash", "trash items never clog core relic_equipped slots")

	# 3. Persistence round-trip + endgame balance scaling & raster icons
	var owned_before := int(summary.owned)
	meta.load_progress()
	_check(int(meta.get_collection_summary().owned) == owned_before, "r62 trash collection survives save/load")

	var gm := root.get_node("GameManager")
	gm.special_mode = ""
	_check(absf(float(gm.get_special_mode_enemy_hp_multiplier()) - 1.0) < 0.001, "campaign enemy HP stays 1.0x")
	gm.special_mode = "bonus"
	_check(float(gm.get_special_mode_enemy_hp_multiplier()) < 1.0, "bonus stage enemies are softer for loot frenzy")
	gm.special_mode = "spire"
	gm.spire_floor = 1
	var s1: float = float(gm.get_special_mode_enemy_hp_multiplier())
	gm.spire_floor = 30
	var s30: float = float(gm.get_special_mode_enemy_hp_multiplier())
	_check(s30 > s1 * 4.0, "spire 30F enemy HP scales up to match endgame power")
	gm.special_mode = "world_boss"
	gm.world_boss_id = "wb_astral_sovereign"
	_check(float(gm.get_special_mode_enemy_hp_multiplier()) >= 4.0, "tier-3 world boss scales to 4.2x HP")
	gm.special_mode = ""
	_check(meta.get_damage_multiplier() <= 9.5 and meta.get_move_speed_multiplier() <= 1.65, "player multipliers respect endgame soft-caps")
	_check(meta._apply_damage_soft_decay(7.0) > meta._apply_damage_soft_decay(5.5) and meta._apply_damage_soft_decay(100.0) <= 9.5, "soft-decay damage curve stays monotonic above raw 5.5 within 9.5x asymptote")
	for rp in ["icon_dungeon.webp", "icon_boss.webp", "icon_gacha.webp", "icon_tower.webp", "icon_ad100x.webp"]:
		var tex := load("res://assets/art/r58/" + rp) as Texture2D
		_check(tex != null and tex.get_width() == 128, "raster icon loads: " + rp)

	# 4. UI trash collection tab across 320x568, 844x390, 1366x600
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("gacha")
	menu.realm_board.gacha_pool_filter = "trash"
	menu.realm_board.refresh()
	await process_frame
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "RealmHub R62 Trash tab fits horizontally at %s" % str(vp))

	menu.queue_free()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R62_POOL_EXPANSION_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
