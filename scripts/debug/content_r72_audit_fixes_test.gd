extends SceneTree
const RELEASE_VERSION := preload("res://scripts/debug/release_version_contract.gd")

const AD_REWARDS := preload("res://scripts/services/ad_reward_catalog.gd")
const GACHA_OVERLAY := preload("res://scripts/ui/gacha_reveal_overlay.gd")
const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Verify orientation and version string
	# R101：行動版以左右橫向旋轉遊玩。
	var orient := int(ProjectSettings.get_setting("display/window/handheld/orientation", 0))
	_check(orient == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "handheld orientation is 4 (SENSOR_LANDSCAPE), got %d" % orient)
	_check(RELEASE_VERSION.is_consistent(), RELEASE_VERSION.label())

	# 2. Verify all 5 pre-baked biome BGM WAV files exist & load as looping AudioStreamWAV
	var am := root.get_node("AudioManager")
	for key in ["bgm_grove", "bgm_forge", "bgm_storm", "bgm_ruins", "bgm_boss"]:
		var path := "res://assets/audio/%s.wav" % key
		_check(FileAccess.file_exists(path), "pre-baked BGM file exists: %s" % path)
		var stream: AudioStream = am._get_or_build_bgm_stream(key)
		_check(stream is AudioStreamWAV and (stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "pre-baked BGM %s loads with LOOP_FORWARD" % key)
	am.set_ad_audio_paused(true)
	_check(am.ad_audio_paused, "AudioManager.set_ad_audio_paused(true) pauses audio for ads")
	am.set_ad_audio_paused(false)
	_check(not am.ad_audio_paused, "AudioManager.set_ad_audio_paused(false) resumes audio")

	# 3. Verify GachaRevealOverlay mobile scaling, resize reflow, and 400ms skip guard
	var sample_results := []
	for i in range(10):
		sample_results.append({"id": "r_%d" % i, "rarity": "SSR" if i == 0 else "R", "name": "測試聖物%d" % i, "category_label": "聖物", "is_new": true, "level": 1})
	root.size = Vector2i(393, 852)
	await process_frame
	var ov: CanvasLayer = GACHA_OVERLAY.present(self, sample_results, "十連測試")
	await process_frame
	_check(ov != null and ov._cards_grid.columns == 2, "GachaRevealOverlay uses 2 columns on portrait phone")
	root.size = Vector2i(1280, 720)
	ov._apply_layout()
	await process_frame
	_check(ov._cards_grid.columns == 5, "GachaRevealOverlay reflows to 5 columns on wide landscape")
	# Click once to skip animation -> immediate second click must be guarded (<400ms)
	ov._on_action_pressed()
	_check(ov._revealed_all and is_instance_valid(ov) and not ov.is_queued_for_deletion(), "First click skips animation without closing")
	ov._on_action_pressed()
	_check(not ov.is_queued_for_deletion(), "Immediate double-tap within 400ms does not accidentally close overlay")
	ov.queue_free()
	await process_frame

	# 4. Verify Scheme A independent Ad daily caps, persistence, and honest non-SDK button label
	var meta := root.get_node("MetaProgress")
	var save_path := "user://r72_audit_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	_check(AD_REWARDS.DAILY_SUPPLY_CAP == 3, "Ad daily supply box cap is 3")
	_check(meta.remaining_ad_rewards_today() == 3, "Fresh save starts with 3 remaining daily supply boxes")
	_check(not AD_REWARDS.offer_button_label(3).contains("觀看廣告"), "Non-SDK mode does not use misleading '觀看廣告' wording")
	for oid in ["ad_supply_gold", "ad_supply_shards", "ad_supply_tickets"]:
		var res: Dictionary = meta.claim_ad_reward(oid)
		_check(bool(res.get("ok", false)), "Supply box claim %s succeeds" % oid)
	_check(meta.remaining_ad_rewards_today() == 0, "Remaining supply boxes is 0 after claiming all 3")
	var dup: Dictionary = meta.claim_ad_reward("ad_supply_shards")
	_check(not bool(dup.get("ok", true)) and str(dup.get("reason", "")) in ["claimed_today", "daily_cap"], "Re-claiming supply box is blocked")
	_check(meta.remaining_ad_quota("revive") == 5 and meta.remaining_ad_quota("gacha_limited") == 3, "Independent channels remain intact when supply boxes are exhausted")
	meta.load_progress()
	_check(meta.remaining_ad_rewards_today() == 0, "Daily supply box cap persists across save/load")
	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)

	# 5. Verify v2.0 Decision A1 purified HUD hides mid-battle lobby buttons & keeps Pause >= 44px
	MOBILE_TUNING.set_device_hints_override_for_tests({"mobile_os": true, "native_form_factor": "phone", "ua_phone": true, "has_touch": true})
	var hud_scene: PackedScene = load("res://scenes/ui/HUD.tscn")
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	root.size = Vector2i(393, 852)
	await process_frame
	hud._apply_responsive_layout()
	await process_frame
	_check(not hud.hud_village_button.visible and not hud.hud_gacha_button.visible and not hud.hud_ad_button.visible, "Purified battle HUD hides mid-combat lobby buttons (Decision A1)")
	_check(hud.pause_button.visible and hud.pause_button.size.y >= 44.0, "HUD pause button stays visible and >= 44px on iPhone 16")
	hud.queue_free()
	MOBILE_TUNING.set_device_hints_override_for_tests({})

	print("R72_AUDIT_FIXES_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
