extends SceneTree
## R94 合併：四條線接起來後才成立的幾件事。
## - 結算那一行寫出過關方式（A1 的 clear_route 由 C 線的結算畫面顯示）。
## - 結算建議與主選單說明改成新規則與白話（攻擊空檔、時間到出最終頭目）。
## - 封隙完成的震動真的接上 A2 的 Haptics。
const RELEASE_VERSION := preload("res://scripts/debug/release_version_contract.gd")

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	await process_frame
	var result: GDScript = load("res://scripts/ui/r4_result_screen.gd")
	_check(result.has_method("victory_outcome"), "the result screen has a route-aware outcome line")
	if result.has_method("victory_outcome"):
		_check(result.victory_outcome({"clear_route": "final_boss"}, "蒼月石鬼") == "擊破最終頭目・蒼月石鬼", "a final-boss clear names the final boss")
		# R94.3：三道封隙改成提早叫出最終頭目，結算那一行跟著改。
		_check(result.victory_outcome({"clear_route": "seals"}, "蒼月石鬼") == "封隙提早叫出・擊破最終頭目・蒼月石鬼", "an early clear names the seals calling the final boss early")
		_check(result.victory_outcome({}, "蒼月石鬼") == "擊破蒼月石鬼", "an old summary without a route keeps the old line")
	var finale: GDScript = load("res://scripts/services/stage_finale.gd")
	_check(finale.ROUTE_FINAL == "final_boss" and finale.ROUTE_SEALS == "seals", "the result screen matches the finale route ids")
	var result_src := FileAccess.get_file_as_string("res://scripts/ui/r4_result_screen.gd")
	_check(not result_src.contains("攻勢間隙") and result_src.contains("攻擊空檔帶兩名隊友站進封隙"), "the result hint uses the plain wording 攻擊空檔")
	# 兩位寫入者各自加過「過關方式」：結果那一行已寫，另一行只補封隙金幣，不重複。
	_check(not result_src.contains("\"過關：%s\""), "the clear route is written once, on the outcome line")
	_check(result_src.contains("封隙金幣 +%d"), "the seal bonus gold still shows on a victory")
	var menu_src := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	_check(menu_src.contains("時間到會出現最終頭目，打倒就過關") and not menu_src.contains("完成封隙並擊破守門者才能通關"), "the menu guide explains the time limit and the final boss")
	_check(not menu_src.contains("攻勢間隙讓隊長站上封隙中心"), "the menu guide drops the old jargon")
	_check(ResourceLoader.exists("res://scripts/services/haptics.gd"), "the haptics service is present after the merge")
	var relay_src := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	_check(relay_src.contains("pulse\", \"seal\"") or relay_src.contains("pulse(\"seal\")"), "a finished seal calls the seal haptic")
	var font: FontFile = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	var missing := ""
	for s in ["擊破最終頭目・蒼月石鬼", "封隙提早叫出・擊破最終頭目", "攻擊空檔帶兩名隊友站進封隙", "攻擊空檔讓隊長走進發光的圈、兩名隊友排在身邊", "時間到會出現最終頭目，打倒就過關；三道封隙都完成，最終頭目會提早出現。"]:
		for i in range(s.length()):
			var c: int = s.unicode_at(i)
			if c > 0x7f and not font.has_char(c):
				missing += char(c)
	_check(missing == "", "every new string is covered by the CJK subset font (missing: %s)" % missing)
	# CI 的「Rebuild UI font subset」會掃出貨檔案（含註解）裡的每個中文字重建字型，超過 1,550,000 位元組就失敗。
	# R94.1 註解多了一個字型裡沒有的字，CI 才擋下；這裡先在回歸裡掃同一個範圍，字型沒有的中文字一律算失敗。
	var outside := _han_outside_font("res://", font)
	_check(outside == "", "shipped scripts and scenes use only Han characters the subset font already has (new: %s)" % outside)
	_check(RELEASE_VERSION.is_consistent(), RELEASE_VERSION.label())
	if failures.is_empty():
		print("R94_MERGE status=PASS checks=%d" % checks)
	else:
		printerr("R94_MERGE status=FAIL checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

## 和 tools/build_font_subset.py 同一個範圍：.gd／.tscn／.tres／.godot，排除測試與範例資料夾。
func _han_outside_font(dir_path: String, font: FontFile) -> String:
	const SKIP_DIRS := ["res://.git", "res://.godot", "res://export", "res://exports", "res://build", "res://dist", "res://addons/admob/gdscript/sample", "res://scripts/debug", "res://scenes/debug"]
	var found := ""
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	for sub in dir.get_directories():
		var child := dir_path.path_join(sub)
		if SKIP_DIRS.has(child):
			continue
		found += _han_outside_font(child, font)
	for file in dir.get_files():
		if not [".gd", ".tscn", ".tres", ".godot"].has("." + file.get_extension()):
			continue
		var text := FileAccess.get_file_as_string(dir_path.path_join(file))
		for i in range(text.length()):
			var c: int = text.unicode_at(i)
			var han := (c >= 0x3400 and c <= 0x4DBF) or (c >= 0x4E00 and c <= 0x9FFF) or (c >= 0xF900 and c <= 0xFAFF) or (c >= 0x20000 and c <= 0x2FA1F)
			if han and not font.has_char(c) and not found.contains(char(c)):
				found += char(c)
	return found

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
