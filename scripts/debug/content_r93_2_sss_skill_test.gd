extends SceneTree

## R93.2（使用者 12/6 同意修正）：R74 光／暗系 SSS 卡的實戰額外技能。
## arena.gd 用 "player" 群組找隊長，但隊長在 "players" 群組，所以技能從來沒放出來過；
## 打到敵人那行又把傷害來源位置傳成 true，真的放出來也會報錯。
## 這支裝上 SSS 卡進戰鬥，確認技能照冷卻時間放出來：附近敵人受到技能傷害、播出 SSS 特效、
## 有回血的技能幫隊長回血；沒裝卡時不會放。

const ELEMENTAL_SSS := preload("res://scripts/services/elemental_sss_catalog.gd")

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(300.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	var save_path := "user://r93_2_sss_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 沒裝 SSS 卡：不放技能
	_unequip_all()
	var control: Dictionary = await _battle(4.0)
	_check(int(control.get("bursts", -1)) == 0, "without an SSS card no SSS skill fires (%d)" % int(control.get("bursts", -1)))

	# 光系：聖光審判雨（只有傷害）
	var light := _find_card("light", false)
	_check(not light.is_empty(), "a light SSS card with a damage skill exists")
	if not light.is_empty():
		await _check_card(light)
	# 暗系：噬魂暗刃（傷害＋回血）
	var dark := _find_card("dark", true)
	_check(not dark.is_empty(), "a dark SSS card with a healing skill exists")
	if not dark.is_empty():
		await _check_card(dark)

	_unequip_all()
	paused = false
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_finish()


func _find_card(element: String, wants_heal: bool) -> Dictionary:
	for card in ELEMENTAL_SSS.all_sss():
		if str(card.get("element", "")) == element and (float(card.get("extra_skill_heal", 0.0)) > 0.0) == wants_heal:
			return card
	return {}


func _unequip_all() -> void:
	for arr in [meta.relic_equipped, meta.gacha_followers_equipped, meta.gacha_skills_equipped, meta.gacha_gear_equipped]:
		var keep: Array[String] = []
		for item_id in arr:
			if ELEMENTAL_SSS.item_by_id(str(item_id)).is_empty():
				keep.append(str(item_id))
		arr.assign(keep)


func _check_card(card: Dictionary) -> void:
	var card_id := str(card.id)
	var skill_name := str(card.extra_skill_name)
	_unequip_all()
	meta.relic_levels[card_id] = 1
	_check(meta.toggle_equip_relic(card_id), "%s can be equipped" % card_id)
	var skills: Array[Dictionary] = meta.get_equipped_sss_extra_skills()
	_check(skills.size() == 1 and str(skills[0].id) == str(card.extra_skill_id), "equipping %s exposes 【%s】" % [card_id, skill_name])
	var result: Dictionary = await _battle(float(card.extra_skill_cd) + 3.0)
	var expected_dmg := float(skills[0].dmg) if not skills.is_empty() else 0.0
	_check(int(result.bursts) >= 2, "【%s】 fires in battle on its cooldown (%d bursts in %.1f s)" % [skill_name, int(result.bursts), float(card.extra_skill_cd) + 3.0])
	# 敵人本身有受傷倍率，只要求同一格掉的血至少有技能傷害的一半（武器同一格也打到時會更多）
	_check(float(result.skill_hit) >= expected_dmg * 0.5, "【%s】 hits the nearby enemy when it fires (%.1f, skill damage %.1f)" % [skill_name, float(result.skill_hit), expected_dmg])
	_check(bool(result.at_leader), "【%s】 bursts at the captain" % skill_name)
	if float(card.get("extra_skill_heal", 0.0)) > 0.0:
		_check(float(result.healed) > 0.0, "【%s】 heals the captain (+%.1f)" % [skill_name, float(result.healed)])
	meta.toggle_equip_relic(card_id)


## 開一局（800×450），關掉刷怪，在隊長旁邊放一隻打不死、不會動的敵人（每格跟著隊長），跑 seconds 秒遊戲時間。
func _battle(seconds: float) -> Dictionary:
	paused = false
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 93203
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = Vector2i(800, 450)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	for i in range(8):
		await process_frame
	arena.get_node("EnemySpawner").set_process(false)
	for enemy in get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.queue_free()
	await process_frame
	var leader: Node2D = gm.player
	var factory: Node = root.get_node("EntityFactory")
	var near: Node = factory.spawn_enemy("r93_2_sss_near", {"max_hp": 1000000.0, "speed": 0.0, "damage": 0.0, "xp": 0, "gold": 0, "radius": 13.0, "sprite_path": "res://assets/sprites/enemy_grunt.png"}, leader.global_position + Vector2(120.0, 0.0))
	await process_frame
	leader.max_hp = maxf(float(leader.max_hp), 200.0)
	leader.current_hp = float(leader.max_hp) * 0.5
	var hp_before := float(leader.current_hp)
	var bursts := 0
	var skill_hit := 0.0
	var at_leader := false
	var seen := {}
	var frames := int(seconds * 60.0)
	for i in range(frames):
		# 自動戰鬥會讓隊長走動，敵人每格跟在隊長右邊 120 px（技能範圍內）
		(near as Node2D).global_position = leader.global_position + Vector2(120.0, 0.0)
		var hp_frame := float(near.hp)
		await process_frame
		var lost := hp_frame - float(near.hp)
		for fx in arena.get_children():
			if str(fx.name).begins_with("SSSElementalVFX") and not seen.has(fx.get_instance_id()):
				seen[fx.get_instance_id()] = true
				bursts += 1
				skill_hit = maxf(skill_hit, lost)
				if (fx as Node2D).global_position.distance_to(leader.global_position) < 24.0:
					at_leader = true
	var result := {
		"bursts": bursts,
		"skill_hit": skill_hit,
		"at_leader": at_leader,
		"healed": float(leader.current_hp) - hp_before,
	}
	gm.game_running = false
	view.queue_free()
	await process_frame
	return result


func _finish() -> void:
	if failures.is_empty():
		print("R93_2_SSS_SKILL_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_2_SSS_SKILL_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
