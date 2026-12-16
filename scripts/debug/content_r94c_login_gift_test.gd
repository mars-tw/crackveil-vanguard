extends SceneTree

## R94C 新手 100 抽改成 7 天登入禮。原本抽卡頁一鍵就領完 100 抽，沒有提示（試玩報告第 8 點）。
## 量：
## 1. 7 天合計契約券 100、殘響 1,000、鍛造核心 10（和原本的新手大禮包一樣）；第 1 天 ≥20 張，加上新帳號的 3 張可以十連兩次。
## 2. 同一天只能領一次；隔天才領下一天；中間幾天沒登入，回來接著領（不重置）；7 天領完不能再領。
## 3. 把手機日期往回調（比上次領的那天早）不能領、不發東西、狀態寫明日期往回調；先往後調領了，再調回正確日期也不能多領。
## 4. 舊存檔：已一次領過 100 抽 → 登入禮完成、不發不扣；還沒領 → 第 1 天可領。天數與最後領取日存讀檔後不變。
## 5. 舊的一次領 100 抽函式在開始領登入禮之後拒絕；新手教學 1、冒險等級、祭壇待領數字改看登入禮。
## 6. 主選單 7 種裝置：入口看得到、≥44px、不重疊、不蓋臉、顯示 7 天進度；打開後領取鈕在第一屏；按下去契約券 +20、
##    播揭曉演出（三張卡：契約券、殘響、核心，標題寫第 1 天）；之後入口顯示 1／7、明天再來。
## 7. 抽卡頁沒有「一鍵領取 100 抽」，改成登入禮小卡；領完就不顯示。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const CATALOG_PATH := "res://scripts/services/login_gift_catalog.gd"
const VILLAGE := preload("res://scripts/services/village_progression_catalog.gd")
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

