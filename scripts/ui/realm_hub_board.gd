extends VBoxContainer

signal dungeon_launch_requested(floor_num: int)
signal bonus_launch_requested
signal world_boss_launch_requested(boss_id: String)
signal spire_launch_requested(floor_num: int)
signal pvp_launch_requested(opp_id: String)
signal content_refreshed

const TAB_STYLE := preload("res://scripts/ui/tab_style.gd")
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

const ART_PATHS := {
	"banner_dungeon": "res://assets/art/r58/banner_dungeon.webp",
	"banner_world_boss": "res://assets/art/r58/banner_world_boss.webp",
	"banner_gacha": "res://assets/art/r58/banner_gacha.webp",
	"banner_tower": "res://assets/art/r58/banner_tower.webp",
	"emblem_tower": "res://assets/art/r58/icon_tower.webp",
	"emblem_boss": "res://assets/art/r58/icon_boss.webp",
	"emblem_gacha": "res://assets/art/r58/icon_gacha.webp",
	"emblem_season": "res://assets/art/r58/icon_dungeon.webp",
	"emblem_ad100x": "res://assets/art/r58/icon_ad100x.webp",
}

var active_tab: String = "dungeon"
var gacha_pool_filter: String = "all"
var leaderboard_filter: String = "total"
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
			tr.custom_minimum_size = Vector2(0.0, 92.0)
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

func set_tab(tab_id: String) -> void:
	if tab_id in ["dungeon", "tower", "boss", "bonus", "bounty", "gacha", "growth", "ads", "pvp"]:
		active_tab = tab_id
		refresh()

func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var wallet := _text("殘響 %d｜契約券 %d｜核心 %d｜高塔 %dF｜%s" % [
		MetaProgress.shards,
		MetaProgress.summon_tickets,
		MetaProgress.forge_cores,
		MetaProgress.spire_best_floor,
		BREAKTHROUGH.current_title(MetaProgress.breakthrough_rank),
	], 13, Color("ffdc82"))
	wallet.name = "RealmWallet"
	add_child(wallet)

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

	var tabs := GridContainer.new()
	tabs.name = "RealmTabs"
	tabs.columns = 3
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	for entry in [
		["dungeon", "地宮"],
		["tower", "裂隙高塔"],
		["boss", "世界王"],
		["bonus", "星輝金庫"],
		["bounty", "刷寶懸賞"],
		["gacha", "祈願套裝"],
	]:
		var btn := _button(entry[1], 42.0)
		btn.name = "Tab_" + entry[0]
		TAB_STYLE.apply(btn, active_tab == entry[0])
		btn.pressed.connect(func():
			if active_tab != entry[0]:
				active_tab = entry[0]
				last_action_note = ""
				refresh())
		tabs.add_child(btn)
	add_child(tabs)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 6)
	var growth_btn := _button("簽到・突破・賽季", 42.0)
	growth_btn.name = "Tab_growth"
	TAB_STYLE.apply(growth_btn, active_tab == "growth")
	growth_btn.pressed.connect(func():
		if active_tab != "growth":
			active_tab = "growth"
			last_action_note = ""
			refresh())
	var pvp_btn := _button("刷怪榜・PvP", 42.0)
	pvp_btn.name = "Tab_pvp"
	TAB_STYLE.apply(pvp_btn, active_tab == "pvp")
	pvp_btn.pressed.connect(func():
		if active_tab != "pvp":
			active_tab = "pvp"
			last_action_note = ""
			refresh())
	var ads_btn := _button("百倍補給×100", 42.0)
	ads_btn.name = "Tab_ads"
	TAB_STYLE.apply(ads_btn, active_tab == "ads")
	ads_btn.pressed.connect(func():
		if active_tab != "ads":
			active_tab = "ads"
			last_action_note = ""
			refresh())
	sub_row.add_child(growth_btn)
	sub_row.add_child(pvp_btn)
	sub_row.add_child(ads_btn)
	add_child(sub_row)

	if last_action_note != "":
		add_child(_text(last_action_note, 13, Color("8ae0b2")))

	match active_tab:
		"dungeon":
			_build_dungeon_tab()
		"tower":
			_build_tower_tab()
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
		"ads":
			_build_ads_tab()
		"pvp":
			_build_pvp_tab()
	content_refreshed.emit()

