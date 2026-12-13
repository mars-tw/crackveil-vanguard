extends SceneTree

const LEADERBOARD := preload("res://scripts/services/leaderboard_catalog.gd")
const PVP_ARENA := preload("res://scripts/services/pvp_arena_catalog.gd")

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
	var save_path := "user://r63_pvp_lb_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Leaderboard tracking across runs + rank rewards
	# R94.3B：對手總擊殺改成實際打得到的量級（前 10 名約要 6,000），2,100 已經進不了前 10；改用 7,100。
	meta.record_leaderboard_run(600)
	meta.record_leaderboard_run(6500)
	_check(meta.total_lifetime_kills == 7100 and meta.best_run_kills == 6500, "leaderboard tracks total and best run kills")
	var b_total: Dictionary = meta.get_leaderboard_data("total")
	_check(int(b_total.player_rank) <= 10, "7100 total kills ranks inside top 10 (rank=%d)" % int(b_total.player_rank))
	var r10: Dictionary = meta.claim_leaderboard_reward("rank_top10")
	_check(bool(r10.ok) and int(r10.tickets) == 10 and int(r10.shards) == 400, "rank_top10 reward grants 400 shards and 10 tickets")
	var r10_dup: Dictionary = meta.claim_leaderboard_reward("rank_top10")
	_check(not bool(r10_dup.ok), "leaderboard rank reward cannot be double-claimed")

	# 2. PvP instant duel + live arena PvP settlement + GameManager banner
	var pwr: int = meta.get_squad_combat_power()
	_check(pwr >= 500, "squad combat power computes cleanly (%d)" % pwr)
	var rng := RandomNumberGenerator.new()
	rng.seed = 63001
	var duel: Dictionary = meta.run_pvp_instant_duel("pvp_low", rng)
	_check(duel.has("won") and int(duel.shards) > 0, "instant PvP duel resolves and awards shards")
	var live_res: Dictionary = meta.record_pvp_arena_run("pvp_even", 95)
	_check(bool(live_res.won) and int(live_res.rating_delta) > 0, "live 60s PvP win boosts rating and grants double rewards")
	gm.special_mode = "pvp"
	_check(gm.get_special_mode_banner_text().contains("PvP 對決"), "GameManager formats PvP banner text")
	gm.special_mode = ""

	# 3. Persistence round-trip
	var saved_kills: int = meta.total_lifetime_kills
	var saved_rating: int = meta.pvp_rating
	meta.load_progress()
	_check(meta.total_lifetime_kills == saved_kills and meta.pvp_rating == saved_rating and meta.leaderboard_rewards_claimed.has("rank_top10"), "r63 leaderboard and PvP state survive save/load")

	# 4. UI PvP + Leaderboard tab across 320x568, 844x390, 1366x600
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("pvp")
	await process_frame
	_check(menu.realm_board.active_tab == "pvp", "RealmHubBoard switches to pvp/leaderboard tab")
	for vp in [Vector2i(320, 568), Vector2i(844, 390), Vector2i(1366, 600)]:
		root.size = vp
		menu._apply_responsive_layout()
		await process_frame
		var layout_w: float = menu.root.size.x
		var sp: Control = menu.side_panel
		_check(sp.position.x >= -1.0 and sp.position.x + sp.size.x <= layout_w + 1.0 and sp.size.x >= 200.0, "RealmHub R63 PvP/Leaderboard fits horizontally at %s" % str(vp))

	menu.queue_free()
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R63_PVP_LEADERBOARD_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
