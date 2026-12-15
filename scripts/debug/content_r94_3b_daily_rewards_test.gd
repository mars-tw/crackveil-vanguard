extends SceneTree

## R94.3B 每日領獎只有一個入口、第一天一鍵全領的券要合理（第三次試玩 P2-6，手 064：「一鍵全領 13 項」第一天給 58 張券）。
## 量：
## 1. 重現手 064：新存檔領登入禮第 1 天、十連兩次、打 4 局共 5,950 擊殺，照一鍵全領的順序領。舊版 13 項 58 張；
##    新版第一天一鍵全領的券 ≤ 20 張（登入禮第 1 天的量），iPad 一局 15,675 擊殺也 ≤ 20 張；回傳每個來源的明細，加起來等於總數。
## 2. 新存檔第 1～7 天：每天只有一個每日獎勵可領（登入禮），村莊簽到不能領、一鍵全領不會領到簽到；
##    第 8 天起改成村莊簽到（從第 1 日）。每天印出登入禮＋一鍵全領的券；一週一鍵全領合計 ≤ 登入禮的 100 張。
## 3. 舊存檔：已領的不重發、不扣回。一次領過 100 抽的舊存檔簽到照常接著領；新手期中途的舊存檔簽到天數保留，
##    登入禮領完才接著簽；已領的榜單獎勵、教學任務不再發。
## 4. 「一鍵全領(N)」的 N 只算按下去會領到的：只剩登入禮可領時寫「無待領」（舊版寫「一鍵全領(1)」，按了沒領到東西）。
## 5. 村莊簽到卡：新手期是「每日領獎・新手登入禮」，按下去領當天的登入禮並播揭曉；7 天領完後才是村莊每日簽到。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
const QUESTS := preload("res://scripts/services/quest_campaign_catalog.gd")
const LEADERBOARD := preload("res://scripts/services/leaderboard_catalog.gd")
const LOGIN_GIFT := preload("res://scripts/services/login_gift_catalog.gd")
const DAILY := preload("res://scripts/services/daily_checkin_catalog.gd")
const PHONE := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DAY1_TICKET_CAP := 20

var meta: Node
var checks := 0
var failures: Array[String] = []
var paths: Array[String] = []
var d0 := 0
var has_new := false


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


func _fresh(tag: String) -> void:
	var p := "user://r94_3b_daily_%s_%d.cfg" % [tag, Time.get_ticks_usec()]
	paths.append(p)
	meta.debug_use_save_path(p, true)


func _run() -> void:
	meta = root.get_node("MetaProgress")
	d0 = int(LOGIN_GIFT.day_number({"year": 2026, "month": 12, "day": 14}))
	has_new = meta.has_method("daily_checkin_paused_for_newbie") and meta.has_method("claim_all_ready_count")
	_check(has_new, "MetaProgress has daily_checkin_paused_for_newbie() and claim_all_ready_count()")
	_check_catalogs()
	_check_day1_repro()
	_check_week()
	_check_old_saves()
	_check_claim_all_count()
	await _check_village_card()
	meta.set("debug_login_today", -1)
	meta.debug_use_save_path("", false)
	for p in paths:
		for suffix in ["", ".r3-backup", ".r3-journal"]:
			if FileAccess.file_exists(p + suffix):
				DirAccess.remove_absolute(p + suffix)
	_finish()


func _check_catalogs() -> void:
	var t1 := QUESTS.quest_def("tut_claim_newbie")
	var t2 := QUESTS.quest_def("tut_first_10pull")
	_check(int(t1.tickets) == 0 and int(t2.tickets) == 0, "tutorials 1 and 2 give no tickets in the newbie week (got %d, %d)" % [int(t1.tickets), int(t2.tickets)])
	_check(int(t1.shards) == 600 and int(t2.shards) == 800, "tutorials 1 and 2 give 300 more shards each instead (got %d, %d)" % [int(t1.shards), int(t2.shards)])
	# 前 10 名要贏第 10 名之後的三位；前 5、3、1 名的門檻要比一局 iPad（15,675 擊殺）高很多。
	var totals: Array = []
	for r in LEADERBOARD.RIVALS:
		totals.append(int(r.total_kills))
	totals.sort()
	totals.reverse()
	_check(int(totals[9]) >= 5000, "top 10 needs a couple of runs, not one short run (10th rival %d)" % int(totals[9]))
	_check(int(totals[4]) >= 60000 and int(totals[2]) >= 200000 and int(totals[0]) >= 500000, "top 5 / 3 / 1 take real time to reach (%d / %d / %d)" % [int(totals[4]), int(totals[2]), int(totals[0])])


