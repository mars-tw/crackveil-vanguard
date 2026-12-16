extends SceneTree

const WORLD_BOSS := preload("res://scripts/services/world_boss_catalog.gd")
const SPECIAL_DROP := preload("res://scripts/services/special_drop_catalog.gd")
const SPECIAL_TRIAL := preload("res://scripts/services/special_trial_catalog.gd")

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
	var save_path := "user://r67_drops_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Catalog counts: 5 World Bosses, 4 Special Trials, 12 Exclusive Drops
	_check(WORLD_BOSS.all_bosses().size() == 5, "5 World Bosses registered (including Tier 4 & Tier 5)")
	_check(SPECIAL_TRIAL.all_trials().size() == 4, "4 Special Trial stages registered")
	_check(SPECIAL_DROP.all_drops().size() == 12, "12 Exclusive Boss/Trial/Tower drops registered")

	# 2. World Boss clear grants exclusive Boss Drop & S-rank levels it up by +2
	var dmg_before: float = meta.get_damage_multiplier()
	var wb_res: Dictionary = meta.record_world_boss_clear("wb_eclipse_titan", 95, 5)
	_check(str(wb_res.rank) == "S", "Tier 5 World Boss S-rank evaluated")
	var dropped: Dictionary = wb_res.get("dropped_item", {})
	_check(str(dropped.get("id", "")) == "drop_wb_eclipse_blade" and int(dropped.get("level", 0)) == 2, "Tier 5 World Boss S-rank drops exclusive blade at Lv.2")
	_check(meta.get_damage_multiplier() > dmg_before and meta.get_damage_multiplier() <= 9.5, "Boss drop permanently boosts damage within 9.5x soft-decay asymptote")
	_check(meta._apply_damage_soft_decay(8.0) > meta._apply_damage_soft_decay(5.5) and meta._apply_damage_soft_decay(50.0) <= 9.5, "Damage soft-decay stays monotonic above raw 5.5")

	# 3. Special Trial stage clear grants shards, tickets, cores, and exclusive drop
	var tr_res: Dictionary = meta.record_special_trial_clear("trial_forge", 130)
	_check(bool(tr_res.ok) and bool(tr_res.first_clear), "Special Trial first clear succeeded")
	_check(str(tr_res.dropped_item.id) == "drop_trial_clock_gear" and int(tr_res.dropped_item.level) == 1, "Special Trial drops exclusive relic")

	# 4. Dungeon F3 & Spire F15/F30 drop exclusive milestone items
	var d3: Dictionary = meta.record_dungeon_floor_clear(3, [])
	_check(str(d3.dropped_item.id) == "drop_dungeon_throne", "Dungeon F3 drops exclusive throne badge")
	var s15: Dictionary = meta.record_spire_floor_clear(15)
	_check(str(s15.dropped_item.id) == "drop_spire_15", "Spire F15 drops exclusive star seal")
	var s30: Dictionary = meta.record_spire_floor_clear(30)
	_check(str(s30.dropped_item.id) == "drop_spire_30", "Spire F30 drops exclusive spire crown")

	var sd_sum: Dictionary = meta.get_special_drop_summary()
	_check(int(sd_sum.owned) == 5 and int(sd_sum.total) == 12, "Special drop vault tracks 5/12 owned")

	# 5. GameManager multipliers for Tier 5 World Boss & Special Trial
	var gm := root.get_node("GameManager")
	gm.special_mode = "world_boss"
	gm.world_boss_id = "wb_eclipse_titan"
	_check(float(gm.get_special_mode_enemy_hp_multiplier()) >= 5.0, "Tier 5 World Boss scales to 5.5x HP")
	gm.special_mode = "special_trial"
	gm.special_trial_id = "trial_forge"
	_check(float(gm.get_special_mode_enemy_hp_multiplier()) >= 2.4, "Trial Forge scales to 2.5x HP")
	gm.special_mode = ""

	# 6. Persistence round-trip
	meta.load_progress()
	_check(int(meta.special_drop_levels.get("drop_wb_eclipse_blade", 0)) == 2, "Boss drop level persists")
	_check(int(meta.special_trial_clears.get("trial_forge", 0)) == 1, "Special trial clear count persists")

	# 7. UI smoke across viewports
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	# R93：R91 把祭壇分成「抽卡召喚」（預設）與「突破・圖鑑裝備」兩個子分頁，王武秘寶卡在後者；
	# set_tab("growth") 就是祭壇的突破子分頁。
	menu.realm_board.set_tab("growth")
	await process_frame
	_check(menu.realm_board.altar_sub == "upgrade" and menu.realm_board.find_child("SpecialDropVaultCard", true, false) != null, "SpecialDropVaultCard renders in Altar (upgrade sub-tab)")
	menu.realm_board.set_tab("dungeon")
	await process_frame
	_check(menu.realm_board.find_child("SpecialTrial_trial_dunes", true, false) != null, "Special Trial stages render in Portal")
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= menu.root.size.x + 1.0, "R67 Village Hub fits at %s" % str(vp))

	print("R67_BOSS_DROPS_TRIALS_TEST checks=%d failures=%s" % [checks, str(failures)])
	quit(0 if failures.is_empty() else 1)
