extends Node2D

const FIRST_RUN_GUIDE_SCRIPT := preload("res://scripts/ui/first_run_guide.gd")
const RUN_THEME := preload("res://scripts/arena/run_theme.gd")
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const ART_RESOURCES := preload("res://scripts/services/art_resources.gd")
const LOOT_DIRECTOR := preload("res://scripts/services/loot_director.gd")
const STAGE_CATALOG := preload("res://scripts/services/stage_catalog.gd")
const PRESENTATION := preload("res://scripts/vfx/combat_presentation.gd")
const LOOP_WORLD := preload("res://scripts/services/loop_world_topology.gd")
const SUMMON_DIRECTOR := preload("res://scripts/services/coin_summon_director.gd")
const SUMMON_SCREEN := preload("res://scripts/ui/summon_shop_screen.gd")
const TACTICAL_DIRECTOR := preload("res://scripts/services/tactical_director.gd")
const SSS_VFX := preload("res://scripts/vfx/sss_elemental_vfx.gd")
const FIRST_RUN_FLAGS := preload("res://scripts/services/first_run_flags.gd")

@export var run_seed: int = 0

@onready var squad_manager: Node = $SquadManager
@onready var level_up_screen: CanvasLayer = $LevelUpScreen
@onready var game_over_screen: CanvasLayer = $GameOverScreen
@onready var rift_shop_screen: CanvasLayer = $RiftShopScreen
@onready var stage_victory_screen: CanvasLayer = $StageVictoryScreen
@onready var contract_screen: CanvasLayer = $ContractScreen

const MAX_PHASE_TWO_HAZARDS := 16

var first_run_guide: CanvasLayer = null
var mobile_color_grade: CanvasModulate = null
var leader_light: Sprite2D = null
var theme_grade: Color = Color.WHITE
var device_grade: Color = Color.WHITE
var _sss_skill_timers: Dictionary = {}
var active_phase_two_hazards: Array[Dictionary] = []