func _build_dungeon_tab() -> void:
	add_child(_banner(
		"banner_dungeon",
		"emblem_season",
		"裂隙地宮・三層連戰（最高 第 %d 層・通關 %d 次）" % [MetaProgress.dungeon_best_floor, MetaProgress.dungeon_clears],
		"逐層推進取得地宮賜福與高額殘響、契約券獎勵。",
		Color("6fd4ff")
	))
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

func _build_tower_tab() -> void:
	var next_floor := clampi(MetaProgress.spire_best_floor + 1, 1, SPIRE.MAX_FLOOR)
	add_child(_banner(
		"banner_tower",
		"emblem_tower",
		"無盡裂隙高塔（目前進度 %d／%d 層・累計通關 %d 場）" % [MetaProgress.spire_best_floor, SPIRE.MAX_FLOOR, MetaProgress.spire_clears],
		"每 5 層設里程碑頭目王，必得契約券與鍛造核心！",
		Color("5ec8ff")
	))
	var floors_to_show: Array[int] = [next_floor]
	for milestone in [5, 10, 15, 20, 25, 30]:
		if milestone <= next_floor and not floors_to_show.has(milestone):
			floors_to_show.append(milestone)
	for fnum in floors_to_show:
		var fdef := SPIRE.floor_def(fnum)
		var card := _card(Color("ffcf5c") if bool(fdef.is_milestone) else Color("5ec8ff"))
		card.name = "SpireFloor_%d" % fnum
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)
		box.add_child(_text("%s（目標 %d 擊殺）" % [str(fdef.name), int(fdef.target_kills)], 15, Color("ffffff")))
		box.add_child(_text("獎勵：殘響 +%d・契約券 +%d・核心 +%d・賽季 +60 XP" % [int(fdef.shards), int(fdef.tickets), int(fdef.cores)], 13, Color("9fe3ff")))
		box.add_child(_text(str(fdef.desc), 12, Color("b9d3e3")))
		var go := _button("攀登高塔第 %d 層" % fnum, 44.0)
		go.name = "StartSpire_%d" % fnum
		go.pressed.connect(func(): spire_launch_requested.emit(fnum))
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
	add_child(_banner(
		"banner_world_boss",
		"emblem_boss",
		"世界王討伐戰（已通關 %d 場）" % MetaProgress.world_boss_clears,
		"90 秒極限輸出評級 C/B/A/S，掉落高額殘響、契約券與鍛造核心。",
		Color("ff8a65")
	))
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
		box.add_child(_text("基礎報酬：殘響 +%d・鍛造核心 +%d・契約券 +1～2・賽季 +70 XP" % [int(bdef.base_shards), int(bdef.base_cores)], 13, Color("9fe3ff")))
		var go := _button("討伐 %s" % str(bdef.name), 44.0)
		go.name = "StartWorldBoss_" + bid
		go.pressed.connect(func(): world_boss_launch_requested.emit(bid))
		box.add_child(go)
		add_child(card)

func _build_bounty_tab() -> void:
	# 1. 新手教學引導任務線（5 步）
	add_child(_text("新手教學引導任務（完成每步領取大量契約券與殘響）", 14, Color("ffe38a")))
	for q in MetaProgress.get_campaign_quest_rows("tutorial"):
		_add_campaign_quest_card(q, Color("ffcf5c"))

	# 2. 長線終局里程碑任務（6 項大目標）
	add_child(_text("長線終局里程碑任務（跨輪累積・高額大獎）", 14, Color("c98bff")))
	for q in MetaProgress.get_campaign_quest_rows("long"):
		_add_campaign_quest_card(q, Color("c98bff"))

	# 3. 刷寶懸賞（可無限刷新）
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

func _add_campaign_quest_card(row: Dictionary, accent: Color) -> void:
	var claimed := bool(row.claimed)
	var claimable := bool(row.claimable)
	var card := _card(Color("8ae0b2") if claimable else (Color("415568") if claimed else accent))
	card.name = "Quest_" + str(row.id)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	box.add_child(_text("%s　%d／%d" % [str(row.name), int(row.progress), int(row.target)], 14, Color("ffffff") if not claimed else Color("8fa6b8")))
	box.add_child(_text("%s　獎勵：殘響 +%d・券 +%d・核心 +%d" % [str(row.desc), int(row.shards), int(row.tickets), int(row.cores)], 12, Color("b9d3e3")))
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 8
	bar.max_value = maxf(1.0, float(row.target))
	bar.value = float(row.progress)
	bar.show_percentage = false
	box.add_child(bar)
	var qid := str(row.id)
	var btn := _button("已領取" if claimed else ("領取任務大獎" if claimable else "進行中"), 38.0)
	btn.name = "ClaimQuest_" + qid
	btn.disabled = not claimable
	btn.pressed.connect(func():
		var res := MetaProgress.claim_campaign_quest(qid)
		if bool(res.get("ok", false)):
			last_action_note = "任務完成「%s」：殘響 +%d・券 +%d・核心 +%d" % [str(res.name), int(res.shards), int(res.tickets), int(res.cores)]
		refresh())
	box.add_child(btn)
	add_child(card)


