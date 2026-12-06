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
	var gm := root.get_node("GameManager")
	var save_path := "user://r78_controls_ad_funnels_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Verify VirtualJoystick follow-drag center behavior
	var vj_script: GDScript = load("res://scripts/ui/virtual_joystick.gd")
	var vj: Control = vj_script.new()
	vj.size = Vector2(260, 260)
	root.add_child(vj)
	await process_frame
	_check(bool(vj.follow_drag_enabled), "VirtualJoystick follow_drag_enabled defaults to true")
	vj.center_active = true
	vj.dynamic_center = Vector2(100, 130)
	vj._update_direction(Vector2(240, 130))
	_check(vj.dynamic_center.x > 100.0, "Dragging past stick_radius pulls dynamic_center smoothly toward finger")
	vj.queue_free()

	# 2. Verify Hero try_dash_dodge() & revive_in_place()
	var hero_script: GDScript = load("res://scripts/heroes/hero.gd")
	var hero: CharacterBody2D = hero_script.new()
	hero.is_alive = true
	hero.max_hp = 100.0
	hero.current_hp = 20.0
	root.add_child(hero)
	await process_frame
	_check(hero.try_dash_dodge(), "Hero try_dash_dodge() activates cleanly")
	_check(hero.get_dash_cooldown_remaining() >= 2.9 and hero.invulnerability_timer > 0.2, "Dash sets 3s cooldown and brief invulnerability")
	_check(not hero.try_dash_dodge(), "Dash cannot be spammed during cooldown")
	hero.revive_in_place()
	_check(hero.current_hp == 100.0 and hero.invulnerability_timer >= 2.9, "revive_in_place restores full HP + 3s invulnerability")

	# 3. Verify GameManager revive_leader_in_place once-per-run guard
	# R93：復活改成一定要找得到隊長（小隊的 leader 或 "players" 群組）；找不到就不復活、不扣廣告次數。
	# 以前沒有隊長也回傳成功，就是稽核員看到的「HP 0/0 卡死」。這裡讓測試英雄當隊長。
	gm.run_revive_used = false
	var previous_squad: Node = gm.squad_manager
	gm.squad_manager = null
	_check(not gm.revive_leader_in_place() and not gm.run_revive_used, "Revive without a captain is refused and does not use the run's revive")
	hero.add_to_group("players")
	_check(gm.revive_leader_in_place(), "First revive_leader_in_place succeeds")
	_check(not gm.revive_leader_in_place(), "Second revive_leader_in_place blocked (1 per run)")
	gm.squad_manager = previous_squad
	gm.player = null
	hero.queue_free()

	# 4. Verify HUD DashButton exists
	var hud_scene: PackedScene = load("res://scenes/ui/HUD.tscn")
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	_check(hud.find_child("DashButton", true, false) != null, "HUD DashButton exists")
	hud.queue_free()

	# 5. Verify Gacha shortfall Ad CTA & Boss Wheel 0-key free spin CTA in RealmHubBoard
	meta.summon_tickets = 0
	meta.shards = 0
	meta.boss_wheel_keys = 0
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("gacha")
	await process_frame
	_check(menu.realm_board.find_child("GachaShortfallAdBtn", true, false) != null, "GachaShortfallAdBtn appears when player cannot afford pull")
	menu.realm_board.set_tab("village")
	menu.realm_board.village_sub = "rogue"
	menu.realm_board.refresh()
	await process_frame
	var spin_btn := menu.realm_board.find_child("SpinBossWheelBtn", true, false) as Button
	_check(spin_btn != null and not spin_btn.disabled, "SpinBossWheelBtn stays enabled as free ad extra spin when keys == 0")
	menu.queue_free()

	# 6. Verify LevelUpScreen AdTakeAllSkillsBtn & ResultScreen AdPromoResultBtn
	var lu_script: GDScript = load("res://scripts/ui/level_up_screen.gd")
	var lu: CanvasLayer = lu_script.new()
	root.add_child(lu)
	await process_frame
	_check(lu.find_child("AdTakeAllSkillsBtn", true, false) != null, "LevelUpScreen has AdTakeAllSkillsBtn")
	lu.queue_free()

	var go_script: GDScript = load("res://scripts/ui/game_over_screen.gd")
	var go: CanvasLayer = go_script.new()
	root.add_child(go)
	await process_frame
	_check(go.find_child("AdPromoResultBtn", true, false) != null, "GameOverScreen has AdPromoResultBtn (Revive / 2x Loot)")
	go.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R78_CONTROLS_AD_FUNNELS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