## 新存檔照手 064 的玩法：領登入禮第 1 天、十連兩次、打幾局，回傳一鍵全領的結果。
func _play_day1(tag: String, runs: Array) -> Dictionary:
	_fresh(tag)
	meta.debug_login_today = d0
	meta.claim_login_gift()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	meta.pull_gacha(10, rng, "all")
	meta.pull_gacha(10, rng, "all")
	for k in runs:
		meta.record_bounty_event("kills", int(k))
		meta.record_bounty_event("elites", 4)
		meta.record_bounty_event("seals", 3)
		meta.record_leaderboard_run(int(k))
	meta.record_combo_streak(40)
	return meta.claim_all_ready_rewards()


func _check_day1_repro() -> void:
	var phone := _play_day1("phone", [900, 450, 3900, 700])
	var tickets := int(phone.get("tickets", 0))
	print("R94_3B_DAY1 phone kills=5950 claimed=%d tickets=%d shards=%d cores=%d" % [int(phone.get("claimed", 0)), tickets, int(phone.get("shards", 0)), int(phone.get("cores", 0))])
	_check(tickets - _one_time_quest_tickets(phone) <= DAY1_TICKET_CAP, "day 1 one-tap claim gives at most %d daily tickets after 4 runs / 5,950 kills (got %d daily of %d total; it was 58)" % [DAY1_TICKET_CAP, tickets - _one_time_quest_tickets(phone), tickets])
	_check_sources(phone, "phone day 1")
	var ipad := _play_day1("ipad", [15675])
	var ipad_tickets := int(ipad.get("tickets", 0))
	print("R94_3B_DAY1 ipad kills=15675 claimed=%d tickets=%d" % [int(ipad.get("claimed", 0)), ipad_tickets])
	_check(ipad_tickets - _one_time_quest_tickets(ipad) <= DAY1_TICKET_CAP, "day 1 one-tap claim gives at most %d daily tickets after one 15,675-kill iPad run (got %d daily of %d total)" % [DAY1_TICKET_CAP, ipad_tickets - _one_time_quest_tickets(ipad), ipad_tickets])
	_check_sources(ipad, "ipad day 1")


## R95：一鍵全領納入村莊 NPC 任務與劇情支線（一次性任務，不是每日農場券）。
## 每日券上限仍照舊檢查，只是先扣掉一次性任務的券，避免把一次性獎勵算成每日灌水。
func _one_time_quest_tickets(res: Dictionary) -> int:
	var total := 0
	for s in res.get("sources", []):
		var kind := str(s.get("kind", ""))
		# eb_village_hero 的條件就是完成 2 個村莊任務，領完任務會在同一次全領連帶解鎖，
		# 同屬一次性任務鏈，不是每日可重複刷的券。
		if kind in ["npc_quest", "story_side"] or (kind == "elite" and str(s.get("id", "")) == "eb_village_hero"):
			total += int(s.get("tickets", 0))
	return total


func _check_sources(res: Dictionary, label: String) -> void:
	_check(res.has("sources"), "%s: one-tap claim lists where every reward came from" % label)
	if not res.has("sources"):
		return
	var sum := {"tickets": 0, "shards": 0, "cores": 0}
	var kinds := {}
	for s in res.sources:
		for k in sum.keys():
			sum[k] = int(sum[k]) + int(s.get(k, 0))
		kinds[str(s.get("kind", ""))] = true
		_check(str(s.get("name", "")) != "", "%s: every source has a name (%s)" % [label, str(s)])
	_check(int(sum.tickets) == int(res.tickets) and int(sum.shards) == int(res.shards) and int(sum.cores) == int(res.cores), "%s: the sources add up to the totals (%s vs %s)" % [label, str(sum), str([res.tickets, res.shards, res.cores])])
	_check((res.sources as Array).size() == int(res.claimed), "%s: one source per claimed item" % label)
	_check(not kinds.has("checkin"), "%s: the village check-in is not claimed while the newbie gift runs" % label)


