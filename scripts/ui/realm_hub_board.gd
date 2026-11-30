extends VBoxContainer

signal dungeon_launch_requested(floor_num: int)
signal bonus_launch_requested
signal world_boss_launch_requested(boss_id: String)
signal content_refreshed

const TAB_STYLE := preload("res://scripts/ui/tab_style.gd")
const DUNGEON := preload("res://scripts/services/dungeon_catalog.gd")
const BONUS := preload("res://scripts/services/bonus_stage_catalog.gd")
const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const DAILY := preload("res://scripts/services/daily_checkin_catalog.gd")
const WORLD_BOSS := preload("res://scripts/services/world_boss_catalog.gd")
const REFORGE := preload("res://scripts/services/relic_reforge_catalog.gd")
const BREAKTHROUGH := preload("res://scripts/services/hero_breakthrough_catalog.gd")

var active_tab: String = "dungeon"
var last_pull_results: Array = []
var last_pull_note: String = ""
var last_action_note: String = ""

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	refresh()

func _text(value: String, font_size: int = 14, color: Color = Color("eaf7ff")) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(value: String, min_h: float = 44.0) -> Button:
	var button := Button.new()
	button.text = value
	button.clip_text = true
	button.custom_minimum_size = Vector2(0.0, min_h)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	return button

func _card(border: Color = Color("5c8fb0")) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0e2133")
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	return panel

func set_tab(tab_id: String) -> void:
	if tab_id in ["dungeon", "bonus", "boss", "bounty", "gacha", "growth"]:
		active_tab = tab_id
		refresh()

func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var wallet := _text("殘響 %d｜契約券 %d 張｜鍛造核心 %d｜突破 %s" % [
		MetaProgress.shards,
		MetaProgress.summon_tickets,
		MetaProgress.forge_cores,
		BREAKTHROUGH.current_title(MetaProgress.breakthrough_rank),
	], 13, Color("ffdc82"))
	wallet.name = "RealmWallet"
	add_child(wallet)

	var tabs := GridContainer.new()
	tabs.name = "RealmTabs"
	tabs.columns = 3
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	for entry in [
		["dungeon", "地宮"],
		["bonus", "金庫"],
		["boss", "世界王"],
		["bounty", "懸賞"],
		["gacha", "祈願精煉"],
		["growth", "簽到突破"],
	]:
		var btn := _button(entry[1], 44.0)
		btn.name = "Tab_" + entry[0]
		TAB_STYLE.apply(btn, active_tab == entry[0])
		btn.pressed.connect(func():
			if active_tab != entry[0]:
				active_tab = entry[0]
				last_action_note = ""
				refresh())
		tabs.add_child(btn)
	add_child(tabs)

	if last_action_note != "":
		add_child(_text(last_action_note, 13, Color("8ae0b2")))

	match active_tab:
		"dungeon":
			_build_dungeon_tab()
		"bonus":
			_build_bonus_tab()
		"boss":
			_build_world_boss_tab()
		"bounty":
			_build_bounty_tab()
		"gacha":
			_build_gacha_tab()
		"growth":
			_build_growth_tab()
	content_refreshed.emit()

func _build_dungeon_tab() -> void:
	add_child(_text("裂隙地宮・三層連戰（最高到達 第 %d 層・通關 %d 次）" % [MetaProgress.dungeon_best_floor, MetaProgress.dungeon_clears], 14, Color("9fe3ff")))
	for fdef in DUNGEON.FLOORS:
		var floor_num := int(fdef.floor)
		var unlocked := floor_num == 1 or MetaProgress.dungeon_best_floor >= floor_num - 1
		var card := _card(Color("6fd4ff") if unlocked else Color("415568"))
		card.name = "DungeonFloor_%d" % floor_num
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)
		box.add_child(_text("%s　獎勵：殘響 +%d・契約券 +%d" % [fdef.name, int(fdef.shard_reward), int(fdef.ticket_reward)], 15, Color("ffffff")))
		box.add_child(_text("%s（目標：%d 擊殺／限時 %d 秒）" % [fdef.desc, int(fdef.target_kills), int(fdef.time_limit)], 13, Color("b9d3e3")))
		var go := _button("挑戰第 %d 層" % floor_num if unlocked else "通關前一層解鎖", 44.0)
		go.name = "StartDungeon_%d" % floor_num
		go.disabled = not unlocked
		go.pressed.connect(func(): dungeon_launch_requested.emit(floor_num))
		box.add_child(go)
		add_child(card)

