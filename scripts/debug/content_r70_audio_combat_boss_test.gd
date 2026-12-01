extends SceneTree

const ELITES := preload("res://scripts/services/special_elite_catalog.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Verify AudioManager pool expansion, pitch variance, and 4 new combat synth SFX
	var am := root.get_node("AudioManager")
	_check(am.PLAYER_POOL_SIZE >= 18, "AudioManager SFX pool expanded >= 18 (got %d)" % am.PLAYER_POOL_SIZE)
	_check(am.PITCH_JITTER_SFX.has("hit") and am.PITCH_JITTER_SFX.has("enemy_shot"), "Combat pitch jitter configured")
	for kind in ["boss_volley", "boss_phase", "elite_cast", "enemy_shot"]:
		var wav: AudioStreamWAV = am._make_combat_synth_stream(kind)
		_check(wav != null and wav.data.size() > 1000, "Synth SFX generated cleanly: " + kind)

	# 2. Verify 9 Special Elite archetypes including 3 new R70 elites
	var profiles := ELITES.get_profiles()
	_check(profiles.size() == 9, "Special elite catalog expanded to 9 archetypes (got %d)" % profiles.size())
	for eid in ["void_sniper", "quake_brute", "arc_weaver"]:
		var cfg := ELITES.make_config(eid, 120)
		_check(not cfg.is_empty() and str(cfg.special_elite_id) == eid, "New R70 elite config builds cleanly: " + eid)

	# 3. Verify Map Boss Phase-2 aimed pressure shots & new boss patterns
	var enemy_scene: PackedScene = load("res://scenes/enemies/Enemy.tscn")
	var boss := enemy_scene.instantiate()
	root.add_child(boss)
	await process_frame
	boss.is_boss = true
	boss.boss_pattern = "moon_cross"
	boss.boss_phase_two_triggered = false
	boss.boss_volley_index = 0
	var p1_count: int = boss._boss_shot_plan().size()
	boss.boss_phase_two_triggered = true
	var p2_count: int = boss._boss_shot_plan().size()
	_check(p2_count == p1_count + 2, "Map Boss Phase 2 adds 2 aimed pressure shots on even volleys (%d -> %d)" % [p1_count, p2_count])
	boss.boss_pattern = "void_vortex"
	_check(boss._boss_shot_plan().size() >= 14, "New void_vortex boss pattern fires >= 14 shots in Phase 2")
	boss.boss_pattern = "celestial_nova"
	_check(boss._boss_shot_plan().size() >= 24, "New celestial_nova boss pattern fires >= 24 shots in Phase 2")
	boss.queue_free()

	print("R70_AUDIO_COMBAT_BOSS_TEST checks=%d failures=%s" % [checks, str(failures)])
	quit(0 if failures.is_empty() else 1)
