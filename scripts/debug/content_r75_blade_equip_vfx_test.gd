extends SceneTree

const EQUIP_VISUAL := preload("res://scripts/services/hero_equipment_visual_catalog.gd")
const SSS_VFX := preload("res://scripts/vfx/sss_elemental_vfx.gd")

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
	var save_path := "user://r75_blade_equip_vfx_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Verify Equipment Visual Catalog resolves SSS Core + Light Guard + Boots + Spirit Companions
	meta.relic_levels["sss_dark_reaper"] = 1
	meta.relic_levels["sss_light_paladin"] = 1
	meta.relic_levels["ad_gear_wings_horizon"] = 1
	meta.relic_levels["sss_dark_emperor"] = 1
	meta.relic_levels["ad_pet_star_dragon"] = 1
	meta.gacha_gear_equipped.assign(["sss_dark_reaper", "sss_light_paladin", "ad_gear_wings_horizon"])
	meta.gacha_followers_equipped.assign(["sss_dark_emperor", "ad_pet_star_dragon"])

	var prof := EQUIP_VISUAL.resolve_from_meta(meta)
	_check(bool(prof.has_core) and str(prof.core_element) == "dark" and float(prof.core_scale) >= 1.35, "SSS dark core weapon resolves to dark blade with >=1.35x scale")
	_check(bool(prof.has_guard) and str(prof.guard_style) == "angel_wings", "SSS light guard armor resolves to angel_wings visual style")
	_check(bool(prof.has_boots), "Equipped boots gear resolves to boots visual trail")
	_check((prof.companions as Array).size() == 2, "Equipped SSS/Limited pets resolve as 2 orbiting spirit companions")

	# 2. Verify PlayerVisual live-binds equipment rig & blade flash
	var dummy_hero := Node2D.new()
	dummy_hero.set_meta("test_dummy", true)
	var pv_script: GDScript = load("res://scripts/player/player_visual.gd")
	var pv: Node2D = pv_script.new()
	dummy_hero.add_child(pv)
	root.add_child(dummy_hero)
	await process_frame
	var state: Dictionary = pv.get_equipment_visual_state()
	_check(bool(state.get("has_core", false)) and bool(state.get("has_guard", false)), "PlayerVisual reflects live equipped core & guard gear")
	pv.trigger_equipped_blade_flash(Vector2.RIGHT)
	_check(pv._blade_flash_timer > 0.15, "PlayerVisual triggers equipped blade swing flash")
	dummy_hero.queue_free()

	# 3. Verify Dark SSS, Light SSS, and Crescent Slash Flash VFX spawn & draw cleanly
	var host := Node2D.new()
	root.add_child(host)
	var fx_dark := SSS_VFX.spawn_sss_burst(host, Vector2(100, 100), "dark", 260.0)
	var fx_light := SSS_VFX.spawn_sss_burst(host, Vector2(200, 100), "light", 270.0)
	var fx_slash := SSS_VFX.spawn_slash_flash(host, Vector2(150, 150), Vector2.RIGHT, Color(0.84, 0.36, 1.0), 1.38)
	await process_frame
	_check(is_instance_valid(fx_dark) and is_instance_valid(fx_light) and is_instance_valid(fx_slash), "Dark SSS, Light SSS, and Crescent Slash VFX spawn cleanly")
	host.queue_free()

	# 4. Verify Projectile script contains crescent blade-wave renderer
	var proj_src := FileAccess.get_file_as_string("res://scripts/projectiles/projectile.gd")
	_check(proj_src.contains("func _draw_cel_blade_wave()"), "Projectile implements crescent blade-wave renderer for Captain")

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R75_BLADE_EQUIP_VFX_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
