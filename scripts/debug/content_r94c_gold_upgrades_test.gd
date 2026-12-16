extends SceneTree

## R94C 加金幣用途：金幣跨局累積，卻只有局內商亭（8～28）和召喚（80／120）能花，幾萬金幣花不掉（試玩報告第 8 點）。
## 主選單加「金幣強化」：隊伍生命、隊伍攻擊、拾取範圍三條，價格每級 ×1.25，各 20 級。
## 量：
## 1. 價格表、效果、上限照 docs/OPTIM_PLAN_R94C.md。
## 2. 錢不夠不能買、不扣錢；買了扣對數目、錢包存檔跟著變；戰鬥中不能買；滿級不能再買。
## 3. 強化走天賦加成的路：get_relic_bonuses() 增加、生命／傷害倍率與拾取加成增加，
##    GameManager.apply_current_meta_progress_to_member() 套到隊員、get_outgoing_damage_multiplier() 跟著變。
## 4. 有「繼續上次戰鬥」存檔時買強化，那份存檔的金幣同步扣掉（恢復戰鬥不會把錢拿回來）。
## 5. 舊存檔（沒有 r94c 欄位、錢包 12,345）載入後三條 0 級、金幣不變；存讀檔後等級不變。
## 6. 主選單 7 種裝置：「金幣強化」入口看得到、≥44px、不重疊、不蓋主角的臉；打開後錢包與三顆強化鈕都在第一屏，
##    字 ≥12px、鈕 ≥44px；真的按下去會升級、扣錢。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const CATALOG_PATH := "res://scripts/services/gold_upgrade_catalog.gd"
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const TABLET := {"mobile_os": false, "ua_mobile": true, "ua_phone": false, "ua_tablet": true, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DEVICES := [
	{"size": Vector2i(390, 844), "tablet": false}, {"size": Vector2i(360, 800), "tablet": false},
	{"size": Vector2i(844, 390), "tablet": false}, {"size": Vector2i(915, 412), "tablet": false},
	{"size": Vector2i(667, 375), "tablet": false},
	{"size": Vector2i(1024, 1366), "tablet": true}, {"size": Vector2i(1366, 1024), "tablet": true},
]
const KEY_ART_SIZE := Vector2(1672.0, 941.0)
const KNIGHT_FACE := Rect2(0.405, 0.27, 0.075, 0.21)
const SWORDSMAN_FACE := Rect2(0.535, 0.30, 0.145, 0.23)
## 計畫裡的價格表：第 1、2、3、5、10、15、20 級與全部買滿。
const PRICE_TABLE := {
	"gold_hp": {"first": [300, 380, 470], "l5": 730, "l10": 2240, "l15": 6820, "l20": 20820, "total": 102900, "cap": 0.30},
	"gold_attack": {"first": [400, 500, 630], "l5": 980, "l10": 2980, "l15": 9090, "l20": 27760, "total": 137190, "cap": 0.20},
	"gold_pickup": {"first": [200, 250, 310], "l5": 490, "l10": 1490, "l15": 4550, "l20": 13880, "total": 68580, "cap": 60.0},
}

var meta: Node
var gm: Node
var checks := 0
var failures: Array[String] = []
var _save_path := ""
var _campaign_path := ""
var _old_campaign_path := ""


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(900.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	meta = root.get_node("MetaProgress")
	gm = root.get_node("GameManager")
	_save_path = "user://r94c_gold_meta_%d.cfg" % Time.get_ticks_usec()
	_campaign_path = "user://r94c_gold_campaign_%d.cfg" % Time.get_ticks_usec()
	_old_campaign_path = str(gm.campaign_save_path)
	gm.campaign_save_path = _campaign_path
	gm.game_running = false
	meta.debug_use_save_path(_save_path, true)
	_set_wallet(0)
	var has_feature := meta.has_method("buy_gold_upgrade") and meta.has_method("gold_upgrade_rows") and ResourceLoader.exists(CATALOG_PATH)
	_check(has_feature, "MetaProgress has the gold upgrade shop (buy_gold_upgrade / gold_upgrade_rows) and its catalog")
	if has_feature:
		_check_catalog()
		_check_buying()
		_check_bonus_path()
		_check_snapshot()
		_check_old_save()
		await _check_menu()
	else:
		await _check_menu_entry_only()
	_cleanup()
	_finish()


func _set_wallet(amount: int) -> void:
	gm.wallet_gold = amount
	gm.gold = amount
	gm._save_campaign()


func _saved_wallet() -> int:
	var file := ConfigFile.new()
	if file.load(_campaign_path) != OK:
		return -1
	return int(file.get_value("campaign", "wallet_gold", -1))


func _check_catalog() -> void:
	var catalog: Script = load(CATALOG_PATH)
	_check(int(catalog.MAX_LEVEL) == 20, "every track has 20 levels")
	var grand := 0
	for tid in PRICE_TABLE:
		var want: Dictionary = PRICE_TABLE[tid]
		var first: Array = want.first
		for i in range(first.size()):
			_check(int(catalog.cost(tid, i)) == int(first[i]), "%s level %d costs %d (got %d)" % [tid, i + 1, int(first[i]), int(catalog.cost(tid, i))])
		_check(int(catalog.cost(tid, 4)) == int(want.l5), "%s level 5 costs %d" % [tid, int(want.l5)])
		_check(int(catalog.cost(tid, 9)) == int(want.l10), "%s level 10 costs %d" % [tid, int(want.l10)])
		_check(int(catalog.cost(tid, 14)) == int(want.l15), "%s level 15 costs %d" % [tid, int(want.l15)])
		_check(int(catalog.cost(tid, 19)) == int(want.l20), "%s level 20 costs %d" % [tid, int(want.l20)])
		_check(int(catalog.cost(tid, 20)) == 0, "%s has nothing to buy after level 20" % tid)
		_check(int(catalog.total_cost(tid)) == int(want.total), "%s costs %d to max (got %d)" % [tid, int(want.total), int(catalog.total_cost(tid))])
		_check(absf(float(catalog.cap(tid)) - float(want.cap)) < 0.0001, "%s caps at %s" % [tid, str(want.cap)])
		for lv in range(1, 20):
			_check(int(catalog.cost(tid, lv)) > int(catalog.cost(tid, lv - 1)), "%s price rises every level (%d)" % [tid, lv])
		grand += int(catalog.total_cost(tid))
	_check(grand == 308670, "all three tracks cost 308,670 gold to max (got %d)" % grand)
	_check(str(catalog.format_gold(29131)) == "29,131" and str(catalog.format_gold(300)) == "300", "gold amounts show thousands separators")


func _check_buying() -> void:
	meta.debug_use_save_path(_save_path, true)
	_set_wallet(0)
	for row in meta.gold_upgrade_rows():
		_check(int(row.level) == 0, "fresh save: %s starts at level 0" % str(row.id))
	var poor: Dictionary = meta.buy_gold_upgrade("gold_hp")
	_check(not bool(poor.ok) and str(poor.get("reason", "")) == "gold" and int(poor.get("short", 0)) == 300, "no gold: buying fails and says 300 short")
	_check(int(gm.wallet_gold) == 0 and meta.gold_upgrade_level("gold_hp") == 0, "no gold: nothing charged, level unchanged")
	_set_wallet(5000)
	var res: Dictionary = meta.buy_gold_upgrade("gold_hp")
	_check(bool(res.ok) and int(res.level) == 1 and int(res.cost) == 300, "5,000 gold: 隊伍生命 level 1 for 300")
	_check(int(gm.wallet_gold) == 4700 and int(gm.gold) == 4700, "wallet drops by exactly 300 (now %d)" % int(gm.wallet_gold))
	_check(_saved_wallet() == 4700, "the wallet file is saved with 4,700 (got %d)" % _saved_wallet())
	var res2: Dictionary = meta.buy_gold_upgrade("gold_hp")
	_check(bool(res2.ok) and int(res2.cost) == 380 and int(gm.wallet_gold) == 4320, "second level costs 380")
	gm.game_running = true
	var in_run: Dictionary = meta.buy_gold_upgrade("gold_attack")
	gm.game_running = false
	_check(not bool(in_run.ok) and str(in_run.get("reason", "")) == "in_run" and int(gm.wallet_gold) == 4320, "cannot buy during a battle, nothing charged")
	meta.load_progress()
	_check(meta.gold_upgrade_level("gold_hp") == 2, "levels survive save and load")
	# 滿級
	meta.gold_upgrade_levels["gold_pickup"] = 19
	meta.save_progress()
	_set_wallet(100000)
	var top: Dictionary = meta.buy_gold_upgrade("gold_pickup")
	_check(bool(top.ok) and int(top.level) == 20 and int(top.cost) == 13880, "level 20 of 拾取範圍 costs 13,880")
	var over: Dictionary = meta.buy_gold_upgrade("gold_pickup")
	_check(not bool(over.ok) and str(over.get("reason", "")) == "max" and int(gm.wallet_gold) == 100000 - 13880, "cannot go past level 20, nothing charged")
	meta.gold_upgrade_levels["gold_pickup"] = 40
	meta.save_progress()
	meta.load_progress()
	_check(meta.gold_upgrade_level("gold_pickup") == 20, "a corrupted level above 20 loads as 20")


func _make_member() -> Node:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar max_hp := 200.0\nvar current_hp := 200.0\nvar pickup_radius := 80.0\n"
	script.reload()
	var member := Node.new()
	member.set_script(script)
	root.add_child(member)
	return member


func _check_bonus_path() -> void:
	meta.debug_use_save_path(_save_path, true)
	_set_wallet(0)
	var base: Dictionary = meta.get_relic_bonuses()
	var hp0: float = meta.get_max_hp_multiplier()
	var dmg0: float = meta.get_damage_multiplier()
	var pick0: float = meta.get_pickup_radius_bonus()
	var out0: float = gm.get_outgoing_damage_multiplier()
	var member0 := _make_member()
	gm.apply_current_meta_progress_to_member(member0)
	var member_hp0 := float(member0.max_hp)
	var member_pick0 := float(member0.pickup_radius)
	meta.gold_upgrade_levels = {"gold_hp": 10, "gold_attack": 10, "gold_pickup": 10}
	meta.save_progress()
	var boosted: Dictionary = meta.get_relic_bonuses()
	_check(absf(float(boosted.max_hp) - float(base.max_hp) - 0.15) < 0.0001, "10 levels add +15% max HP to the talent bonus pool")
	_check(absf(float(boosted.damage) - float(base.damage) - 0.10) < 0.0001, "10 levels add +10% damage to the talent bonus pool")
	_check(absf(float(boosted.pickup) - float(base.pickup) - 30.0) < 0.0001, "10 levels add +30 pickup range to the talent bonus pool")
	var hp_ratio: float = meta.get_max_hp_multiplier() / hp0
	var want_hp := (1.0 + float(base.max_hp) + 0.15) / (1.0 + float(base.max_hp))
	_check(absf(hp_ratio - want_hp) < 0.001, "max HP multiplier grows %.3fx (got %.3fx)" % [want_hp, hp_ratio])
	var dmg_ratio: float = meta.get_damage_multiplier() / dmg0
	var want_dmg := (1.0 + float(base.damage) + 0.10) / (1.0 + float(base.damage))
	_check(absf(dmg_ratio - want_dmg) < 0.001, "damage multiplier grows %.3fx (got %.3fx)" % [want_dmg, dmg_ratio])
	_check(absf(meta.get_pickup_radius_bonus() - pick0 - 30.0) < 0.001, "pickup bonus grows by 30")
	var out_ratio: float = gm.get_outgoing_damage_multiplier() / out0
	_check(absf(out_ratio - want_dmg) < 0.001, "GameManager outgoing damage grows %.3fx (got %.3fx)" % [want_dmg, out_ratio])
	var member1 := _make_member()
	gm.apply_current_meta_progress_to_member(member1)
	_check(absf(float(member1.max_hp) / member_hp0 - want_hp) < 0.001, "a squad member's max HP grows %.3fx when the run applies meta progress (%.1f → %.1f)" % [want_hp, member_hp0, float(member1.max_hp)])
	_check(absf(float(member1.pickup_radius) - member_pick0 - 30.0) < 0.001, "a squad member's pickup range grows by 30 (%.1f → %.1f)" % [member_pick0, float(member1.pickup_radius)])
	meta.gold_upgrade_levels = {"gold_hp": 20, "gold_attack": 20, "gold_pickup": 20}
	var full: Dictionary = meta.get_relic_bonuses()
	_check(absf(float(full.max_hp) - float(base.max_hp) - 0.30) < 0.0001 and absf(float(full.damage) - float(base.damage) - 0.20) < 0.0001 and absf(float(full.pickup) - float(base.pickup) - 60.0) < 0.0001, "maxed tracks add exactly +30% HP, +20% damage, +60 pickup")
	meta.gold_upgrade_levels = {}
	meta.save_progress()
	member0.queue_free()
	member1.queue_free()


func _check_snapshot() -> void:
	meta.debug_use_save_path(_save_path, true)
	_set_wallet(5000)
	meta.saved_run_snapshot = {"level": 4, "xp": 0, "kills": 120, "gold": 5000, "stage_id": "moon", "run_mode": "campaign"}
	meta.save_progress()
	_check(meta.has_saved_run(), "a resumable battle exists")
	var res: Dictionary = meta.buy_gold_upgrade("gold_attack")
	_check(bool(res.ok) and int(gm.wallet_gold) == 4600, "bought 隊伍攻擊 level 1 for 400 with a resumable battle saved")
	_check(int(meta.saved_run_snapshot.get("gold", -1)) == 4600, "the resumable battle's gold drops by the same 400 (got %d)" % int(meta.saved_run_snapshot.get("gold", -1)))
	meta.load_progress()
	_check(int(meta.saved_run_snapshot.get("gold", -1)) == 4600, "the lowered battle gold is saved")
	meta.saved_run_snapshot = {}
	meta.save_progress()


func _check_old_save() -> void:
	var legacy_path := "user://r94c_gold_legacy_%d.cfg" % Time.get_ticks_usec()
	var legacy := ConfigFile.new()
	legacy.set_value("echo", "shards", 777)
	legacy.set_value("echo", "lifetime_shards", 900)
	legacy.set_value("r61", "newbie_pack_claimed", true)
	legacy.set_value("r79", "talent_levels", {"tal_iron_will": 2})
	legacy.save(legacy_path)
	var campaign := ConfigFile.new()
	campaign.set_value("campaign", "clears", [])
	campaign.set_value("campaign", "wallet_gold", 12345)
	campaign.save(_campaign_path)
	gm._load_campaign()
	meta.debug_use_save_path(legacy_path, false)
	_check(meta.shards == 777, "old save loads its own shards")
	for row in meta.gold_upgrade_rows():
		_check(int(row.level) == 0, "old save: %s is level 0" % str(row.id))
	_check(int(gm.wallet_gold) == 12345 and meta.gold_wallet() == 12345, "old save keeps its 12,345 gold")
	var res: Dictionary = meta.buy_gold_upgrade("gold_hp")
	_check(bool(res.ok) and int(gm.wallet_gold) == 12045, "old save can buy right away (12,345 → 12,045)")
	meta.load_progress()
	_check(meta.gold_upgrade_level("gold_hp") == 1 and int(meta.talent_levels.get("tal_iron_will", 0)) == 2, "old save keeps its talents and the new level after reload")
	meta.debug_use_save_path(_save_path, false)
	if FileAccess.file_exists(legacy_path):
		DirAccess.remove_absolute(legacy_path)


func _insets(size: Vector2i, tablet: bool) -> Dictionary:
	if tablet:
		return {"top": 24.0, "bottom": 20.0, "left": 0.0, "right": 0.0}
	if size.y > size.x:
		return {"top": 47.0, "bottom": 34.0, "left": 0.0, "right": 0.0}
	if size.x == 844:
		return {"top": 0.0, "bottom": 21.0, "left": 47.0, "right": 47.0}
	return {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}


func _drawn_art_rect(art: TextureRect) -> Rect2:
	var box := art.get_global_rect()
	var scale := maxf(box.size.x / KEY_ART_SIZE.x, box.size.y / KEY_ART_SIZE.y)
	var drawn := KEY_ART_SIZE * scale
	return Rect2(box.position + (box.size - drawn) * 0.5, drawn)


func _face(art: Rect2, face_u: Rect2) -> Rect2:
	return Rect2(art.position + face_u.position * art.size, face_u.size * art.size)


func _open_menu(size: Vector2i, tablet: bool) -> Array:
	MOBILE_TUNING.set_device_hints_override_for_tests(TABLET if tablet else PHONE)
	MOBILE_TUNING.set_safe_area_override_for_tests(_insets(size, tablet))
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(8)
	var expand := menu.find_child("OtherModes",true,false) as Button
	_check(expand != null and expand.is_visible_in_tree() and not expand.disabled and expand.size.y >= 44, "Other modes is reachable")
	_check(not menu.get("feature_strip").visible, "First view prioritizes the campaign")
	if expand != null:
		expand.pressed.emit()
		await _frames(8)
	return [view, menu]


func _check_entry(menu: Node, name: String, size: Vector2i, entry: Button, words: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	_check(entry != null and entry.is_visible_in_tree(), "%s: the main menu shows %s" % [name, words])
	if entry == null or not entry.is_visible_in_tree():
		return
	var rect := entry.get_global_rect()
	var safe := MOBILE_TUNING.safe_rect(screen.size)
	_check(safe.grow(0.5).encloses(rect), "%s: %s is inside the safe area %s" % [name, words, str(rect)])
	_check(rect.size.y >= 44.0 - 0.5, "%s: %s is at least 44 px tall (%.0f)" % [name, words, rect.size.y])
	_check(entry.get_theme_font_size("font_size") >= 12, "%s: %s font is at least 12 px (%d)" % [name, words, entry.get_theme_font_size("font_size")])
	var font := entry.get_theme_font("font")
	var widest := 0.0
	for line in entry.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, entry.get_theme_font_size("font_size")).x)
	_check(widest <= preload("res://scripts/ui/text_fit.gd").room_for(entry) + 1.0, "%s: %s text fits on its lines (%.0f px)" % [name, words, widest])
	for node in menu.find_children("*", "Button", true, false):
		var other := node as Button
		if other == entry or not other.is_visible_in_tree() or (menu.get("side_panel") as Control).is_ancestor_of(other):
			continue
		_check(not rect.intersects(other.get_global_rect()), "%s: %s does not overlap %s" % [name, words, other.text.replace("\n", " ")])
	var art := _drawn_art_rect(menu.get("key_art") as TextureRect)
	var faces: Array = [_face(art, KNIGHT_FACE)]
	if size.x > size.y:
		faces.append(_face(art, SWORDSMAN_FACE))
	for face in faces:
		var face_rect: Rect2 = (face as Rect2).intersection(screen)
		if face_rect.size.x > 0.0 and face_rect.size.y > 0.0:
			_check(not rect.intersects(face_rect), "%s: %s does not cover a hero's face %s / %s" % [name, words, str(rect), str(face_rect)])


func _check_menu() -> void:
	for device in DEVICES:
		var size: Vector2i = device.size
		var tablet: bool = device.tablet
		var name := "%s %dx%d" % ["tablet" if tablet else "phone", size.x, size.y]
		meta.debug_use_save_path(_save_path, true)
		_set_wallet(29131)
		var opened := await _open_menu(size, tablet)
		var view: SubViewport = opened[0]
		var menu: Node = opened[1]
		var entry := menu.find_child("GoldUpgradeBtn", true, false) as Button
		_check_entry(menu, name, size, entry, "金幣強化")
		if entry != null:
			_check(entry.text.contains("金幣強化") and entry.text.contains("29,131"), "%s: the entry shows the wallet (%s)" % [name, entry.text.replace("\n", " ")])
			entry.pressed.emit()
			await _frames(6)
			var board := menu.find_child("GoldUpgradeBoard", true, false) as Control
			_check(board != null and board.is_visible_in_tree(), "%s: 金幣強化 opens the gold upgrade page" % name)
			_check(str((menu.get("side_title") as Label).text) == "金幣強化", "%s: the page title says 金幣強化" % name)
			if board != null:
				var scroll := menu.get("side_scroll") as ScrollContainer
				var view_rect := scroll.get_global_rect()
				var wallet := board.find_child("GoldWalletLabel", true, false) as Label
				_check(wallet != null and str(wallet.get_meta("r93_4_wrap_source", wallet.text)).contains("29,131") and view_rect.grow(0.5).encloses(wallet.get_global_rect()), "%s: the wallet line is on the first screen" % name)
				for tid in PRICE_TABLE:
					var buy := board.find_child("GoldUpgradeBuy_" + tid, true, false) as Button
					_check(buy != null and buy.is_visible_in_tree(), "%s: %s has a buy button" % [name, tid])
					if buy == null:
						continue
					var br := buy.get_global_rect()
					_check(view_rect.grow(0.5).encloses(br), "%s: %s buy button is on the first screen %s inside %s" % [name, tid, str(br), str(view_rect)])
					_check(Rect2(Vector2.ZERO, Vector2(size)).grow(0.5).encloses(br), "%s: %s buy button is on screen" % [name, tid])
					_check(br.size.y >= 44.0 - 0.5, "%s: %s buy button is at least 44 px tall (%.0f)" % [name, tid, br.size.y])
					_check(not buy.disabled and buy.text.contains(str(PRICE_TABLE[tid].first[0])), "%s: %s button offers level 1 at its price (%s)" % [name, tid, buy.text])
				for node in board.find_children("*", "", true, false):
					if (node is Label or node is Button) and (node as Control).is_visible_in_tree() and str(node.get("text")).strip_edges() != "":
						var fs := (node as Control).get_theme_font_size("font_size")
						_check(fs >= 12, "%s: 「%s」font %d px is at least 12 px" % [name, str(node.get("text")).left(10), fs])
				var buy_hp := board.find_child("GoldUpgradeBuy_gold_hp", true, false) as Button
				if buy_hp != null:
					buy_hp.pressed.emit()
					await _frames(4)
					_check(meta.gold_upgrade_level("gold_hp") == 1 and int(gm.wallet_gold) == 29131 - 300, "%s: pressing the button buys 隊伍生命 level 1 for 300 (wallet %d)" % [name, int(gm.wallet_gold)])
					var refreshed := menu.find_child("GoldUpgradeBoard", true, false) as Control
					var after := refreshed.find_child("GoldUpgradeBuy_gold_hp", true, false) as Button if refreshed != null else null
					_check(after != null and after.text.contains("380"), "%s: the page now offers level 2 for 380 (%s)" % [name, after.text if after != null else "missing"])
					_check(entry.text.contains("28,831"), "%s: the main menu entry shows the new wallet (%s)" % [name, entry.text.replace("\n", " ")])
			(menu.get("side_close_button") as Button).pressed.emit()
			await _frames(3)
		menu.queue_free()
		view.queue_free()
		await _frames(2)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()


## 舊寫法沒有強化功能時，只量主選單有沒有入口（一定失敗），不呼叫不存在的函式。
func _check_menu_entry_only() -> void:
	var opened := await _open_menu(Vector2i(390, 844), false)
	var menu: Node = opened[1]
	var entry := menu.find_child("GoldUpgradeBtn", true, false) as Button
	_check(entry != null, "phone 390x844: the main menu has a 金幣強化 entry")
	menu.queue_free()
	(opened[0] as Node).queue_free()
	await _frames(2)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()


func _cleanup() -> void:
	meta.debug_use_save_path("", false)
	gm.campaign_save_path = _old_campaign_path
	gm._load_campaign()
	for path in [_save_path, _campaign_path]:
		for suffix in ["", ".r3-backup", ".r3-journal"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(path + suffix)


func _finish() -> void:
	if failures.is_empty():
		print("R94C_GOLD_UPGRADES_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94C_GOLD_UPGRADES_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 60))])
	quit(0 if failures.is_empty() else 1)
