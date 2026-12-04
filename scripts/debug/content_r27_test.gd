extends SceneTree
const RELEASE_VERSION := preload("res://scripts/debug/release_version_contract.gd")

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	await process_frame
	var catalog: GDScript = load("res://scripts/services/special_elite_catalog.gd")
	var base: Dictionary = catalog.make_config("shield", 40)
	var garden: Dictionary = catalog.apply_stage_variant(catalog.make_config("shield", 40), "garden")
	_check(str(garden.special_elite_name) == "荊盾重衛" and str(base.special_elite_name) == "星盾重衛", "the second stage fields its own elite names")
	_check(float(garden.speed) > float(base.speed) and str(garden.special_skill) == str(base.special_skill), "a stage changes the elite pressure but keeps its skill (and formation answer)")
	_check(catalog.apply_stage_variant(catalog.make_config("shield", 40), "moon").get("special_elite_name") == "星盾重衛", "the first stage keeps the original roster")
	var spawner_src := FileAccess.get_file_as_string("res://scripts/enemies/enemy_spawner.gd")
	_check(spawner_src.count("SPECIAL_ELITES.apply_stage_variant(SPECIAL_ELITES.make_config(") == 2, "both special and tactical elites take the stage variant")
	var result: GDScript = load("res://scripts/ui/r4_result_screen.gd")
	# R52: says what the catch-up does (the members damage bonus) instead of 隊員追擊.
	_check(result.catch_up_line({"catch_up_peak": 1.84, "catch_up_damage": 2310.4}) == "隊員傷害加成最高 ×1.8・多打 2310 HP", "the result explains the catch-up, its peak and the damage it added")
	_check(result.catch_up_line({"catch_up_peak": 1.0, "catch_up_damage": 0.0}) == "", "no catch-up line when it never triggered")
	var hud_src := FileAccess.get_file_as_string("res://scripts/ui/hud.gd")
	_check(hud_src.contains("var catch_up_tag := (\"｜隊員傷害 ×%.1f\" % catch_up) if catch_up >= 1.05 else \"\""), "the top bar names the catch-up while it is active")
	var gm_src := FileAccess.get_file_as_string("res://scripts/autoload/game_manager.gd")
	_check(gm_src.contains("catch_up_damage += amount * (1.0 - 1.0 / catch_up)") and gm_src.contains("\"catch_up_peak\": catch_up_peak, \"catch_up_damage\": catch_up_damage,"), "the catch-up damage is measured on real member hits and carried to the result")
	var result_src := FileAccess.get_file_as_string("res://scripts/ui/r4_result_screen.gd")
	_check(result_src.contains("rows.sort_custom(func(a, b): return float(a.get(\"damage\", 0.0)) > float(b.get(\"damage\", 0.0)))"), "the output tab lists heroes by damage dealt")
	# R51: the shrink loops moved into _fit_column; the gold lines stop at 11 px
	# (was 10) and whole lines move to 紀錄 instead of going smaller.
	# R93: the portrait column also gives up the ad row (ad_row, 0 when the ad button is hidden).
	_check(result_src.contains("var tab_cap:=minf(size.y-226-ad_row,size.y-108-ad_row-4-record_room-50)") and result_src.contains("_fit_column(left_w,left_w,tab_cap-58.0,0.0,size.y-300-ad_row)") and result_src.contains("if gain_font>GOLD_MIN_FONT:gain_font-=1") and int(load("res://scripts/ui/r4_result_screen.gd").GOLD_MIN_FONT) >= 11, "the portrait gain lines shrink to fit instead of running under the tabs")
	_check(result_src.contains("_fit_column(left_w,left_w-8,column_bottom-56.0,2.0,INF,24.0)") and result_src.contains("elif summary_font>SUMMARY_MIN_FONT:summary_font-=1") and result_src.contains("_place(progress_label,20,gain_y+gain_h+2,left_w-8,maxf(18.0,progress_line_h))"), "the landscape left column shrinks gain then summary until the progress line fits above the footer")
	_check(RELEASE_VERSION.is_consistent(), RELEASE_VERSION.label())
	if failures.is_empty():
		print("R27_REGRESSION status=PASS checks=%d" % checks)
	else:
		printerr("R27_REGRESSION status=FAIL checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