var meta: Node
var checks := 0
var failures: Array[String] = []
var _save_path := ""
var d0 := 0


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
	_save_path = "user://r94c_login_meta_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(_save_path, true)
	var has_feature := meta.has_method("claim_login_gift") and meta.has_method("login_gift_status") and ResourceLoader.exists(CATALOG_PATH)
	_check(has_feature, "MetaProgress has the 7-day login gift (claim_login_gift / login_gift_status) and its catalog")
	if has_feature:
		var catalog: Script = load(CATALOG_PATH)
		d0 = int(catalog.day_number({"year": 2026, "month": 12, "day": 10}))
		_check(int(catalog.day_number({"year": 2026, "month": 12, "day": 11})) == d0 + 1 and int(catalog.day_number({"year": 2027, "month": 1, "day": 1})) == d0 + 22, "local dates turn into consecutive day numbers")
		_check_catalog(catalog)
		_check_daily_rules()
		_check_rollback()
		_check_old_saves()
		_check_hooks()
		await _check_menu()
		await _check_gacha_card()
	else:
		await _check_menu_entry_only()
	meta.set("debug_login_today", -1)
	meta.debug_use_save_path("", false)
	for suffix in ["", ".r3-backup", ".r3-journal"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	_finish()


func _check_catalog(catalog: Script) -> void:
	var totals: Dictionary = catalog.totals()
	_check(int(totals.tickets) == 100 and int(totals.shards) == 1000 and int(totals.cores) == 10, "7 days add up to 100 tickets, 1,000 shards, 10 cores (%s)" % str(totals))
	_check(int(catalog.DAYS) == 7 and catalog.REWARDS.size() == 7, "the gift lasts 7 days")
	var day1: Dictionary = catalog.reward(1)
	_check(int(day1.tickets) >= 20 and 3 + int(day1.tickets) >= 20, "day 1 gives at least 20 tickets: with the 3 starting tickets a new player can ten-pull twice")
	_check(int((catalog.reward(7) as Dictionary).tickets) == 30, "day 7 is the biggest day (30 tickets)")
	_check(str(catalog.progress_marks(2)) == "◆◆◇◇◇◇◇", "progress shows claimed days as ◆ and the rest as ◇")
	for path in [catalog.ICON_TICKET, catalog.ICON_SHARD, catalog.ICON_CORE, catalog.ICON_GIFT]:
		_check(ResourceLoader.exists(str(path)), "gift art exists: %s" % str(path))
	_check(meta.summon_tickets == 3, "a new account starts with 3 tickets")


func _claim(day: int) -> Dictionary:
	meta.debug_login_today = day
	return meta.claim_login_gift()


func _check_daily_rules() -> void:
	meta.debug_use_save_path(_save_path, true)
	meta.debug_login_today = d0
	var st: Dictionary = meta.login_gift_status()
	_check(bool(st.claimable) and int(st.next_day) == 1 and int(st.claimed_days) == 0 and not bool(st.complete), "fresh save: day 1 is ready")
	var t0: int = meta.summon_tickets
	var s0: int = meta.shards
	var c0: int = meta.forge_cores
	var r1 := _claim(d0)
	_check(bool(r1.ok) and int(r1.day) == 1 and meta.summon_tickets == t0 + 20 and meta.shards == s0 + 300 and meta.forge_cores == c0 + 2, "day 1 gives 20 tickets, 300 shards, 2 cores")
	_check(meta.summon_tickets >= 20 and meta.can_pull_gacha(10), "after day 1 the player can ten-pull")
	var again := _claim(d0)
	_check(not bool(again.ok) and str(again.get("reason", "")) == "claimed_today" and meta.summon_tickets == t0 + 20, "the same day cannot be claimed twice")
	var st_again: Dictionary = meta.login_gift_status()
	_check(not bool(st_again.claimable) and str(st_again.reason) == "claimed_today" and int(st_again.next_day) == 2, "status says come back tomorrow for day 2")
	var r2 := _claim(d0 + 1)
	_check(bool(r2.ok) and int(r2.day) == 2 and meta.summon_tickets == t0 + 30, "next calendar day gives day 2 (+10 tickets)")
	var r3 := _claim(d0 + 5)
	_check(bool(r3.ok) and int(r3.day) == 3, "missing a few days does not reset: day 3 comes next")
	for i in range(4):
		var r := _claim(d0 + 6 + i)
		_check(bool(r.ok) and int(r.day) == 4 + i, "day %d is claimed" % (4 + i))
	_check(meta.summon_tickets == t0 + 100 and meta.shards == s0 + 1000 and meta.forge_cores == c0 + 10, "after 7 days the player got exactly 100 tickets, 1,000 shards, 10 cores")
	var done: Dictionary = meta.login_gift_status()
	_check(bool(done.complete) and not bool(done.claimable) and int(done.claimed_days) == 7, "after 7 days the gift is complete")
	var extra := _claim(d0 + 30)
	_check(not bool(extra.ok) and str(extra.get("reason", "")) == "complete" and meta.summon_tickets == t0 + 100, "nothing more after day 7")
	meta.load_progress()
	_check(meta.login_gift_days == 7 and meta.login_gift_last_day == d0 + 9, "claimed days and the last claim day survive save and load")


func _check_rollback() -> void:
	meta.debug_use_save_path(_save_path, true)
	var t0: int = meta.summon_tickets
	_check(bool(_claim(d0).ok), "rollback case: day 1 claimed on the real date")
	var back := _claim(d0 - 1)
	_check(not bool(back.ok) and str(back.get("reason", "")) == "rolled_back" and meta.summon_tickets == t0 + 20, "setting the phone back one day does not give day 2")
	var far := _claim(d0 - 30)
	_check(not bool(far.ok) and meta.summon_tickets == t0 + 20 and meta.login_gift_days == 1, "setting the phone back a month gives nothing")
	meta.debug_login_today = d0 - 1
	var st: Dictionary = meta.login_gift_status()
	_check(str(st.reason) == "rolled_back" and not bool(st.claimable), "status explains the date was set back")
	_check(bool(_claim(d0 + 1).ok) and meta.login_gift_days == 2, "back on the right date, the next day works again")
	# 先往後調到 +5 領一天，再調回正確日期（+2）：不能領，要等到真的過了 +5 那天。
	_check(bool(_claim(d0 + 5).ok) and meta.login_gift_days == 3, "claimed with the clock set forward")
	var back_to_real := _claim(d0 + 2)
	_check(not bool(back_to_real.ok) and str(back_to_real.get("reason", "")) == "rolled_back" and meta.login_gift_days == 3, "after setting the clock back to the real date, no extra day")
	var same_future := _claim(d0 + 5)
	_check(not bool(same_future.ok) and meta.login_gift_days == 3, "the forward day itself cannot be claimed twice")
	_check(bool(_claim(d0 + 6).ok) and meta.login_gift_days == 4, "the day after the last claim works")
	meta.load_progress()
	meta.debug_login_today = d0 + 3
	_check(not bool(meta.login_gift_status().claimable), "rollback protection survives reload")


func _check_old_saves() -> void:
	# 已經一次領過 100 抽的舊存檔
	var old_claimed := "user://r94c_login_old_claimed_%d.cfg" % Time.get_ticks_usec()
	var cfg := ConfigFile.new()
	cfg.set_value("echo", "shards", 1500)
	cfg.set_value("r56", "summon_tickets", 64)
	cfg.set_value("r61", "newbie_pack_claimed", true)
	cfg.set_value("r61", "campaign_quests_claimed", ["tut_claim_newbie"])
	cfg.save(old_claimed)
	meta.debug_use_save_path(old_claimed, false)
	meta.debug_login_today = d0
	var st: Dictionary = meta.login_gift_status()
	_check(bool(st.complete) and bool(st.legacy) and not bool(st.claimable), "old save that took 100 pulls: login gift counts as done")
	var r: Dictionary = meta.claim_login_gift()
	_check(not bool(r.ok) and meta.summon_tickets == 64 and meta.shards == 1500, "old save that took 100 pulls: nothing given, nothing taken")
	_check(not bool(meta.claim_newbie_100_pack().ok) and meta.summon_tickets == 64, "old save cannot take the 100 pulls again")
	_check(int(VILLAGE.compute_level(meta).xp) >= 120, "old save keeps the starter-gift adventure XP")
	# 還沒領的舊存檔
	var old_fresh := "user://r94c_login_old_fresh_%d.cfg" % Time.get_ticks_usec()
	var cfg2 := ConfigFile.new()
	cfg2.set_value("echo", "shards", 40)
	cfg2.set_value("r56", "summon_tickets", 5)
	cfg2.set_value("r61", "newbie_pack_claimed", false)
	cfg2.save(old_fresh)
	meta.debug_use_save_path(old_fresh, false)
	var st2: Dictionary = meta.login_gift_status()
	_check(bool(st2.claimable) and int(st2.next_day) == 1 and not bool(st2.complete), "old save that never took the pack: day 1 is ready")
	var r2: Dictionary = meta.claim_login_gift()
	_check(bool(r2.ok) and meta.summon_tickets == 25, "old save that never took the pack: day 1 adds 20 tickets (5 → 25)")
	_check(not bool(meta.claim_newbie_100_pack().ok) and meta.summon_tickets == 25, "after day 1 the old one-shot 100 pulls is refused")
	meta.load_progress()
	_check(meta.login_gift_days == 1 and meta.login_gift_last_day == d0 and not meta.newbie_pack_claimed, "old save keeps its new login progress after reload")
	meta.debug_use_save_path(_save_path, true)
	for path in [old_claimed, old_fresh]:
		for suffix in ["", ".r3-backup", ".r3-journal"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(path + suffix)


func _check_hooks() -> void:
	meta.debug_use_save_path(_save_path, true)
	meta.debug_login_today = d0
	_check(int(VILLAGE.compute_level(meta).level) == 1, "fresh save starts at adventure level 1")
	_check(str(VILLAGE.next_objective(meta).station) == "altar" and str(VILLAGE.next_objective(meta).text).contains("登入禮"), "the first village objective points to the login gift")
	_check(int(meta.get_village_badges().altar) >= 1, "the altar badge counts the ready login gift")
	_claim(d0)
	var claimed_today := int(meta.get_village_badges().altar)
	meta.debug_login_today = d0 + 1
	var ready_tomorrow := int(meta.get_village_badges().altar)
	meta.debug_login_today = d0
	_check(ready_tomorrow == claimed_today + 1, "the altar badge counts the login gift only while it is ready (today %d, tomorrow %d)" % [claimed_today, ready_tomorrow])
	_check(int(VILLAGE.compute_level(meta).level) >= 2, "day 1 lifts the adventure level to 2 (tower and boss unlock)")
	var tut: Dictionary = meta.claim_campaign_quest("tut_claim_newbie")
	_check(bool(tut.ok), "tutorial step 1 completes after day 1")
	_check(str(preload("res://scripts/services/quest_campaign_catalog.gd").quest_def("tut_claim_newbie").name).contains("登入禮"), "tutorial step 1 is named after the login gift")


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


func _close_reveal() -> void:
	var overlay := root.get_node_or_null("GachaRevealOverlay")
	if overlay != null:
		overlay.queue_free()
	await _frames(2)


func _check_menu() -> void:
	for device in DEVICES:
		var size: Vector2i = device.size
		var tablet: bool = device.tablet
		var name := "%s %dx%d" % ["tablet" if tablet else "phone", size.x, size.y]
		var screen := Rect2(Vector2.ZERO, Vector2(size))
		meta.debug_use_save_path(_save_path, true)
		meta.debug_login_today = d0
		var opened := await _open_menu(size, tablet)
		var view: SubViewport = opened[0]
		var menu: Node = opened[1]
		var entry := menu.find_child("LoginGiftBtn", true, false) as Button
		_check(entry != null and entry.is_visible_in_tree(), "%s: the main menu shows 新手登入禮" % name)
		if entry != null and entry.is_visible_in_tree():
			var rect := entry.get_global_rect()
			_check(MOBILE_TUNING.safe_rect(screen.size).grow(0.5).encloses(rect), "%s: 新手登入禮 is inside the safe area %s" % [name, str(rect)])
			_check(rect.size.y >= 44.0 - 0.5, "%s: 新手登入禮 is at least 44 px tall (%.0f)" % [name, rect.size.y])
			_check(entry.get_theme_font_size("font_size") >= 12, "%s: 新手登入禮 font is at least 12 px" % name)
			_check(entry.text.contains("0／7") and (entry.text.contains("◇◇◇◇◇◇◇") or (entry.has_node("Ready") and entry.get_node("Ready").visible)) and entry.text.contains("今天可領"), "%s: the entry shows 7-day progress and that today is ready (%s)" % [name, entry.text.replace("\n", " ")])
			var font := entry.get_theme_font("font")
			var widest := 0.0
			for line in entry.text.split("\n"):
				widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, entry.get_theme_font_size("font_size")).x)
			_check(widest <= preload("res://scripts/ui/text_fit.gd").room_for(entry) + 1.0, "%s: 新手登入禮 text fits (%.0f px)" % [name, widest])
			for node in menu.find_children("*", "Button", true, false):
				var other := node as Button
				if other == entry or not other.is_visible_in_tree() or (menu.get("side_panel") as Control).is_ancestor_of(other):
					continue
				_check(not rect.intersects(other.get_global_rect()), "%s: 新手登入禮 does not overlap %s" % [name, other.text.replace("\n", " ")])
			var art := _drawn_art_rect(menu.get("key_art") as TextureRect)
			var faces: Array = [_face(art, KNIGHT_FACE)]
			if size.x > size.y:
				faces.append(_face(art, SWORDSMAN_FACE))
			for face in faces:
				var face_rect: Rect2 = (face as Rect2).intersection(screen)
				if face_rect.size.x > 0.0 and face_rect.size.y > 0.0:
					_check(not rect.intersects(face_rect), "%s: 新手登入禮 does not cover a hero's face %s / %s" % [name, str(rect), str(face_rect)])
			entry.pressed.emit()
			await _frames(6)
			var board := menu.find_child("LoginGiftBoard", true, false) as Control
			_check(board != null and board.is_visible_in_tree(), "%s: the entry opens the login gift page" % name)
			if board != null:
				var view_rect := (menu.get("side_scroll") as Control).get_global_rect()
				var claim := board.find_child("LoginGiftClaimBtn", true, false) as Button
				_check(claim != null and not claim.disabled and claim.text.contains("第 1 天"), "%s: the page offers day 1" % name)
				if claim != null:
					var cr := claim.get_global_rect()
					_check(view_rect.grow(0.5).encloses(cr) and screen.grow(0.5).encloses(cr), "%s: the claim button is on the first screen %s inside %s" % [name, str(cr), str(view_rect)])
					_check(cr.size.y >= 44.0 - 0.5, "%s: the claim button is at least 44 px tall" % name)
				var status := board.find_child("LoginGiftStatus", true, false) as Label
				_check(status != null and _src(status).contains("第 1 天") and _src(status).contains("20"), "%s: the page explains today's gift (%s)" % [name, _src(status) if status != null else "missing"])
				for day in range(1, 8):
					_check(board.find_child("LoginGiftDay%d" % day, true, false) != null, "%s: the page shows day %d" % [name, day])
				for node in board.find_children("*", "", true, false):
					if (node is Label or node is Button) and (node as Control).is_visible_in_tree() and str(node.get("text")).strip_edges() != "":
						var fs := (node as Control).get_theme_font_size("font_size")
						_check(fs >= 12, "%s: 「%s」font %d px is at least 12 px" % [name, str(node.get("text")).left(10), fs])
				var tickets_before: int = meta.summon_tickets
				if claim != null:
					claim.pressed.emit()
					await _frames(4)
				_check(meta.summon_tickets == tickets_before + 20 and meta.login_gift_days == 1, "%s: pressing claim gives day 1 (+20 tickets)" % name)
				var overlay := root.get_node_or_null("GachaRevealOverlay")
				_check(overlay != null, "%s: claiming plays the reveal" % name)
				if overlay != null:
					var grid := overlay.find_child("RevealCardsGrid", true, false)
					_check(grid != null and grid.get_child_count() == 3, "%s: the reveal shows three gift cards" % name)
					var text_all := ""
					for node in overlay.find_children("*", "Label", true, false):
						text_all += str((node as Label).text) + "|"
					_check(text_all.contains("第 1 天") and text_all.contains("契約券 ×20") and text_all.contains("殘響 ×300") and text_all.contains("鍛造核心 ×2"), "%s: the reveal names day 1's gifts" % name)
					await _close_reveal()
				var refreshed := menu.find_child("LoginGiftBoard", true, false) as Control
				var claim2 := refreshed.find_child("LoginGiftClaimBtn", true, false) as Button if refreshed != null else null
				_check(claim2 != null and claim2.disabled and claim2.text.contains("明天"), "%s: after claiming the page says come back tomorrow" % name)
				_check(entry.text.contains("1／7") and (entry.text.contains("◆◇◇◇◇◇◇") or (entry.has_node("Ready") and not entry.get_node("Ready").visible)) and entry.text.contains("明天再來"), "%s: the main menu entry now shows 1／7 (%s)" % [name, entry.text.replace("\n", " ")])
			(menu.get("side_close_button") as Button).pressed.emit()
			await _frames(3)
		# 7 天領完：入口收起來
		meta.login_gift_days = 7
		menu.call("_refresh_feature_strip")
		await _frames(2)
		var gone := menu.find_child("LoginGiftBtn", true, false) as Button
		_check(gone == null or not gone.is_visible_in_tree(), "%s: the entry hides after all 7 days" % name)
		var gold := menu.find_child("GoldUpgradeBtn", true, false) as Button
		if gold != null and gold.is_visible_in_tree():
			_check(MOBILE_TUNING.safe_rect(screen.size).grow(0.5).encloses(gold.get_global_rect()), "%s: 金幣強化 stays inside the safe area alone" % name)
		menu.queue_free()
		view.queue_free()
		await _frames(2)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()


