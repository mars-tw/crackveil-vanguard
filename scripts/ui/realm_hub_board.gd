extends VBoxContainer

signal stage_launch_requested(stage_id: String)
signal dungeon_launch_requested(floor_num: int)
signal bonus_launch_requested
signal world_boss_launch_requested(boss_id: String)
signal spire_launch_requested(floor_num: int)
signal pvp_launch_requested(opp_id: String)
signal daily_rift_launch_requested(rift_id: String)
signal special_trial_launch_requested(trial_id: String)
signal elemental_stage_launch_requested(elem_id: String)
signal boss_rush_launch_requested(tier_id: String)
signal story_chapter_launch_requested(chapter_id: String, choice_buff: String)
signal content_refreshed

const TAB_STYLE := preload("res://scripts/ui/tab_style.gd")
const TEXT_FIT := preload("res://scripts/ui/text_fit.gd")
const STAGE_CATALOG := preload("res://scripts/services/stage_catalog.gd")
const DUNGEON := preload("res://scripts/services/dungeon_catalog.gd")
const BONUS := preload("res://scripts/services/bonus_stage_catalog.gd")
const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const DAILY := preload("res://scripts/services/daily_checkin_catalog.gd")
const WORLD_BOSS := preload("res://scripts/services/world_boss_catalog.gd")
const REFORGE := preload("res://scripts/services/relic_reforge_catalog.gd")
const BREAKTHROUGH := preload("res://scripts/services/hero_breakthrough_catalog.gd")
const SPIRE := preload("res://scripts/services/spire_tower_catalog.gd")
const RELIC_SETS := preload("res://scripts/services/relic_set_catalog.gd")
const SKINS := preload("res://scripts/services/skin_catalog.gd")
const SEASON := preload("res://scripts/services/season_trial_catalog.gd")
const AD_REWARDS := preload("res://scripts/services/ad_reward_catalog.gd")
const QUEST_CAMPAIGN := preload("res://scripts/services/quest_campaign_catalog.gd")
const LEADERBOARD := preload("res://scripts/services/leaderboard_catalog.gd")
const PVP_ARENA := preload("res://scripts/services/pvp_arena_catalog.gd")
const VILLAGE := preload("res://scripts/services/village_progression_catalog.gd")
const PET_JUNK_AD := preload("res://scripts/services/pet_junk_and_ad_catalog.gd")
const ELEMENTAL_STAGE := preload("res://scripts/services/elemental_stage_catalog.gd")
const ELEMENTAL_SSS := preload("res://scripts/services/elemental_sss_catalog.gd")
const BOSS_RUSH := preload("res://scripts/services/boss_rush_catalog.gd")
const ELEMENTAL_TOTEM := preload("res://scripts/services/elemental_totem_catalog.gd")
const TITLE_CATALOG := preload("res://scripts/services/title_catalog.gd")
const PET_FUSION_AFK := preload("res://scripts/services/pet_fusion_afk_catalog.gd")
const LUCKY_WHEEL_EVO := preload("res://scripts/services/lucky_wheel_evo_catalog.gd")
const GOD_BLESSING := preload("res://scripts/services/god_blessing_catalog.gd")
const WAVE_SHOP := preload("res://scripts/services/wave_shop_catalog.gd")
const SPIRE_BOARD := preload("res://scripts/services/spire_board_catalog.gd")
const STORY_CAMPAIGN := preload("res://scripts/services/story_campaign_catalog.gd")
const TALENT_TREE := preload("res://scripts/services/talent_tree_catalog.gd")
const STORY_OVERLAY := preload("res://scripts/ui/story_dialogue_overlay.gd")
const ABYSS_GACHA := preload("res://scripts/services/abyss_gacha_catalog.gd")
const ABYSS_EXPEDITION := preload("res://scripts/services/abyss_expedition_catalog.gd")
const DAILY_RIFT := preload("res://scripts/services/daily_rift_catalog.gd")
const ASCENSION := preload("res://scripts/services/ascension_catalog.gd")
const CELESTIAL_GACHA := preload("res://scripts/services/celestial_gacha_catalog.gd")
const GUILD_RAID := preload("res://scripts/services/guild_raid_catalog.gd")
const SPECIAL_DROP := preload("res://scripts/services/special_drop_catalog.gd")
const SPECIAL_TRIAL := preload("res://scripts/services/special_trial_catalog.gd")
const ELITE_BOUNTY := preload("res://scripts/services/elite_bounty_catalog.gd")
const EQUIP_ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const GACHA_REVEAL := preload("res://scripts/ui/gacha_reveal_overlay.gd")

const ART_PATHS := {
	"banner_dungeon": "res://assets/art/r58/banner_dungeon.webp",
	"banner_world_boss": "res://assets/art/r58/banner_world_boss.webp",
	"banner_gacha": "res://assets/art/r58/banner_gacha.webp",
	"banner_tower": "res://assets/art/r58/banner_tower.webp",
	"banner_ad_supply": "res://assets/art/r91/banner_ad_supply.webp",
	"emblem_tower": "res://assets/art/r58/icon_tower.webp",
	"emblem_boss": "res://assets/art/r58/icon_boss.webp",
	"emblem_gacha": "res://assets/art/r58/icon_gacha.webp",
	"emblem_season": "res://assets/art/r58/icon_dungeon.webp",
	"emblem_ad100x": "res://assets/art/r58/icon_ad100x.webp",
}

const VALID_TABS := [
	"village", "portal", "altar", "honor",
	"dungeon", "tower", "boss", "bonus", "bounty", "gacha", "growth", "ads", "pvp",
]

var active_tab: String = "village"
var village_sub: String = "quests"
var portal_sub: String = "maps"
var altar_sub: String = "pull"
var honor_sub: String = "ads"
var gacha_pool_filter: String = "all"
var leaderboard_filter: String = "total"
var last_pull_results: Array = []
var last_pull_note: String = ""
var last_action_note: String = ""
var _pull_in_flight: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	refresh()

func _apply_touch_scroll_pass(node: Node) -> void:
	for child in node.get_children():
		if child is Label or child is TextureRect or child is ProgressBar:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		elif child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		_apply_touch_scroll_pass(child)

func _station_for_tab(tab_id: String) -> String:
	match tab_id:
		"village", "bounty":
			return "village"
		"portal", "dungeon", "tower", "boss", "bonus":
			return "portal"
		"altar", "gacha", "growth":
			return "altar"
		"honor", "pvp", "ads":
			return "honor"
		_:
			return "village"