## 每天能領的每日獎勵（登入禮、村莊簽到）有幾個。
func _daily_entries(day_str: String) -> Array[String]:
	var out: Array[String] = []
	if bool(meta.login_gift_status().get("claimable", false)):
		out.append("login_gift")
	if meta.can_claim_daily_checkin(day_str):
		out.append("village_checkin")
	return out


func _check_week() -> void:
	_fresh("week")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7007
	var week_claim_all := 0
	var week_one_time_quest := 0
	var week_gift := 0
	var lines := PackedStringArray()
	for i in range(8):
		var day := i + 1
		# 第 8 天用今天的日期：一鍵全領也用今天的日期判斷簽到，兩邊才不會各算一次。
		var day_str := Time.get_date_string_from_system() if day == 8 else "2027-01-%02d" % day
		meta.debug_login_today = d0 + i
		var entries := _daily_entries(day_str)
		if day <= 7:
			_check(str(entries) == str(["login_gift"]), "day %d: the only daily reward is the newbie login gift (%s)" % [day, str(entries)])
			_check(not meta.can_claim_daily_checkin(day_str) and not bool(meta.claim_daily_checkin(day_str).get("ok", false)), "day %d: the village check-in cannot be claimed during the newbie week" % day)
		else:
			_check(str(entries) == str(["village_checkin"]), "day %d: after the gift the only daily reward is the village check-in (%s)" % [day, str(entries)])
		var gift_tickets := 0
		if entries.has("login_gift"):
			var g: Dictionary = meta.claim_login_gift()
			gift_tickets = int(g.get("tickets", 0))
		var checkin_tickets := 0
		if entries.has("village_checkin"):
			var c: Dictionary = meta.claim_daily_checkin(day_str)
			_check(bool(c.get("ok", false)) and int(c.get("day", 0)) == day - 7, "day %d: the village check-in starts from its day 1 after the gift (got day %d)" % [day, int(c.get("day", 0))])
			checkin_tickets = int(c.get("tickets", 0))
		# 一般玩法：每天 4 局（每局 1,500 擊殺、4 精英、2 道封隙），有券就十連一次。
		for r in range(4):
			meta.record_bounty_event("kills", 1500)
			meta.record_bounty_event("elites", 4)
			meta.record_bounty_event("seals", 2)
			meta.record_leaderboard_run(1500)
		if meta.can_pull_gacha(10):
			meta.pull_gacha(10, rng, "all")
		var res: Dictionary = meta.claim_all_ready_rewards()
		var ca := int(res.get("tickets", 0))
		if res.has("sources"):
			for src in res.sources:
				_check(str(src.get("kind", "")) != "checkin", "day %d: one-tap claim never takes a second daily check-in" % day)
		if day == 7:
			_check(not meta.can_claim_daily_checkin(Time.get_date_string_from_system()), "day 7: the day the gift ends there is still only one daily reward (check-in starts tomorrow)")
		if day <= 7:
			week_claim_all += ca
			week_one_time_quest += _one_time_quest_tickets(res)
			week_gift += gift_tickets
			_check(ca - _one_time_quest_tickets(res) <= DAY1_TICKET_CAP, "day %d: one-tap claim gives at most %d daily tickets (got %d daily of %d total)" % [day, DAY1_TICKET_CAP, ca - _one_time_quest_tickets(res), ca])
		lines.append("day%d gift=%d checkin=%d claim_all=%d" % [day, gift_tickets, checkin_tickets, ca])
	print("R94_3B_WEEK " + " | ".join(lines))
	_check(week_gift == 100, "the 7 gift days still give exactly 100 tickets (got %d)" % week_gift)
	_check(week_claim_all - week_one_time_quest <= week_gift, "over the newbie week one-tap daily claims give fewer tickets than the gift (%d daily of %d total vs %d)" % [week_claim_all - week_one_time_quest, week_claim_all, week_gift])