func _build_bonus_tab() -> void:
	var cfg := BONUS.config()
	var card := _card(Color("ffcf5c"))
	card.name = "BonusStageCard"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	box.add_child(_text("%s（已通關 %d 次）" % [cfg.name, MetaProgress.bonus_clears], 16, Color("ffe38a")))
	box.add_child(_text(str(cfg.desc), 14, Color("e6f4ff")))
	box.add_child(_text("基礎獎勵：殘響 +%d（擊殺最高再加 +%d）・裂隙契約券 +%d" % [BONUS.BASE_SHARD_REWARD, BONUS.MAX_KILL_BONUS, BONUS.TICKET_REWARD], 13, Color("9fe3ff")))
	var start_btn := _button("立即出擊・星輝金庫", 48.0)
	start_btn.name = "StartBonusStage"
	start_btn.pressed.connect(func(): bonus_launch_requested.emit())
	box.add_child(start_btn)
	add_child(card)

func _build_world_boss_tab() -> void:
	add_child(_text("世界王討伐戰（已通關 %d 場｜掉落殘響、契約券與聖物鍛造核心）" % MetaProgress.world_boss_clears, 14, Color("ff9e80")))
	for bdef in WORLD_BOSS.all_bosses():
		var bid := str(bdef.id)
		var best_rank := str(MetaProgress.world_boss_best_rank.get(bid, "未挑戰"))
		var best_score := int(MetaProgress.world_boss_best_score.get(bid, 0))
		var card := _card(Color("ff8a65"))
		card.name = "WorldBoss_" + bid
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)
		box.add_child(_text("%s（最高評級：%s｜分數 %d）" % [str(bdef.name), best_rank, best_score], 15, Color("ffe38a")))
		box.add_child(_text(str(bdef.desc), 13, Color("d4e9f7")))
		box.add_child(_text("基礎報酬：殘響 +%d・鍛造核心 +%d・契約券 +1～2" % [int(bdef.base_shards), int(bdef.base_cores)], 13, Color("9fe3ff")))
		var go := _button("討伐 %s" % str(bdef.name), 44.0)
		go.name = "StartWorldBoss_" + bid
		go.pressed.connect(func(): world_boss_launch_requested.emit(bid))
		box.add_child(go)
		add_child(card)

func _build_bounty_tab() -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.add_child(_text("刷寶懸賞・第 %d 輪（完成領取殘響與契約券）" % MetaProgress.bounty_cycle, 14, Color("9fe3ff")))
	var refresh_btn := _button("刷新懸賞", 40.0)
	refresh_btn.name = "RefreshBounties"
	refresh_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	refresh_btn.custom_minimum_size = Vector2(96.0, 40.0)
	refresh_btn.pressed.connect(func():
		MetaProgress.refresh_bounties()
		refresh())
	header.add_child(refresh_btn)
	add_child(header)

	for row in MetaProgress.get_bounty_rows():
		var card := _card(Color("8ae0b2") if bool(row.claimable) else Color("5c8fb0"))
		card.name = "Bounty_" + str(row.id)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)
		box.add_child(_text("%s　%d／%d　殘響 +%d・券 +%d" % [row.name, int(row.progress), int(row.target), int(row.shard_reward), int(row.ticket_reward)], 14))
		box.add_child(_text(str(row.desc), 13, Color("b9d3e3")))
		var bar := ProgressBar.new()
		bar.custom_minimum_size.y = 8
		bar.max_value = maxf(1.0, float(row.target))
		bar.value = float(row.progress)
		bar.show_percentage = false
		box.add_child(bar)
		var claim := _button("已領取" if bool(row.claimed) else ("領取獎勵" if bool(row.claimable) else "進行中"), 40.0)
		claim.name = "Claim_" + str(row.id)
		claim.disabled = not bool(row.claimable)
		var bid := str(row.id)
		claim.pressed.connect(func():
			MetaProgress.claim_bounty(bid)
			refresh())
		box.add_child(claim)
		add_child(card)