func _text(value: String, font_size: int = 14, color: Color = Color("eaf7ff")) -> Label:
	var label := Label.new()
	label.text = TEXT_FIT.glue(value)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(value: String, min_h: float = 44.0) -> Button:
	var button := Button.new()
	button.text = value
	button.clip_text = true
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.custom_minimum_size = Vector2(0.0, maxf(min_h, 42.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	return button

func _card(border: Color = Color("5c8fb0")) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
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

func _banner(art_key: String, emblem_key: String, title: String, subtitle: String, border: Color) -> PanelContainer:
	var card := _card(border)
	card.name = "Banner_" + art_key
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var art_path := str(ART_PATHS.get(art_key, ""))
	if art_path != "" and ResourceLoader.exists(art_path):
		var tex := load(art_path) as Texture2D
		if tex != null:
			var tr := TextureRect.new()
			tr.name = "Art_" + art_key
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.custom_minimum_size = Vector2(0.0, 86.0)
			tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_child(tr)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var emb_path := str(ART_PATHS.get(emblem_key, ""))
	if emb_path != "" and ResourceLoader.exists(emb_path):
		var etex := load(emb_path) as Texture2D
		if etex != null:
			var er := TextureRect.new()
			er.texture = etex
			er.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			er.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			er.custom_minimum_size = Vector2(36.0, 36.0)
			head.add_child(er)
	var txt_col := VBoxContainer.new()
	txt_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_col.add_child(_text(title, 15, Color("ffe38a")))
	txt_col.add_child(_text(subtitle, 12, Color("c9e3f5")))
	head.add_child(txt_col)
	box.add_child(head)
	return card

func current_section_title() -> String:
	match _station_for_tab(active_tab):
		"village":
			return "天賦與圖騰" if village_sub == "totem" else "前哨村莊・任務"
		"portal":
			return "主線劇情・副本出擊"
		"altar":
			return "抽卡召喚" if altar_sub == "pull" else "英雄突破・裝備庫"
		"honor":
			return "補給領獎" if honor_sub == "ads" else "公會排行・賽季"
		_:
			return "前哨村莊"


func set_tab(tab_id: String) -> void:
	if tab_id in VALID_TABS:
		active_tab = tab_id
		if tab_id in ["dungeon", "tower", "boss", "bonus"]:
			portal_sub = tab_id
		elif tab_id == "gacha":
			altar_sub = "pull"
		elif tab_id == "growth":
			altar_sub = "upgrade"
		elif tab_id == "ads":
			honor_sub = "ads"
		elif tab_id == "pvp":
			honor_sub = "rank"
		elif tab_id in ["village", "bounty"]:
			village_sub = "quests"
		refresh()

func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var vprog := VILLAGE.compute_level(MetaProgress)
	var vlv := int(vprog.level)
	var wallet := _text("冒險 Lv.%d｜殘響 %d｜契約券 %d｜核心 %d｜戰力 %d" % [
		vlv,
		MetaProgress.shards,
		MetaProgress.summon_tickets,
		MetaProgress.forge_cores,
		MetaProgress.get_squad_combat_power(),
	], 13, Color("ffdc82"))
	wallet.name = "RealmWallet"
	add_child(wallet)

	# Clean 4-station Outpost Village bar with smart red-dot counters
	var badges := MetaProgress.get_village_badges()
	var cur_station := _station_for_tab(active_tab)
	var tabs := HBoxContainer.new()
	tabs.name = "VillageStations"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", 6)
	for entry in [
		["village", "村莊"],
		["portal", "主線"],
		["altar", "抽卡"],
		["honor", "補給"],
	]:
		var skey := str(entry[0])
		var b_cnt := int(badges.get(skey, 0))
		var label_txt := "%s(%d)" % [str(entry[1]), b_cnt] if b_cnt > 0 else str(entry[1])
		var btn := _button(label_txt, 44.0)
		btn.name = "Station_" + skey
		TAB_STYLE.apply(btn, cur_station == skey)
		btn.pressed.connect(func():
			if cur_station != skey:
				active_tab = skey
				if skey == "altar":
					altar_sub = "pull"
				elif skey == "honor":
					honor_sub = "ads"
				last_action_note = ""
				refresh())
		tabs.add_child(btn)
	add_child(tabs)

	# R91: Streamlined single action strip (逛村莊 + 一鍵全領 + 一鍵配裝) — zero redundant nav rows!
	# R93.3：窄畫面（360、375 寬的暫停村莊頁）四顆擠一排時「▶ 返回戰鬥」一字一行；改成兩欄兩排。
	var narrow_board := size.x < 520.0 or (get_viewport() != null and get_viewport().get_visible_rect().size.x < 700.0)
	var quick_row := GridContainer.new()
	quick_row.columns = 2 if narrow_board else 4
	quick_row.name = "VillageQuickBar"
	quick_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_row.add_theme_constant_override("h_separation", 6)
	quick_row.add_theme_constant_override("v_separation", 6)
	var walk_btn := _button("逛村莊", 38.0)
	walk_btn.name = "EnterSideScrollVillageBtn"
	walk_btn.pressed.connect(func():
		var v_ov := preload("res://scripts/ui/village_sidescroll_overlay.gd")
		v_ov.present(get_tree(), _on_sidescroll_feature_from_hub))
	var tot_claim := int(badges.get("total_claimable", 0))
	var claim_all_btn := _button("一鍵全領(%d)" % tot_claim if tot_claim > 0 else "無待領", 38.0)
	claim_all_btn.name = "ClaimAllRewards"
	claim_all_btn.disabled = tot_claim <= 0
	claim_all_btn.pressed.connect(func():
		var res := MetaProgress.claim_all_ready_rewards()
		if bool(res.get("ok", false)):
			last_action_note = "一鍵全領 %d 項：殘響 +%d・券 +%d・核心 +%d" % [int(res.claimed), int(res.shards), int(res.tickets), int(res.cores)]
		refresh())
	var auto_eq_btn := _button("一鍵配裝", 38.0)
	auto_eq_btn.name = "AutoEquipBest"
	auto_eq_btn.pressed.connect(func():
		var res := MetaProgress.auto_equip_best_loadout()
		last_action_note = "已自動裝備最強陣容：隨從 %d・技能 %d・神裝 %d・聖物 %d" % [int(res.followers), int(res.skills), int(res.gear), int(res.relics)]
		refresh())
	quick_row.add_child(walk_btn)
	quick_row.add_child(claim_all_btn)
	quick_row.add_child(auto_eq_btn)
	if GameManager != null and bool(GameManager.game_running) and bool(GameManager.manual_paused):
		var resume_btn := _button("▶ 返回戰鬥", 38.0)
		resume_btn.name = "PauseQuickResumeBtn"
		resume_btn.pressed.connect(func():
			GameManager.set_manual_pause(false))
		quick_row.add_child(resume_btn)
	add_child(quick_row)

	if last_action_note != "":
		add_child(_text(last_action_note, 13, Color("8ae0b2")))

	match cur_station:
		"village":
			_build_village_station(vprog)
		"portal":
			_build_portal_station(vlv)
		"altar":
			_build_altar_station()
		"honor":
			_build_honor_station()
	_apply_touch_scroll_pass(self)
	content_refreshed.emit()
	# R93.2：排好之後把小於 12px、放不下的字調整好（窄手機的分頁、抽卡子分頁、單抽／十連鈕）。
	_fit_texts_later()


func _fit_texts_later() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_inside_tree():
		# R93.3：平板畫面大，內文下限再加 1px（12px 的中文字實際筆畫只有約 10px 高，複驗看起來偏小）。
		var tablet := MobileTuning.use_tablet_ui(MobileTuning.ui_layout_size(get_viewport().get_visible_rect().size))
		TEXT_FIT.fit_tree(self, 13 if tablet else TEXT_FIT.MIN_FONT)

func _build_village_station(vprog: Dictionary) -> void:
	# R91: Sub-tabs right at top so clicking ★天賦強化 immediately shows TalentTreeCard with zero scrolling!
	var v_sub := HBoxContainer.new()
	v_sub.name = "VillageSubTabs"
	v_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v_sub.add_theme_constant_override("separation", 6)
	for entry in [["quests", "任務"], ["totem", "天賦"], ["expedition", "遠征"], ["rogue", "玩法"]]:
		var sk := str(entry[0])
		var sb := _button(str(entry[1]), 40.0)
		sb.name = "VillageSub_" + sk
		TAB_STYLE.apply(sb, village_sub == sk)
		sb.pressed.connect(func():
			village_sub = sk
			refresh())
		v_sub.add_child(sb)
	add_child(v_sub)

	if village_sub == "quests":
		var obj := VILLAGE.next_objective(MetaProgress)
		var guide := _card(Color("ffcf5c"))
		guide.name = "VillageGuideCard"
		var gbox := VBoxContainer.new()
		gbox.add_theme_constant_override("separation", 5)
		guide.add_child(gbox)
		gbox.add_child(_text("前哨村莊・冒險等級 Lv.%d／%d（破關升級解鎖更多副本）" % [int(vprog.level), VILLAGE.MAX_LEVEL], 15, Color("ffe38a")))
		var lv_bar := ProgressBar.new()
		lv_bar.custom_minimum_size.y = 8
		lv_bar.max_value = float(vprog.next_xp)
		lv_bar.value = float(vprog.progress)
		lv_bar.show_percentage = false
		gbox.add_child(lv_bar)
		gbox.add_child(_text("村長指引：%s" % str(obj.text), 13, Color("e6f4ff")))
		var go_btn := _button("一鍵前往下一步", 40.0)
		go_btn.name = "VillageNextStep"
		go_btn.pressed.connect(func():
			active_tab = str(obj.station)
			refresh())
		gbox.add_child(go_btn)
		add_child(guide)

		# Daily 7-day check-in right in the village square
		var checkin_card := _card(Color("8ae0b2"))
		checkin_card.name = "DailyCheckinCard"
		var cbox := VBoxContainer.new()
		cbox.add_theme_constant_override("separation", 5)
		checkin_card.add_child(cbox)
		var next_day := DAILY.next_day_index(MetaProgress.daily_streak)
		var today_rew := DAILY.day_reward(next_day)
		var can_claim := MetaProgress.can_claim_daily_checkin()
		cbox.add_child(_text("村莊每日簽到（第 %d 日・%s：殘響 +%d・券 +%d・核心 +%d）" % [next_day, str(today_rew.name), int(today_rew.shards), int(today_rew.tickets), int(today_rew.cores)], 13, Color("ffe38a")))
		var checkin_btn := _button("領取今日簽到獎勵" if can_claim else "今日已簽到（明日繼續）", 40.0)
		checkin_btn.name = "ClaimDailyCheckin"
		checkin_btn.disabled = not can_claim
		checkin_btn.pressed.connect(func():
			var res := MetaProgress.claim_daily_checkin()
			if bool(res.get("ok", false)):
				last_action_note = "簽到成功：殘響 +%d・券 +%d・核心 +%d" % [int(res.shards), int(res.tickets), int(res.cores)]
			refresh())
		cbox.add_child(checkin_btn)
		add_child(checkin_card)

		var eb_card := _card(Color("ffcf5c"))
		eb_card.name = "EliteBountyCard"
		var ebbox := VBoxContainer.new()
		ebbox.add_theme_constant_override("separation", 5)
		eb_card.add_child(ebbox)
		ebbox.add_child(_text("★ 精英懸賞令（達成戰鬥挑戰即領殘響／契約券／核心）", 13, Color("ffe38a")))
		for eb in ELITE_BOUNTY.all_bounties():
			var bid := str(eb.id)
			var prog := MetaProgress.get_elite_bounty_progress(bid)
			var tgt := int(eb.target)
			var claimed := MetaProgress.elite_bounties_claimed.has(bid)
			var ready := MetaProgress.is_elite_bounty_ready(bid)
			var txt := "%s（%d/%d）｜%s" % [str(eb.title), mini(prog, tgt), tgt, "✓ 已領取" if claimed else ("★ 可領取" if ready else str(eb.desc))]
			var bbtn := _button(txt, 38.0)
			bbtn.name = "EliteBountyBtn_" + bid
			bbtn.disabled = not ready
			bbtn.pressed.connect(func():
				var r := MetaProgress.claim_elite_bounty(bid)
				if bool(r.get("ok", false)):
					last_action_note = "精英懸賞完成：殘響 +%d・券 +%d・核 +%d" % [int(r.shards), int(r.tickets), int(r.cores)]
				refresh())
			ebbox.add_child(bbtn)
		add_child(eb_card)
	if village_sub == "rogue":
		# 1. Offline AFK Patrol + Junk Pet 3-to-1 Fusion Furnace
		var afk_prev := MetaProgress.get_afk_patrol_preview()
		var afk_card := _card(Color("8ae0b2"))
		afk_card.name = "AfkPatrolCard"
		var afkb := VBoxContainer.new()
		afkb.add_theme_constant_override("separation", 5)
		afk_card.add_child(afkb)
		afkb.add_child(_text("★ 離線掛機巡邏寶箱（已累積 %d 分鐘｜殘響 +%d・核心 +%d）" % [int(afk_prev.minutes), int(afk_prev.shards), int(afk_prev.cores)], 13, Color("ffe38a")))
		var afk_row := HBoxContainer.new()
		afk_row.add_theme_constant_override("separation", 6)
		var afk_btn := _button("一鍵領取掛機", 40.0)
		afk_btn.name = "ClaimAfkBtn"
		afk_btn.pressed.connect(func():
			var r := MetaProgress.claim_afk_patrol(false)
			if bool(r.get("ok", false)):
				last_action_note = "掛機寶箱入袋：殘響 +%d・核心 +%d" % [int(r.shards), int(r.cores)]
			refresh())
		var afk_ad := _button("雙倍領取（廣告/體驗）", 40.0)
		afk_ad.name = "DoubleAfkAdBtn"
		afk_ad.pressed.connect(func():
			AD_REWARDS.request_rewarded_ad(get_tree(), "afk_double", func(_id: String):
				var r := MetaProgress.claim_afk_patrol(true)
				if bool(r.get("ok", false)):
					last_action_note = "雙倍掛機入袋：殘響 +%d・核心 +%d" % [int(r.shards), int(r.cores)]
				refresh()))
		afk_row.add_child(afk_btn)
		afk_row.add_child(afk_ad)
		afkb.add_child(afk_row)
		var fusable := MetaProgress.count_fusable_junk_pets()
		var fuse_btn := _button("小廢物寵物 3 合 1 融合（可融合數 %d｜換 1 契約券 +150 殘響 +1%% 永傷）" % fusable, 42.0)
		fuse_btn.name = "FuseJunkPetsBtn"
		fuse_btn.disabled = fusable < PET_FUSION_AFK.FUSE_COST_PETS
		fuse_btn.pressed.connect(func():
			var r := MetaProgress.fuse_junk_pets()
			if bool(r.get("ok", false)):
				last_action_note = "寵物融合成功！契約券 +1・殘響 +150・累計融合 %d 次" % int(r.fusions_done)
			refresh())
		afkb.add_child(fuse_btn)
		add_child(afk_card)

		# 2. Boss Lucky Slot Wheel + 4 Super-Weapon Evolutions
		var wheel_card := _card(Color("ffcf5c"))
		wheel_card.name = "LuckyWheelEvoCard"
		var wb := VBoxContainer.new()
		wb.add_theme_constant_override("separation", 5)
		wheel_card.add_child(wb)
		wb.add_child(_text("★ 首領幸運轉盤（鑰匙 %d 把）＆ 超武覺醒合成（%d/4）" % [MetaProgress.boss_wheel_keys, MetaProgress.unlocked_evolutions.size()], 13, Color("ffe38a")))
		var has_key := MetaProgress.boss_wheel_keys >= 1
		var can_ad_spin := (not has_key) and MetaProgress.remaining_ad_rewards_today() > 0
		var spin_lbl := "轉動首領幸運轉盤（消耗 1 鑰匙・最高五連大獎！）" if has_key else ("★ 免費再轉 1 次幸運轉盤！（剩 %d/%d）" % [MetaProgress.remaining_ad_rewards_today(), AD_REWARDS.DAILY_CAP])
		var spin_btn := _button(spin_lbl, 42.0)
		spin_btn.name = "SpinBossWheelBtn"
		spin_btn.disabled = (not has_key) and (not can_ad_spin)
		spin_btn.pressed.connect(func():
			if MetaProgress.boss_wheel_keys >= 1:
				var r := MetaProgress.spin_boss_wheel(null, false)
				if bool(r.get("ok", false)):
					last_action_note = "%s 殘響 +%d・券 +%d・核心 +%d" % [str(r.label), int(r.shards), int(r.tickets), int(r.cores)]
				refresh()
			else:
				AD_REWARDS.request_rewarded_ad(get_tree(), "boss_wheel_free_spin", func(_id: String):
					var r := MetaProgress.spin_boss_wheel(null, true)
					if bool(r.get("ok", false)):
						last_action_note = "免費加轉：%s 殘響 +%d・券 +%d・核心 +%d" % [str(r.label), int(r.shards), int(r.tickets), int(r.cores)]
					refresh()))
		wb.add_child(spin_btn)
		for evo in LUCKY_WHEEL_EVO.all_evolutions():
			var eid := str(evo.id)
			var done := MetaProgress.unlocked_evolutions.has(eid)
			var ebtn := _button("%s｜%s" % [str(evo.name), "已覺醒" if done else ("合成：%d殘響+%d核心" % [int(evo.cost_shards), int(evo.cost_cores)])], 38.0)
			ebtn.name = "UnlockEvo_" + eid
			ebtn.disabled = done or MetaProgress.shards < int(evo.cost_shards) or MetaProgress.forge_cores < int(evo.cost_cores)
			ebtn.pressed.connect(func():
				var r := MetaProgress.unlock_evolution(eid)
				if bool(r.get("ok", false)):
					last_action_note = "超武覺醒成功：【%s】！" % str(r.name)
				refresh())
			wb.add_child(ebtn)
		add_child(wheel_card)

		# 3. Dual Rift Door God Blessings (Hades)
		var god_card := _card(Color("c98bff"))
		god_card.name = "GodDoorsCard"
		var gb := VBoxContainer.new()
		gb.add_theme_constant_override("separation", 5)
		god_card.add_child(gb)
		var cur_gb := GOD_BLESSING.blessing_by_id(MetaProgress.active_god_blessing_id)
		gb.add_child(_text("★ 雙門神明祝福抉擇（目前生效：%s）" % (str(cur_gb.name) if not cur_gb.is_empty() else "尚未選擇"), 13, Color("ffe38a")))
		var door_row := HBoxContainer.new()
		door_row.add_theme_constant_override("separation", 6)
		for door in MetaProgress.get_god_door_choices():
			var did := str(door.id)
			var dbtn := _button("%s\n%s" % [str(door.name), str(door.desc)], 52.0)
			dbtn.name = "GodDoor_" + did
			dbtn.pressed.connect(func():
				var r := MetaProgress.choose_god_door(did)
				if bool(r.get("ok", false)):
					last_action_note = "獲得神明祝福：【%s】！" % str(r.name)
				refresh())
			door_row.add_child(dbtn)
		gb.add_child(door_row)
		add_child(god_card)

		# 4. Brotato Wave Tactical Shop (Buy + Lock + Reroll)
		var shop_card := _card(Color("5ec8ff"))
		shop_card.name = "WaveShopCard"
		var shb := VBoxContainer.new()
		shb.add_theme_constant_override("separation", 5)
		shop_card.add_child(shb)
		shb.add_child(_text("★ 戰地疊加商店（購買可疊詞條｜支援鎖定與刷新）", 13, Color("ffe38a")))
		for sid in MetaProgress.wave_shop_shelf:
			var it := WAVE_SHOP.item_by_id(sid)
			if it.is_empty():
				continue
			var st := int(MetaProgress.wave_shop_owned.get(sid, 0))
			var locked := MetaProgress.wave_shop_locked.has(sid)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			var buyb := _button("%s(%d/%d) %d殘響｜%s" % [str(it.name), st, WAVE_SHOP.MAX_STACK, int(it.cost), str(it.desc)], 40.0)
			buyb.name = "BuyShop_" + sid
			buyb.disabled = st >= WAVE_SHOP.MAX_STACK or MetaProgress.shards < int(it.cost)
			buyb.pressed.connect(func():
				var r := MetaProgress.buy_wave_shop_item(sid)
				if bool(r.get("ok", false)):
					last_action_note = "購入【%s】Lv.%d" % [str(r.name), int(r.stack)]
				refresh())
			var lockb := _button("已鎖" if locked else "鎖定", 40.0)
			lockb.custom_minimum_size.x = 64.0
			lockb.size_flags_horizontal = Control.SIZE_SHRINK_END
			lockb.pressed.connect(func():
				MetaProgress.toggle_lock_wave_shop_item(sid)
				refresh())
			row.add_child(buyb)
			row.add_child(lockb)
			shb.add_child(row)
		var rr_btn := _button("刷新商店貨架（%d 殘響）" % WAVE_SHOP.REROLL_SHARD_COST, 38.0)
		rr_btn.name = "RerollShopBtn"
		rr_btn.disabled = MetaProgress.shards < WAVE_SHOP.REROLL_SHARD_COST
		rr_btn.pressed.connect(func():
			MetaProgress.reroll_wave_shop(false)
			refresh())
		shb.add_child(rr_btn)
		add_child(shop_card)

		# 5. Slay the Spire 10-Floor Branching Expedition Board + Async PvP Ghost Code
		var sb_card := _card(Color("ff6b9d"))
		sb_card.name = "SpireBoardCard"
		var sbb := VBoxContainer.new()
		sbb.add_theme_constant_override("separation", 5)
		sb_card.add_child(sbb)
		sbb.add_child(_text("★ 10 層分支遠征棋盤（第 %d／%d 層｜累計祝福 +%d%%｜通關 %d 次）" % [
			MetaProgress.spire_board_floor, SPIRE_BOARD.MAX_FLOOR,
			roundi(MetaProgress.spire_board_buff * 100.0), MetaProgress.spire_board_clears
		], 13, Color("ffe38a")))
		var br_row := HBoxContainer.new()
		br_row.add_theme_constant_override("separation", 6)
		for ch in SPIRE_BOARD.floor_choices(MetaProgress.spire_board_floor):
			var br_key := str(ch.branch)
			var ch_btn := _button("%s（殘響+%d・券+%d）" % [str(ch.label), int(ch.shards), int(ch.tickets)], 42.0)
			ch_btn.name = "SpireBoardBtn_" + br_key
			ch_btn.pressed.connect(func():
				var r := MetaProgress.advance_spire_board(br_key)
				if bool(r.get("ok", false)):
					last_action_note = "棋盤推進：%s（殘響 +%d・券 +%d）" % [str(r.label), int(r.shards), int(r.tickets)]
				refresh())
			br_row.add_child(ch_btn)
		sbb.add_child(br_row)
		add_child(sb_card)
		return

	if village_sub == "totem":
		# R91: Vanguard Talent Tree FIRST at the very top when clicking ★天賦強化!
		var tal_card := _card(Color("5ec8ff"))
		tal_card.name = "TalentTreeCard"
		var talb := VBoxContainer.new()
		talb.add_theme_constant_override("separation", 5)
		tal_card.add_child(talb)
		if ResourceLoader.exists("res://assets/art/r85/banner_talent_tree.webp"):
			var t_tex := load("res://assets/art/r85/banner_talent_tree.webp") as Texture2D
			if t_tex != null:
				var t_img := TextureRect.new()
				t_img.name = "TalentBannerArt"
				t_img.texture = t_tex
				t_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				t_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				t_img.custom_minimum_size = Vector2(0.0, 82.0)
				t_img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				talb.add_child(t_img)
		talb.add_child(_text("★ 先鋒天賦樹（猛攻／生存／財富 3 大系｜消耗殘響永久強化）", 13, Color("ffe38a")))
		var any_tal_afford := false
		for tal_chk in TALENT_TREE.all_talents():
			if MetaProgress.can_upgrade_talent(str(tal_chk.id)):
				any_tal_afford = true
				break
		var up_all_tal_btn := _button("一鍵強化全部可升天賦", 38.0)
		up_all_tal_btn.name = "UpgradeAllTalentsBtn"
		up_all_tal_btn.disabled = not any_tal_afford
		up_all_tal_btn.pressed.connect(func():
			var res := MetaProgress.upgrade_all_affordable_talents()
			if bool(res.get("ok", false)):
				last_action_note = "一鍵強化 %d 級天賦（消耗 %d 殘響）" % [int(res.upgraded), int(res.shards_spent)]
			refresh())
		talb.add_child(up_all_tal_btn)
		for tal in TALENT_TREE.all_talents():
			var tid := str(tal.id)
			var lv := int(MetaProgress.talent_levels.get(tid, 0))
			var cost := TALENT_TREE.upgrade_cost(tid, lv)
			var lbl := "%s Lv.%d/%d（%s）" % [str(tal.name), lv, TALENT_TREE.MAX_LEVEL, str(tal.desc)]
			lbl += "｜已滿級" if lv >= TALENT_TREE.MAX_LEVEL else ("｜升等 %d 殘響" % cost)
			var tbtn := _button(lbl, 38.0)
			tbtn.name = "TalentUp_" + tid
			tbtn.disabled = not MetaProgress.can_upgrade_talent(tid)
			tbtn.pressed.connect(func():
				var r := MetaProgress.upgrade_talent(tid)
				if bool(r.get("ok", false)):
					last_action_note = "天賦強化：【%s】Lv.%d！" % [str(tal.name), int(r.level)]
				refresh())
			talb.add_child(tbtn)
		add_child(tal_card)

		var syn := ELEMENTAL_TOTEM.synergy_tier(MetaProgress.elemental_totem_levels)
		var tot_card := _card(Color("ffe38a"))
		tot_card.name = "ElementalTotemsCard"
		var ttbox := VBoxContainer.new()
		ttbox.add_theme_constant_override("separation", 5)
		tot_card.add_child(ttbox)
		ttbox.add_child(_text("★ 元素共鳴圖騰（四象共鳴階級 Lv.%d｜全滿 Lv.10 獲得 +35%% 全隊戰力）" % syn, 13, Color("ffe38a")))
		for tdef in ELEMENTAL_TOTEM.all_totems():
			var tid := str(tdef.id)
			var lv := int(MetaProgress.elemental_totem_levels.get(tid, 0))
			var cost := ELEMENTAL_TOTEM.upgrade_cost(lv)
			var tlbl := "%s Lv.%d/%d（%s）" % [str(tdef.name), lv, ELEMENTAL_TOTEM.MAX_LEVEL, str(tdef.desc)]
			if lv < ELEMENTAL_TOTEM.MAX_LEVEL:
				tlbl += "｜升等：%d殘響+%d核心" % [int(cost.shards), int(cost.cores)]
			else:
				tlbl += "｜已滿級"
			var tbtn := _button(tlbl, 42.0)
			tbtn.name = "TotemUp_" + tid
			tbtn.disabled = not MetaProgress.can_upgrade_elemental_totem(tid)
			tbtn.pressed.connect(func():
				var res := MetaProgress.upgrade_elemental_totem(tid)
				if bool(res.get("ok", false)):
					last_action_note = "%s 強化至 Lv.%d！（四象共鳴 Lv.%d）" % [str(tdef.name), int(res.level), int(res.synergy_tier)]
				refresh())
			ttbox.add_child(tbtn)
		add_child(tot_card)

		var title_card := _card(Color("c98bff"))
		title_card.name = "VanguardTitlesCard"
		var tlbox := VBoxContainer.new()
		tlbox.add_theme_constant_override("separation", 5)
		title_card.add_child(tlbox)
		var cur_t := TITLE_CATALOG.title_by_id(MetaProgress.equipped_title_id)
		tlbox.add_child(_text("★ 先鋒稱號（目前佩戴：【%s】）" % str(cur_t.name), 13, Color("ffe38a")))
		for td in TITLE_CATALOG.all_titles():
			var tid := str(td.id)
			var owned := MetaProgress.unlocked_titles.has(tid) or (tid == "title_mythic_collector" and int(MetaProgress.get_elemental_sss_summary().total_owned) > 0)
			var eq := MetaProgress.equipped_title_id == tid
			var status_txt := "已佩戴" if eq else ("點擊佩戴" if owned else "未解鎖")
			var b := _button("【%s】%s｜%s" % [str(td.name), status_txt, str(td.desc)], 40.0)
			b.name = "TitleBtn_" + tid
			b.disabled = not owned or eq
			b.pressed.connect(func():
				if MetaProgress.equip_title(tid):
					last_action_note = "已佩戴稱號：【%s】" % str(td.name)
				refresh())
			tlbox.add_child(b)
		add_child(title_card)
		return

	if village_sub == "expedition":
		# Abyss Expedition Squad Dispatch
		var exp_power := ABYSS_EXPEDITION.compute_squad_power(MetaProgress)
		var vlv := int(vprog.level)
		add_child(_text("深淵遠征隊・派遣隨從賺抽卡資源（目前遠征戰力 %d｜已完成 %d 次）" % [exp_power, int(MetaProgress.expedition_clears)], 14, Color("5ec8ff")))
		for route in ABYSS_EXPEDITION.all_routes():
			var rid := str(route.id)
			var req_lv := int(route.req_level)
			var unlocked := vlv >= req_lv
			var mult := ABYSS_EXPEDITION.bonus_multiplier(exp_power, int(route.req_power))
			var ecard := _card(Color("5ec8ff") if unlocked else Color("49657a"))
			ecard.name = "Expedition_" + rid
			var ebox := VBoxContainer.new()
			ebox.add_theme_constant_override("separation", 4)
			ecard.add_child(ebox)
			ebox.add_child(_text("%s（Lv.%d｜倍率 %.1f×｜殘響 +%d・券 +%d・核心 +%d）" % [str(route.name), req_lv, mult, int(round(float(route.shards) * mult)), int(route.tickets), int(route.reforge_cores)], 13, Color("ffe38a") if unlocked else Color("9cb6c9")))
			ebox.add_child(_text(str(route.desc), 12, Color("b9d3e3")))
			var ebtn := _button("立即派遣遠征（已完成 %d 次）" % int(MetaProgress.expedition_clears_by_id.get(rid, 0)) if unlocked else "冒險等級 Lv.%d 解鎖" % req_lv, 42.0)
			ebtn.name = "Dispatch_" + rid
			ebtn.disabled = not unlocked
			ebtn.pressed.connect(func():
				var res := MetaProgress.dispatch_abyss_expedition(rid)
				if bool(res.get("ok", false)):
					last_action_note = "遠征凱旋（%.1f×）：殘響 +%d・券 +%d・核心 +%d" % [float(res.mult), int(res.shards), int(res.tickets), int(res.cores)]
				refresh())
			ebox.add_child(ebtn)
			add_child(ecard)
		return

	# Tutorial + Long Quests + Refreshable Bounties (Immediately visible on tap!)
	add_child(_text("新手教學引導任務", 14, Color("ffe38a")))
	for q in MetaProgress.get_campaign_quest_rows("tutorial"):
		_add_campaign_quest_card(q, Color("ffcf5c"))

	add_child(_text("長線終局里程碑任務", 14, Color("c98bff")))
	for q in MetaProgress.get_campaign_quest_rows("long"):
		_add_campaign_quest_card(q, Color("c98bff"))

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.add_child(_text("村莊刷寶懸賞・第 %d 輪" % MetaProgress.bounty_cycle, 14, Color("9fe3ff")))
	var refresh_btn := _button("刷新懸賞", 38.0)
	refresh_btn.name = "RefreshBounties"
	refresh_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	refresh_btn.custom_minimum_size = Vector2(96.0, 38.0)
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
		box.add_child(_text("%s　%d／%d　殘響 +%d・券 +%d" % [row.name, int(row.progress), int(row.target), int(row.shard_reward), int(row.ticket_reward)], 13))
		box.add_child(_text(str(row.desc), 12, Color("b9d3e3")))
		var claim := _button("已領取" if bool(row.claimed) else ("領取獎勵" if bool(row.claimable) else "進行中"), 36.0)
		claim.name = "Claim_" + str(row.id)
		claim.disabled = not bool(row.claimable)
		var bid := str(row.id)
		claim.pressed.connect(func():
			MetaProgress.claim_bounty(bid)
			refresh())
		box.add_child(claim)
		add_child(card)

func _build_portal_station(vlv: int) -> void:
	# Clean sub-filter inside Portal station: 主線地圖 / 地宮金庫 / 高塔世界王 / PvP
	var sub := GridContainer.new()
	sub.columns = 4
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.add_theme_constant_override("h_separation", 4)
	for entry in [["maps", "換地圖"], ["dungeon", "地宮金庫"], ["tower", "高塔王"], ["pvp", "PvP"]]:
		var btn := _button(entry[1], 38.0)
		btn.name = "Portal_" + entry[0]
		var key := str(entry[0])
		var is_on: bool = (portal_sub == key) or (key == "dungeon" and portal_sub == "bonus") or (key == "tower" and portal_sub == "boss")
		TAB_STYLE.apply(btn, is_on)
		btn.pressed.connect(func():
			portal_sub = entry[0]
			refresh())
		sub.add_child(btn)
	add_child(sub)

	if portal_sub == "maps":
		add_child(_banner("banner_dungeon", "emblem_season", "前哨傳送門・主線地圖切換", "選擇戰場立即出發刷怪升級，所有裝備與隨從同步出戰！", Color("6fd4ff")))
		for st in STAGE_CATALOG.get_stages():
			var sid := str(st.get("id", "moon"))
			var card := _card(Color("6fd4ff"))
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 4)
			card.add_child(box)
			box.add_child(_text("%s（頭目：%s）" % [str(st.get("name", sid)), str(st.get("boss_name", ""))], 15, Color("ffffff")))
			box.add_child(_text(str(st.get("summary", "主線裂隙戰場，擊殺怪物與頭目提升冒險等級。")), 12, Color("b9d3e3")))
			var go := _button("傳送至「%s」出擊" % str(st.get("name", sid)), 42.0)
			go.name = "StartMap_" + sid
			go.pressed.connect(func(): stage_launch_requested.emit(sid))
			box.add_child(go)
			add_child(card)
		return

	if portal_sub in ["dungeon", "bonus"]:
		add_child(_banner("banner_dungeon", "emblem_season", "裂隙地宮（最高 第 %d 層）＆ 星輝金庫" % MetaProgress.dungeon_best_floor, "逐層破關取得地宮賜福，或進入 60 秒星輝金庫狂刷殘響！", Color("6fd4ff")))
		for fdef in DUNGEON.FLOORS:
			var floor_num := int(fdef.floor)
			var unlocked := floor_num == 1 or MetaProgress.dungeon_best_floor >= floor_num - 1
			var card := _card(Color("6fd4ff") if unlocked else Color("415568"))
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 4)
			card.add_child(box)
			box.add_child(_text("%s　獎勵：殘響 +%d・券 +%d" % [fdef.name, int(fdef.shard_reward), int(fdef.ticket_reward)], 14, Color("ffffff")))
			var go := _button("挑戰地宮第 %d 層" % floor_num if unlocked else "通關前一層解鎖", 40.0)
			go.disabled = not unlocked
			go.pressed.connect(func(): dungeon_launch_requested.emit(floor_num))
			box.add_child(go)
			add_child(card)
		var cfg := BONUS.config()
		var bcard := _card(Color("ffcf5c"))
		var bbox := VBoxContainer.new()
		bbox.add_theme_constant_override("separation", 4)
		bcard.add_child(bbox)
		bbox.add_child(_text("%s（已通關 %d 次）" % [cfg.name, MetaProgress.bonus_clears], 15, Color("ffe38a")))
		bbox.add_child(_text(str(cfg.desc), 12, Color("e6f4ff")))
		var bbtn := _button("立即出擊・星輝金庫", 44.0)
		bbtn.pressed.connect(func(): bonus_launch_requested.emit())
		bbox.add_child(bbtn)
		add_child(bcard)

		# Daily Affix Rift Raid
		var today := DAILY_RIFT.today_rift()
		add_child(_text("每日詞條裂隙突襲（今日推薦：%s｜首通 1.5× 大獎）" % str(today.name), 14, Color("ffcf5c")))
		for rdef in DAILY_RIFT.all_rifts():
			var dr_id := str(rdef.id)
			var is_today := dr_id == str(today.id)
			var cleared := MetaProgress.daily_rift_cleared_ids.has(dr_id)
			var drcard := _card(Color("ffcf5c") if is_today else Color("5c8fb0"))
			drcard.name = "DailyRift_" + dr_id
			var drbox := VBoxContainer.new()
			drbox.add_theme_constant_override("separation", 4)
			drcard.add_child(drbox)
			var tag := "【今日加碼】" if is_today else ("【已首通】" if cleared else "【可挑戰】")
			drbox.add_child(_text("%s%s｜殘響 +%d・券 +%d・核心 +%d" % [tag, str(rdef.name), int(rdef.shards), int(rdef.tickets), int(rdef.reforge_cores)], 13, Color("ffe38a") if is_today else Color("eaf7ff")))
			drbox.add_child(_text(str(rdef.affix_desc), 12, Color("b9d3e3")))
			var drbtn := _button("突襲 %s" % str(rdef.name), 38.0)
			drbtn.name = "Launch_" + dr_id
			drbtn.pressed.connect(func(): daily_rift_launch_requested.emit(dr_id))
			drbox.add_child(drbtn)
			add_child(drcard)

		# Four Special Trial Stages (Exclusive Relic/Boss Drop Stages)
		add_child(_text("四大秘境試煉關卡（必掉抽卡池無法取得的專屬秘寶！）", 14, Color("8ae0b2")))
		for tdef in SPECIAL_TRIAL.all_trials():
			var tid := str(tdef.id)
			var req_lv := int(tdef.req_level)
			var t_ok := vlv >= req_lv
			var ddef := SPECIAL_DROP.drop_for_source(tid)
			var dlv := int(MetaProgress.special_drop_levels.get(str(ddef.get("id", "")), 0))
			var tcard := _card(Color("8ae0b2") if t_ok else Color("49657a"))
			tcard.name = "SpecialTrial_" + tid
			var tbox := VBoxContainer.new()
			tbox.add_theme_constant_override("separation", 4)
			tcard.add_child(tbox)
			var drop_txt := "專屬掉落：%s（Lv.%d/%d）" % [str(ddef.get("name", "")), dlv, SPECIAL_DROP.MAX_LEVEL] if not ddef.is_empty() else ""
			tbox.add_child(_text("%s（Lv.%d｜%s｜殘響 +%d・券 +%d）" % [str(tdef.name), req_lv, drop_txt, int(tdef.shards), int(tdef.tickets)], 13, Color("ffe38a") if t_ok else Color("9cb6c9")))
			tbox.add_child(_text(str(tdef.desc), 12, Color("b9d3e3")))
			var tbtn := _button("挑戰 %s" % str(tdef.name) if t_ok else "冒險 Lv.%d 解鎖" % req_lv, 38.0)
			tbtn.name = "Launch_" + tid
			tbtn.disabled = not t_ok
			tbtn.pressed.connect(func(): special_trial_launch_requested.emit(tid))
			tbox.add_child(tbtn)
			add_child(tcard)
		# R79: Main Story Campaign (6 Chapters with Dialogue + Tactical Choice!)
		var story_card := _card(Color("ffcf5c"))
		story_card.name = "StoryCampaignSection"
		var stbox := VBoxContainer.new()
		stbox.add_theme_constant_override("separation", 5)
		story_card.add_child(stbox)
		if ResourceLoader.exists("res://assets/art/cover.png"):
			var s_tex := load("res://assets/art/cover.png") as Texture2D
			if s_tex != null:
				var s_img := TextureRect.new()
				s_img.name = "StoryCampaignBannerArt"
				s_img.texture = s_tex
				s_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				s_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				s_img.custom_minimum_size = Vector2(0.0, 86.0)
				s_img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				stbox.add_child(s_img)
		stbox.add_child(_text("★ 主線劇情戰役（已通關 %d／%d 章｜含劇情對話與戰術抉擇）" % [MetaProgress.story_chapters_cleared.size(), STORY_CAMPAIGN.CHAPTERS.size()], 14, Color("ffe38a")))
		var st_bar := ProgressBar.new()
		st_bar.name = "StoryProgressBar"
		st_bar.min_value = 0.0
		st_bar.max_value = float(STORY_CAMPAIGN.CHAPTERS.size())
		st_bar.value = float(MetaProgress.story_chapters_cleared.size())
		st_bar.show_percentage = false
		st_bar.custom_minimum_size = Vector2(0.0, 10.0)
		stbox.add_child(st_bar)
		var next_ch := MetaProgress.get_next_story_chapter()
		if not next_ch.is_empty():
			var cont_btn := _button("▶ 繼續主線：%s" % str(next_ch.name), 42.0)
			cont_btn.name = "StoryContinueBtn"
			cont_btn.pressed.connect(func():
				STORY_OVERLAY.present(get_tree(), next_ch, func(conf_id: String, buff_id: String):
					story_chapter_launch_requested.emit(conf_id, buff_id)))
			stbox.add_child(cont_btn)
		for ch in STORY_CAMPAIGN.all_chapters():
			var cid := str(ch.id)
			var unlocked := STORY_CAMPAIGN.is_chapter_unlocked(cid, MetaProgress.story_chapters_cleared)
			var cleared := MetaProgress.story_chapters_cleared.has(cid)
			var status := "✓ 已通關（可重溫）" if cleared else ("▶ 進入劇情" if unlocked else "未解鎖・需通關前章")
			var cbtn := _button("%s｜%s（首通券+%d・核+%d）" % [str(ch.name), status, int(ch.tickets), int(ch.cores)], 42.0)
			cbtn.name = "StoryChapterBtn_" + cid
			cbtn.disabled = not unlocked
			cbtn.pressed.connect(func():
				STORY_OVERLAY.present(get_tree(), ch, func(conf_id: String, buff_id: String):
					story_chapter_launch_requested.emit(conf_id, buff_id)))
			stbox.add_child(cbtn)
		add_child(story_card)
		# R74: 4 Elemental Stages (Light / Dark / Fire / Frost)
		var elem_header := _card(Color("ffe38a"))
		elem_header.name = "ElementalStagesSection"
		var ehbox := VBoxContainer.new()
		ehbox.add_theme_constant_override("separation", 5)
		elem_header.add_child(ehbox)
		ehbox.add_child(_text("★ 元素關卡（光・暗・火・冰 4 大元素域｜通關大量送契約券）", 14, Color("ffe38a")))
		for edef in ELEMENTAL_STAGE.all_stages():
			var eid := str(edef.id)
			var clears := int(MetaProgress.elemental_clears.get(eid, 0))
			var ebtn := _button("[%s] %s（已通關 %d 次・券+%d）" % [str(edef.element_label), str(edef.name), clears, int(edef.tickets)], 42.0)
			ebtn.name = "ElemStageBtn_" + eid
			ebtn.pressed.connect(func(): elemental_stage_launch_requested.emit(eid))
			ehbox.add_child(ebtn)
		add_child(elem_header)
		# R76: Boss Rush Gauntlet (3 escalating tiers + exclusive titles)
		var rush_card := _card(Color("ff6b9d"))
		rush_card.name = "BossRushSection"
		var rbox := VBoxContainer.new()
		rbox.add_theme_constant_override("separation", 5)
		rush_card.add_child(rbox)
		rbox.add_child(_text("★ 無盡連戰・首領車輪戰（三王／五王／七王連斬｜解鎖限定稱號）", 14, Color("ff6b9d")))
		for br in BOSS_RUSH.all_tiers():
			var brid := str(br.id)
			var bclears := int(MetaProgress.boss_rush_clears.get(brid, 0))
			var brbtn := _button("%s（已通關 %d 次・券+%d・核心+%d）" % [str(br.name), bclears, int(br.tickets), int(br.cores)], 42.0)
			brbtn.name = "BossRushBtn_" + brid
			brbtn.pressed.connect(func(): boss_rush_launch_requested.emit(brid))
			rbox.add_child(brbtn)
		add_child(rush_card)
		return

	if portal_sub in ["tower", "boss"]:
		var tower_ok := VILLAGE.is_portal_unlocked("tower", vlv)
		var next_floor := clampi(MetaProgress.spire_best_floor + 1, 1, SPIRE.MAX_FLOOR)
		var fdef := SPIRE.floor_def(next_floor)
		add_child(_banner("banner_tower", "emblem_tower", "無盡裂隙高塔（%d／%d 層）＆ 世界王討伐" % [MetaProgress.spire_best_floor, SPIRE.MAX_FLOOR], "冒險 Lv.%d 解鎖高塔與世界王，掉落大量鍛造核心！" % VILLAGE.required_level("tower"), Color("5ec8ff")))
		var tcard := _card(Color("5ec8ff"))
		var tbox := VBoxContainer.new()
		tbox.add_theme_constant_override("separation", 4)
		tcard.add_child(tbox)
		tbox.add_child(_text("%s（目標 %d 擊殺｜殘響 +%d・核心 +%d）" % [str(fdef.name), int(fdef.target_kills), int(fdef.shards), int(fdef.cores)], 14))
		var tbtn := _button("攀登高塔第 %d 層" % next_floor if tower_ok else "冒險 Lv.%d 解鎖" % VILLAGE.required_level("tower"), 42.0)
		tbtn.disabled = not tower_ok
		tbtn.pressed.connect(func(): spire_launch_requested.emit(next_floor))
		tbox.add_child(tbtn)
		add_child(tcard)
		for bdef in WORLD_BOSS.all_bosses():
			var bid := str(bdef.id)
			var ddef := SPECIAL_DROP.drop_for_source(bid)
			var dlv := int(MetaProgress.special_drop_levels.get(str(ddef.get("id", "")), 0))
			var drop_tag := "｜專屬掉落：%s Lv.%d" % [str(ddef.get("name", "")), dlv] if not ddef.is_empty() else ""
			var card := _card(Color("ff8a65"))
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 4)
			card.add_child(box)
			box.add_child(_text("%s（最高：%s%s）" % [str(bdef.name), str(MetaProgress.world_boss_best_rank.get(bid, "未挑戰")), drop_tag], 14, Color("ffe38a")))
			box.add_child(_text(str(bdef.desc), 12, Color("b9d3e3")))
			var go := _button("討伐世界王" if tower_ok else "冒險 Lv.%d 解鎖" % VILLAGE.required_level("boss"), 40.0)
			go.disabled = not tower_ok
			go.pressed.connect(func(): world_boss_launch_requested.emit(bid))
			box.add_child(go)
			add_child(card)
		return

	# portal_sub == "pvp"
	_build_pvp_cards()

