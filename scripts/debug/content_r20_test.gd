extends SceneTree
const RELEASE_VERSION := preload("res://scripts/debug/release_version_contract.gd")

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	await process_frame
	var relay_script: GDScript = load("res://scripts/services/formation_relay.gd")
	var relay_src := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	_check(relay_script.FORMATION_SYNERGY_MEMBER == 1.8, "formation synergy gives members +80% damage")
	_check(relay_src.contains("synergy_active = correct and pressure.started and pressure.phase in [\"warning\",\"active\"]") and relay_src.contains("\tsettled = 0\n\tsynergy_active = false"), "synergy is on only while a warned or active wave is answered, and drops otherwise")
	var gm_src := FileAccess.get_file_as_string("res://scripts/autoload/game_manager.gd")
	_check(gm_src.contains("source.get(\"hero_id\") != null and source.get(\"is_leader\") == false") and gm_src.contains("multiplier *= float(tactical_director.relay.FORMATION_SYNERGY_MEMBER)"), "the bonus applies to members only, never the captain or pets")
	_check(relay_src.contains("return \"%s・陣形正確・隊員增傷 +80%%\" % pressure.status_text()") and relay_src.contains("・陣形正確・%s・隊員 +80%%\""), "the top bar says the members' bonus while it is on")
	var result_script: GDScript = load("res://scripts/ui/r4_result_screen.gd")
	var line: String = result_script.formation_read_line({"pressure_seconds": 60.0, "matched_seconds": 52.4, "wrong": 1, "fast_seals": 3, "slow_seals": 0})
	# R52: 封隙 replaces 封合 on the result line.
	# R94.3B：白話（「隊員協同 N 秒」→「隊員增傷 N 秒」，和戰鬥中「陣形正確・隊員增傷」同一說法），秒數不變。
	_check(line == "來襲時陣形對 87%・陣形不對扣血 1 次\n封隙：最快陣形 3 道・較慢 0 道・隊員增傷 52 秒", "the result reports how long the members fought with synergy")
	var catalog: GDScript = load("res://scripts/services/starting_build_catalog.gd")
	var gunner: Dictionary = catalog.node("crew_gunner")
	var escort: Dictionary = catalog.node("spec_escort")
	var step: Dictionary = catalog.node("spec_step")
	_check(str(gunner.get("cost_text", "")) == "隊長回能 100%→75%" and str(escort.get("cost_text", "")) == "移速 100%→88%；圓陣封正面封隙 6→7 秒" and str(step.get("cost_text", "")) == "換陣冷卻 4→7 秒", "build costs read as before → after values")
	var signed := 0
	for row in catalog.NODES:
		for key in ["benefit", "cost_text"]:
			var text := str(row.get(key, ""))
			if text.contains(" +") and text.ends_with("%") or text.contains(" -") and text.ends_with("%"):
				signed += 1
	_check(signed == 0, "no build text is left as a bare +N%/-N% change")
	var pressure_src := FileAccess.get_file_as_string("res://scripts/services/encounter_pressure.gd")
	_check(pressure_src.contains("if count > 1 and not wrong:") and pressure_src.contains("var text := answer_label(accepted)"), "two-answer badges drop the repeated 可用 caption; single and wrong keep it")
	_check(pressure_src.contains("draw_arc(target, 58.0, -PI * 0.5, -PI * 0.5 + TAU * left, 40, Color(\"ffe6a6\"), 4.0, true)") and pressure_src.contains("Enemy.reserve_plate_area(get_viewport().get_canvas_transform() * get_global_transform() * Rect2(target - Vector2.ONE * 62.0"), "landing rings get a countdown arc and keep name plates off them")
	_check(RELEASE_VERSION.is_consistent(), RELEASE_VERSION.label())
	if failures.is_empty():
		print("R20_REGRESSION status=PASS checks=%d" % checks)
	else:
		printerr("R20_REGRESSION status=FAIL checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
