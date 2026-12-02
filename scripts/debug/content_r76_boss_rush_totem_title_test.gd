extends SceneTree

const BOSS_RUSH := preload("res://scripts/services/boss_rush_catalog.gd")
const ELEMENTAL_TOTEM := preload("res://scripts/services/elemental_totem_catalog.gd")
const TITLE_CATALOG := preload("res://scripts/services/title_catalog.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_check(BOSS_RUSH.all_tiers().size() == 3, "3 Boss Rush Gauntlet tiers configured")
	_check(ELEMENTAL_TOTEM.all_totems().size() == 4, "4 Elemental Resonance Totems configured")
	_check(TITLE_CATALOG.all_titles().size() == 6, "6 Vanguard Titles configured")

	var meta := root.get_node("MetaProgress")
	var save_path := "user://r76_boss_rush_totem_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Boss Rush clear grants first-clear bonus + unlocks exclusive title
	var br1: Dictionary = meta.record_boss_rush_clear("rush_tier1", 50)
	_check(bool(br1.ok) and bool(br1.first_clear) and str(br1.unlocked_title) == "title_boss_slayer", "Boss Rush tier 1 first clear unlocks title_boss_slayer")
	_check(meta.unlocked_titles.has("title_boss_slayer"), "title_boss_slayer added to unlocked_titles")

	# 2. Equip title and verify stat bonus increases
	var dmg_before: float = float(meta.get_relic_bonuses().damage)
	_check(meta.equip_title("title_boss_slayer"), "Equipping unlocked title succeeds")
	var dmg_after: float = float(meta.get_relic_bonuses().damage)
	_check(dmg_after > dmg_before + 0.05, "Equipped title increases total damage bonus")
	_check(not meta.equip_title("title_endless_sovereign"), "Cannot equip locked title")

	# 3. Upgrade all 4 Elemental Totems to Lv.3 -> triggers Four-Element Synergy Lv.1 (+10% all)
	meta.shards = 20000
	meta.forge_cores = 50
	for tdef in ELEMENTAL_TOTEM.all_totems():
		var tid := str(tdef.id)
		for _lv in range(3):
			var up: Dictionary = meta.upgrade_elemental_totem(tid)
			_check(bool(up.ok), "Upgrading %s succeeds" % tid)
	_check(ELEMENTAL_TOTEM.synergy_tier(meta.elemental_totem_levels) == 1, "All 4 totems at Lv.3 triggers Synergy Tier 1")
	var dmg_totem: float = float(meta.get_relic_bonuses().damage)
	_check(dmg_totem > dmg_after + 0.20, "Elemental totems + synergy visibly boost damage")

	# 4. Persistence round-trip
	meta.load_progress()
	_check(int(meta.boss_rush_clears.get("rush_tier1", 0)) == 1, "Boss Rush clear survives save/load")
	_check(meta.equipped_title_id == "title_boss_slayer", "Equipped title survives save/load")
	_check(int(meta.elemental_totem_levels.get("totem_light", 0)) == 3, "Elemental totem level survives save/load")

	# 5. UI check: BossRushSection in Dungeon tab & Totems/Titles in Village Totem sub-tab
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("dungeon")
	await process_frame
	_check(menu.realm_board.find_child("BossRushSection", true, false) != null, "BossRushSection renders in Dungeon tab")
	menu.realm_board.set_tab("village")
	menu.realm_board.village_sub = "totem"
	menu.realm_board.refresh()
	await process_frame
	_check(menu.realm_board.find_child("ElementalTotemsCard", true, false) != null, "ElementalTotemsCard renders in Village totem sub-tab")
	_check(menu.realm_board.find_child("VanguardTitlesCard", true, false) != null, "VanguardTitlesCard renders in Village totem sub-tab")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R76_BOSS_RUSH_TOTEM_TITLE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
