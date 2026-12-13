extends SceneTree

## R94.3 整合：A、B 兩條線都把字改白話，同一件事要用同一個說法。
## 1. 羈絆（兩位英雄同隊就有的加成）：升級卡副資訊、戰場大橫幅寫「羈絆」，和結算「羈絆收益」、主選單說明「羈絆」、
##    出擊整備分頁「羈絆」同一個詞；卡上不再出現「同隊加成」「連動」。
## 2. 封隙後的反擊秒數：換陣卡寫「較慢 N 秒・反擊 M 秒」，和戰報「較慢陣形・反擊 M 秒」同一個詞、同一個秒數；
##    任務列在反擊時寫「反擊增傷」，不寫「對陣」。
## 3. 主選單說明：不寫「錯陣」「對陣」「質變」「Boss」，改成和結算、升級卡、任務列一樣的「陣形不對」「陣形對了」
##    「新效果等級」「傷害強化」「最終頭目／頭目」。
## 4. 遠征任務「不破的陣線」：不寫「錯陣反噬」，改成和結算一樣的「陣形不對扣血 0 次」。
## 舊寫法（f4a43b5）：升級卡與大橫幅「同隊加成」、換陣卡「增傷 10 秒」、任務列「對陣反擊增傷」、
## 說明「錯陣會扣血，對陣…」「質變等級」「擊敗 Boss」、遠征「沒有錯陣反噬」。