func _ready() -> void:
	_apply_run_seed()
	_apply_mobile_color_grade()
	_apply_background_theme()
	var stage := STAGE_CATALOG.get_stage(GameManager.selected_stage_id)
	var spawner := get_node_or_null("EnemySpawner")
	if spawner != null:
		spawner.boss_time = 120.0 if GameManager.run_mode == "endless" else float(stage.get("boss_time", 180.0))
	if not get_viewport().size_changed.is_connected(_apply_mobile_color_grade):
		get_viewport().size_changed.connect(_apply_mobile_color_grade)

	var level_up_callable := Callable(level_up_screen, "show_options")
	var game_over_callable := Callable(self, "_on_game_over_requested")
	var shop_callable := Callable(rift_shop_screen, "show_options")
	var stage_victory_callable := Callable(self, "_on_stage_victory_requested")
	var contract_callable := Callable(contract_screen, "show_options")
	var guide_replay_callable := Callable(self, "_on_guide_replay_requested")
	var dungeon_blessing_callable := Callable(self, "_on_dungeon_floor_blessing_requested")
	var boss_hazard_callable := Callable(self, "_on_boss_phase_two_hazard_requested")
	active_phase_two_hazards.clear()
	if not GameManager.level_up_requested.is_connected(level_up_callable):
		GameManager.level_up_requested.connect(level_up_callable)
	if not GameManager.game_over_requested.is_connected(game_over_callable):
		GameManager.game_over_requested.connect(game_over_callable)
	if not GameManager.shop_requested.is_connected(shop_callable):
		GameManager.shop_requested.connect(shop_callable)
	if not GameManager.stage_victory_requested.is_connected(stage_victory_callable):
		GameManager.stage_victory_requested.connect(stage_victory_callable)
	if not GameManager.contract_requested.is_connected(contract_callable):
		GameManager.contract_requested.connect(contract_callable)
	if GameManager.has_signal("guide_replay_requested") and not GameManager.guide_replay_requested.is_connected(guide_replay_callable):
		GameManager.guide_replay_requested.connect(guide_replay_callable)
	if GameManager.has_signal("dungeon_floor_blessing_requested") and not GameManager.dungeon_floor_blessing_requested.is_connected(dungeon_blessing_callable):
		GameManager.dungeon_floor_blessing_requested.connect(dungeon_blessing_callable)
	if GameManager.has_signal("boss_phase_two_hazard_requested") and not GameManager.boss_phase_two_hazard_requested.is_connected(boss_hazard_callable):
		GameManager.boss_phase_two_hazard_requested.connect(boss_hazard_callable)

	if level_up_screen.has_signal("upgrade_selected"):
		level_up_screen.upgrade_selected.connect(Callable(GameManager, "apply_upgrade"))
	if game_over_screen.has_signal("restart_requested"):
		game_over_screen.restart_requested.connect(_on_restart_requested)
	if game_over_screen.has_signal("main_menu_requested"):
		game_over_screen.main_menu_requested.connect(_on_main_menu_requested)
	# R52: an endless result's 回世界地圖 opens the map with its practice advice.
	if game_over_screen.has_signal("world_map_requested"):
		game_over_screen.world_map_requested.connect(Callable(GameManager, "return_to_world_map"))
	if rift_shop_screen.has_signal("purchase_selected"):
		rift_shop_screen.purchase_selected.connect(Callable(GameManager, "apply_shop_purchase"))
	if stage_victory_screen.has_signal("continue_requested"):
		stage_victory_screen.continue_requested.connect(Callable(GameManager, "continue_after_stage_victory"))
	if stage_victory_screen.has_signal("main_menu_requested"):
		stage_victory_screen.main_menu_requested.connect(_on_main_menu_requested)
	if contract_screen.has_signal("contract_selected"):
		contract_screen.contract_selected.connect(Callable(GameManager, "apply_contract"))
	if contract_screen.has_signal("seed_restart_requested"):
		contract_screen.seed_restart_requested.connect(_on_seed_restart_requested)

	GameManager.arena = self
	var loop_world := LOOP_WORLD.new()
	loop_world.name = "LoopWorldTopology"
	add_child(loop_world)
	var presentation := PRESENTATION.new()
	presentation.name = "CombatPresentation"
	add_child(presentation)
	var loot_director := LOOT_DIRECTOR.new()
	loot_director.name = "LootDirector"
	add_child(loot_director)
	loot_director.setup(self, GameManager.current_run_seed)
	EntityFactory.initialize_for_arena(self)
	var leader: Node = null
	if squad_manager != null and squad_manager.has_method("start_squad"):
		if GameManager.pending_starting_formal:
			squad_manager.squad_data=squad_manager.squad_data.duplicate(true)
			squad_manager.squad_data.starting_heroes.clear()
			for id in GameManager.STARTING_BUILD.roster(GameManager.pending_starting_team,GameManager.pending_starting_node):
				squad_manager.squad_data.starting_heroes.append(load("res://resources/heroes/%s.tres" % id))
			if GameManager.pending_starting_node=="bond_construct": squad_manager.squad_data.max_members=8
		leader = squad_manager.start_squad()
	if leader is Node2D:
		leader.global_position = Vector2(0, 1000)
		for member in get_tree().get_nodes_in_group("heroes"):
			if member != leader and member is Node2D:
				member.global_position += Vector2(0, 1000)
		loop_world.set_run_origin(leader.global_position)
		var camera := leader.get_node_or_null("Camera2D") as Camera2D
		if camera != null:
			camera.reset_smoothing()
			camera.force_update_scroll()
	_attach_leader_light(leader as Node2D)
	GameManager.start_run(self, leader, squad_manager, false)
	if is_instance_valid(leader) and is_instance_valid(leader.get("visual")):
		var path := preload("res://scripts/arena/captain_paths.gd").new()
		path.name = "CaptainPath"
		add_child(path)
		path.setup(leader, loot_director, MetaProgress.captain_path)
	var tactics := TACTICAL_DIRECTOR.new()
	tactics.name = "TacticalDirector"
	GameManager.tactical_director = tactics
	add_child(tactics)
	var identity:=preload("res://scripts/arena/r4_battle_identity.gd").new()
	identity.name="BattleIdentity"
	add_child(identity)
	var landmarks:=preload("res://scripts/arena/r4_encounter_landmarks.gd").new()
	landmarks.name="EncounterLandmarks"
	add_child(landmarks)
	var summons := SUMMON_DIRECTOR.new()
	summons.name = "CoinSummonDirector"
	summons.save_path = GameManager.campaign_save_path.replace(".cfg", "_pets.cfg")
	add_child(summons)
	summons.setup(self, GameManager.current_run_seed)
	GameManager.summon_director = summons
	var summon_screen := SUMMON_SCREEN.new()
	summon_screen.name = "SummonShopScreen"
	add_child(summon_screen)
	GameManager.summon_screen = summon_screen
	GameManager.paid_summon.clear()
	summon_screen.draw_requested.connect(Callable(GameManager, "purchase_summon"))
	summon_screen.choice_selected.connect(Callable(GameManager, "complete_summon"))
	summon_screen.closed.connect(Callable(GameManager, "close_summon_shop"))
	var is_phone := MOBILE_TUNING.layout_tier(MOBILE_TUNING.ui_layout_size(get_viewport_rect().size)) == MOBILE_TUNING.LayoutTier.PHONE
	# R94：自動戰鬥不再替玩家選升級卡（auto_upgrade_enabled 只留給測試機器人）；手機第一局、
	# 或還沒完成第一次封隙前預設關，之後照玩家上次的選擇（first_run_flags.gd）。
	GameManager.auto_upgrade_enabled = false
	GameManager.set_auto_battle(FIRST_RUN_FLAGS.auto_battle_default(is_phone), false)
	var hud := get_node_or_null("HUD")
	if hud != null and hud.has_method("attach_equipment_panel"):
		hud.attach_equipment_panel(loot_director)
	if GameManager.run_mode == "campaign" and str(GameManager.special_mode).is_empty():
		var relay := preload("res://scripts/arena/beacon_relay.gd").new()
		relay.name = "BeaconRelay"
		add_child(relay)
	_attach_first_run_guide()
	# R94：第一次開遊戲：兩張情境提示卡（移動、過關目標），不擋操作；之後第一道封隙有帶領步驟。
	var coaching := first_run_guide != null and first_run_guide.has_method("start_coach") and not FIRST_RUN_FLAGS.is_done(FIRST_RUN_FLAGS.COACH_CARDS) and GameManager.run_mode == "campaign" and str(GameManager.special_mode) == ""
	if coaching:
		first_run_guide.start_coach()
	_play_entry_fade()
	if not coaching:
		GameManager.show_toast("拖左下搖桿移動；按住「旋斬」持續攻擊，放開回能。" if MOBILE_TUNING.has_confirmed_touch() else "WASD 移動；按住空白鍵旋斬，放開回能。")