func _check_gacha_card() -> void:
	meta.debug_use_save_path(_save_path, true)
	meta.debug_login_today = d0
	var opened := await _open_menu(Vector2i(390, 844), false)
	var view: SubViewport = opened[0]
	var menu: Node = opened[1]
	menu.call("_open_realm_shortcut", "gacha")
	await _frames(6)
	var board := menu.get("realm_board") as Node
	_check(board != null, "gacha page opens")
	if board != null:
		_check(board.find_child("ClaimNewbie100Pack", true, false) == null, "gacha page: no one-tap 100-pull button any more")
		_check(board.find_child("LoginGiftCard", true, false) == null, "gacha page: no duplicate LoginGiftCard (single source of truth in MainMenu LoginGiftBtn)")
		var pull1 := board.find_child("GachaPull1", true, false) as Button
		_check(pull1 != null and pull1.is_visible_in_tree(), "gacha page: clean GachaPull1 stays on top without duplicate cards")
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()
	menu.queue_free()
	view.queue_free()
	await _frames(2)


## 舊寫法沒有登入禮時，只量主選單有沒有入口、抽卡頁是不是還有一鍵 100 抽（一定失敗），不呼叫不存在的函式。
func _check_menu_entry_only() -> void:
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE)
	MOBILE_TUNING.set_safe_area_override_for_tests(_insets(Vector2i(390, 844), false))
	var opened := await _open_menu(Vector2i(390, 844), false)
	var menu: Node = opened[1]
	_check(menu.find_child("LoginGiftBtn", true, false) != null, "phone 390x844: the main menu has a 新手登入禮 entry")
	menu.call("_open_realm_shortcut", "gacha")
	await _frames(6)
	var board := menu.get("realm_board") as Node
	_check(board != null and board.find_child("ClaimNewbie100Pack", true, false) == null, "gacha page: no one-tap 100-pull button any more")
	menu.queue_free()
	(opened[0] as Node).queue_free()
	await _frames(2)
	MOBILE_TUNING.set_device_hints_override_for_tests()
	MOBILE_TUNING.set_safe_area_override_for_tests()


## 說明字會被頁面自己斷行（插入換行），比對內容時看原文。
func _src(label: Label) -> String:
	return str(label.get_meta("r93_4_wrap_source", label.text))


func _finish() -> void:
	if failures.is_empty():
		print("R94C_LOGIN_GIFT_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94C_LOGIN_GIFT_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 60))])
	quit(0 if failures.is_empty() else 1)
