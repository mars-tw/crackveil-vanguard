extends SceneTree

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
	var save_path := "user://r77_roguelite_ext_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Junk Pet 3-to-1 Fusion + Offline AFK Patrol
	meta.relic_levels["junk_pet_n_001"] = 2
	meta.relic_levels["junk_pet_n_002"] = 1
	_check(meta.count_fusable_junk_pets() == 3, "Counts 3 fusable junk pet copies")
	var fuse_res: Dictionary = meta.fuse_junk_pets()
	_check(bool(fuse_res.ok) and int(fuse_res.tickets) == 1 and meta.pet_fusions_done == 1, "3-to-1 junk pet fusion grants +1 ticket and +1 fusion stack")
	var afk_res: Dictionary = meta.claim_afk_patrol(true)
	_check(bool(afk_res.ok) and int(afk_res.shards) > 0 and bool(afk_res.doubled), "Offline AFK patrol claims doubled rewards")

	# 2. Boss Lucky Slot Wheel + Super-Weapon Evolution
	var rng := RandomNumberGenerator.new()
	rng.seed = 77001
	var spin: Dictionary = meta.spin_boss_wheel(rng, false)
	_check(bool(spin.ok) and int(spin.shards) >= 220 and meta.boss_wheel_keys == 1, "Boss Lucky Wheel consumes 1 key and grants rewards")
	meta.shards = 5000
	meta.forge_cores = 20
	var evo: Dictionary = meta.unlock_evolution("evo_aurora_blade")
	_check(bool(evo.ok) and meta.unlocked_evolutions.has("evo_aurora_blade"), "Super-Weapon Evolution unlocks cleanly")

	# 3. Dual Rift Door God Blessings (Hades)
	var doors: Array[Dictionary] = meta.get_god_door_choices()
	_check(doors.size() == 2, "Dual Rift Doors offer 2 distinct god blessings")
	var chosen: Dictionary = meta.choose_god_door(str(doors[0].id))
	_check(bool(chosen.ok) and meta.active_god_blessing_id == str(doors[0].id), "Choosing God Door activates blessing")

	# 4. Brotato Wave Tactical Shop (Buy + Lock + Reroll)
	var buy_res: Dictionary = meta.buy_wave_shop_item("shop_berserk_band")
	_check(bool(buy_res.ok) and int(buy_res.stack) == 1, "Wave Tactical Shop item purchase stacks cleanly")
	meta.toggle_lock_wave_shop_item("shop_berserk_band")
	var rr: Dictionary = meta.reroll_wave_shop(false, rng)
	_check(bool(rr.ok) and (rr.shelf as Array).has("shop_berserk_band"), "Locked shop item persists across reroll")

	# 5. Slay the Spire 10-Floor Branching Board (v2.0 Decision A3: requires real-run credits)
	meta.spire_board_credits = 0
	var blocked_adv: Dictionary = meta.advance_spire_board("left")
	_check(not bool(blocked_adv.ok) and str(blocked_adv.get("reason", "")) != "", "Spire Board blocks zero-cost clicking without real-run credits")
	meta.grant_spire_board_credit(10)
	for _step in range(10):
		var adv: Dictionary = meta.advance_spire_board("left" if _step < 9 else "boss")
		_check(bool(adv.ok), "Spire Board floor %d advance succeeds with real-run credit" % (_step + 1))
	_check(meta.spire_board_clears == 1 and meta.spire_board_floor == 1, "Clearing Floor 10 boss increments spire_board_clears and resets to Floor 1")

	# 6. Async PvP Ghost Code export & parse round-trip
	var code: String = meta.export_pvp_ghost_code()
	var parsed: Dictionary = meta.parse_pvp_ghost_code(code)
	_check(bool(parsed.ok) and int(parsed.power) > 0, "Async PvP Ghost Share Code exports and parses cleanly (%s)" % code)

	# 7. Persistence round-trip + UI check
	meta.load_progress()
	_check(meta.pet_fusions_done == 1 and meta.unlocked_evolutions.has("evo_aurora_blade") and meta.spire_board_clears == 1, "All R77 progression survives save/load")

	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("village")
	menu.realm_board.village_sub = "rogue"
	menu.realm_board.refresh()
	await process_frame
	_check(menu.realm_board.find_child("AfkPatrolCard", true, false) != null, "AfkPatrolCard renders in Rogue Extensions sub-tab")
	_check(menu.realm_board.find_child("LuckyWheelEvoCard", true, false) != null, "LuckyWheelEvoCard renders in Rogue Extensions sub-tab")
	_check(menu.realm_board.find_child("GodDoorsCard", true, false) != null, "GodDoorsCard renders in Rogue Extensions sub-tab")
	_check(menu.realm_board.find_child("WaveShopCard", true, false) != null, "WaveShopCard renders in Rogue Extensions sub-tab")
	_check(menu.realm_board.find_child("SpireBoardCard", true, false) != null, "SpireBoardCard renders in Rogue Extensions sub-tab")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R77_ROGUELITE_EXTENSIONS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