func _check_old_saves() -> void:
	# 一次領過 100 抽的舊存檔：簽到第 3 日接著領第 4 日；已領的榜單與教學不再發。
	var legacy := "user://r94_3b_legacy_%d.cfg" % Time.get_ticks_usec()
	paths.append(legacy)
	var cfg := ConfigFile.new()
	cfg.set_value("r56", "summon_tickets", 77)
	cfg.set_value("r61", "newbie_pack_claimed", true)
	cfg.set_value("r61", "campaign_quests_claimed", ["tut_claim_newbie", "tut_first_10pull"])
	cfg.set_value("r57", "last_checkin_date", "2027-02-03")
	cfg.set_value("r57", "daily_streak", 3)
	cfg.set_value("r57", "total_checkins", 3)
	cfg.set_value("r63", "leaderboard_rewards_claimed", ["rank_top10", "rank_top5"])
	cfg.set_value("r63", "total_lifetime_kills", 20000)
	cfg.save(legacy)
	meta.debug_use_save_path(legacy, false)
	_check(int(meta.summon_tickets) == 77 and int(meta.daily_streak) == 3, "legacy save loads its tickets and streak untouched (%d, %d)" % [int(meta.summon_tickets), int(meta.daily_streak)])
	_check(meta.can_claim_daily_checkin("2027-02-04"), "legacy save (took the 100 pulls): the village check-in goes on")
	var c: Dictionary = meta.claim_daily_checkin("2027-02-04")
	_check(bool(c.get("ok", false)) and int(c.get("day", 0)) == 4, "legacy save: next check-in is day 4 (got %s)" % str(c))
	_check(not bool(meta.claim_leaderboard_reward("rank_top10").get("ok", false)) and not bool(meta.claim_campaign_quest("tut_claim_newbie").get("ok", false)), "legacy save: rewards already taken are not given again")
	_check(int(meta.summon_tickets) == 77 + int(DAILY.day_reward(4).tickets), "legacy save: nothing taken back, only today's check-in added (%d)" % int(meta.summon_tickets))
	# 新手期中途的舊存檔（登入禮領了 3 天、村莊簽到也簽過 2 天）：簽到暫停但天數不扣，登入禮領完後接著第 3 日。
	var mid := "user://r94_3b_mid_%d.cfg" % Time.get_ticks_usec()
	paths.append(mid)
	var cfg2 := ConfigFile.new()
	cfg2.set_value("r56", "summon_tickets", 40)
	cfg2.set_value("r57", "last_checkin_date", "2027-03-02")
	cfg2.set_value("r57", "daily_streak", 2)
	cfg2.set_value("r57", "total_checkins", 2)
	cfg2.set_value("r94c", "login_gift_days", 3)
	cfg2.set_value("r94c", "login_gift_last_day", d0 + 40)
	cfg2.save(mid)
	meta.debug_use_save_path(mid, false)
	_check(int(meta.daily_streak) == 2 and int(meta.total_checkins) == 2 and int(meta.summon_tickets) == 40, "mid-newbie save keeps its check-in days and tickets")
	_check(not meta.can_claim_daily_checkin("2027-03-03"), "mid-newbie save: the village check-in waits for the gift")
	for i in range(4):
		meta.debug_login_today = d0 + 41 + i
		meta.claim_login_gift()
	_check(bool(meta.login_gift_status().get("complete", false)), "mid-newbie save finishes the gift")
	_check(not meta.can_claim_daily_checkin("2027-03-09"), "mid-newbie save: on the day the gift ends the check-in still waits")
	meta.debug_login_today = d0 + 45
	var c2: Dictionary = meta.claim_daily_checkin("2027-03-10")
	_check(bool(c2.get("ok", false)) and int(c2.get("day", 0)) == 3 and int(meta.total_checkins) == 3, "mid-newbie save: after the gift the check-in carries on at day 3 (got %s)" % str(c2))
	meta.load_progress()
	_check(int(meta.daily_streak) == 3 and str(meta.last_checkin_date) == "2027-03-10", "mid-newbie save: the check-in survives save and load")