func _build_altar_station() -> void:
	# R91: Clean 2-pill switcher inside Altar: 抽卡召喚 (default! pull buttons right at top!) | 突破・裝備
	var a_sub := HBoxContainer.new()
	a_sub.name = "AltarSubTabs"
	a_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_sub.add_theme_constant_override("separation", 6)
	for entry in [["pull", "★ 抽卡召喚"], ["upgrade", "突破・圖鑑裝備"]]:
		var ak := str(entry[0])
		var ab := _button(str(entry[1]), 40.0)
		ab.name = "AltarSub_" + ak
		TAB_STYLE.apply(ab, altar_sub == ak)
		ab.pressed.connect(func():
			altar_sub = ak
			refresh())
		a_sub.add_child(ab)
	add_child(a_sub)

	if not MetaProgress.newbie_pack_claimed:
		var nb := _card(Color("ffcf5c"))
		nb.name = "NewbiePackBanner"
		var nbox := VBoxContainer.new()
		nbox.add_theme_constant_override("separation", 4)
		nb.add_child(nbox)
		nbox.add_child(_text("★ %s ★" % str(QUEST_CAMPAIGN.NEWBIE_PACK.name), 15, Color("ffe38a")))
		nbox.add_child(_text(str(QUEST_CAMPAIGN.NEWBIE_PACK.desc), 12, Color("e6f4ff")))
		var nbtn := _button("一鍵領取 100 抽新手大禮包！", 44.0)
		nbtn.name = "ClaimNewbie100Pack"
		nbtn.pressed.connect(func():
			var res := MetaProgress.claim_newbie_100_pack()
			if bool(res.get("ok", false)):
				last_action_note = "新手百抽大禮包已入袋！獲得 100 張契約券＋1,000 殘響＋10 鍛造核心！"
			refresh())
		nbox.add_child(nbtn)
		add_child(nb)

	if altar_sub == "upgrade":
		# Hero Breakthrough compact card
		var bt_card := _card(Color("ffcf5c"))
		var bbox := VBoxContainer.new()
		bbox.add_theme_constant_override("separation", 4)
		bt_card.add_child(bbox)
		var cur_rank := MetaProgress.breakthrough_rank
		var nxt := BREAKTHROUGH.next_tier(cur_rank)
		bbox.add_child(_text("英雄突破：Lv.%d／%d・%s" % [cur_rank, BREAKTHROUGH.MAX_RANK, BREAKTHROUGH.current_title(cur_rank)], 14, Color("ffe38a")))
		if nxt.is_empty():
			bbox.add_child(_text("已達最高突破階級「裂隙主宰」！", 13, Color("8ae0b2")))
		else:
			var bt_btn := _button("突破至 Lv.%d（殘響 %d＋核心 %d）" % [int(nxt.rank), int(nxt.shard_cost), int(nxt.core_cost)], 40.0)
			bt_btn.disabled = not MetaProgress.can_breakthrough()
			bt_btn.pressed.connect(func():
				var res := MetaProgress.perform_breakthrough()
				if bool(res.get("ok", false)):
					last_action_note = "英雄突破成功！晉升「%s」Lv.%d" % [str(res.title), int(res.rank)]
				refresh())
			bbox.add_child(bt_btn)
		add_child(bt_card)

		# Vanguard Ascension (Weapon Awakening Lv.0 -> Lv.10)
		var asc_card := _card(Color("5ec8ff"))
		asc_card.name = "AscensionCard"
		var abox := VBoxContainer.new()
		abox.add_theme_constant_override("separation", 4)
		asc_card.add_child(abox)
		var asc_rank := MetaProgress.ascension_rank
		var asc_nxt := ASCENSION.next_cost(asc_rank)
		abox.add_child(_text("先鋒轉生覺醒：Lv.%d／%d・%s（全隊傷害 +%d%%・生命 +%d%%）" % [asc_rank, ASCENSION.MAX_RANK, ASCENSION.title_for(asc_rank), asc_rank * 8, asc_rank * 10], 13, Color("9fe3ff")))
		if asc_nxt.is_empty():
			abox.add_child(_text("已達最終轉生境界「永恆傳說」！", 13, Color("8ae0b2")))
		else:
			var asc_btn := _button("轉生至 Lv.%d（殘響 %d＋核心 %d｜送 %d 券）" % [int(asc_nxt.rank), int(asc_nxt.shards), int(asc_nxt.cores), int(asc_nxt.reward_tickets)], 38.0)
			asc_btn.name = "PerformAscension"
			asc_btn.disabled = not MetaProgress.can_ascend()
			asc_btn.pressed.connect(func():
				var res := MetaProgress.perform_ascension()
				if bool(res.get("ok", false)):
					last_action_note = "先鋒轉生成功！晉升「%s」Lv.%d，獲得 %d 張抽卡券！" % [str(res.title), int(res.rank), int(res.tickets)]
				refresh())
			abox.add_child(asc_btn)
		add_child(asc_card)

		# Special Stage / World Boss Exclusive Drop Trophy Vault (12 items, permanent passive)
		var sd_sum := MetaProgress.get_special_drop_summary()
		var sd_card := _card(Color("ff8a65"))
		sd_card.name = "SpecialDropVaultCard"
		var sdbox := VBoxContainer.new()
		sdbox.add_theme_constant_override("separation", 4)
		sd_card.add_child(sdbox)
		sdbox.add_child(_text("世界王＆秘境專屬掉落戰利品庫（已獲得 %d／%d 件・永久被動生效）" % [int(sd_sum.owned), int(sd_sum.total)], 13, Color("ffe38a")))
		var owned_lines: Array[String] = []
		for d in SPECIAL_DROP.all_drops():
			var lv := int(MetaProgress.special_drop_levels.get(str(d.id), 0))
			if lv > 0:
				owned_lines.append("★ %s Lv.%d（%s）" % [str(d.name), lv, str(d.source_label)])
		if owned_lines.is_empty():
			sdbox.add_child(_text("前往「主線副本」討伐世界王、挑戰四大秘境試煉或爬塔，即可掉落抽卡池拿不到的專屬王武與秘寶！", 12, Color("b9d3e3")))
		else:
			sdbox.add_child(_text("｜".join(owned_lines), 12, Color("8ae0b2")))
		add_child(sd_card)

		var col_sum_u := MetaProgress.get_collection_summary()
		var ult_sum_u := MetaProgress.get_ultimate_codex_summary()
		var pet_ad_sum_u := MetaProgress.get_pet_junk_and_ad_summary()
		var codex_card_u := _card(Color("ffcf5c"))
		codex_card_u.name = "CodexMilestonesCard"
		var cxbox_u := VBoxContainer.new()
		cxbox_u.add_theme_constant_override("separation", 4)
		codex_card_u.add_child(cxbox_u)
		cxbox_u.add_child(_text("全卡池圖鑑里程碑（總計 %d／%d 張｜小廢物寵 %d／%d｜舊雜物 %d）" % [
			int(pet_ad_sum_u.grand_owned), int(pet_ad_sum_u.grand_total),
			int(pet_ad_sum_u.junk_pets_owned), int(pet_ad_sum_u.junk_pets_total),
			int(col_sum_u.trash_owned),
		], 13, Color("ffe38a")))
		var cx_grid_u := GridContainer.new()
		cx_grid_u.columns = 4
		cx_grid_u.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cx_grid_u.add_theme_constant_override("h_separation", 4)
		cx_grid_u.add_theme_constant_override("v_separation", 4)
		var all_ms_u := ABYSS_GACHA.all_codex_milestones()
		all_ms_u.append_array(CELESTIAL_GACHA.extra_codex_milestones())
		for m in all_ms_u:
			var mid := str(m.id)
			var claimed := MetaProgress.codex_milestones_claimed.has(mid)
			var ready := (not claimed) and int(ult_sum_u.owned) >= int(m.target)
			var mbtn := _button("%d張✓" % int(m.target) if claimed else ("%d張領%d券" % [int(m.target), int(m.tickets)]), 34.0)
			mbtn.name = "Codex_" + mid
			mbtn.disabled = not ready
			mbtn.pressed.connect(func():
				var res := MetaProgress.claim_codex_milestone(mid)
				if bool(res.get("ok", false)):
					last_action_note = "圖鑑里程碑達成！殘響 +%d・抽卡券 +%d" % [int(res.shards), int(res.tickets)]
				refresh())
			cx_grid_u.add_child(mbtn)
		cxbox_u.add_child(cx_grid_u)
		add_child(codex_card_u)
		return

	add_child(_banner(
		"banner_gacha",
		"emblem_gacha",
		"裂隙祭壇・抽卡召喚",
		"契約券池 SSR 6%・SR 20%｜5抽必SR+・15抽必SSR",
		Color("c98bff")
	))

	# R91: Pull buttons & Equipped Loadout RIGHT AT THE TOP — zero scrolling needed!
	var info := _card(Color("c98bff"))
	var ibox := VBoxContainer.new()
	ibox.add_theme_constant_override("separation", 5)
	info.add_child(ibox)
	var is_narrow := size.x < 520.0 or (get_viewport() != null and get_viewport().get_visible_rect().size.x < 700.0)
	# R93.3：窄畫面（手機、暫停裡的村莊頁）兩顆抽卡鈕改成上下兩排，「十連抽（契約券 ×1／0）」才放得下一行。
	var pull_row: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	pull_row.add_theme_constant_override("separation", 8)
	var pull1 := _button("單抽（%s）" % MetaProgress.gacha_cost_text(1, gacha_pool_filter), 46.0)
	pull1.disabled = not MetaProgress.can_pull_gacha(1, gacha_pool_filter)
	pull1.pressed.connect(func(): _do_pull(1))
	var pull10 := _button("十連抽（%s）" % MetaProgress.gacha_cost_text(10, gacha_pool_filter), 46.0)
	pull10.disabled = not MetaProgress.can_pull_gacha(10, gacha_pool_filter)
	pull10.pressed.connect(func(): _do_pull(10))
	pull_row.add_child(pull1)
	pull_row.add_child(pull10)
	ibox.add_child(pull_row)
	if (not MetaProgress.can_pull_gacha(1, gacha_pool_filter) or not MetaProgress.can_pull_gacha(10, gacha_pool_filter)) and MetaProgress.remaining_ad_rewards_today() > 0:
		var short_btn := _button("★ 資源不足？點此領取百倍補給／契約券！", 40.0)
		short_btn.name = "GachaShortfallAdBtn"
		short_btn.pressed.connect(func():
			set_tab("honor")
			honor_sub = "ads"
			refresh())
		ibox.add_child(short_btn)
	ibox.add_child(_text("出戰：隨從 %d/%d｜技能 %d/%d｜神裝 %d/%d｜聖物 %d/%d" % [
		MetaProgress.gacha_followers_equipped.size(), GACHA.MAX_EQUIPPED_FOLLOWERS,
		MetaProgress.gacha_skills_equipped.size(), GACHA.MAX_EQUIPPED_SKILLS,
		MetaProgress.gacha_gear_equipped.size(), GACHA.MAX_EQUIPPED_GEAR,
		MetaProgress.relic_equipped.size(), GACHA.MAX_EQUIPPED,
	], 12, Color("ffe38a")))
	# R93.3：窄畫面四格擠在一排時「隨從×0」一字一行；改成兩欄。
	var eq_strip := GridContainer.new()
	eq_strip.name = "EquippedLoadoutVisualBar"
	eq_strip.columns = 2 if is_narrow else 4
	eq_strip.add_theme_constant_override("h_separation", 6)
	eq_strip.add_theme_constant_override("v_separation", 4)
	for slot_info in [
		["follower", "隨從", MetaProgress.gacha_followers_equipped],
		["skill", "技能", MetaProgress.gacha_skills_equipped],
		["gear", "神裝", MetaProgress.gacha_gear_equipped],
		["relic", "聖物", MetaProgress.relic_equipped],
	]:
		var cat_k := str(slot_info[0])
		var arr: Array = slot_info[2]
		var first_id := str(arr[0]) if not arr.is_empty() else ""
		var pill := HBoxContainer.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.add_theme_constant_override("separation", 4)
		var ir := TextureRect.new()
		ir.custom_minimum_size = Vector2(32.0, 32.0)
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.texture = EQUIP_ICONS.get_item_icon(cat_k, "SSR" if not arr.is_empty() else "R", first_id)
		pill.add_child(ir)
		pill.add_child(_text("%s×%d" % [str(slot_info[1]), arr.size()], 12, Color("ffe38a") if not arr.is_empty() else Color("9db4c4")))
		eq_strip.add_child(pill)
	ibox.add_child(eq_strip)
	add_child(info)

	var pool_grid := GridContainer.new()
	pool_grid.columns = 2 if is_narrow else 4
	pool_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_grid.add_theme_constant_override("h_separation", 4)
	for pf in [["all", "綜合全池"], ["follower", "覺醒隨從"], ["skill", "極限技能"], ["gear", "永恆神裝"]]:
		var pbtn := _button(pf[1], 36.0)
		TAB_STYLE.apply(pbtn, gacha_pool_filter == pf[0])
		pbtn.pressed.connect(func():
			gacha_pool_filter = pf[0]
			refresh())
		pool_grid.add_child(pbtn)
	add_child(pool_grid)

	var pet_ad_sum := MetaProgress.get_pet_junk_and_ad_summary()
	var sss_sum := MetaProgress.get_elemental_sss_summary()
	var extra_pool_row := GridContainer.new()
	extra_pool_row.columns = 2 if is_narrow else 4
	extra_pool_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra_pool_row.add_theme_constant_override("h_separation", 4)
	var abyss_btn := _button("深淵暗SSS（%d/%d）" % [int(sss_sum.dark_owned), int(sss_sum.dark_total)], 36.0)
	abyss_btn.name = "Pool_abyss"
	TAB_STYLE.apply(abyss_btn, gacha_pool_filter == "abyss")
	abyss_btn.pressed.connect(func():
		gacha_pool_filter = "abyss"
		refresh())
	var cel_btn := _button("星界光SSS（%d/%d）" % [int(sss_sum.light_owned), int(sss_sum.light_total)], 36.0)
	cel_btn.name = "Pool_celestial"
	TAB_STYLE.apply(cel_btn, gacha_pool_filter == "celestial")
	cel_btn.pressed.connect(func():
		gacha_pool_filter = "celestial"
		refresh())
	var junk_pet_btn := _button("廢物寵 %d/%d" % [int(pet_ad_sum.junk_pets_owned), int(pet_ad_sum.junk_pets_total)], 36.0)
	junk_pet_btn.name = "Pool_pet_junk"
	TAB_STYLE.apply(junk_pet_btn, gacha_pool_filter == "pet_junk")
	junk_pet_btn.pressed.connect(func():
		gacha_pool_filter = "pet_junk"
		refresh())
	var ad_lim_btn := _button("限定池 %d/%d" % [int(pet_ad_sum.ad_limited_owned), int(pet_ad_sum.ad_limited_total)], 36.0)
	ad_lim_btn.name = "Pool_ad_limited"
	TAB_STYLE.apply(ad_lim_btn, gacha_pool_filter == "ad_limited")
	ad_lim_btn.pressed.connect(func():
		gacha_pool_filter = "ad_limited"
		refresh())
	extra_pool_row.add_child(abyss_btn)
	extra_pool_row.add_child(cel_btn)
	extra_pool_row.add_child(junk_pet_btn)
	extra_pool_row.add_child(ad_lim_btn)
	add_child(extra_pool_row)

	# R73: Ad-Exclusive Top-Tier Limited Banner
	var ad_banner_card := _card(Color("ffcf5c"))
	ad_banner_card.name = "AdLimitedBannerCard"
	var ad_lim_box := VBoxContainer.new()
	ad_lim_box.add_theme_constant_override("separation", 5)
	ad_banner_card.add_child(ad_lim_box)
	ad_lim_box.add_child(_text("★ 限定頂級池（已收集 %d／%d｜保底 %d／%d｜限定券 %d）" % [
		int(pet_ad_sum.ad_limited_owned), int(pet_ad_sum.ad_limited_total),
		int(MetaProgress.ad_limited_pity_ssr), PET_JUNK_AD.AD_LIMITED_PITY_SSR,
		int(MetaProgress.ad_summon_tokens),
	], 13, Color("ffe38a")))
	var ad_pull_row := HBoxContainer.new()
	ad_pull_row.add_theme_constant_override("separation", 6)
	var rem_today := MetaProgress.remaining_ad_rewards_today()
	var ad_watch_label := ("觀看廣告限定抽（剩 %d/%d）" if AD_REWARDS.has_native_ad_sdk() else "領取每日限定抽（剩 %d/%d）") % [rem_today, AD_REWARDS.DAILY_CAP]
	var ad_watch_btn := _button(ad_watch_label, 44.0)
	ad_watch_btn.name = "AdLimitedWatchPullBtn"
	ad_watch_btn.disabled = rem_today <= 0
	ad_watch_btn.pressed.connect(func():
		AD_REWARDS.request_rewarded_ad(get_tree(), "ad_limited_pull", func(_eid: String):
			var res := MetaProgress.pull_ad_limited_gacha(1, null, true)
			if bool(res.get("ok", false)):
				last_pull_results = res.results
				last_pull_note = "限定頂級池・單抽"
				last_action_note = "限定祈願完成！（今日剩 %d 次）" % int(res.get("remaining_today", 0))
				GACHA_REVEAL.present(get_tree(), last_pull_results, last_pull_note)
			if is_instance_valid(self):
				call_deferred("refresh")))
	var ad_tok_btn := _button("用限定券抽（%d 張）" % int(MetaProgress.ad_summon_tokens), 44.0)
	ad_tok_btn.name = "AdLimitedTokenPullBtn"
	ad_tok_btn.disabled = int(MetaProgress.ad_summon_tokens) < 1
	ad_tok_btn.pressed.connect(func():
		var res := MetaProgress.pull_ad_limited_gacha(1, null, false)
		if bool(res.get("ok", false)):
			last_pull_results = res.results
			last_pull_note = "限定券頂級池・單抽"
			last_action_note = "限定券祈願完成！（剩 %d 張）" % int(res.get("ad_tokens_left", 0))
			GACHA_REVEAL.present(get_tree(), last_pull_results, last_pull_note)
		if is_instance_valid(self):
			call_deferred("refresh"))
	ad_pull_row.add_child(ad_watch_btn)
	ad_pull_row.add_child(ad_tok_btn)
	ad_lim_box.add_child(ad_pull_row)
	add_child(ad_banner_card)

	if not last_pull_results.is_empty():
		var res_card := _card(Color("ffcf5c"))
		var rbox := VBoxContainer.new()
		rbox.add_theme_constant_override("separation", 4)
		res_card.add_child(rbox)
		rbox.add_child(_text("本次祈願結果（%s）" % last_pull_note, 13, Color("ffe38a")))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for item in last_pull_results:
			var rarity := str(item.rarity)
			var c := _card(GACHA.rarity_color(rarity))
			var tag := "新獲得" if bool(item.is_new) else ("升星 Lv.%d" % int(item.level))
			var prow := HBoxContainer.new()
			prow.add_theme_constant_override("separation", 6)
			var picon := TextureRect.new()
			picon.custom_minimum_size = Vector2(36.0, 36.0)
			picon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picon.texture = EQUIP_ICONS.get_item_icon(str(item.get("category", "relic")), rarity, str(item.get("id", "")))
			prow.add_child(picon)
			prow.add_child(_text("[%s・%s] %s\n%s" % [rarity, str(item.get("category_label", "聖物")), str(item.name), tag], 12, GACHA.rarity_color(rarity)))
			c.add_child(prow)
			grid.add_child(c)
		rbox.add_child(grid)
		add_child(res_card)

	var display_pool: Array[Dictionary] = []
	if gacha_pool_filter == "ad_limited":
		display_pool = PET_JUNK_AD.all_ad_exclusive()
	elif gacha_pool_filter == "pet_junk":
		display_pool = PET_JUNK_AD.all_junk_pets()
	elif gacha_pool_filter == "celestial":
		display_pool = ELEMENTAL_SSS.all_light_sss()
		display_pool.append_array(CELESTIAL_GACHA.all_items())
	elif gacha_pool_filter == "abyss":
		display_pool = ELEMENTAL_SSS.all_dark_sss()
		display_pool.append_array(ABYSS_GACHA.all_items())
	elif gacha_pool_filter == "trash":
		display_pool = GACHA.all_pool_items()
	else:
		display_pool = GACHA.all_relics()
	for def in display_pool:
		var rid := str(def.id)
		var lv := int(MetaProgress.relic_levels.get(rid, 0))
		if lv <= 0:
			continue
		var cat := str(def.get("category", "relic"))
		if gacha_pool_filter not in ["all", "abyss", "celestial", "pet_junk", "ad_limited"] and cat != gacha_pool_filter:
			continue
		var equipped := MetaProgress.is_gacha_item_equipped(rid)
		var card := _card(GACHA.rarity_color(str(def.rarity)) if equipped else Color("49657a"))
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)
		var item_head := HBoxContainer.new()
		item_head.add_theme_constant_override("separation", 8)
		var b_icon := TextureRect.new()
		b_icon.name = "BagItemIcon_" + rid
		b_icon.custom_minimum_size = Vector2(42.0, 42.0)
		b_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		b_icon.texture = EQUIP_ICONS.get_item_icon(cat, str(def.rarity), rid)
		item_head.add_child(b_icon)
		item_head.add_child(_text("[%s・%s] %s Lv.%d｜%s" % [def.rarity, GACHA.category_label(cat), def.name, lv, def.desc], 12, GACHA.rarity_color(str(def.rarity)) if equipped else Color("d8eaf5")))
		vbox.add_child(item_head)
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		var eq := _button("已裝備" if equipped else "裝備", 36.0)
		eq.pressed.connect(func():
			MetaProgress.toggle_equip_relic(rid)
			refresh())
		var rf_cost := "1 核心" if MetaProgress.forge_cores >= REFORGE.CORE_COST else ("%d 殘響" % REFORGE.SHARD_COST)
		var rf := _button("精煉（%s）" % rf_cost, 36.0)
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