func _build_gacha_tab() -> void:
	add_child(_banner(
		"banner_gacha",
		"emblem_gacha",
		"裂隙祈願・隨從／技能／裝備／聖物全卡池",
		"爽玩機率 UP！SSR 6%・SR 20%・R 34%・N 40%｜5抽必SR+・15抽必SSR",
		Color("c98bff")
	))
	var pool_grid := GridContainer.new()
	pool_grid.name = "GachaPoolTabs"
	pool_grid.columns = 4
	pool_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_grid.add_theme_constant_override("h_separation", 4)
	for pf in [["all", "綜合全池"], ["follower", "覺醒隨從"], ["skill", "極限技能"], ["gear", "永恆神裝"]]:
		var pbtn := _button(pf[1], 38.0)
		pbtn.name = "Pool_" + pf[0]
		TAB_STYLE.apply(pbtn, gacha_pool_filter == pf[0])
		pbtn.pressed.connect(func():
			if gacha_pool_filter != pf[0]:
				gacha_pool_filter = pf[0]
				refresh())
		pool_grid.add_child(pbtn)
	add_child(pool_grid)

	var col_sum := MetaProgress.get_collection_summary()
	var trash_btn := _button("小廢物圖鑑（已收集 %d／84 件｜總圖鑑 %d／%d 張）" % [
		int(col_sum.trash_owned),
		int(col_sum.owned),
		int(col_sum.total),
	], 38.0)
	trash_btn.name = "Pool_trash"
	TAB_STYLE.apply(trash_btn, gacha_pool_filter == "trash")
	trash_btn.pressed.connect(func():
		if gacha_pool_filter != "trash":
			gacha_pool_filter = "trash"
			refresh())
	add_child(trash_btn)

	var info := _card(Color("c98bff"))
	info.name = "GachaBanner"
	var ibox := VBoxContainer.new()
	ibox.add_theme_constant_override("separation", 6)
	info.add_child(ibox)
	ibox.add_child(_text("已出戰／裝備：隨從 %d/%d｜技能 %d/%d｜裝備 %d/%d｜聖物 %d/%d" % [
		MetaProgress.gacha_followers_equipped.size(), GACHA.MAX_EQUIPPED_FOLLOWERS,
		MetaProgress.gacha_skills_equipped.size(), GACHA.MAX_EQUIPPED_SKILLS,
		MetaProgress.gacha_gear_equipped.size(), GACHA.MAX_EQUIPPED_GEAR,
		MetaProgress.relic_equipped.size(), GACHA.MAX_EQUIPPED,
	], 12, Color("ffe38a")))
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
			var cat_lbl := str(item.get("category_label", "聖物"))
			var c := _card(GACHA.rarity_color(rarity))
			var tag := "新獲得" if bool(item.is_new) else ("升星 Lv.%d (+%d 殘響)" % [int(item.level), int(item.refund)])
			c.add_child(_text("[%s・%s] %s\n%s" % [rarity, cat_lbl, str(item.name), tag], 12, GACHA.rarity_color(rarity)))
			grid.add_child(c)
		rbox.add_child(grid)
		add_child(res_card)

	var active_sets := MetaProgress.get_active_relic_sets()
	if not active_sets.is_empty():
		var set_parts: PackedStringArray = []
		for s in active_sets:
			set_parts.append("【%s %d件】%s" % [str(s.name), int(s.count), str(s.desc)])
		add_child(_text("已啟動套裝共鳴：" + "｜".join(set_parts), 13, Color("ffcf5c")))
	else:
		add_child(_text("套裝共鳴：裝備 2 件以上同套裝聖物（星輝／熾焰／虛空／守護）即可啟動額外加成！", 12, Color("b9d3e3")))

	var bonuses := MetaProgress.get_relic_bonuses()
	add_child(_text("總加成：傷害 +%d%%・生命 +%d%%・爆擊 +%d%%・移速 +%d%%" % [
		roundi(float(bonuses.damage) * 100.0),
		roundi(float(bonuses.max_hp) * 100.0),
		roundi(float(bonuses.crit) * 100.0),
		roundi(float(bonuses.move_speed) * 100.0),
	], 13, Color("9fe3ff")))

	var owned_count := 0
	var display_pool := GACHA.all_pool_items() if gacha_pool_filter == "trash" else GACHA.all_relics()
	for def in display_pool:
		var rid := str(def.id)
		var lv := int(MetaProgress.relic_levels.get(rid, 0))
		if lv <= 0:
			continue
		var cat := str(def.get("category", "relic"))
		if gacha_pool_filter != "all" and cat != gacha_pool_filter:
			continue
		owned_count += 1
		var equipped := MetaProgress.is_gacha_item_equipped(rid)
		var af: Variant = MetaProgress.relic_affixes.get(rid, {})
		var af_text := str(af.get("label", "尚未精煉詞條")) if af is Dictionary and not af.is_empty() else "尚未精煉詞條"
		var set_name := RELIC_SETS.set_name_for_relic(rid)
		var cat_lbl := GACHA.category_label(cat)
		var extra_tag := ("（%s）" % set_name) if set_name != "" else ("（%s）" % cat_lbl)
		var card := _card(GACHA.rarity_color(str(def.rarity)) if equipped else Color("49657a"))
		card.name = "Relic_" + rid
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)
		vbox.add_child(_text("[%s・%s] %s Lv.%d%s｜%s" % [def.rarity, cat_lbl, def.name, lv, extra_tag, def.desc], 13, GACHA.rarity_color(str(def.rarity)) if equipped else Color("d8eaf5")))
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
	# 1. Daily 7-day check-in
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

	# 2. Hero Breakthrough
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
		var bt_btn := _button("突破至 Lv.%d・%s" % [int(nxt.rank), str(nxt.title)], 44.0)
		bt_btn.name = "PerformBreakthrough"
		bt_btn.disabled = not MetaProgress.can_breakthrough()
		bt_btn.pressed.connect(func():
			var res := MetaProgress.perform_breakthrough()
			if bool(res.get("ok", false)):
				last_action_note = "英雄突破成功！晉升「%s」Lv.%d" % [str(res.title), int(res.rank)]
			refresh())
		bbox.add_child(bt_btn)
	add_child(bt_card)

	# 3. Free Season Trial Track (5 tiers)
	var season_card := _card(Color("6fd4ff"))
	season_card.name = "SeasonTrialCard"
	var sbox := VBoxContainer.new()
	sbox.add_theme_constant_override("separation", 5)
	season_card.add_child(sbox)
	sbox.add_child(_text("免費賽季挑戰通行證（目前賽季經驗：%d XP）" % MetaProgress.season_xp, 15, Color("ffe38a")))
	for tdef in SEASON.all_tiers():
		var tnum := int(tdef.tier)
		var claimed := MetaProgress.season_claimed_tiers.has(tnum)
		var ready := (not claimed) and MetaProgress.season_xp >= int(tdef.xp)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(_text("第%d階 %s（%d XP）殘響+%d 券+%d 核心+%d" % [tnum, str(tdef.name), int(tdef.xp), int(tdef.shards), int(tdef.tickets), int(tdef.cores)], 12, Color("8ae0b2") if ready else Color("d4e9f7")))
		var cbtn := _button("已領" if claimed else ("領取" if ready else "未達"), 34.0)
		cbtn.name = "ClaimSeason_%d" % tnum
		cbtn.size_flags_horizontal = Control.SIZE_SHRINK_END
		cbtn.custom_minimum_size = Vector2(72.0, 34.0)
		cbtn.disabled = not ready
		cbtn.pressed.connect(func():
			var res := MetaProgress.claim_season_tier(tnum)
			if bool(res.get("ok", false)):
				last_action_note = "已領取賽季第 %d 階獎勵！" % tnum
			refresh())
		row.add_child(cbtn)
		sbox.add_child(row)
	add_child(season_card)

	# 4. Vanguard Skins
	var skin_card := _card(Color("c98bff"))
	skin_card.name = "VanguardSkinCard"
	var kbox := VBoxContainer.new()
	kbox.add_theme_constant_override("separation", 5)
	skin_card.add_child(kbox)
	kbox.add_child(_text("先鋒外觀塗裝（目前：%s）" % str(MetaProgress.get_equipped_skin().name), 15, Color("ffe38a")))
	for sdef in SKINS.all_skins():
		var sid := str(sdef.id)
		var owned := MetaProgress.skins_owned.has(sid)
		var equipped := MetaProgress.skin_equipped == sid
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(_text("%s｜%s" % [str(sdef.name), str(sdef.desc)], 12, Color(str(sdef.aura))))
		var sbtn := _button("已套用" if equipped else ("套用" if owned else "解鎖 %d 殘響" % int(sdef.cost_shards)), 36.0)
		sbtn.name = "Skin_" + sid
		sbtn.size_flags_horizontal = Control.SIZE_SHRINK_END
		sbtn.custom_minimum_size = Vector2(106.0, 36.0)
		sbtn.disabled = equipped or (not owned and MetaProgress.shards < int(sdef.cost_shards))
		sbtn.pressed.connect(func():
			var res := MetaProgress.unlock_or_equip_skin(sid)
			if bool(res.get("ok", false)):
				last_action_note = "塗裝已切換為「%s」" % str(sdef.name)
			refresh())
		row.add_child(sbtn)
		kbox.add_child(row)
	add_child(skin_card)

