extends SceneTree

const SPIRE := preload("res://scripts/services/spire_tower_catalog.gd")
const RELIC_SETS := preload("res://scripts/services/relic_set_catalog.gd")
const SKINS := preload("res://scripts/services/skin_catalog.gd")
const SEASON := preload("res://scripts/services/season_trial_catalog.gd")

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
	var save_path := "user://r58_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. R58 Art Assets exist and load cleanly
	for p in [
		"res://assets/art/r58/banner_dungeon.webp",
		"res://assets/art/r58/banner_world_boss.webp",
		"res://assets/art/r58/banner_gacha.webp",
		"res://assets/art/r58/banner_tower.webp",
		"res://assets/art/r58/emblem_tower.svg",
		"res://assets/art/r58/emblem_boss.svg",
		"res://assets/art/r58/emblem_gacha.svg",
		"res://assets/art/r58/emblem_season.svg",
	]:
		var tex := load(p) as Texture2D
		_check(tex != null and tex.get_width() > 0, "R58 art asset loads: " + p)

	# 2. Spire Tower 1F -> 30F milestone rewards + GameManager banner
	var f5: Dictionary = meta.record_spire_floor_clear(5)
	_check(meta.spire_best_floor == 5 and int(f5.tickets) == 1 and int(f5.cores) == 2, "spire milestone 5F awards ticket and 2 cores")
	var f30: Dictionary = meta.record_spire_floor_clear(30)
	_check(meta.spire_best_floor == 30 and int(f30.shards) >= 300, "spire 30F awards high shards")
	gm.special_mode = "spire"
	gm.spire_floor = 10
	_check(gm.get_special_mode_banner_text().contains("高塔 10/30 層"), "GameManager formats spire banner text")
	gm.special_mode = ""

	# 3. Relic Set Resonance (2-piece and 3-piece)
	meta.relic_levels = {"moon_crown": 1, "bloom_lantern": 1, "focus_lens": 1}
	meta.relic_equipped.assign(["moon_crown", "bloom_lantern"])
	var s2: Array = meta.get_active_relic_sets()
	_check(s2.size() == 1 and int(s2[0].count) == 2 and str(s2[0].name) == "星輝套裝", "2-piece 星輝套裝 activates")
	meta.relic_equipped.assign(["moon_crown", "bloom_lantern", "focus_lens"])
	var s3: Array = meta.get_active_relic_sets()
	_check(s3.size() == 1 and int(s3[0].count) == 3, "3-piece 星輝套裝 activates")
	var dmg_mult: float = meta.get_damage_multiplier()
	_check(dmg_mult > 1.30, "3-piece set bonus adds into get_damage_multiplier")

	# 4. Vanguard Skins unlock & equip
	meta.shards = 1000
	var sk_res: Dictionary = meta.unlock_or_equip_skin("skin_aurora")
	_check(bool(sk_res.ok) and meta.skin_equipped == "skin_aurora" and meta.skins_owned.has("skin_aurora"), "skin_aurora unlocks and equips")

	# 5. Free Season Trial Track
	meta.add_season_xp(1000)
	var st5: Dictionary = meta.claim_season_tier(5)
	_check(bool(st5.ok) and int(st5.tickets) == 3 and int(st5.cores) == 5, "season tier 5 grants jackpot rewards")
	var st5_dup: Dictionary = meta.claim_season_tier(5)
	_check(not bool(st5_dup.ok), "season tier cannot be double-claimed")

	# 6. Persistence round-trip
	meta.load_progress()
	_check(meta.spire_best_floor == 30 and meta.skin_equipped == "skin_aurora" and meta.season_claimed_tiers.has(5), "r58 state survives save/load")

	# 7. UI all 7 tabs with banners across 3 viewports
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	for tab in ["dungeon", "tower", "boss", "bonus", "bounty", "gacha", "growth"]:
		menu.realm_board.set_tab(tab)
		await process_frame
		_check(menu.realm_board.active_tab == tab, "RealmHubBoard switches to tab " + tab)
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "RealmHub R58 SidePanel fits horizontally at %s" % str(vp))

	menu.queue_free()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R58_ASSETS_SYSTEMS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
