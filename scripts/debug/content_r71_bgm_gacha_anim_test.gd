extends SceneTree

const GACHA_REVEAL := preload("res://scripts/ui/gacha_reveal_overlay.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var am := root.get_node("AudioManager")
	var orig_path: String = am.save_path
	am.save_path = "user://r71_audio_test_%d.cfg" % Time.get_ticks_usec()

	# 1. Per-map BGM routing & seamless looping synth streams
	_check(am.bgm_key_for_context("garden", "") == "bgm_grove", "garden routes to bgm_grove")
	_check(am.bgm_key_for_context("ember", "") == "bgm_forge", "ember routes to bgm_forge")
	_check(am.bgm_key_for_context("storm", "") == "bgm_storm", "storm routes to bgm_storm")
	_check(am.bgm_key_for_context("dunes", "") == "bgm_ruins", "dunes routes to bgm_ruins")
	_check(am.bgm_key_for_context("moon", "world_boss") == "bgm_boss", "world_boss routes to bgm_boss")
	for key in ["bgm_grove", "bgm_forge", "bgm_storm", "bgm_ruins", "bgm_boss"]:
		var wav: AudioStreamWAV = am._make_biome_bgm_stream(key)
		_check(wav != null and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.data.size() > 100000, "Seamless looping BGM built: " + key)

	# 2. Gacha SFX synth generation
	for sfx in ["gacha_roll", "gacha_ssr", "gacha_sr", "gacha_open"]:
		var wav: AudioStreamWAV = am._make_combat_synth_stream(sfx)
		_check(wav != null and wav.data.size() > 1000, "Gacha SFX built: " + sfx)

	# 3. Independent music_enabled / sfx_enabled toggle persistence + HUD Settings sync
	am.set_music_enabled(false)
	am.set_sfx_enabled(false)
	am._load_settings()
	_check(am.music_enabled == false and am.sfx_enabled == false, "music_enabled & sfx_enabled persist false")
	var hud_scene: PackedScene = load("res://scenes/ui/HUD.tscn")
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	_check(hud.pause_music_check != null and hud.pause_sfx_check != null, "HUD Settings has Music and SFX toggles")
	_check(hud.pause_music_check.button_pressed == false and hud.pause_sfx_check.button_pressed == false, "HUD toggles sync with AudioManager")
	am.set_music_enabled(true)
	am.set_sfx_enabled(true)
	am.save_path = orig_path
	hud.queue_free()
	await process_frame

	# 4. Gacha Summon Animation overlay present, skip, and close
	var sample_results: Array = [
		{"id": "moon_crown", "category_label": "聖物", "name": "蒼月星冕", "rarity": "SSR", "is_new": true, "level": 1},
		{"id": "bloom_lantern", "category_label": "聖物", "name": "月華靈燈", "rarity": "SR", "is_new": false, "level": 2},
	]
	var ov := GACHA_REVEAL.present(self, sample_results, "2 連抽")
	await process_frame
	_check(ov != null and ov.find_child("SummonPortalRing", true, false) != null, "GachaRevealOverlay portal ring rendered")
	_check(ov._card_nodes.size() == 2, "GachaRevealOverlay created cards for all results")
	ov._on_action_pressed() # Skip animation -> reveal all
	await process_frame
	_check(ov._revealed_all == true and ov._cards_scroll.visible == true, "Tapping skip reveals all cards immediately")
	ov._on_action_pressed() # Close
	await process_frame

	print("R71_BGM_GACHA_ANIM_TEST checks=%d failures=%s" % [checks, str(failures)])
	quit(0 if failures.is_empty() else 1)