func _build_ads_tab() -> void:
	add_child(_banner(
		"banner_gacha",
		"emblem_ad100x",
		"爽玩百倍補給 ×100（已領取 %d 次）" % MetaProgress.ad_rewards_claimed,
		AD_REWARDS.runtime_mode_label(),
		Color("ffcf5c")
	))
	for offer in AD_REWARDS.all_offers():
		var oid := str(offer.id)
		var claimed_n := int(MetaProgress.ad_rewards_by_id.get(oid, 0))
		var card := _card(Color(str(offer.color)))
		card.name = "AdOffer_" + oid
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)
		box.add_child(_text("[%s] %s（已領 %d 次）" % [str(offer.badge), str(offer.name), claimed_n], 15, Color(str(offer.color))))
		box.add_child(_text(str(offer.desc), 13, Color("e6f4ff")))
		var parts: PackedStringArray = []
		if int(offer.shards) > 0:
			parts.append("殘響 +%d" % int(offer.shards))
		if int(offer.tickets) > 0:
			parts.append("契約券 +%d" % int(offer.tickets))
		if int(offer.cores) > 0:
			parts.append("鍛造核心 +%d" % int(offer.cores))
		if int(offer.season_xp) > 0:
			parts.append("賽季 +%d XP" % int(offer.season_xp))
		box.add_child(_text("禮包內容：" + "・".join(parts), 13, Color("ffe38a")))
		var btn_label := "看激勵廣告領 ×100 禮包" if AD_REWARDS.has_native_ad_sdk() else "立即領取 ×100 爽玩補給"
		var btn := _button(btn_label, 46.0)
		btn.name = "ClaimAd_" + oid
		btn.pressed.connect(func():
			var res := MetaProgress.claim_ad_reward(oid)
			if bool(res.get("ok", false)):
				last_action_note = "百倍補給入袋！%s（殘響 +%d・券 +%d・核心 +%d）" % [
					str(res.name), int(res.shards), int(res.tickets), int(res.cores)
				]
			refresh())
		box.add_child(btn)
		add_child(card)

