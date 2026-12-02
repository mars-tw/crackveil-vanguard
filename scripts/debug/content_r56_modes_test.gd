extends SceneTree

const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const DUNGEON := preload("res://scripts/services/dungeon_catalog.gd")
const BOUNTY := preload("res://scripts/services/bounty_catalog.gd")
const BONUS := preload("res://scripts/services/bonus_stage_catalog.gd")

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
	var save_path := "user://r56_modes_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Starter tickets + gacha single pull + 10-pull pity + SSR 30-pull pity + relic bonuses
	_check(meta.summon_tickets == 3, "fresh save grants 3 starter summon tickets")
	var rng := RandomNumberGenerator.new()
	rng.seed = 56001
	var p1: Dictionary = meta.pull_gacha(1, rng)
	_check(bool(p1.ok) and p1.results.size() == 1, "single gacha pull succeeds with ticket")
	_check(meta.summon_tickets == 2, "ticket decremented after single pull")
	_check(meta.relic_equipped.size() == 1, "first relic auto-equipped")

	meta.shards = 2000
	var p10: Dictionary = meta.pull_gacha(10, rng)
	_check(bool(p10.ok) and p10.results.size() == 10, "ten-pull succeeds")
	var has_sr_plus := false
	for item in p10.results:
		if str(item.rarity) in ["SR", "SSR"]:
			has_sr_plus = true
	_check(has_sr_plus, "10-pull guarantees at least one SR or SSR")

	# Push to 30 pulls with summon tickets -> must hit ticket SSR pity (shard pulls have no SSR pity)
	meta.summon_tickets = 20
	var p10b: Dictionary = meta.pull_gacha(10, rng)
	var p10c: Dictionary = meta.pull_gacha(10, rng)
	var total_ssr := 0
	for batch in [p1.results, p10.results, p10b.results, p10c.results]:
		for item in batch:
			if str(item.rarity) == "SSR":
				total_ssr += 1
	_check(total_ssr >= 1, "30-pull pity guarantees at least one SSR")
	_check(meta.get_damage_multiplier() >= 1.0, "meta damage multiplier includes relic bonus cleanly")
	_check(meta.get_max_hp_multiplier() >= 1.0, "meta hp multiplier includes relic bonus cleanly")

	# 2. Dungeon 3-floor progression + blessings + persistence
	var bl := DUNGEON.pick_blessings([], rng, 3)
	_check(bl.size() == 3, "dungeon offers 3 distinct blessings")
	var d1: Dictionary = meta.record_dungeon_floor_clear(1, [str(bl[0].id)])
	_check(meta.dungeon_best_floor == 1 and int(d1.shards) >= 45 and int(d1.tickets) >= 1, "dungeon floor 1 rewards shards and ticket")
	var d3: Dictionary = meta.record_dungeon_floor_clear(3, ["blessing_ticket"])
	_check(meta.dungeon_best_floor == 3 and meta.dungeon_clears == 1 and int(d3.tickets) == 3, "dungeon floor 3 + ticket blessing awards 3 tickets")

	# 3. Bonus stage 60s calculation & clear
	var b_res: Dictionary = meta.record_bonus_stage_clear(100)
	_check(meta.bonus_clears == 1 and int(b_res.shards) >= 130 and int(b_res.tickets) == 1, "bonus stage awards kill-scaled shards and ticket")

	# 4. Bounties progress, claim, and refresh
	meta.record_bounty_event("kills", 120)
	var rows: Array = meta.get_bounty_rows()
	var slay_row := {}
	for r in rows:
		if str(r.id) == "bounty_slay_120":
			slay_row = r
	_check(bool(slay_row.get("claimable", false)), "bounty becomes claimable at target")
	var c_res: Dictionary = meta.claim_bounty("bounty_slay_120")
	_check(bool(c_res.ok) and int(c_res.shards) == 50 and int(c_res.tickets) == 1, "claiming bounty grants shards and ticket")
	var cycle_before: int = meta.bounty_cycle
	_check(meta.refresh_bounties() and meta.bounty_cycle == cycle_before + 1, "refreshing bounties increments cycle and resets tasks")

	# 5. Persistence round-trip + GameManager banner text
	var tickets_before: int = meta.summon_tickets
	var best_before: int = meta.dungeon_best_floor
	meta.load_progress()
	_check(meta.summon_tickets == tickets_before and meta.dungeon_best_floor == best_before, "r56 state survives save/load round-trip")
	gm.special_mode = "dungeon"
	gm.dungeon_floor = 2
	_check(gm.get_special_mode_banner_text().contains("地宮 2/3 層"), "GameManager formats dungeon banner text")
	gm.special_mode = "bonus"
	_check(gm.get_special_mode_banner_text().contains("星輝金庫"), "GameManager formats bonus stage banner text")
	gm.special_mode = ""

	# 6. MainMenu + RealmHubBoard UI across 320x568, 844x390, 1366x600
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	_check(menu.get("realm_button") != null, "MainMenu exposes RealmHubButton")
	menu._show_panel("realm")
	await process_frame
	_check(menu.side_panel.visible and menu.realm_board != null, "RealmHubBoard opens inside SidePanel")
	for tab in ["dungeon", "bonus", "bounty", "gacha"]:
		menu.realm_board.set_tab(tab)
		await process_frame
		_check(menu.realm_board.active_tab == tab, "RealmHubBoard switches to tab " + tab)
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "RealmHub SidePanel fits horizontally at %s" % str(vp))

	menu.queue_free()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R56_MODES_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
