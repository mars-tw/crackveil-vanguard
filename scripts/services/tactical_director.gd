extends Node

# Per-sortie goals use real movement, successful formation changes and combat events.
const CATALOG := preload("res://scripts/services/tactical_catalog.gd")
var formations: Dictionary = {"wedge": true}
var distance_walked := 0.0
var last_position := Vector2.ZERO
var claimed: Dictionary = {}
var hunt_announced := false
var hunt_spawned := false
var boss_guard_at := -1.0
var boss_guard_spawned := false
var tick_timer := 0.0
var guard_history: Array[Dictionary] = []
var guard_refs: Array[Dictionary] = []
var relay: Node2D

func _ready() -> void:
	if is_instance_valid(GameManager.player):
		last_position = GameManager.player.global_position
	GameManager.boss_phase_transition_requested.connect(_on_boss_phase)
	relay = preload("res://scripts/services/formation_relay.gd").new()
	relay.name = "FormationRelay"
	add_child(relay)

func _process(delta: float) -> void:
	if not GameManager.game_running or get_tree().paused:
		return
	if is_instance_valid(GameManager.player):
		var current: Vector2 = GameManager.player.global_position
		# Ignore wrap/teleport discontinuities; an idle player earns no distance.
		var step := last_position.distance_to(current)
		if step < 100.0:
			distance_walked += step
		last_position = current
	if is_instance_valid(GameManager.squad_manager):
		formations[GameManager.squad_manager.get_formation_id()] = true
	tick_timer -= delta
	if tick_timer > 0.0:
		return
	tick_timer = 0.15
	check_objectives()
	GameManager.try_complete_campaign_victory()
	if GameManager.run_mode != "campaign":
		return
	if GameManager.elapsed_time >= 32.0 and not hunt_announced:
		hunt_announced = true
		GameManager.show_toast("追獵預告：6 秒後菁英抵達。圓陣護衛，楔形反擊。", "hunt", false)
	if GameManager.elapsed_time >= 38.0 and not hunt_spawned and not GameManager.boss_active:
		hunt_spawned = _spawn_guard("hunt")
	if boss_guard_at >= 0.0 and GameManager.elapsed_time >= boss_guard_at and GameManager.boss_active and not boss_guard_spawned:
		boss_guard_spawned = _spawn_guard("boss_guard")

func check_objectives() -> void:
	if GameManager.run_mode != "campaign":
		return
	if distance_walked >= 160.0 and formations.size() == 3:
		_claim("maneuver")
	if GameManager.elites_killed >= 2:
		_claim("hunt")
	if GameManager.boss_killed and relay.completed and guards_resolved():
		_claim("clear")

func _claim(id: String) -> void:
	if claimed.has(id):
		return
	var result: int = MetaProgress.award_tactical_medal(GameManager.selected_stage_id, id)
	if result < 0:
		return # A failed disk write remains retryable.
	claimed[id] = true
	var definition := CATALOG.medal(id)
	GameManager.show_toast("%s完成%s" % [definition.name, "：殘響 +%d" % result if result > 0 else "（已收藏）"], "hunt", false)
	if id == "clear":
		GameManager.show_toast(str(CATALOG.RECORDS.get(GameManager.selected_stage_id, "")), "hunt", false)

func _on_boss_phase() -> void:
	if boss_guard_at >= 0.0 or GameManager.run_mode != "campaign":
		return
	boss_guard_at = GameManager.elapsed_time + 2.0
	GameManager.show_toast("守關者呼叫護衛！2 秒後抵達，留出退路。", "battle", true)