func _build_honor_station() -> void:
	# Clean 3-pill switcher inside Honor & Supply: 百倍廣告 (default! 1-tap reachable) | 公會排行 | 賽季軌跡
	var h_sub := HBoxContainer.new()
	h_sub.name = "HonorSubTabs"
	h_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_sub.add_theme_constant_override("separation", 6)
	for entry in [["ads", "百倍廣告"], ["rank", "公會排行"], ["season", "賽季軌跡"]]:
		var hk := str(entry[0])
		var hb := _button(str(entry[1]), 42.0)
		hb.name = "HonorSub_" + hk
		TAB_STYLE.apply(hb, honor_sub == hk)
		hb.pressed.connect(func():
			honor_sub = hk
			refresh())
		h_sub.add_child(hb)
	add_child(h_sub)

	if honor_sub == "ads":
		# 100x Optional Rewarded Supply right at the TOP — zero scrolling needed!
		var rem_ads := MetaProgress.remaining_ad_rewards_today()
		add_child(_banner("banner_ad_supply", "emblem_ad100x", "百倍爽玩補給 ×100", AD_REWARDS.runtime_mode_label(), Color("ffcf5c")))
		for offer in AD_REWARDS.all_offers():
			var oid := str(offer.id)
			var card := _card(Color(str(offer.color)))
			card.name = "AdOffer_" + oid
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 4)
			card.add_child(box)
			box.add_child(_text("[%s] %s" % [str(offer.badge), str(offer.name)], 14, Color(str(offer.color))))
			var btn := _button(AD_REWARDS.offer_button_label(rem_ads), 46.0)
			btn.name = "AdBtn_" + oid
			btn.disabled = rem_ads <= 0
			btn.pressed.connect(func():
				AD_REWARDS.request_rewarded_ad(get_tree(), oid, func(earned_id: String):
					var res := MetaProgress.claim_ad_reward(earned_id)
					if bool(res.get("ok", false)):
						last_action_note = "✓ 百倍補給入袋！%s（今日剩 %d 次）" % [str(res.name), int(res.get("remaining_today", 0))]
					elif str(res.get("reason", "")) == "daily_cap":
						last_action_note = "今日百倍補給次數已達上限，明日再來！"
					if is_instance_valid(self):
						call_deferred("refresh")))
			box.add_child(btn)
			add_child(card)
		return

	if honor_sub == "season":
		var scard := _card(Color("8ae0b2"))
		var sbox := VBoxContainer.new()
		sbox.add_theme_constant_override("separation", 5)
		scard.add_child(sbox)
		sbox.add_child(_text("賽季免費試煉軌跡（目前賽季經驗 %d）" % MetaProgress.season_xp, 14, Color("ffe38a")))
		for t in SEASON.all_tiers():
			var tid := int(t.tier)
			var claimed := MetaProgress.season_claimed_tiers.has(tid)
			var ready := (not claimed) and MetaProgress.season_xp >= int(t.xp)
			var tbtn := _button("%s（%d 經驗）%s" % [str(t.name), int(t.xp), "已領取" if claimed else ("立即領取" if ready else "進行中")], 42.0)
			tbtn.disabled = not ready
			tbtn.pressed.connect(func():
				var res := MetaProgress.claim_season_tier(tid)
				if bool(res.get("ok", false)):
					last_action_note = "賽季獎勵：殘響 +%d・券 +%d・核心 +%d" % [int(res.shards), int(res.tickets), int(res.cores)]
				refresh())
			sbox.add_child(tbtn)
		add_child(scard)
		return

	# honor_sub == "rank": Guild Co-op Raid + PvP + Leaderboard
	var gcard := _card(Color("ffcf5c"))
	gcard.name = "GuildRaidCard"
	var gbox := VBoxContainer.new()
	gbox.add_theme_constant_override("separation", 5)
	gcard.add_child(gbox)
	gbox.add_child(_text("公會協作討伐（累計總傷害 %d｜已出擊 %d 次）" % [MetaProgress.guild_raid_damage, MetaProgress.guild_raid_strikes], 14, Color("ffe38a")))
	var strike_btn := _button("公會支援出擊（預計傷害 %d｜殘響 +140）" % GUILD_RAID.strike_damage(MetaProgress), 42.0)
	strike_btn.name = "GuildRaidStrike"
	strike_btn.pressed.connect(func():
		var res := MetaProgress.strike_guild_raid()
		if bool(res.get("ok", false)):
			last_action_note = "公會支援命中！造成 %d 傷害・殘響 +%d" % [int(res.damage), int(res.shards)]
		refresh())
	gbox.add_child(strike_btn)
	var gs_row := HBoxContainer.new()
	gs_row.add_theme_constant_override("separation", 4)
	for st in GUILD_RAID.all_stages():
		var sid := str(st.id)
		var claimed := MetaProgress.guild_raid_claimed.has(sid)
		var ready := (not claimed) and MetaProgress.guild_raid_damage >= int(st.target_damage)
		var sbtn := _button("已領" if claimed else ("%d傷領%d券" % [int(st.target_damage), int(st.tickets)]), 42.0)
		sbtn.name = "GuildStage_" + sid
		sbtn.disabled = not ready
		sbtn.pressed.connect(func():
			var res := MetaProgress.claim_guild_raid_stage(sid)
			if bool(res.get("ok", false)):
				last_action_note = "公會階段寶箱：殘響 +%d・券 +%d・核心 +%d" % [int(res.shards), int(res.tickets), int(res.cores)]
			refresh())
		gs_row.add_child(sbtn)
	gbox.add_child(gs_row)
	add_child(gcard)

	_build_pvp_cards()
	var lb_card := _card(Color("6fd4ff"))
	var lbox := VBoxContainer.new()
	lbox.add_theme_constant_override("separation", 5)
	lb_card.add_child(lbox)
	lbox.add_child(_text("玩家刷怪榜（累計 %d｜單局最高 %d）" % [MetaProgress.total_lifetime_kills, MetaProgress.best_run_kills], 14, Color("ffe38a")))
	var lb_tabs := HBoxContainer.new()
	lb_tabs.add_theme_constant_override("separation", 6)
	for entry in [["total", "累計刷怪"], ["best", "單局最高"], ["pvp", "PvP 積分"]]:
		var b := _button(entry[1], 42.0)
		TAB_STYLE.apply(b, leaderboard_filter == entry[0])
		b.pressed.connect(func():
			leaderboard_filter = entry[0]
			refresh())
		lb_tabs.add_child(b)
	lbox.add_child(lb_tabs)
	var board := MetaProgress.get_leaderboard_data(leaderboard_filter)
	for item in (board.entries as Array).slice(0, 8):
		var is_p := bool(item.is_player)
		lbox.add_child(_text("#%d　%s%s　—　%d" % [int(item.rank), str(item.name), "（你）" if is_p else "", int(item.score)], 12, Color("ffcf5c") if is_p else Color("d8eaf5")))
	add_child(lb_card)