func _play_entry_fade() -> void:
	var fade_layer := CanvasLayer.new()
	fade_layer.name = "EntryFadeLayer"
	fade_layer.layer = 60
	var rect := ColorRect.new()
	rect.color = Color(0.015, 0.027, 0.059, 0.90)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(rect)
	add_child(fade_layer)
	var tw := create_tween()
	# R94.3：第一次開遊戲的提示卡會讓戰鬥暫停，開場的淡入照樣播完（不然畫面停在九成暗）。
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(rect, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(fade_layer.queue_free)


func _apply_mobile_color_grade() -> void:
	if mobile_color_grade == null:
		mobile_color_grade = CanvasModulate.new()
		mobile_color_grade.name = "MobileBattlefieldGrade"
		add_child(mobile_color_grade)
	var viewport_size := get_viewport().get_visible_rect().size
	var mobile := MOBILE_TUNING.use_mobile_ui(viewport_size)
	# 手機面板通常偏亮、偏豔：微壓亮度與紅色，留下冷青裂隙高光。
	device_grade = MOBILE_TUNING.battlefield_color_modulate(viewport_size, mobile)
	mobile_color_grade.color = device_grade * theme_grade
	_update_leader_light()


func set_theme_grade(color: Color) -> void:
	theme_grade = color
	if mobile_color_grade != null:
		mobile_color_grade.color = device_grade * theme_grade


func _attach_leader_light(leader: Node2D) -> void:
	if leader == null or not is_instance_valid(leader):
		return
	leader_light = Sprite2D.new()
	leader_light.name = "SquadSoftLight"
	leader_light.texture = ART_RESOURCES.get_radial_glow()
	leader_light.centered = true
	leader_light.show_behind_parent = true
	leader_light.z_index = -12
	leader_light.material = ART_RESOURCES.get_additive_material()
	leader.add_child(leader_light)
	_update_leader_light()


func _update_leader_light() -> void:
	if leader_light == null or not is_instance_valid(leader_light):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var mobile_lod := MOBILE_TUNING.mobile_lod_enabled(viewport_size)
	# The light follows as a child transform; refreshes remain event-driven on
	# attach/viewport changes rather than becoming a per-frame position update.
	var diameter := 240.0 if mobile_lod else 420.0
	ART_RESOURCES.fit_sprite(leader_light, ART_RESOURCES.get_radial_glow(), diameter)
	leader_light.modulate = Color(0.22, 0.72, 1.0, 0.08 if mobile_lod else 0.12)


func _exit_tree() -> void:
	var boss_hazard_callable := Callable(self, "_on_boss_phase_two_hazard_requested")
	if is_instance_valid(GameManager) and GameManager.has_signal("boss_phase_two_hazard_requested") and GameManager.boss_phase_two_hazard_requested.is_connected(boss_hazard_callable):
		GameManager.boss_phase_two_hazard_requested.disconnect(boss_hazard_callable)
	active_phase_two_hazards.clear()


func _on_restart_requested() -> void:
	if not is_inside_tree(): return
	clear_phase_two_hazards()
	if GameManager.active_starting_formal and not GameManager.pending_starting_settlements.is_empty():
		GameManager.open_preparation_on_menu=true
		_on_main_menu_requested()
		return
	if GameManager.special_mode != "":
		GameManager.restart_current_run_mode()
		return
	if GameManager.active_starting_formal: GameManager.prepare_starting_build()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_seed_restart_requested(seed_text: String) -> void:
	clear_phase_two_hazards()
	if GameManager.active_starting_formal: GameManager.prepare_starting_build()
	GameManager.forced_run_seed = GameManager.seed_from_text(seed_text)
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_main_menu_requested() -> void:
	# A second queued touch/mouse callback may arrive after scene removal.
	if not is_inside_tree():
		return
	clear_phase_two_hazards()
	get_tree().paused = false
	GameManager.game_running = false
	GameManager.system_pause_owners.clear()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func _on_game_over_requested(summary: Dictionary) -> void:
	_hide_modal_screens([game_over_screen])
	game_over_screen.show_summary(summary)


func _on_stage_victory_requested(summary: Dictionary) -> void:
	_hide_modal_screens([stage_victory_screen])
	stage_victory_screen.show_summary(summary)


func _on_dungeon_floor_blessing_requested(floor_cleared: int, options: Array, reward: Dictionary) -> void:
	var ov_script := preload("res://scripts/ui/dungeon_blessing_overlay.gd")
	ov_script.present(get_tree(), floor_cleared, options, reward, func(blessing_id: String):
		if GameManager.has_method("_release_system_pause"):
			GameManager._release_system_pause("dungeon_blessing")
		GameManager.advance_dungeon_floor(blessing_id)
	, func():
		if GameManager.has_method("_release_system_pause"):
			GameManager._release_system_pause("dungeon_blessing")
		GameManager.return_to_main_menu_route("realm", "portal", "dungeon"))


func _attach_first_run_guide() -> void:
	if first_run_guide != null and is_instance_valid(first_run_guide):
		return
	first_run_guide = FIRST_RUN_GUIDE_SCRIPT.new()
	first_run_guide.name = "FirstRunGuide"
	add_child(first_run_guide)


func _on_guide_replay_requested() -> void:
	_attach_first_run_guide()
	if first_run_guide != null and first_run_guide.has_method("force_show"):
		first_run_guide.force_show()


func _hide_modal_screens(except_screens: Array = []) -> void:
	for screen in [level_up_screen, game_over_screen, rift_shop_screen, stage_victory_screen, contract_screen]:
		if screen == null or except_screens.has(screen):
			continue
		if screen.has_method("hide_screen"):
			screen.hide_screen()
			continue
		var screen_root: Variant = screen.get("root")
		if screen_root is Control:
			(screen_root as Control).visible = false


func _apply_run_seed() -> void:
	var selected_seed := run_seed
	for argument in OS.get_cmdline_args():
		if argument.begins_with("--run-seed="):
			selected_seed = GameManager.seed_from_text(argument.get_slice("=", 1))
	if selected_seed == 0 and int(GameManager.get("forced_run_seed")) != 0:
		selected_seed = int(GameManager.get("forced_run_seed"))
	GameManager.expedition_seeded = selected_seed != 0
	if selected_seed == 0:
		randomize()
		selected_seed = max(1, randi())
	seed(selected_seed)
	GameManager.current_run_seed = selected_seed
	var stage := STAGE_CATALOG.get_stage(GameManager.selected_stage_id)
	var theme_id := str(stage.get("theme_id", RUN_THEME.select_theme_id(selected_seed)))
	GameManager.set_current_run_theme(theme_id, RUN_THEME.get_theme_name(theme_id))


func _apply_background_theme() -> void:
	var background := get_node_or_null("Background")
	if background != null and background.has_method("configure_run_theme"):
		background.configure_run_theme(
			GameManager.current_run_seed,
			GameManager.current_run_theme_id
		)


func _process(delta: float) -> void:
	if not GameManager.game_running or GameManager.is_game_over or get_tree().paused:
		return
	_tick_phase_two_hazards(delta)
	if MetaProgress == null or not MetaProgress.has_method("get_equipped_sss_extra_skills"):
		return
	var extra_skills: Array[Dictionary] = MetaProgress.get_equipped_sss_extra_skills()
	if extra_skills.is_empty():
		return
	# R93.2（使用者 12/6 同意修正）：R74 這裡找 "player" 群組，但隊長在 "players" 群組（hero.gd），
	# 永遠找不到，光／暗系 SSS 卡的實戰額外技能從來沒放出來過。改用目前的隊長。
	var player: Node2D = null
	if is_instance_valid(GameManager.player) and GameManager.player is Node2D:
		player = GameManager.player
	else:
		player = get_tree().get_first_node_in_group("players") as Node2D
	if player == null or not is_instance_valid(player) or player.get("is_alive") == false:
		return
	for sk in extra_skills:
		var sid := str(sk.id)
		var timer := float(_sss_skill_timers.get(sid, 1.5)) - delta
		if timer > 0.0:
			_sss_skill_timers[sid] = timer
			continue
		_sss_skill_timers[sid] = float(sk.cd)
		_trigger_sss_extra_skill(player, sk)


func _trigger_sss_extra_skill(player: Node2D, sk: Dictionary) -> void:
	var radius := float(sk.get("radius", 260.0))
	var dmg := float(sk.get("dmg", 135.0)) * GameManager.get_special_mode_damage_multiplier()
	var heal := float(sk.get("heal", 0.0))
	var hit_any := false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and is_instance_valid(enemy):
			if (enemy as Node2D).global_position.distance_to(player.global_position) <= radius:
				if enemy.has_method("take_damage"):
					# R93.2：第二個參數是傷害來源位置（Vector2），原本傳 true 會直接報錯。
					enemy.take_damage(dmg, player.global_position)
					hit_any = true
	if heal > 0.0 and player.has_method("heal"):
		player.heal(heal)
	if hit_any or heal > 0.0:
		SSS_VFX.spawn_sss_burst(self, player.global_position, str(sk.get("element", "light")), radius)
		var am := get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_sfx"):
			am.play_sfx("explosion" if str(sk.get("element", "")) == "dark" else "pulse", false, -6.0)


func clear_phase_two_hazards() -> void:
	if active_phase_two_hazards.is_empty():
		return
	active_phase_two_hazards.clear()
	queue_redraw()


func _on_boss_phase_two_hazard_requested(boss_name: String, stage_id: String, boss_pos: Vector2) -> void:
	if not is_inside_tree():
		return
	spawn_phase_two_biome_hazard(boss_name, stage_id, boss_pos)
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.play_sfx("boss_phase", false, -5.0)


func _make_phase_two_hazard(boss_name: String, stage_id: String, kind: String, origin: Vector2, direction: Vector2, radius: float, inner_radius: float, half_width: float, color: Color, accent: Color, warn_duration: float, linger_duration: float, damage: float, slow_strength: float = 0.0, slow_duration: float = 0.0) -> Dictionary:
	return {
		"boss_name": boss_name,
		"stage_id": stage_id,
		"kind": kind,
		"origin": origin,
		"direction": direction.normalized() if direction.length_squared() > 0.0001 else Vector2.RIGHT,
		"radius": radius,
		"inner_radius": inner_radius,
		"half_width": half_width,
		"color": color,
		"accent": accent,
		"warn_duration": warn_duration,
		"linger_duration": linger_duration,
		"age": 0.0,
		"detonated": false,
		"damage": damage,
		"slow_strength": slow_strength,
		"slow_duration": slow_duration,
		"hits": 0,
	}


func spawn_phase_two_biome_hazard(boss_name: String, stage_id: String, boss_pos: Vector2) -> Array[Dictionary]:
	var anchor := boss_pos
	if is_instance_valid(GameManager.player) and GameManager.player is Node2D:
		anchor = (GameManager.player as Node2D).global_position
	var to_player := anchor - boss_pos
	var aim := to_player.normalized() if to_player.length_squared() > 1.0 else Vector2.RIGHT
	var side := aim.orthogonal()
	var spawned: Array[Dictionary] = []

	match stage_id:
		"garden":
			for offset in [Vector2.ZERO, side * 125.0, -side * 125.0]:
				spawned.append(_make_phase_two_hazard(boss_name, stage_id, "ring", anchor + offset, aim, 92.0, 0.0, 0.0, Color("ff5a6a"), Color("6fbf5a"), 1.25, 0.75, 10.0, 0.40, 1.6))
		"ember":
			spawned.append(_make_phase_two_hazard(boss_name, stage_id, "annulus", anchor, aim, 175.0, 62.0, 0.0, Color("ff8a3d"), Color("ffd27a"), 1.35, 0.65, 14.0, 0.0, 0.0))
			spawned.append(_make_phase_two_hazard(boss_name, stage_id, "ring", boss_pos, aim, 105.0, 0.0, 0.0, Color("ff8a3d"), Color("ffd27a"), 1.25, 0.60, 12.0, 0.0, 0.0))
		"storm":
			for offset in [Vector2(115.0, 0.0), Vector2(-115.0, 0.0), Vector2(0.0, 115.0), Vector2(0.0, -115.0)]:
				spawned.append(_make_phase_two_hazard(boss_name, stage_id, "ring", anchor + offset, aim, 78.0, 0.0, 0.0, Color("ffe14d"), Color("9fd8ff"), 1.30, 0.60, 15.0, 0.35, 1.0))
		"frost":
			var start_a := anchor - side * 220.0 + aim * 70.0
			var start_b := anchor + side * 220.0 - aim * 70.0
			spawned.append(_make_phase_two_hazard(boss_name, stage_id, "lane", start_a, side, 440.0, 0.0, 36.0, Color("7fd4ff"), Color("cfefff"), 1.35, 0.70, 12.0, 0.50, 1.6))
			spawned.append(_make_phase_two_hazard(boss_name, stage_id, "lane", start_b, -side, 440.0, 0.0, 36.0, Color("7fd4ff"), Color("cfefff"), 1.35, 0.70, 12.0, 0.50, 1.6))
		"veil":
			for angle_offset in [-0.28, 0.0, 0.28]:
				spawned.append(_make_phase_two_hazard(boss_name, stage_id, "lane", boss_pos, aim.rotated(angle_offset), 520.0, 0.0, 24.0, Color("c58bff"), Color("f3e8ff"), 1.20, 0.55, 16.0, 0.0, 0.0))
		"forge":
			spawned.append(_make_phase_two_hazard(boss_name, stage_id, "ring", boss_pos, aim, 128.0, 0.0, 0.0, Color("f2c66d"), Color("ff8a6a"), 1.30, 0.65, 14.0, 0.30, 1.2))
			for offset in [side * 110.0, -side * 110.0]:
				spawned.append(_make_phase_two_hazard(boss_name, stage_id, "ring", anchor + offset, aim, 95.0, 0.0, 0.0, Color("f2c66d"), Color("ff8a6a"), 1.30, 0.65, 13.0, 0.30, 1.2))
		"dunes":
			for offset in [Vector2.ZERO, aim * 120.0, -aim * 120.0]:
				spawned.append(_make_phase_two_hazard(boss_name, stage_id, "ring", anchor + offset, aim, 100.0, 0.0, 0.0, Color("e6b86a"), Color("fff0c8"), 1.25, 0.65, 12.0, 0.35, 1.2))
		"tide":
			spawned.append(_make_phase_two_hazard(boss_name, stage_id, "lane", anchor - aim * 230.0 + side * 65.0, aim, 460.0, 0.0, 38.0, Color("5ce1e6"), Color("cffbff"), 1.30, 0.65, 12.0, 0.35, 1.2))
			spawned.append(_make_phase_two_hazard(boss_name, stage_id, "lane", anchor - aim * 230.0 - side * 65.0, aim, 460.0, 0.0, 38.0, Color("5ce1e6"), Color("cffbff"), 1.30, 0.65, 12.0, 0.35, 1.2))
		_:
			for offset in [Vector2.ZERO, side * 120.0, -side * 120.0]:
				spawned.append(_make_phase_two_hazard(boss_name, stage_id, "ring", anchor + offset, aim, 100.0, 0.0, 0.0, Color("b26bff"), Color("fbf7ff"), 1.25, 0.60, 12.0, 0.25, 1.0))

	for entry in spawned:
		active_phase_two_hazards.append(entry)
	while active_phase_two_hazards.size() > MAX_PHASE_TWO_HAZARDS:
		active_phase_two_hazards.pop_front()
	queue_redraw()
	return spawned


func _tick_phase_two_hazards(delta: float) -> void:
	if active_phase_two_hazards.is_empty():
		return
	for i in range(active_phase_two_hazards.size() - 1, -1, -1):
		var h: Dictionary = active_phase_two_hazards[i]
		var age := float(h.get("age", 0.0)) + delta
		h["age"] = age
		var warn_dur := float(h.get("warn_duration", 1.25))
		var linger_dur := float(h.get("linger_duration", 0.6))
		if not bool(h.get("detonated", false)) and age >= warn_dur:
			h["detonated"] = true
			_detonate_phase_two_hazard(h)
		if age >= warn_dur + linger_dur:
			active_phase_two_hazards.remove_at(i)
	queue_redraw()


func _point_in_phase_two_hazard(h: Dictionary, world_pos: Vector2) -> bool:
	var origin: Vector2 = h.get("origin", Vector2.ZERO)
	var radius := float(h.get("radius", 96.0))
	var kind := str(h.get("kind", "ring"))
	if kind == "annulus":
		var dist := world_pos.distance_to(origin)
		return dist >= float(h.get("inner_radius", 0.0)) and dist <= radius
	if kind == "lane":
		var dir: Vector2 = h.get("direction", Vector2.RIGHT)
		if dir.length_squared() < 0.0001:
			dir = Vector2.RIGHT
		dir = dir.normalized()
		var rel := world_pos - origin
		var along := rel.dot(dir)
		var across := absf(rel.dot(dir.orthogonal()))
		return along >= -24.0 and along <= radius and across <= float(h.get("half_width", 28.0))
	return world_pos.distance_squared_to(origin) <= radius * radius


func _detonate_phase_two_hazard(h: Dictionary) -> void:
	if not is_inside_tree():
		return
	var origin: Vector2 = h.get("origin", Vector2.ZERO)
	var mode_mult := 1.0
	if GameManager != null and GameManager.has_method("get_special_mode_enemy_damage_multiplier"):
		mode_mult = clampf(float(GameManager.get_special_mode_enemy_damage_multiplier()), 0.8, 2.2)
	var dmg := roundf(float(h.get("damage", 12.0)) * mode_mult)
	var slow_str := float(h.get("slow_strength", 0.0))
	var slow_dur := float(h.get("slow_duration", 0.0))
	for hero in get_tree().get_nodes_in_group("heroes"):
		if not hero is Node2D or not is_instance_valid(hero) or hero.get("is_alive") == false:
			continue
		if not _point_in_phase_two_hazard(h, (hero as Node2D).global_position):
			continue
		if hero.has_method("take_damage"):
			hero.take_damage(dmg, origin)
		if slow_str > 0.0 and slow_dur > 0.0 and hero.has_method("apply_movement_slow"):
			hero.apply_movement_slow(slow_dur, slow_str)
		h["hits"] = int(h.get("hits", 0)) + 1
	if EntityFactory != null and EntityFactory.has_method("spawn_death_burst"):
		EntityFactory.spawn_death_burst(origin, h.get("color", Color("ff8a3d")), 1.85, "burst")


func _draw() -> void:
	if active_phase_two_hazards.is_empty():
		return
	for h in active_phase_two_hazards:
		var local_origin := to_local(h.get("origin", Vector2.ZERO))
		var radius := maxf(8.0, float(h.get("radius", 96.0)))
		var age := float(h.get("age", 0.0))
		var warn_dur := maxf(0.01, float(h.get("warn_duration", 1.25)))
		var linger_dur := maxf(0.01, float(h.get("linger_duration", 0.6)))
		var detonated := bool(h.get("detonated", false))
		var warn_t := clampf(age / warn_dur, 0.0, 1.0)
		var fade := 1.0 if not detonated else clampf(1.0 - (age - warn_dur) / linger_dur, 0.0, 1.0)
		if fade <= 0.0:
			continue
		var col: Color = h.get("color", Color("ff8a3d"))
		var acc: Color = h.get("accent", Color("ffd27a"))
		var kind := str(h.get("kind", "ring"))
		var fill_alpha := (0.14 + 0.10 * warn_t) if not detonated else 0.38 * fade
		if kind == "annulus":
			var inner_r := clampf(float(h.get("inner_radius", 60.0)), 4.0, radius - 4.0)
			var mid_r := (inner_r + radius) * 0.5
			var band_w := maxf(4.0, radius - inner_r)
			draw_arc(local_origin, mid_r, 0.0, TAU, 64, Color(col, fill_alpha), band_w, true)
			draw_arc(local_origin, inner_r, 0.0, TAU, 40, Color("ffe6a6", 0.92 * fade), 2.5, true)
			draw_arc(local_origin, radius, 0.0, TAU, 56, Color("0d1426", 0.85 * fade), 7.0, true)
			draw_arc(local_origin, radius, 0.0, TAU, 56, Color(col, 0.95 * fade), 3.0, true)
			if not detonated:
				draw_arc(local_origin, radius + 9.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - warn_t), 48, Color(acc, 0.95), 3.5, true)
			else:
				draw_arc(local_origin, radius * (1.0 + 0.15 * (1.0 - fade)), 0.0, TAU, 56, Color(acc, 0.9 * fade), 4.0, true)
		elif kind == "lane":
			var dir: Vector2 = h.get("direction", Vector2.RIGHT)
			if dir.length_squared() < 0.0001:
				dir = Vector2.RIGHT
			dir = dir.normalized()
			var side := dir.orthogonal()
			var end_pt := local_origin + dir * radius
			var hw := maxf(4.0, float(h.get("half_width", 28.0)))
			var quad := PackedVector2Array([
				local_origin + side * hw,
				end_pt + side * hw,
				end_pt - side * hw,
				local_origin - side * hw,
			])
			draw_colored_polygon(quad, Color(col, fill_alpha))
			var outline := PackedVector2Array([quad[0], quad[1], quad[2], quad[3], quad[0]])
			draw_polyline(outline, Color("0d1426", 0.85 * fade), 6.0, true)
			draw_polyline(outline, Color(col, 0.95 * fade), 2.5, true)
			if not detonated:
				var inner_hw := maxf(2.0, hw * warn_t)
				var inner_quad := PackedVector2Array([
					local_origin + side * inner_hw,
					end_pt + side * inner_hw,
					end_pt - side * inner_hw,
					local_origin - side * inner_hw,
				])
				draw_colored_polygon(inner_quad, Color(acc, 0.20 + 0.22 * warn_t))
			else:
				draw_line(local_origin, end_pt, Color(acc, 0.92 * fade), maxf(2.0, hw * 0.85 * fade), true)
		else:
			draw_circle(local_origin, radius, Color(col, fill_alpha))
			draw_arc(local_origin, radius, 0.0, TAU, 48, Color("0d1426", 0.85 * fade), 7.0, true)
			draw_arc(local_origin, radius, 0.0, TAU, 48, Color(col, 0.95 * fade), 3.0, true)
			if not detonated:
				draw_arc(local_origin, maxf(4.0, radius * warn_t), 0.0, TAU, 36, Color(acc, 0.78), 2.2, true)
				draw_arc(local_origin, radius + 9.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - warn_t), 40, Color(col, 0.95), 3.5, true)
			else:
				draw_arc(local_origin, radius * (1.0 + 0.25 * (1.0 - fade)), 0.0, TAU, 48, Color(acc, 0.9 * fade), 4.5, true)