func _build_pvp_tab() -> void:
	var power := MetaProgress.get_squad_combat_power()
	var tier := PVP_ARENA.tier_for_rating(MetaProgress.pvp_rating)
	add_child(_banner(
		"banner_world_boss",
		"emblem_boss",
		"先鋒 PvP 競技場・%s（積分 %d｜戰力 %d）" % [str(tier.name), MetaProgress.pvp_rating, power],
		"勝 %d／敗 %d｜目前連勝 %d｜可選即時對決或 60 秒實戰刷怪競速！" % [MetaProgress.pvp_wins, MetaProgress.pvp_losses, MetaProgress.pvp_streak],
		Color(str(tier.color))
	))
	for opp in PVP_ARENA.match_opponents(power, MetaProgress.pvp_rating):
		var oid := str(opp.id)
		var card := _card(Color("ff8a65"))
		card.name = "PvpOpp_" + oid
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)
		box.add_child(_text("[%s] %s（戰力 %d｜積分 %d）" % [str(opp.tag), str(opp.name), int(opp.power), int(opp.rating)], 14, Color("ffe38a")))
		box.add_child(_text("勝場獎勵：積分 +%d・殘響 +%d・券 +%d・核心 +%d（實戰目標 %d 擊殺）" % [int(opp.win_rating), int(opp.win_shards), int(opp.win_tickets), int(opp.win_cores), int(opp.target_kills)], 12, Color("d4e9f7")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var instant_btn := _button("即時戰力對決", 40.0)
		instant_btn.name = "PvpInstant_" + oid
		instant_btn.pressed.connect(func():
			var res := MetaProgress.run_pvp_instant_duel(oid)
			var verb := "勝出！" if bool(res.won) else "惜敗"
			last_action_note = "PvP %s（%d vs %d）積分 %+d｜殘響 +%d・券 +%d・核心 +%d" % [
				verb, int(res.player_score), int(res.opp_score), int(res.rating_delta),
				int(res.shards), int(res.tickets), int(res.cores)
			]
			refresh())
		var live_btn := _button("60秒實戰競速", 40.0)
		live_btn.name = "PvpLive_" + oid
		live_btn.pressed.connect(func(): pvp_launch_requested.emit(oid))
		row.add_child(instant_btn)
		row.add_child(live_btn)
		box.add_child(row)
		add_child(card)

	# 玩家刷怪榜（3 榜單切換）
	var lb_card := _card(Color("6fd4ff"))
	lb_card.name = "LeaderboardCard"
	var lbox := VBoxContainer.new()
	lbox.add_theme_constant_override("separation", 5)
	lb_card.add_child(lbox)
	lbox.add_child(_text("玩家刷怪榜（累計擊殺 %d｜單局最高 %d）" % [MetaProgress.total_lifetime_kills, MetaProgress.best_run_kills], 15, Color("ffe38a")))
	var lb_tabs := HBoxContainer.new()
	lb_tabs.add_theme_constant_override("separation", 6)
	for entry in [["total", "累計刷怪"], ["best", "單局最高"], ["pvp", "PvP 積分"]]:
		var b := _button(entry[1], 36.0)
		b.name = "LbTab_" + entry[0]
		TAB_STYLE.apply(b, leaderboard_filter == entry[0])
		b.pressed.connect(func():
			if leaderboard_filter != entry[0]:
				leaderboard_filter = entry[0]
				refresh())
		lb_tabs.add_child(b)
	lbox.add_child(lb_tabs)

	var board := MetaProgress.get_leaderboard_data(leaderboard_filter)
	lbox.add_child(_text("你的目前排名：第 %d 名（分數 %d）" % [int(board.player_rank), int(board.player_score)], 13, Color("8ae0b2")))
	for item in (board.entries as Array).slice(0, 10):
		var is_p := bool(item.is_player)
		var line := "#%d　%s%s　—　%d" % [int(item.rank), str(item.name), "（你）" if is_p else "", int(item.score)]
		lbox.add_child(_text(line, 13, Color("ffcf5c") if is_p else Color("d8eaf5")))

	# 衝榜里程碑獎勵
	var total_rank := int(MetaProgress.get_leaderboard_data("total").player_rank)
	for rdef in LEADERBOARD.RANK_REWARDS:
		var rid := str(rdef.id)
		var claimed := MetaProgress.leaderboard_rewards_claimed.has(rid)
		var ready := (not claimed) and total_rank <= int(rdef.max_rank)
		var rrow := HBoxContainer.new()
		rrow.add_theme_constant_override("separation", 6)
		rrow.add_child(_text("%s：殘響+%d 券+%d 核心+%d" % [str(rdef.name), int(rdef.shards), int(rdef.tickets), int(rdef.cores)], 12, Color("8ae0b2") if ready else Color("b9d3e3")))
		var cbtn := _button("已領" if claimed else ("領取" if ready else "未達"), 34.0)
		cbtn.name = "ClaimLb_" + rid
		cbtn.size_flags_horizontal = Control.SIZE_SHRINK_END
		cbtn.custom_minimum_size = Vector2(72.0, 34.0)
		cbtn.disabled = not ready
		cbtn.pressed.connect(func():
			var res := MetaProgress.claim_leaderboard_reward(rid)
			if bool(res.get("ok", false)):
				last_action_note = "領取衝榜獎勵「%s」！" % str(res.name)
			refresh())
		rrow.add_child(cbtn)
		lbox.add_child(rrow)
	add_child(lb_card)


func _do_pull(count: int) -> void:
	var res := MetaProgress.pull_gacha(count, null, gacha_pool_filter)
	if not bool(res.get("ok", false)):
		return
	last_pull_results = res.get("results", [])
	var refund := int(res.get("refund_shards", 0))
	last_pull_note = "%d 連抽｜重複返還 +%d 殘響" % [count, refund] if refund > 0 else "%d 連抽" % count
	refresh()