func _spawn_guard(reason: String) -> bool:
	var spawner := get_parent().get_node_or_null("EnemySpawner")
	if spawner == null:
		return false
	var enemy: Node = spawner.spawn_tactical_guard(CATALOG.guard_id(GameManager.selected_stage_id))
	if enemy == null:
		return false
	# Escort enters the readable battlefield after its arrival warning, so
	# neither protected attack cycle is spent beyond the camera boundary.
	if is_instance_valid(GameManager.player):
		var forward: Vector2=GameManager.player.get_locomotion_facing_direction()
		enemy.global_position=GameManager.player.global_position+forward*190+forward.orthogonal()*45
	guard_refs.append({"ref":weakref(enemy),"token":enemy.spawn_token})
	guard_history.append({"reason":reason, "stage":GameManager.selected_stage_id, "time":GameManager.elapsed_time, "profile":CATALOG.guard_id(GameManager.selected_stage_id)})
	return true

func record_guard_cycle(enemy: Node) -> void:
	for i in guard_refs.size():
		var row: Dictionary=guard_refs[i]
		if row.ref.get_ref()==enemy and row.token==enemy.spawn_token:
			var history: Dictionary=guard_history[i]
			history["recoveries"]=enemy.tactical_recoveries
			history["impacts"]=enemy.attack_impact_count
			if enemy.death_finalized:
				row["resolved"]=true
				history["death_finalized_at"]=GameManager.elapsed_time
			else:history["last_recovery_at"]=GameManager.elapsed_time
			return

func guards_resolved() -> bool:
	for ref in guard_refs:
		if ref.get("resolved",false):continue
		var enemy: Object = ref.ref.get_ref()
		if is_instance_valid(enemy) and enemy.get("spawn_token") == ref.token and (enemy.get("is_active")==true or enemy.get("is_dying")==true):
			return false
	return true

func current_hint() -> String:
	if is_instance_valid(relay) and not relay.completed:
		return relay.hint()
	if not claimed.has("maneuver"):
		if distance_walked < 160.0:
			var move := "拖搖桿移動" if MobileTuning.has_confirmed_touch() else "WASD 移動"
			return "%s・自動攻擊｜走位 %d/160" % [move,mini(160, int(distance_walked))]
		return "演練紀錄待保存" if formations.size()==3 else "演練：再試其他陣形"
	if not claimed.has("hunt"):
		return "雙菁追獵 %d/2｜首取殘響 +5" % mini(2, GameManager.elites_killed)
	if not claimed.has("clear"):
		var stage: Dictionary=CATALOG.STAGES.get_stage(GameManager.selected_stage_id)
		var boss_name:=str(stage.get("boss_name","守關者"))
		if GameManager.run_mode=="endless":return "首領 %s・無盡第 %d 波" % [boss_name,GameManager.get_endless_wave()]
		if GameManager.boss_active:return "守關・首領 %s 已出現・首取 +8" % boss_name
		var boss_time:=float(stage.get("boss_time",90))
		if GameManager.elapsed_time<boss_time:return "首領 %s・%s 後登場・首取 +8" % [boss_name,GameManager.format_time(boss_time-GameManager.elapsed_time)]
		return "首領 %s・正在入場・首取 +8" % boss_name
	# R94.3：三道封隙叫出的最終頭目還沒倒時，不說「本關目標完成」（打倒它才算過關）。
	if GameManager.run_mode == "campaign" and float(GameManager.stage_time_limit()) > 0.0 and bool(GameManager.get("final_boss_spawned")) and not bool(GameManager.get("final_boss_killed")) and not GameManager.stage_victory_pending:
		return "最終頭目已出現・打倒它才算過關"
	return "本關目標完成！回主選單查看收藏"

func progress_text() -> String:
	var seal: String = relay.hint() if is_instance_valid(relay) else "三陣封隙"
	return seal + "\n三陣演練：走位 %d/160・%s\n雙菁追獵：%d/2　守關突破：%s\n徽記 %d/3（首取 +3／+5／+8 殘響）" % [mini(160,int(distance_walked)), "三陣皆用過" if formations.size()==3 else "尚待試用其他陣形", mini(2,GameManager.elites_killed), "完成" if claimed.has("clear") else "未完成", MetaProgress.get_tactical_medal_count(GameManager.selected_stage_id)]