func _build_gacha_tab() -> void:
	var info := _card(Color("c98bff"))
	info.name = "GachaBanner"
	var ibox := VBoxContainer.new()
	ibox.add_theme_constant_override("separation", 6)
	info.add_child(ibox)
	ibox.add_child(_text("裂隙祈願・聖物召喚（完全免費局內貨幣，無付費內購）", 15, Color("ffe38a")))
	ibox.add_child(_text("機率公示：傳說 SSR 2%%｜史詩 SR 10%%｜精良 R 28%%｜普通 N 60%%" % [], 13, Color("d4e9f7")))
	ibox.add_child(_text("保底進度：距必出 SR 以上還差 %d 抽｜距必出 SSR 還差 %d 抽（累計 %d 抽）" % [
		maxi(1, GACHA.PITY_SR - MetaProgress.gacha_pity_sr),
		maxi(1, GACHA.PITY_SSR - MetaProgress.gacha_pity_ssr),
		MetaProgress.gacha_total_pulls
	], 13, Color("9fe3ff")))

	var pull_row := HBoxContainer.new()
	pull_row.add_theme_constant_override("separation", 8)
	var pull1 := _button("單抽（%s）" % MetaProgress.gacha_cost_text(1), 46.0)
	pull1.name = "PullOne"
	pull1.disabled = not MetaProgress.can_pull_gacha(1)
	pull1.pressed.connect(func(): _do_pull(1))
	var pull10 := _button("十連抽（%s）" % MetaProgress.gacha_cost_text(10), 46.0)
	pull10.name = "PullTen"
	pull10.disabled = not MetaProgress.can_pull_gacha(10)
	pull10.pressed.connect(func(): _do_pull(10))
	pull_row.add_child(pull1)
	pull_row.add_child(pull10)
	ibox.add_child(pull_row)
	add_child(info)

	if not last_pull_results.is_empty():
		var res_card := _card(Color("ffcf5c"))
		res_card.name = "GachaResultCard"
		var rbox := VBoxContainer.new()
		rbox.add_theme_constant_override("separation", 4)
		res_card.add_child(rbox)
		rbox.add_child(_text("本次祈願結果（%s）" % last_pull_note, 14, Color("ffe38a")))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for item in last_pull_results:
			var rarity := str(item.rarity)
			var c := _card(GACHA.rarity_color(rarity))
			var tag := "新獲得" if bool(item.is_new) else ("升星 Lv.%d (+%d 殘響)" % [int(item.level), int(item.refund)])
			c.add_child(_text("[%s] %s\n%s" % [rarity, str(item.name), tag], 12, GACHA.rarity_color(rarity)))
			grid.add_child(c)
		rbox.add_child(grid)
		add_child(res_card)

	var bonuses := MetaProgress.get_relic_bonuses()
	add_child(_text("聖物裝備與精煉詞條（總加成：傷害 +%d%%・生命 +%d%%・爆擊 +%d%%・移速 +%d%%）" % [
		roundi(float(bonuses.damage) * 100.0),
		roundi(float(bonuses.max_hp) * 100.0),
		roundi(float(bonuses.crit) * 100.0),
		roundi(float(bonuses.move_speed) * 100.0),
	], 13, Color("9fe3ff")))

	var owned_count := 0
	for def in GACHA.all_relics():
		var rid := str(def.id)
		var lv := int(MetaProgress.relic_levels.get(rid, 0))
		if lv <= 0:
			continue
		owned_count += 1
		var equipped := MetaProgress.relic_equipped.has(rid)
		var af: Variant = MetaProgress.relic_affixes.get(rid, {})
		var af_text := str(af.get("label", "尚未精煉詞條")) if af is Dictionary and not af.is_empty() else "尚未精煉詞條"
		var card := _card(GACHA.rarity_color(str(def.rarity)) if equipped else Color("49657a"))
		card.name = "Relic_" + rid
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)
		vbox.add_child(_text("[%s] %s Lv.%d｜%s" % [def.rarity, def.name, lv, def.desc], 13, GACHA.rarity_color(str(def.rarity)) if equipped else Color("d8eaf5")))
		vbox.add_child(_text("精煉詞條：%s" % af_text, 12, Color(str(af.get("color", "9fb7c9"))) if af is Dictionary and not af.is_empty() else Color("8fa6b8")))
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		var eq := _button("已裝備" if equipped else "裝備", 38.0)
		eq.name = "Equip_" + rid
		eq.pressed.connect(func():
			MetaProgress.toggle_equip_relic(rid)
			refresh())
		var rf_cost := "1 核心" if MetaProgress.forge_cores >= REFORGE.CORE_COST else ("%d 殘響" % REFORGE.SHARD_COST)
		var rf := _button("精煉（%s）" % rf_cost, 38.0)
		rf.name = "Reforge_" + rid
		rf.disabled = not MetaProgress.can_reforge_relic(rid)
		rf.pressed.connect(func():
			var res := MetaProgress.reforge_relic(rid)
			if bool(res.get("ok", false)):
				last_action_note = "精煉成功：%s" % str(res.affix.label)
			refresh())
		btn_row.add_child(eq)
		btn_row.add_child(rf)
		vbox.add_child(btn_row)
		add_child(card)
	if owned_count == 0:
		add_child(_text("尚未擁有聖物，點上方「單抽」即可使用免費新手契約券體驗！", 13, Color("b9d3e3")))

