extends SceneTree

## R94（C 線轉來）：按「繼續上次戰鬥」時，局內金幣和錢包要一致。
## 舊寫法只做 gold = snap.gold，沒同步 wallet_gold：撤退後在主選單花了錢，再按繼續，
## 局內金幣變回存檔裡的舊數字，下一次撿金幣（wallet_gold = gold）就把花掉的錢加回錢包。
## 這支：1. 沒花錢就繼續：局內金幣＝錢包＝離開時的金幣；
##       2. 撤退後先花錢再繼續：局內金幣＝錢包＝花完剩下的，撿金幣後也不會把錢變回來；
##       3. 存戰鬥進度時錢包一起存檔。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(300.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	TUNING.set_device_hints_override_for_tests({"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true})
	meta.debug_use_save_path("user://r94_resume_wallet_meta_%d.cfg" % Time.get_ticks_usec(), true)
	meta.seal_lesson_seen = true
	gm.campaign_save_path = "user://r94_resume_wallet_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.wallet_gold = 300
	gm._save_campaign()
	await _resume_case(false)
	await _resume_case(true)
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	_finish()


func _open(resume: Dictionary) -> Dictionary:
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 94401
	gm.system_pause_owners.clear()
	paused = false
	if not resume.is_empty():
		gm.set("_pending_resume_snapshot", resume.duplicate(true))
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	gm.auto_upgrade_enabled = true
	arena.get_node("EnemySpawner").set_process(false)
	return {"view": view, "arena": arena}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


func _saved_wallet() -> int:
	var config := ConfigFile.new()
	if config.load(gm.campaign_save_path) != OK:
		return -1
	return int(config.get_value("campaign", "wallet_gold", -1))


func _resume_case(spend_first: bool) -> void:
	var label := "spend then resume" if spend_first else "plain resume"
	# 一局：撿到 120 金幣後離開（存戰鬥進度）。
	var ctx := await _open({})
	var start_gold: int = int(gm.gold)
	check(start_gold == int(gm.wallet_gold), "%s: a run starts with the wallet's gold" % label)
	gm.add_gold(120)
	gm.save_active_run_snapshot()
	var left_with: int = int(gm.gold)
	check(int(meta.saved_run_snapshot.get("gold", -1)) == left_with, "%s: the battle save holds the gold" % label)
	check(_saved_wallet() == left_with, "%s: the wallet is saved together with the battle save (%d vs %d)" % [label, _saved_wallet(), left_with])
	await _close(ctx)
	# 主選單：先花錢（金幣強化等都走 spend_gold）。
	var spent := 0
	if spend_first:
		spent = 250
		check(gm.spend_gold(spent), "%s: the menu can spend %d gold" % [label, spent])
	var expected: int = left_with - spent
	check(int(gm.wallet_gold) == expected, "%s: the wallet has %d after the menu" % [label, expected])
	# 繼續上次戰鬥
	var snap: Dictionary = meta.saved_run_snapshot.duplicate(true)
	check(not snap.is_empty(), "%s: there is a battle to continue" % label)
	ctx = await _open(snap)
	check(int(gm.gold) == int(gm.wallet_gold), "%s: after continuing, run gold %d equals the wallet %d" % [label, int(gm.gold), int(gm.wallet_gold)])
	check(int(gm.gold) == expected, "%s: the run continues with %d gold (got %d; the save said %d)" % [label, expected, int(gm.gold), int(snap.get("gold", -1))])
	gm.add_gold(10)
	await _frames(2)
	check(int(gm.gold) == expected + 10 and int(gm.wallet_gold) == expected + 10, "%s: picking up gold later does not bring spent gold back (gold %d, wallet %d, expected %d)" % [label, int(gm.gold), int(gm.wallet_gold), expected + 10])
	gm._save_campaign()
	check(_saved_wallet() == expected + 10, "%s: the saved wallet matches (%d)" % [label, _saved_wallet()])
	await _close(ctx)
	meta.clear_run_snapshot()


func _finish() -> void:
	if failures.is_empty():
		print("R94_RESUME_WALLET_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_RESUME_WALLET_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