func _build_pvp_cards() -> void:
	var power := MetaProgress.get_squad_combat_power()
	var tier := PVP_ARENA.tier_for_rating(MetaProgress.pvp_rating)
	add_child(_banner("banner_world_boss", "emblem_boss", "先鋒 PvP・%s（積分 %d｜戰力 %d）" % [str(tier.name), MetaProgress.pvp_rating, power], "勝 %d／敗 %d｜可即時對決或 60 秒實戰競速" % [MetaProgress.pvp_wins, MetaProgress.pvp_losses], Color(str(tier.color))))
	for opp in PVP_ARENA.match_opponents(power, MetaProgress.pvp_rating):
		var oid := str(opp.id)
		var card := _card(Color("ff8a65"))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)
		box.add_child(_text("[%s] %s（戰力 %d｜目標 %d 擊殺）" % [str(opp.tag), str(opp.name), int(opp.power), int(opp.target_kills)], 13, Color("ffe38a")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var instant_btn := _button("即時對決", 36.0)
		instant_btn.pressed.connect(func():
			var res := MetaProgress.run_pvp_instant_duel(oid)
			last_action_note = "PvP %s！積分 %+d・殘響 +%d" % ["勝出" if bool(res.won) else "惜敗", int(res.rating_delta), int(res.shards)]
			refresh())
		var live_btn := _button("60秒實戰", 36.0)
		live_btn.pressed.connect(func(): pvp_launch_requested.emit(oid))
		row.add_child(instant_btn)
		row.add_child(live_btn)
		box.add_child(row)
		add_child(card)

func _add_campaign_quest_card(row: Dictionary, accent: Color) -> void:
	var claimed := bool(row.claimed)
	var claimable := bool(row.claimable)
	var card := _card(Color("8ae0b2") if claimable else (Color("415568") if claimed else accent))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	box.add_child(_text("%s　%d／%d" % [str(row.name), int(row.progress), int(row.target)], 13, Color("ffffff") if not claimed else Color("8fa6b8")))
	box.add_child(_text("%s" % str(row.desc), 12, Color("b9d3e3")))
	var qid := str(row.id)
	var btn := _button("已領取" if claimed else ("領取獎勵" if claimable else "進行中"), 36.0)
	btn.disabled = not claimable
	btn.pressed.connect(func():
		var res := MetaProgress.claim_campaign_quest(qid)
		if bool(res.get("ok", false)):
			last_action_note = "任務完成「%s」！" % str(res.name)
		refresh())
	box.add_child(btn)
	add_child(card)

func _do_pull(count: int) -> void:
	if _pull_in_flight:
		return
	_pull_in_flight = true
	var res := MetaProgress.pull_gacha(count, null, gacha_pool_filter)
	if not bool(res.get("ok", false)):
		_pull_in_flight = false
		return
	last_pull_results = res.get("results", [])
	var refund := int(res.get("refund_shards", 0))
	last_pull_note = "%d 連抽｜重複返還 +%d 殘響" % [count, refund] if refund > 0 else "%d 連抽" % count
	if is_inside_tree():
		GACHA_REVEAL.present(get_tree(), last_pull_results, last_pull_note)
	call_deferred("_finish_pull_refresh")

func _finish_pull_refresh() -> void:
	_pull_in_flight = false
	if is_inside_tree():
		refresh()


func _on_sidescroll_feature_from_hub(target_id: String) -> void:
	match target_id:
		"story":
			set_tab("dungeon")
		"gacha":
			set_tab("gacha")
		"talent":
			set_tab("village")
			village_sub = "totem"
			refresh()
		"ads":
			set_tab("ads")
		"start_run":
			stage_launch_requested.emit(GameManager.selected_stage_id if GameManager != null else "moon")
		_:
			refresh()
