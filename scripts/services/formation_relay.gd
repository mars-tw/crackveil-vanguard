extends Node2D

# 封印石：每關三座，時間到就從隊伍附近的地面升起來，之後不會移動。隊長走到旁邊就開始封印，
# 隊員自己會跟上。走開時進度慢慢退，不會歸零；不用管陣形，也不用踩特定的點。
const STONES := 3
const HOLD_SECONDS := 6.0
# 新玩家的第一座站兩秒就好，而且那座不會引來攻勢。
const GUIDE_HOLD := 2.0
const OPEN_TIMES := [12.0, 46.0, 84.0]
const FIRST_OPEN_TIME := 10.0
# 第三座最早在這個時間封完，跟上架版的節奏一樣。
const LAST_SEAL_AT := 90.0
const CAPTAIN_RADIUS := 110.0
# 守衛來襲時，隊員打得比較痛。
const GUARD_RADIUS := 160.0
const FORMATION_SYNERGY_MEMBER := 1.8
const SLIP_RATE := 0.35
const STONE_WIDTH := 168.0
# 隊伍跑到看不見石頭的地方這麼久，就換到附近再升起來。舊的那座早就在畫面外了。
const LOST_DISTANCE := 950.0
const LOST_SECONDS := 6.0
const PLACE_DISTANCE := 190.0
const RISE_SECONDS := 0.7
const FLASH_SECONDS := 0.7
const FIELD := preload("res://scripts/services/field_art.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
const BURST := preload("res://assets/art/r95/vfx_light_burst.webp")
const FIRST_RUN_FLAGS := preload("res://scripts/services/first_run_flags.gd")
const STAGE_FINALE := preload("res://scripts/services/stage_finale.gd")
const MOON_BLOOM := preload("res://scripts/vfx/moon_bloom.gd")
var anchor := Vector2.ZERO
var step := 0
var hold := 0.0
var captain_on := false
var completed := false
var reward_saved := false
var retry_timer := 0.0
var history: Array[Dictionary] = []
var pressure: Node2D
# 攻勢期間經過的秒數，和其中隊長守在石頭附近的秒數，結算會用到。
var pressure_seconds := 0.0
var matched_seconds := 0.0
var synergy_active := false
var synergy_damage := 0.0
# 封完一座後的增傷時間。
var counter_timer := 0.0
var last_seal_gold := 0
# 封好的石頭留在原地，這一局都看得到。
var closed: Array[Vector2] = []
# 每放好一座就加一，場景裝飾看這個決定什麼時候擺。
var placed := 0
var _placed_step := -1
var _lost_time := 0.0
var _risen := 0.0
var _flash_time := INF
var _pulse := 0.0
var ground: Node2D
var light: Node2D


func _ready() -> void:
	add_to_group("formation_relay")
	pressure = preload("res://scripts/services/encounter_pressure.gd").new()
	add_child(pressure)
	ground = FIELD.layer(self, FIELD.Z_SEAL, _draw_stones)
	light = FIELD.layer(self, FIELD.Z_PROP, _draw_light)
	if is_instance_valid(GameManager.player):
		anchor = GameManager.player.global_position + first_stone_offset(MobileTuning.ui_layout_size(get_viewport_rect().size))
	if GameManager.arena.has_meta("saved_seals"):
		_restore_seals(GameManager.arena.get_meta("saved_seals"))
		GameManager.arena.remove_meta("saved_seals")
	pressure.configure(anchor, mini(step, STONES - 1))
	pressure.enabled = not completed


# 直拿時放在隊長上方，橫拿放右邊，都不會被按鈕擋住。
static func first_stone_offset(layout: Vector2) -> Vector2:
	return Vector2(-30, -170) if layout.y > layout.x else Vector2(180, 0)


# 新玩家的第一座：站兩秒就完成。
func guide_mode() -> bool:
	return step == 0 and not completed and GameManager.run_mode == "campaign" and not FIRST_RUN_FLAGS.is_done(FIRST_RUN_FLAGS.SEAL_GUIDE)


func guide_active() -> bool:
	return guide_mode() and is_open()


func open_time() -> float:
	return FIRST_OPEN_TIME if guide_mode() else float(OPEN_TIMES[mini(step, STONES - 1)])


func is_open() -> bool:
	return not completed and GameManager.elapsed_time >= open_time()


func needed_seconds() -> float:
	return GUIDE_HOLD if guide_mode() else HOLD_SECONDS


func seal_rate() -> float:
	var rate := 1.0
	rate *= maxf(1.0, float(MetaProgress.get_seal_speed_multiplier()))
	if str(GameManager.get("story_choice_buff")) == "hp":
		rate *= 1.20
	if GameManager.has_method("get_dungeon_seal_speed_multiplier"):
		rate *= maxf(1.0, float(GameManager.get_dungeon_seal_speed_multiplier()))
	var held: String = GameManager.squad_manager.get_formation_id() if is_instance_valid(GameManager.squad_manager) else ""
	return clampf(rate, 1.0, 1.85) * GameManager.gear_effects.seal_rate() * float(GameManager.STARTING_BUILD.seal_rate(GameManager.active_starting_node, held))


func seconds_left() -> int:
	return maxi(1, ceili((needed_seconds() - hold) / maxf(0.01, seal_rate())))


# 只存已經封好的，站到一半的不存。
func seal_snapshot() -> Dictionary:
	return {
		"step": step, "history": history.duplicate(true), "reward_saved": reward_saved,
		"pressure": pressure_seconds, "matched": matched_seconds, "synergy": synergy_damage,
		"waves": pressure.waves_resolved, "answered": pressure.waves_answered, "counter": counter_timer,
	}


func _restore_seals(data: Dictionary) -> void:
	step = clampi(str(data.get("step", 0)).to_int(), 0, STONES)
	completed = step == STONES
	reward_saved = completed and data.get("reward_saved") == true
	GameManager.seal_bonus_gold = step * STAGE_FINALE.SEAL_GOLD
	if data.get("history") is Array:
		for event in data.history.slice(0, step):
			if event is Dictionary and event.get("pressure") in pressure.KINDS:
				history.append(event.duplicate(true))
	pressure_seconds = maxf(0.0, str(data.get("pressure", 0)).to_float())
	matched_seconds = clampf(str(data.get("matched", 0)).to_float(), 0.0, pressure_seconds)
	synergy_damage = maxf(0.0, str(data.get("synergy", 0)).to_float())
	pressure.waves_resolved = maxi(0, str(data.get("waves", 0)).to_int())
	pressure.waves_answered = clampi(str(data.get("answered", 0)).to_int(), 0, pressure.waves_resolved)
	counter_timer = clampf(str(data.get("counter", 0)).to_float(), 0.0, 10.0)


func _process(delta: float) -> void:
	visible = GameManager.run_mode == "campaign" and GameManager.game_running
	if get_tree().paused or not GameManager.game_running:
		return
	_pulse += delta
	_risen += delta
	_flash_time += delta
	counter_timer = maxf(0.0, counter_timer - delta)
	if GameManager.run_mode != "campaign":
		return
	advance(delta)
	ground.queue_redraw()
	light.queue_redraw()


func advance(delta: float) -> void:
	delta = maxf(0.0, delta)
	synergy_active = false
	if completed:
		captain_on = false
		_settle_reward(delta)
		return
	var captain: Node2D = GameManager.player
	if not is_instance_valid(GameManager.squad_manager) or not is_instance_valid(captain) or not captain.is_alive:
		captain_on = false
		return
	if not is_open():
		captain_on = false
		return
	_keep_in_reach(captain, delta)
	var distance := captain.global_position.distance_to(anchor)
	captain_on = distance <= CAPTAIN_RADIUS
	if not guide_mode():
		pressure.begin()
		if pressure.phase in ["warning", "active"]:
			pressure_seconds += delta
			# 守衛來襲時全隊隊員都更有力，不看陣形也不看站哪裡，不然走開清怪會越打越慢
			synergy_active = true
			if distance <= GUARD_RADIUS:
				matched_seconds += delta
	if not captain_on:
		hold = maxf(0.0, hold - delta * SLIP_RATE)
		return
	GameManager.gear_effects.seal_tick(step, anchor, CAPTAIN_RADIUS, delta)
	hold = minf(needed_seconds(), hold + delta * seal_rate())
	for member in helpers():
		var row: Dictionary = GameManager.contribution_row(str(member.get("hero_id")))
		row["seal"] = float(row.get("seal", 0.0)) + delta
	if hold < needed_seconds() or (step == STONES - 1 and GameManager.elapsed_time < LAST_SEAL_AT):
		return
	_complete_seal()


# 跟在旁邊一起封的隊員，結算會記他們的功勞。
func helpers() -> Array:
	var out: Array = []
	for member in GameManager.squad_manager.get_members():
		if is_instance_valid(member) and member != GameManager.player and member.is_alive and member.get("hero_id") != null and member.global_position.distance_to(anchor) <= GUARD_RADIUS * 1.6:
			out.append(member)
	return out


func _keep_in_reach(captain: Node2D, delta: float) -> void:
	if _placed_step != step:
		# 原本預留的位置還在隊長附近就用它，不然換到隊長旁邊看得到的地方。
		if captain.global_position.distance_to(anchor) > PLACE_DISTANCE * 2.0:
			anchor = _spot_near(captain)
		_placed_step = step
		_raise_stone()
		return
	_lost_time = _lost_time + delta if captain.global_position.distance_to(anchor) > LOST_DISTANCE else 0.0
	if _lost_time >= LOST_SECONDS and hold <= 0.0 and not GameManager.boss_active:
		anchor = _spot_near(captain)
		_raise_stone()


func _raise_stone() -> void:
	_lost_time = 0.0
	_risen = 0.0
	hold = 0.0
	placed += 1
	pressure.configure(anchor, mini(step, STONES - 1))


# 隊長周圍、在畫面裡、離大型地標和之前封好的石頭都有距離的位置。
func _spot_near(captain: Node2D) -> Vector2:
	var here := captain.global_position
	var solid: Array[Vector2] = closed.duplicate()
	var background := GameManager.arena.get_node_or_null("Background") if is_instance_valid(GameManager.arena) else null
	if background != null and background.has_method("get_landmarks"):
		for landmark in background.get_landmarks():
			solid.append(background._nearest_image(landmark.visual_position, here))
	var best := here + Vector2(PLACE_DISTANCE, 0)
	var best_room := -INF
	for i in range(12):
		var tried := here + Vector2.from_angle(TAU * float(i) / 12.0) * PLACE_DISTANCE
		var seen := MOON_BLOOM.on_screen(captain, tried)
		var room := -seen.distance_to(tried) * 3.0
		for other in solid:
			room += minf(0.0, tried.distance_to(other) - 330.0)
		if room > best_room + 0.5:
			best_room = room
			best = tried
	return best


func _complete_seal() -> void:
	if completed or step >= STONES:
		return
	var guided := guide_mode()
	GameManager.gear_effects.seal_done(step, anchor)
	history.append({"formation": GameManager.squad_manager.get_formation_id(), "pressure": pressure.kind, "cycles": pressure.cycles, "time": GameManager.elapsed_time, "followers": helpers().size()})
	counter_timer = GameManager.STARTING_BUILD.counter_seconds(GameManager.active_starting_node)
	_flash_time = 0.0
	closed.append(anchor)
	GameManager.request_combat_impact(5.0, 0.035)
	EntityFactory.spawn_death_burst(anchor, Color("ffdcac"), 3.4, "gold_rain")
	var heal := float(GameManager.STARTING_BUILD.SEAL_HEAL)
	if GameManager.active_starting_node == "spec_prepare":
		for member in GameManager.squad_manager.get_members():
			GameManager.starting_benefits.healing_forgone += minf(heal, member.max_hp - member.current_hp)
	else:
		GameManager.squad_manager.heal_members(heal)
	step += 1
	hold = 0.0
	if guided:
		FIRST_RUN_FLAGS.mark_done(FIRST_RUN_FLAGS.SEAL_GUIDE)
	last_seal_gold = GameManager.award_seal_bonus(step)
	Haptics.pulse("seal")
	if step == STONES:
		completed = true
		pressure.enabled = false
		GameManager.try_complete_campaign_victory()
		var reward: int = MetaProgress.award_formation_seal(GameManager.selected_stage_id)
		reward_saved = reward >= 0
		retry_timer = 2.0
		var record := "首次封完，殘響 +4" if reward > 0 else "" if reward == 0 else "紀錄還沒存好，等一下會再試"
		GameManager.show_toast("三座封印石都封好了！" + bonus_words() + ("\n" + record if record != "" else ""), "battle", true)
	else:
		anchor += Vector2(0, -190) if step == 1 else Vector2(-230, 0)
		pressure.configure(anchor, step)
		GameManager.show_toast("封好第 %d 座！%s" % [step, bonus_words()], "battle", true)
	GameManager.save_active_run_snapshot()
	AudioManager.play_sfx("level_up")


func bonus_words() -> String:
	var words := PackedStringArray() if GameManager.active_starting_node == "spec_prepare" else PackedStringArray(["全隊回血"])
	words.append("%d 秒內傷害提高" % roundi(counter_timer))
	if last_seal_gold > 0:
		words.append("金幣 +%d、最終頭目變弱" % last_seal_gold)
	return "、".join(words)


func _settle_reward(delta: float) -> void:
	if GameManager.boss_killed:
		GameManager.try_complete_campaign_victory()
	if reward_saved:
		return
	retry_timer = maxf(0.0, retry_timer - delta)
	if retry_timer <= 0.0:
		reward_saved = MetaProgress.award_formation_seal(GameManager.selected_stage_id) >= 0
		retry_timer = 2.0


# 上方任務列的第二行：現在該做什麼。
func next_action() -> String:
	if completed:
		return "三座都封好了"
	if not is_open():
		var wait := ceili(open_time() - GameManager.elapsed_time)
		return "封印石 %d 秒後出現" % wait if wait <= 15 else "先清怪，撿經驗升級"
	if captain_on:
		return "封印中，再撐 %d 秒" % seconds_left()
	if hold > 0.0:
		return "回到封印石旁，再撐 %d 秒" % seconds_left()
	return "走到封印石旁，就會開始封印"


func hint() -> String:
	return "封隙 3/3　完成" if completed else "封隙 %d/3　%s" % [step, next_action()]


func probe() -> Dictionary:
	return {"step": step, "open": is_open(), "anchor": anchor, "hold": hold, "captain_on": captain_on, "completed": completed, "placed": placed, "closed": closed.duplicate(), "phase": pressure.phase if is_instance_valid(pressure) else ""}


# 石頭的裂縫從大開、點亮第一把鎖、第二把，到三把鎖全亮封死，看圖就知道封到哪了。
func _draw_stones() -> void:
	for i in range(closed.size()):
		FIELD.lay(ground, "seal_3", closed[i], STONE_WIDTH)
	if not is_open() or _placed_step != step:
		return
	var rise := smoothstep(0.0, 1.0, clampf(_risen / RISE_SECONDS, 0.0, 1.0))
	var breath := 0.5 + 0.5 * sin(_pulse * 3.0)
	var glow := STONE_WIDTH * (2.0 + 0.25 * breath)
	ground.draw_texture_rect(GLOW, Rect2(anchor - Vector2.ONE * glow * 0.5, Vector2.ONE * glow), false, Color("ffc66d", (0.45 + 0.35 * breath) * rise) if captain_on else Color("74d8ff", (0.45 + 0.30 * breath) * rise))
	var width := STONE_WIDTH * (0.7 + 0.3 * rise)
	var along := clampf(hold / needed_seconds(), 0.0, 1.0) * 3.0
	var stage := mini(2, int(along))
	FIELD.lay(ground, "seal_%d" % stage, anchor, width, Color(1.1, 1.1, 1.1, rise))
	if along > float(stage):
		FIELD.lay(ground, "seal_%d" % (stage + 1), anchor, width, Color(1.1, 1.1, 1.1, (along - float(stage)) * rise))


# 封好的那一下，石頭中間炸開一道金光。
func _draw_light() -> void:
	if closed.is_empty() or _flash_time >= FLASH_SECONDS:
		return
	var t := _flash_time / FLASH_SECONDS
	var size := STONE_WIDTH * (0.9 + 1.5 * sqrt(t))
	light.draw_texture_rect(BURST, Rect2(closed.back() - Vector2.ONE * size * 0.5, Vector2.ONE * size), false, Color(1, 1, 1, 1.0 - t * t))
