extends SceneTree

const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const ELEMENTAL_STAGE := preload("res://scripts/services/elemental_stage_catalog.gd")
const ELEMENTAL_SSS := preload("res://scripts/services/elemental_sss_catalog.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Verify 4 Elemental Stages & 6 SSS Cards (3 Dark + 3 Light) + total 338 codex
	var stages := ELEMENTAL_STAGE.all_stages()
	_check(stages.size() == 4, "4 Elemental Stages configured (Light/Dark/Fire/Frost)")
	var dark_sss := ELEMENTAL_SSS.all_dark_sss()
	var light_sss := ELEMENTAL_SSS.all_light_sss()
	_check(dark_sss.size() == 3, "3 Dark-element SSS cards configured")
	_check(light_sss.size() == 3, "3 Light-element SSS cards configured")
	_check(GACHA.all_338_codex_items().size() == 338, "Total codex expanded to 338 cards, got %d" % GACHA.all_338_codex_items().size())

	# 2. Verify every SSS card is >= 25% stronger than legacy SSR baseline and has an extra combat skill
	# Legacy SSR maxes: follower damage=0.22, gear core damage=0.24, gear guard max_hp=0.30, skill damage=0.18
	for it in ELEMENTAL_SSS.all_sss():
		_check(str(it.rarity) == "SSS", "SSS rarity set on %s" % str(it.id))
		_check(str(it.get("extra_skill_id", "")) != "" and float(it.get("extra_skill_dmg", 0.0)) >= 120.0, "SSS card %s carries real extra combat skill" % str(it.id))
		var cat := str(it.category)
		if cat == "follower":
			_check(float(it.get("damage", 0.0)) >= 0.22 * 1.25 - 0.001, "SSS follower %s damage >= 1.25x legacy SSR" % str(it.id))
		elif cat == "skill":
			_check(float(it.get("damage", 0.0)) >= 0.18 * 1.25 - 0.001, "SSS skill %s damage >= 1.25x legacy SSR" % str(it.id))
		elif str(it.get("slot", "")) == "core":
			_check(float(it.get("damage", 0.0)) >= 0.24 * 1.25 - 0.001, "SSS core gear %s damage >= 1.25x legacy SSR" % str(it.id))
		elif str(it.get("slot", "")) == "guard":
			_check(float(it.get("max_hp", 0.0)) >= 0.30 * 1.25 - 0.001, "SSS guard gear %s max_hp >= 1.25x legacy SSR" % str(it.id))

	# 3. Verify Abyss special pool drops Dark SSS & Celestial special pool drops Light SSS (ticket-only)
	var meta := root.get_node("MetaProgress")
	var save_path := "user://r74_elem_sss_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	meta.summon_tickets = 300
	var rng := RandomNumberGenerator.new()
	rng.seed = 74001
	var dark_hits := 0
	for _i in range(15):
		var res: Dictionary = meta.pull_gacha(10, rng, "abyss")
		_check(bool(res.ok), "Abyss ticket 10-pull succeeds")
		for r in res.results:
			if str(r.rarity) == "SSS":
				dark_hits += 1
				_check(str(r.id).begins_with("sss_dark_"), "Abyss SSS drop is Dark element (%s)" % str(r.id))
	var light_hits := 0
	for _i in range(15):
		var res: Dictionary = meta.pull_gacha(10, rng, "celestial")
		_check(bool(res.ok), "Celestial ticket 10-pull succeeds")
		for r in res.results:
			if str(r.rarity) == "SSS":
				light_hits += 1
				_check(str(r.id).begins_with("sss_light_"), "Celestial SSS drop is Light element (%s)" % str(r.id))
	_check(dark_hits >= 1, "150 Abyss ticket pulls yield Dark SSS (got %d)" % dark_hits)
	_check(light_hits >= 1, "150 Celestial ticket pulls yield Light SSS (got %d)" % light_hits)

	# 4. Verify equipping an SSS card exposes its real extra combat skill
	meta.relic_levels["sss_dark_emperor"] = 1
	meta.gacha_followers_equipped.clear()
	meta.gacha_followers_equipped.append("sss_dark_emperor")
	var equipped_skills: Array[Dictionary] = meta.get_equipped_sss_extra_skills()
	_check(equipped_skills.size() >= 1 and str(equipped_skills[0].id) == "dark_eclipse_nova", "Equipped SSS card exposes real extra combat skill to Arena")

	# 5. Verify Elemental Stage clear rewards & persistence
	var clr: Dictionary = meta.record_elemental_stage_clear("elem_light", 60)
	_check(bool(clr.ok) and bool(clr.first_clear) and int(clr.tickets) == 5 and int(clr.cores) == 4, "Elemental stage first clear grants bonus tickets & cores")
	meta.load_progress()
	_check(int(meta.elemental_clears.get("elem_light", 0)) == 1, "Elemental stage clear count survives save/load")

	# 6. Verify Elemental Stages UI renders in RealmHubBoard
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("dungeon")
	await process_frame
	_check(menu.realm_board.find_child("ElementalStagesSection", true, false) != null, "ElementalStagesSection renders in Adventure tab")
	_check(menu.realm_board.find_child("ElemStageBtn_elem_dark", true, false) != null, "ElemStageBtn_elem_dark renders in Adventure tab")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R74_ELEMENTAL_SSS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