func _build_growth_tab() -> void:
	# 1. Daily 7-day check-in card
	var checkin_card := _card(Color("8ae0b2"))
	checkin_card.name = "DailyCheckinCard"
	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 6)
	checkin_card.add_child(cbox)
	var next_day := DAILY.next_day_index(MetaProgress.daily_streak)
	var today_rew := DAILY.day_reward(next_day)
	var can_claim := MetaProgress.can_claim_daily_checkin()
	cbox.add_child(_text("每日七日簽到（已累計 %d 天｜下一領取：第 %d 日・%s）" % [MetaProgress.total_checkins, next_day, str(today_rew.name)], 15, Color("ffe38a")))
	cbox.add_child(_text("本日獎勵：殘響 +%d・契約券 +%d・鍛造核心 +%d" % [int(today_rew.shards), int(today_rew.tickets), int(today_rew.cores)], 13, Color("d4e9f7")))
	var checkin_btn := _button("領取第 %d 日簽到獎勵" % next_day if can_claim else "今日已簽到（明日繼續）", 44.0)
	checkin_btn.name = "ClaimDailyCheckin"
	checkin_btn.disabled = not can_claim
	checkin_btn.pressed.connect(func():
		var res := MetaProgress.claim_daily_checkin()
		if bool(res.get("ok", false)):
			last_action_note = "簽到成功（第 %d 日）：殘響 +%d・券 +%d・核心 +%d" % [int(res.day), int(res.shards), int(res.tickets), int(res.cores)]
		refresh())
	cbox.add_child(checkin_btn)
	add_child(checkin_card)

	# 2. Hero Breakthrough card
	var bt_card := _card(Color("ffcf5c"))
	bt_card.name = "BreakthroughCard"
	var bbox := VBoxContainer.new()
	bbox.add_theme_constant_override("separation", 6)
	bt_card.add_child(bbox)
	var cur_rank := MetaProgress.breakthrough_rank
	var cur_b := BREAKTHROUGH.bonuses_for_rank(cur_rank)
	bbox.add_child(_text("英雄突破階級：Lv.%d／%d・%s" % [cur_rank, BREAKTHROUGH.MAX_RANK, BREAKTHROUGH.current_title(cur_rank)], 15, Color("ffe38a")))
	bbox.add_child(_text("目前永久全隊加成：傷害 +%d%%・生命 +%d%%・爆擊 +%d%%・移速 +%d%%" % [
		roundi(float(cur_b.damage) * 100.0),
		roundi(float(cur_b.max_hp) * 100.0),
		roundi(float(cur_b.crit) * 100.0),
		roundi(float(cur_b.move_speed) * 100.0),
	], 13, Color("9fe3ff")))
	var nxt := BREAKTHROUGH.next_tier(cur_rank)
	if nxt.is_empty():
		bbox.add_child(_text("已達最高突破階級「裂隙主宰」！", 14, Color("8ae0b2")))
	else:
		bbox.add_child(_text("下一階「%s」消耗：殘響 %d＋鍛造核心 %d" % [str(nxt.title), int(nxt.shard_cost), int(nxt.core_cost)], 13, Color("d4e9f7")))
		var bt_btn := _button("突破至 Lv.%d・%s" % [int(nxt.rank), str(nxt.title)], 46.0)
		bt_btn.name = "PerformBreakthrough"
		bt_btn.disabled = not MetaProgress.can_breakthrough()
		bt_btn.pressed.connect(func():
			var res := MetaProgress.perform_breakthrough()
			if bool(res.get("ok", false)):
				last_action_note = "英雄突破成功！晉升「%s」Lv.%d" % [str(res.title), int(res.rank)]
			refresh())
		bbox.add_child(bt_btn)
	add_child(bt_card)

func _do_pull(count: int) -> void:
	var res := MetaProgress.pull_gacha(count)
	if not bool(res.get("ok", false)):
		return
	last_pull_results = res.get("results", [])
	var refund := int(res.get("refund_shards", 0))
	last_pull_note = "%d 連抽｜重複返還 +%d 殘響" % [count, refund] if refund > 0 else "%d 連抽" % count
	refresh()