const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FIXTURES := preload("res://scripts/debug/content_r51_fixtures.gd")

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var evidence := {}
var _meta_path := ""
var _campaign_path := ""


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(600.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	_meta_path = "user://r94_3i_words_meta_%d.cfg" % Time.get_ticks_usec()
	_campaign_path = "user://r94_3i_words_campaign_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(_meta_path, true)
	gm.campaign_save_path = _campaign_path
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	await _bond_words()
	_counter_words()
	await _guide_words()
	_expedition_words()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	for path in [_meta_path, _campaign_path]:
		for suffix in ["", ".r3-backup", ".r3-journal", ".bak", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(path + suffix)
	print("R94_3I_WORDS_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view


static func _texts(node: Node) -> String:
	var out := PackedStringArray()
	for c in node.find_children("*", "Control", true, false):
		if c is Label:
			out.append((c as Label).text)
		elif c is Button:
			out.append((c as Button).text)
		elif c is RichTextLabel:
			out.append((c as RichTextLabel).get_parsed_text())
	return "\n".join(out)


# 1. 羈絆
func _bond_words() -> void:
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 94392
	gm.system_pause_owners.clear()
	paused = false
	var view := _view(Vector2i(1280, 720))
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	arena.get_node("EnemySpawner").set_process(false)
	gm.auto_upgrade_enabled = true
	gm.next_shop_time = 1.0e9
	var squad: Node = gm.squad_manager
	var squad_script: GDScript = load("res://scripts/heroes/squad_manager.gd")
	var bond_names: Array[String] = []
	for definition in squad_script.BOND_DEFINITIONS:
		bond_names.append(str(definition.get("name", "")))
	var heroes: Array = []
	for hero_data in squad.get("squad_data").get("available_heroes"):
		if hero_data != null:
			heroes.append(str(hero_data.get("id")))
	var banners: Array[String] = []
	for hero_id in heroes.slice(0, 8):
		squad.recruit_hero(str(hero_id))
		var banner := str(squad.get("bond_reveal_text"))
		if banner != "" and not banners.has(banner):
			banners.append(banner)
	gm.level = 7
	await _frames(2)
	evidence["banners"] = banners
	_check(not banners.is_empty(), "recruiting two teams shows a bond banner")
	for banner in banners:
		_check(banner.begins_with("羈絆「") and not banner.contains("同隊加成") and not banner.contains("連動"), "the bond banner says 羈絆 like the result and the guide (%s)" % banner.replace("\n", "/"))
	var preview: GDScript = load("res://scripts/services/upgrade_preview.gd")
	var pool: Array = squad.build_upgrade_pool(gm.PLAYER_UPGRADE_POOL.duplicate(true))
	var bond_lines: Array[String] = []
	var bad: Array[String] = []
	for option in pool:
		for line in str(preview.card_secondary_text(option)).split("\n"):
			var names_bond := false
			for bond_name in bond_names:
				if bond_name != "" and line.contains("「" + bond_name + "」"):
					names_bond = true
			if not names_bond:
				continue
			if not bond_lines.has(line):
				bond_lines.append(line)
			if not line.begins_with("羈絆") or line.contains("同隊加成") or line.contains("連動"):
				bad.append(line)
	evidence["card_bond_lines"] = bond_lines.slice(0, 4)
	_check(bond_lines.size() >= 2, "upgrade cards name the bonds (%d lines)" % bond_lines.size())
	_check(bad.is_empty(), "every bond line on an upgrade card starts with 羈絆 (%s)" % str(bad.slice(0, 3)))
	gm.waiting_for_upgrade = false
	gm.game_running = false
	gm.system_pause_owners.clear()
	paused = false
	view.queue_free()
	await _frames(2)
	# 結算、出擊整備、主選單說明用的就是「羈絆」（這裡確認統一的對象沒有改掉）。
	var result_src := FileAccess.get_file_as_string("res://scripts/ui/r4_result_screen.gd")
	var prep_src := FileAccess.get_file_as_string("res://scripts/ui/r4_build_preparation.gd")
	_check(result_src.contains("羈絆收益・%s已生效") and prep_src.contains("隊員／羈絆／專精共選一個"), "the result and the preparation page call it 羈絆")


# 2. 反擊秒數
func _counter_words() -> void:
	var relay_script: GDScript = load("res://scripts/services/formation_relay.gd")
	var pressure_script: GDScript = load("res://scripts/services/encounter_pressure.gd")
	var catalog: GDScript = load("res://scripts/services/starting_build_catalog.gd")
	gm.active_starting_node = ""
	var rows := []
	for kind in ["front", "pincer", "artillery"]:
		var secondary := str(catalog.SECONDARY.get(kind, ""))
		if secondary == "":
			continue
		var card := str(relay_script.switch_card_for(kind, secondary))
		var warning := str(pressure_script.choice_text(kind, ""))
		var seconds := int(catalog.counter_seconds("", kind, secondary))
		rows.append([card, warning])
		var word := "反擊 %d 秒" % seconds
		_check(card.contains("較慢") and card.ends_with(word), "the slower formation's switch card says 「%s」 (%s)" % [word, card])
		_check(warning.ends_with("較慢陣形・" + word), "the battle log says the same 「%s」 (%s)" % [word, warning])
		_check(not card.contains("增傷"), "the switch card does not call the counter 增傷 (%s)" % card)
	evidence["counter"] = rows
	var relay: Node = relay_script.new()
	gm.elapsed_time = 999.0
	relay.set("counter_timer", 5.0)
	var bar := str(relay.next_action())
	evidence["top_bar_counter"] = bar
	_check(bar.begins_with("反擊增傷 +20%") and not bar.contains("對陣"), "the mission bar says 反擊增傷 without 對陣 (%s)" % bar)
	relay.free()
	gm.elapsed_time = 0.0


# 3. 主選單說明
func _guide_words() -> void:
	var view := _view(Vector2i(390, 844))
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(8)
	menu._show_panel("guide")
	await _frames(3)
	var text := _texts(menu.get("side_content"))
	evidence["guide_length"] = text.length()
	_check(text.contains("「三陣封隙」") and text.contains("「進化」"), "the guide page opens")
	for word in ["錯陣", "對陣", "質變", "Boss"]:
		_check(not text.contains(word), "the guide no longer says 「%s」" % word)
	for word in ["陣形不對會扣血", "陣形對了", "新效果等級", "傷害強化", "打倒最終頭目之後", "頭目必掉傳說", "特定成員同隊會啟用羈絆"]:
		_check(text.contains(word), "the guide says 「%s」 like the other screens" % word)
	menu.queue_free()
	view.queue_free()
	await _frames(2)


# 4. 遠征任務
func _expedition_words() -> void:
	var catalog: GDScript = load("res://scripts/services/expedition_catalog.gd")
	var found := ""
	for mission in catalog.MISSIONS:
		if str(mission.get("id", "")) == "moon_mastery":
			found = str(mission.get("description", ""))
	evidence["moon_mastery"] = found
	_check(found.contains("陣形不對扣血 0 次") and not found.contains("錯陣") and not found.contains("反噬"), "the clean-seal mission uses the result's words (%s)" % found)
	# 結算頁用的就是「陣形不對扣血 N 次」。
	var screen: CanvasLayer = load("res://scripts/ui/stage_victory_screen.gd").new()
	var view := _view(Vector2i(1280, 720))
	view.add_child(screen)
	screen.show_summary(FIXTURES.escort_victory())
	var shown := _texts(screen.root)
	_check(shown.contains("陣形不對扣血"), "the result page says 陣形不對扣血")
	view.queue_free()


func _finish() -> void:
	if failures.is_empty():
		print("R94_3I_WORDS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3I_WORDS_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 60))])
	quit(0 if failures.is_empty() else 1)