func _check_claim_all_count() -> void:
	if not has_new:
		_check(false, "claim_all_ready_count() exists")
		return
	_fresh("count")
	meta.debug_login_today = d0
	meta.claim_login_gift()
	meta.claim_all_ready_rewards()
	meta.debug_login_today = d0 + 1
	var badges: Dictionary = meta.get_village_badges()
	_check(int(badges.total_claimable) >= 1, "next day: the badge counts the ready login gift")
	_check(int(meta.claim_all_ready_count()) == 0 and not bool(meta.claim_all_ready_rewards().get("ok", false)), "next day with only the gift ready: one-tap claim has nothing to claim and says so (count %d)" % int(meta.claim_all_ready_count()))
	meta.record_bounty_event("kills", 200)
	_check(int(meta.claim_all_ready_count()) == 1, "a finished bounty makes the count 1 (got %d)" % int(meta.claim_all_ready_count()))
	var r: Dictionary = meta.claim_all_ready_rewards()
	_check(int(r.get("claimed", 0)) == 1, "and pressing it claims exactly that one")


func _open_village(size: Vector2i) -> Array:
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE)
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _frames(6)
	menu._show_panel("realm")
	await _frames(2)
	menu.realm_board.set_tab("village")
	await _frames(3)
	return [view, menu]


func _close(opened: Array) -> void:
	var overlay := root.get_node_or_null("GachaRevealOverlay")
	if overlay != null:
		overlay.queue_free()
	(opened[1] as Node).queue_free()
	(opened[0] as Node).queue_free()
	await _frames(2)
	MOBILE_TUNING.set_device_hints_override_for_tests()


func _check_village_card() -> void:
	_fresh("ui")
	meta.debug_login_today = d0
	var opened := await _open_village(Vector2i(390, 844))
	var menu: Node = opened[1]
	var board: Node = menu.realm_board
	var card := board.find_child("DailyCheckinCard", true, false) as Control
	var btn := board.find_child("ClaimDailyCheckin", true, false) as Button
	_check(card != null and btn != null, "village shows the daily reward card")
	if btn != null:
		_check(str(btn.get_meta("daily_entry", "")) == "login_gift" and btn.text.contains("領取第 1 天") and not btn.disabled, "newbie week: the village daily card is the login gift, day 1 (%s)" % btn.text)
		var card_text := ""
		for node in card.find_children("*", "Label", true, false):
			card_text += str((node as Label).text)
		_check(card_text.contains("新手登入禮") and not card_text.contains("村莊每日簽到（第"), "newbie week: the card names the login gift, not a second check-in (%s)" % card_text.replace("\n", " "))
		var before: int = meta.summon_tickets
		btn.pressed.emit()
		await _frames(4)
		_check(int(meta.summon_tickets) == before + 20 and int(meta.login_gift_days) == 1, "pressing it claims login gift day 1 (+20 tickets)")
		_check(root.get_node_or_null("GachaRevealOverlay") != null, "claiming from the village plays the gift reveal")
		_check(meta.last_checkin_date == "", "the village check-in was not claimed as well")
		var btn2 := board.find_child("ClaimDailyCheckin", true, false) as Button
		_check(btn2 != null and btn2.disabled and btn2.text.contains("今天"), "after claiming the card says come back tomorrow (%s)" % (btn2.text if btn2 != null else "missing"))
	var quick := board.find_child("ClaimAllRewards", true, false) as Button
	if has_new and quick != null:
		var n := int(meta.claim_all_ready_count())
		_check(quick.text == ("一鍵全領(%d)" % n if n > 0 else "無待領"), "the one-tap button shows what it will really claim (%s, count %d)" % [quick.text, n])
	await _close(opened)
	# 7 天領完：卡片換回村莊每日簽到。
	_fresh("ui_done")
	meta.login_gift_days = 7
	meta.login_gift_last_day = d0
	meta.debug_login_today = d0 + 1
	var opened2 := await _open_village(Vector2i(390, 844))
	var board2: Node = (opened2[1] as Node).realm_board
	var btn3 := board2.find_child("ClaimDailyCheckin", true, false) as Button
	_check(btn3 != null and str(btn3.get_meta("daily_entry", "")) == "village_checkin" and btn3.text.contains("簽到"), "after the gift the village card is the daily check-in (%s)" % (btn3.text if btn3 != null else "missing"))
	await _close(opened2)


func _finish() -> void:
	if failures.is_empty():
		print("R94_3B_DAILY_REWARDS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3B_DAILY_REWARDS_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 60))])
	quit(0 if failures.is_empty() else 1)
