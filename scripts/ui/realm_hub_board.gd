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
const VILLAGE_STORY := preload("res://scripts/services/village_story_link_catalog.gd")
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
const SUMMON_PRIZES := preload("res://scripts/services/summon_prizes.gd")
const LOGIN_GIFT := preload("res://scripts/services/login_gift_catalog.gd")
const LOGIN_GIFT_BOARD := preload("res://scripts/ui/login_gift_board.gd")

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
var trial_view := false
var last_pull_results: Array = []
var last_pull_note: String = ""
var last_action_note: String = ""
var _pull_in_flight: bool = false

## R94B：看板自己管字級（主選單與暫停村莊頁都一樣）。原本主選單的通用觸控放大把看板的字放大 1.96 倍，
## 再被「放不下就縮」縮到最小：資源列 25px 換三行、分頁只剩 10～12px，同一頁大小字混在一起（手 065、082、133）。
## 現在照裝置等級用一套固定字級：標題、小標、內文、說明、按鈕、分頁各一級；手機最小 13px。
## 舊的呼叫寫的是 12～15 的基準字級，照下表換成該等級的字級（桌機維持原樣）。
const TYPE_SCALE := {
	"phone": {"heading": 17, "title": 16, "body": 14, "caption": 13, "button": 15, "tab": 15, "wallet": 14, "min_h": 44.0},
	"tablet": {"heading": 20, "title": 18, "body": 16, "caption": 15, "button": 17, "tab": 17, "wallet": 16, "min_h": 48.0},
	"desktop": {"heading": 15, "title": 14, "body": 13, "caption": 12, "button": 14, "tab": 14, "wallet": 13, "min_h": 42.0},
}
const ROLE_FOR_BASE := {15: "heading", 14: "title", 13: "body", 12: "caption"}
const BUTTON_SIDE_PAD := 8.0
const STAGE_THUMB_SIZE := Vector2(84.0, 58.0)
var _type: Dictionary = TYPE_SCALE["desktop"]
var _tier_name: String = "desktop"
var _last_fit_width: float = -1.0


func _init() -> void:
	set_meta(MobileTuning.META_KEEP_OWN_SIZES, true)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	resized.connect(func():
		if absf(size.x - _last_fit_width) > 1.0:
			_fit_texts_later())
	refresh()


## R94B：看板可用的寬度。剛建立時自己還沒排版（寬度 0），改看外面那一層；都沒有才用畫面寬扣掉面板邊框。
func _avail_width() -> float:
	# 看板是撐滿外層的直排容器；剛換頁時自己的寬度可能還是上一次排版的舊值，先看外層。
	var parent := get_parent() as Control
	if parent != null:
		var parent_w := maxf(parent.size.x, parent.custom_minimum_size.x)
		if parent_w > 1.0:
			return parent_w
	if size.x > 1.0:
		return size.x
	var vp := get_viewport()
	return (MobileTuning.ui_layout_size(vp.get_visible_rect().size).x - 72.0) if vp != null else 1280.0


## R94B：畫面矮（手機橫拿）。這時大橫幅圖收起來，標題列與分頁併排，主要按鈕才進得了第一屏。
func _short_view() -> bool:
	var vp := get_viewport()
	return vp != null and MobileTuning.ui_layout_size(vp.get_visible_rect().size).y < 520.0


func _update_type_scale() -> void:
	_tier_name = "desktop"
	var vp := get_viewport()
	if vp != null:
		_tier_name = MobileTuning.layout_tier_name(MobileTuning.ui_layout_size(vp.get_visible_rect().size))
	_type = TYPE_SCALE.get(_tier_name, TYPE_SCALE["desktop"])


## 舊的基準字級（12～15）換成這個裝置等級的字級。
func font_for(base_size: int) -> int:
	var role := str(ROLE_FOR_BASE.get(clampi(base_size, 12, 15), "body"))
	return int(_type.get(role, base_size))


func type_size(role: String) -> int:
	return int(_type.get(role, 14))


## 目前這一頁（站別＋子分頁＋卡池）的代號；主選單用它判斷「換了一頁」要捲回最上面。
func section_key() -> String:
	var station := _station_for_tab(active_tab)
	match station:
		"village":
			return "village/" + village_sub
		"portal":
			return "portal/" + ("dungeon" if portal_sub == "bonus" else ("tower" if portal_sub == "boss" else portal_sub))
		"altar":
			return "altar/%s/%s" % [altar_sub, gacha_pool_filter]
		"honor":
			return "honor/" + honor_sub
	return station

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
	label.text = _glue_brackets(TEXT_FIT.glue(value))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_for(font_size))
	label.add_theme_color_override("font_color", color)
	return label

## R94B：英數和括號之間不換行（「Lv.1／30（破關…」不會斷成「30」「（破關…」），逗號、句號不放在行首。
## 字變小以後斷行位置跟著變，原本 29px 時剛好沒斷在這裡。照 TEXT_FIT.glue 的做法插入不佔寬度的連字符（U+2060）。
const BRACKETS := "（）()"
func _glue_brackets(value: String) -> String:
	var joiner := String.chr(0x2060)
	var out := ""
	for i in range(value.length()):
		var ch := value[i]
		if i > 0:
			var prev := value[i - 1]
			if (BRACKETS.contains(ch) and TEXT_FIT.GLUE_TOKENS.contains(prev)) or (BRACKETS.contains(prev) and TEXT_FIT.GLUE_TOKENS.contains(ch)):
				out += joiner
			elif TEXT_FIT.WRAP_NO_START.contains(ch) and prev != " " and prev != "
" and prev != joiner:
				# 逗號、句號這類標點不放在行首（跟著前一個字走）
				out += joiner
		out += ch
	return out


func _button(value: String, min_h: float = 44.0) -> Button:
	var button := Button.new()
	button.text = value
	button.clip_text = true
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	# R94B：看板不吃主選單的觸控放大，按鈕高度自己保證：手機 ≥44px、平板 ≥48px。
	button.custom_minimum_size = Vector2(0.0, maxf(maxf(min_h, 42.0), float(_type.get("min_h", 42.0))))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", type_size("button"))
	return button


## 分頁鈕：同一套分頁字級與高度。
func _tab_button(value: String, selected: bool) -> Button:
	var button := _button(value, 44.0)
	button.add_theme_font_size_override("font_size", type_size("tab"))
	TAB_STYLE.apply(button, selected)
	button.set_meta("r94b_tab", true)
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
			tr.visible = not _short_view()  # R94B：手機橫拿畫面矮，大橫幅圖收起來，主要按鈕進第一屏。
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
			return "補給領獎" if honor_sub == "ads" else "賽季獎勵" if honor_sub == "season" else "討伐里程碑"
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

	_update_type_scale()
	# R94B：手機橫拿畫面矮，區塊間距收緊一點。
	add_theme_constant_override("separation", 6 if _short_view() else 10)
	var vprog := VILLAGE.compute_level(MetaProgress)
	var vlv := int(vprog.level)
	# R94B：資源列改成一格一格的小標籤，換行只會換在兩格之間（不再出現「核心」「13」被拆到兩行）。
	var wallet := HFlowContainer.new()
	wallet.name = "RealmWallet"
	wallet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet.add_theme_constant_override("h_separation", 12)
	wallet.add_theme_constant_override("v_separation", 2)
	for chip_text in [
		"金幣 %d" % MetaProgress.gold_wallet(),
		"殘響 %d" % MetaProgress.shards,
		"券 %d" % MetaProgress.summon_tickets,
		"核心 %d" % MetaProgress.forge_cores,
		"戰力 %d" % MetaProgress.get_squad_combat_power(),
	]:
		var chip := Label.new()
		chip.text = chip_text
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_font_size_override("font_size", type_size("wallet"))
		chip.add_theme_color_override("font_color", Color("ffdc82"))
		wallet.add_child(chip)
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
		var btn := _tab_button(label_txt, cur_station == skey)
		btn.name = "Station_" + skey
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

	# R91: Streamlined single action strip (逛村莊 + 一鍵全領 + 一鍵配裝) — zero redundant nav rows!
	# R93.3：窄畫面（360、375 寬的暫停村莊頁）四顆擠一排時「▶ 返回戰鬥」一字一行；改成兩欄兩排。
	var paused_in_run := GameManager != null and bool(GameManager.game_running) and bool(GameManager.manual_paused)
	# R94B：窄不窄看看板實際可用的寬度（剛建立時自己還沒有寬度，改看外面那一層）。
	var narrow_board := _avail_width() < 520.0
	# R94B：手機橫拿畫面矮，站別分頁和快捷列併成一排，主要按鈕才進得了第一屏。
	var compact_header := not narrow_board and _short_view() and not paused_in_run
	var quick_row := GridContainer.new()
	# R94B：主選單（三顆）在窄畫面也排成一排，省一整排高度；暫停時多一顆「返回戰鬥」才排兩欄兩排。
	quick_row.columns = (2 if paused_in_run else 3) if narrow_board else (4 if paused_in_run else 3)
	quick_row.name = "VillageQuickBar"
	quick_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_row.add_theme_constant_override("h_separation", 6)
	quick_row.add_theme_constant_override("v_separation", 6)
	var walk_btn := _button("逛村莊", 38.0)
	walk_btn.name = "EnterSideScrollVillageBtn"
	walk_btn.pressed.connect(func():
		var v_ov := preload("res://scripts/ui/village_sidescroll_overlay.gd")
		v_ov.present(get_tree(), _on_sidescroll_feature_from_hub))
	# R94.3B：數字只算按下去真的會領到的（原本連登入禮、突破、升階也算，按了卻沒領到）。
	var tot_claim := MetaProgress.claim_all_ready_count()
	var claim_all_btn := _button("一鍵全領(%d)" % tot_claim if tot_claim > 0 else "無待領", 38.0)
	claim_all_btn.name = "ClaimAllRewards"
	claim_all_btn.disabled = tot_claim <= 0
	claim_all_btn.pressed.connect(func():
		var res := MetaProgress.claim_all_ready_rewards()
		if bool(res.get("ok", false)):
			last_action_note = "一鍵全領 %d 項：殘響 +%d・券 +%d・核心 +%d" % [int(res.claimed), int(res.shards), int(res.tickets), int(res.cores)]
		refresh())
	var loadout_locked := MetaProgress.gear_loadout_locked()
	var auto_eq_btn := _button("戰後配裝" if loadout_locked else "一鍵配裝", 38.0)
	auto_eq_btn.name = "AutoEquipBest"
	auto_eq_btn.disabled = loadout_locked
	if loadout_locked:
		auto_eq_btn.tooltip_text = "完成冒險後才能換裝。"
	auto_eq_btn.pressed.connect(func():
		var res := MetaProgress.auto_equip_best_loadout()
		if res.ok:
			last_action_note = "已配裝　隨從 %d・技能 %d・神裝 %d・聖物 %d" % [int(res.followers), int(res.skills), int(res.gear), int(res.relics)]
		else:
			last_action_note = "完成冒險後才能換裝。" if res.reason == "run_locked" else "配裝未儲存，保留原本的裝備。"
		refresh())
	quick_row.add_child(walk_btn)
	quick_row.add_child(claim_all_btn)
	quick_row.add_child(auto_eq_btn)
	if paused_in_run:
		var resume_btn := _button("▶ 返回戰鬥", 38.0)
		resume_btn.name = "PauseQuickResumeBtn"
		resume_btn.pressed.connect(func():
			GameManager.set_manual_pause(false))
		quick_row.add_child(resume_btn)
	add_child(tabs)
	if compact_header:
		# 快捷列併進站別分頁那一排（站別分頁仍是看板的第一層，暫停村莊頁與舊測試找得到）。
		quick_row.columns = quick_row.get_child_count()
		quick_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick_row.size_flags_stretch_ratio = float(quick_row.get_child_count())
		for station_button in tabs.get_children():
			(station_button as Control).size_flags_stretch_ratio = 1.0
		tabs.add_theme_constant_override("separation", 6)
		tabs.add_child(quick_row)
	else:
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
		_fit_board_texts()
		# R93.3：平板畫面大，內文下限再加 1px（12px 的中文字實際筆畫只有約 10px 高，複驗看起來偏小）。
		var tablet := MobileTuning.use_tablet_ui(MobileTuning.ui_layout_size(get_viewport().get_visible_rect().size))
		TEXT_FIT.fit_tree(self, 13 if tablet else TEXT_FIT.MIN_FONT)


## R94B：排好之後量一次，讓同一種東西用同一個字級：
## - 一整排按鈕（分頁、快捷列、卡池、子分頁）：放不下先收窄左右內距，再整排一起縮（不低於說明字級）；
## - 一般按鈕：字太長就照自己的字級斷行（自己量寬度斷，網頁版也斷得對），不縮字。
func _fit_board_texts() -> void:
	_last_fit_width = size.x
	var floor_size := maxi(TEXT_FIT.MIN_FONT, type_size("caption"))
	var rows: Array[Container] = []
	var singles: Array[Button] = []
	var wrapping: Array[Label] = []
	var pending: Array[Node] = [self]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is CanvasItem and not (node as CanvasItem).visible:
			continue
		if (node is HBoxContainer or node is GridContainer) and _is_button_row(node as Container):
			rows.append(node as Container)
			# 一排裡夾著別的容器（橫拿時站別分頁那一排裡的快捷列）也要量
			for child in node.get_children():
				if not (child is Button):
					pending.append(child)
			continue
		if node is Button:
			singles.append(node as Button)
			continue
		if node is Label and ((node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF or node.has_meta(TEXT_FIT.META_WRAP_SOURCE)):
			wrapping.append(node as Label)
		for child in node.get_children():
			pending.append(child)
	for row in rows:
		_fit_button_row(row, floor_size)
	for button in singles:
		_wrap_long_button(button)
	for label in wrapping:
		_wrap_label(label)


## R94B：會換行的說明字自己量寬度斷行（網頁版沒有中文斷詞資料，引擎會把「，」「。」斷到行首）。
## 原文記在標籤上，版面變寬變窄時從原文重新斷。
func _wrap_label(label: Label) -> void:
	if label.size.x <= 1.0:
		return
	var source := str(label.get_meta(TEXT_FIT.META_WRAP_SOURCE, label.text))
	label.set_meta(TEXT_FIT.META_WRAP_SOURCE, source)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text = TEXT_FIT.wrap_text(label.get_theme_font("font"), label.get_theme_font_size("font_size"), source, label.size.x - 1.0)


func _is_button_row(row: Container) -> bool:
	var count := 0
	for child in row.get_children():
		if not (child is Control) or not (child as Control).visible:
			continue
		if child is Button:
			count += 1
		elif not (child is Container):
			return false
	return count >= 2


func _fit_button_row(row: Container, floor_size: int) -> void:
	var buttons: Array[Button] = []
	for child in row.get_children():
		if child is Button and (child as Button).visible:
			buttons.append(child as Button)
	var row_size := 999
	for button in buttons:
		if button.size.x <= 1.0:
			return
		var source := TEXT_FIT.source_text(button)
		var size_now := _base_font(button)
		if source.contains("\n"):
			row_size = mini(row_size, size_now)
			continue
		button.text = source
		if TEXT_FIT.text_width(button, source, size_now) > TEXT_FIT.room_for(button):
			_narrow_side_pad(button)
		while size_now > floor_size and TEXT_FIT.text_width(button, source, size_now) > TEXT_FIT.room_for(button):
			size_now -= 1
		row_size = mini(row_size, size_now)
	if row_size == 999:
		return
	for button in buttons:
		button.add_theme_font_size_override("font_size", row_size)
		var source := TEXT_FIT.source_text(button)
		if not source.contains("\n") and TEXT_FIT.text_width(button, source, row_size) > TEXT_FIT.room_for(button) + 1.0:
			TEXT_FIT.wrap_button(button, source, Vector2(button.size.x, 9999.0), row_size, row_size)


func _wrap_long_button(button: Button) -> void:
	if button.size.x <= 1.0:
		return
	var source := TEXT_FIT.source_text(button)
	if source.strip_edges() == "":
		return
	var own := _base_font(button)
	button.add_theme_font_size_override("font_size", own)
	var widest := 0.0
	for line in source.split("\n"):
		widest = maxf(widest, TEXT_FIT.text_width(button, line, own))
	if widest <= TEXT_FIT.room_for(button) and not button.has_meta(TEXT_FIT.META_WRAP_SOURCE):
		return
	TEXT_FIT.wrap_button(button, source, Vector2(button.size.x, 9999.0), own, own)


## 按鈕建立時的字級（之後縮過也從這個字級重新量；轉方向變寬時才放得回來）。
func _base_font(button: Button) -> int:
	if not button.has_meta("r94b_base_font"):
		button.set_meta("r94b_base_font", button.get_theme_font_size("font_size"))
	return int(button.get_meta("r94b_base_font"))


func _narrow_side_pad(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style := button.get_theme_stylebox(state)
		if style == null or (style.get_margin(SIDE_LEFT) <= BUTTON_SIDE_PAD and style.get_margin(SIDE_RIGHT) <= BUTTON_SIDE_PAD):
			continue
		var copy := style.duplicate() as StyleBox
		copy.content_margin_left = BUTTON_SIDE_PAD
		copy.content_margin_right = BUTTON_SIDE_PAD
		button.add_theme_stylebox_override(state, copy)

func _build_village_station(vprog: Dictionary) -> void:
	# R91: Sub-tabs right at top so clicking ★天賦強化 immediately shows TalentTreeCard with zero scrolling!
	var v_sub := HBoxContainer.new()
	v_sub.name = "VillageSubTabs"
	v_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v_sub.add_theme_constant_override("separation", 6)
	for entry in [["quests", "任務"], ["totem", "天賦"], ["expedition", "遠征"], ["rogue", "掛機轉盤"]]:
		var sk := str(entry[0])
		var sb := _tab_button(str(entry[1]), village_sub == sk)
		sb.name = "VillageSub_" + sk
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
		var recon := VILLAGE_STORY.current_reconstruction_tier(MetaProgress.story_chapters_cleared)
		var recon_lv := int(recon.get("level", 1))
		var recon_name := str(recon.get("name", "戒備前哨"))
		var cleared_cnt := (MetaProgress.story_chapters_cleared as Array).size()
		gbox.add_child(_text("前哨村莊・村莊復興 Lv.%d／4 %s（主線 %d／10 關）" % [recon_lv, recon_name, cleared_cnt], 15, Color("ffe38a")))
		var lv_bar := ProgressBar.new()
		lv_bar.custom_minimum_size.y = 8
		lv_bar.max_value = 10.0
		lv_bar.value = float(clampi(cleared_cnt, 0, 10))
		lv_bar.show_percentage = false
		gbox.add_child(_text("村長指引：%s" % str(obj.text), 13, Color("e6f4ff")))
		var go_btn := _button("一鍵前往下一步", 40.0)
		go_btn.name = "VillageNextStep"
		go_btn.pressed.connect(func():
			var st_tab := str(obj.get("station", "portal"))
			var st_sub := str(obj.get("sub", ""))
			active_tab = st_tab
			if st_sub != "":
				match st_tab:
					"village":
						village_sub = st_sub
					"portal":
						portal_sub = st_sub
					"altar":
						altar_sub = st_sub
					"honor":
						honor_sub = st_sub
			refresh())
		gbox.add_child(go_btn)
		# R94B：等級進度條移到按鈕下面，「一鍵前往下一步」往上提（橫拿也在第一屏）。
		gbox.add_child(lv_bar)
		add_child(guide)

		# Daily 7-day check-in right in the village square
		# R94.3B：每天只有一個領獎入口。新手 7 天登入禮還沒領完時，這張卡就是登入禮（同一份，按下去領當天的）；
		# 7 天領完後才換成村莊每日簽到。
		var checkin_card := _card(Color("8ae0b2"))
		checkin_card.name = "DailyCheckinCard"
		var cbox := VBoxContainer.new()
		cbox.add_theme_constant_override("separation", 5)
		checkin_card.add_child(cbox)
		if MetaProgress.daily_checkin_paused_for_newbie():
			var gift_st: Dictionary = MetaProgress.login_gift_status()
			var gift_rew: Dictionary = gift_st.reward
			cbox.add_child(_text("每日領獎・新手登入禮（%d／7 天）" % int(gift_st.claimed_days), 13, Color("ffe38a")))
			cbox.add_child(_text("新手期間每天在這裡領一次；7 天領完後改成村莊每日簽到。", 12, Color("c9dceb")))
			var gift_text := LOGIN_GIFT_BOARD.status_text(gift_st).get_slice("。", 0)
			if bool(gift_st.claimable):
				# 和抽卡頁的登入禮小卡同一句。
				gift_text = "領取第 %d 天：契約券 ×%d" % [int(gift_st.next_day), int(gift_rew.tickets)]
			elif bool(gift_st.complete):
				gift_text = "7 天都領完了，明天開始村莊每日簽到"
			var gift_btn := _button(gift_text, 40.0)
			gift_btn.name = "ClaimDailyCheckin"
			gift_btn.set_meta("daily_entry", "login_gift")
			gift_btn.disabled = not bool(gift_st.claimable)
			gift_btn.pressed.connect(func():
				var res: Dictionary = LOGIN_GIFT_BOARD.claim_and_present(get_tree())
				if bool(res.get("ok", false)):
					last_action_note = "新手登入禮第 %d 天：契約券 +%d、殘響 +%d、鍛造核心 +%d。" % [int(res.day), int(res.tickets), int(res.shards), int(res.cores)]
				refresh())
			cbox.add_child(gift_btn)
		else:
			var next_day := DAILY.next_day_index(MetaProgress.daily_streak)
			var today_rew := DAILY.day_reward(next_day)
			var can_claim := MetaProgress.can_claim_daily_checkin()
			cbox.add_child(_text("村莊每日簽到（第 %d 日・%s：殘響 +%d・券 +%d・核心 +%d）" % [next_day, str(today_rew.name), int(today_rew.shards), int(today_rew.tickets), int(today_rew.cores)], 13, Color("ffe38a")))
			var checkin_btn := _button("領取今日簽到獎勵" if can_claim else "今日已簽到（明日繼續）", 40.0)
			checkin_btn.name = "ClaimDailyCheckin"
			checkin_btn.set_meta("daily_entry", "village_checkin")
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
		ebbox.add_child(_text("★ 菁英懸賞令（達成戰鬥挑戰即領殘響／契約券／核心）", 13, Color("ffe38a")))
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
					last_action_note = "菁英懸賞完成：殘響 +%d・券 +%d・核 +%d" % [int(r.shards), int(r.tickets), int(r.cores)]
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
		var afk_btn := _button("直接領取\n殘響 +%d、核心 +%d" % [int(afk_prev.shards), int(afk_prev.cores)], 54.0)
		afk_btn.name = "ClaimAfkBtn"
		afk_btn.pressed.connect(func():
			var r := MetaProgress.claim_afk_patrol(false)
			if bool(r.get("ok", false)):
				last_action_note = "掛機寶箱入袋：殘響 +%d・核心 +%d" % [int(r.shards), int(r.cores)]
			refresh())
		var afk_ad_rem := MetaProgress.remaining_ad_quota("afk_2x")
		var afk_ad := _button("看廣告，領雙倍\n殘響 +%d、核心 +%d" % [int(afk_prev.shards) * 2, int(afk_prev.cores) * 2], 54.0)
		afk_ad.name = "DoubleAfkAdBtn"
		afk_ad.disabled = afk_ad_rem <= 0 or int(afk_prev.shards) <= 0
		afk_ad.pressed.connect(func():
			AD_REWARDS.request_rewarded_ad(get_tree(), "afk_double", func(_id: String):
				var r := MetaProgress.claim_afk_patrol(true)
				if bool(r.get("ok", false)):
					last_action_note = "雙倍掛機入袋：殘響 +%d・核心 +%d%s" % [int(r.shards), int(r.cores), _unsaved_note(r)]
				refresh()))
		afk_row.add_child(afk_btn)
		afk_row.add_child(afk_ad)
		afkb.add_child(afk_row)
		afkb.add_child(_text("看廣告領雙倍，今天還有 %d 次" % afk_ad_rem, 12, Color("b9d3e3")))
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
		# 獎品是隨機的，只用打頭目拿到的鑰匙轉，不拿看廣告來換。
		wb.add_child(_text(LUCKY_WHEEL_EVO.wheel_text(), 12, Color("d8eaf5")))
		var spin_btn := _button("用 1 把鑰匙轉一次" if has_key else "沒有鑰匙，打倒頭目就會拿到", 42.0)
		spin_btn.name = "SpinBossWheelBtn"
		spin_btn.disabled = not has_key
		spin_btn.pressed.connect(func():
			var r := MetaProgress.spin_boss_wheel()
			if bool(r.get("ok", false)):
				last_action_note = "轉到%s！殘響 +%d、契約券 +%d、核心 +%d%s" % [str(r.label), int(r.shards), int(r.tickets), int(r.cores), "、限定券 +%d" % int(r.ad_tokens) if int(r.ad_tokens) > 0 else ""]
			refresh())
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
		var god_rem := maxi(0, 1 - int(MetaProgress.daily_god_door_count))
		gb.add_child(_text("★ 雙門神明祝福抉擇（目前生效：%s｜今日免費剩 %d 次）" % [str(cur_gb.name) if not cur_gb.is_empty() else "尚未選擇", god_rem], 13, Color("ffe38a")))
		var door_row := HBoxContainer.new()
		door_row.add_theme_constant_override("separation", 6)
		for door in MetaProgress.get_god_door_choices():
			var did := str(door.id)
			var dbtn := _button("%s\n%s" % [str(door.name), str(door.desc)], 52.0)
			dbtn.name = "GodDoor_" + did
			dbtn.disabled = god_rem <= 0
			dbtn.pressed.connect(func():
				var r := MetaProgress.choose_god_door(did)
				if bool(r.get("ok", false)):
					last_action_note = "獲得神明祝福：【%s】！" % str(r.name)
				elif str(r.get("reason", "")) != "":
					last_action_note = str(r.reason)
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
		var sb_credits := int(MetaProgress.spire_board_credits)
		sbb.add_child(_text("★ 10 層分支遠征棋盤（第 %d／%d 層｜推進令 %d｜累計 +%d%%｜通關 %d 次）" % [
			MetaProgress.spire_board_floor, SPIRE_BOARD.MAX_FLOOR, sb_credits,
			roundi(MetaProgress.spire_board_buff * 100.0), MetaProgress.spire_board_clears
		], 13, Color("ffe38a")))
		var br_row := HBoxContainer.new()
		br_row.add_theme_constant_override("separation", 6)
		for ch in SPIRE_BOARD.floor_choices(MetaProgress.spire_board_floor):
			var br_key := str(ch.branch)
			var ch_btn := _button("%s（殘響+%d・券+%d）" % [str(ch.label), int(ch.shards), int(ch.tickets)] if sb_credits > 0 else "通關主線或地城取得推進令", 42.0)
			ch_btn.name = "SpireBoardBtn_" + br_key
			ch_btn.disabled = sb_credits <= 0
			ch_btn.pressed.connect(func():
				var r := MetaProgress.advance_spire_board(br_key)
				if bool(r.get("ok", false)):
					last_action_note = "棋盤推進：%s（殘響 +%d・券 +%d）" % [str(r.label), int(r.shards), int(r.tickets)]
				elif str(r.get("reason", "")) != "":
					last_action_note = str(r.reason)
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
				t_img.visible = not _short_view()  # R94B：手機橫拿畫面矮，大橫幅圖收起來，主要按鈕進第一屏。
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

		# Unified growth quick-links (connects Talents -> Breakthrough/Equip & Stage Map)
		var jump_card := _card(Color("6fd4ff"))
		jump_card.name = "GrowthJumpCard"
		var jrow := HBoxContainer.new()
		jrow.add_theme_constant_override("separation", 6)
		var to_bt := _button("前往英雄突破・裝備庫", 40.0)
		to_bt.name = "JumpToBreakthroughBtn"
		to_bt.pressed.connect(func():
			set_tab("growth"))
		var to_map := _button("前往主線地圖出擊", 40.0)
		to_map.name = "JumpToStageMapBtn"
		to_map.pressed.connect(func():
			active_tab = "portal"
			portal_sub = "maps"
			refresh())
		jrow.add_child(to_bt)
		jrow.add_child(to_map)
		jump_card.add_child(jrow)
		add_child(jump_card)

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

		# Resurrected Era-A Echo Upgrades (shards tracks) + Relic Sets UI + Hero Skins Wardrobe
		var echo_card := _card(Color("8ae0b2"))
		echo_card.name = "EchoUpgradesCard"
		var ecbox := VBoxContainer.new()
		ecbox.add_theme_constant_override("separation", 4)
		echo_card.add_child(ecbox)
		ecbox.add_child(_text("★ 殘響基礎強化（永久隊伍屬性）", 13, Color("ffe38a")))
		for trk in MetaProgress.get_track_definitions():
			var tk_id := str(trk.get("id", ""))
			var tk_lv := MetaProgress.get_upgrade_level(tk_id)
			var tk_max := int(trk.get("max_level", 1))
			var tk_cost := MetaProgress.get_upgrade_cost(tk_id)
			var tk_lbl := "%s Lv.%d/%d｜%s" % [str(trk.get("name", tk_id)), tk_lv, tk_max, "已滿級" if tk_lv >= tk_max else ("強化 %d 殘響" % tk_cost)]
			var eub := _button(tk_lbl, 38.0)
			eub.name = "EchoUp_" + tk_id
			eub.disabled = tk_lv >= tk_max or MetaProgress.shards < tk_cost
			eub.pressed.connect(func():
				if MetaProgress.buy_upgrade(tk_id):
					last_action_note = "殘響基礎強化：【%s】Lv.%d！" % [str(trk.get("name", "")), MetaProgress.get_upgrade_level(tk_id)]
				refresh())
			ecbox.add_child(eub)
		add_child(echo_card)

		var set_card := _card(Color("6fd4ff"))
		set_card.name = "RelicSetsCard"
		var stbox := VBoxContainer.new()
		stbox.add_theme_constant_override("separation", 4)
		set_card.add_child(stbox)
		var active_sets := MetaProgress.get_active_relic_sets()
		stbox.add_child(_text("★ 遺物套裝共鳴（已啟動 %d 組）" % active_sets.size(), 13, Color("ffe38a")))
		for rs in RELIC_SETS.SETS:
			var need_ids: Array = rs.get("members", [])
			var eq_cnt := 0
			for nid in need_ids:
				if MetaProgress.relic_equipped.has(str(nid)):
					eq_cnt += 1
			var is_on := eq_cnt >= 2
			var desc_txt := str(rs.get("desc3", "")) if eq_cnt >= 3 else str(rs.get("desc2", ""))
			stbox.add_child(_text("%s 【%s】(%d/3)｜%s" % ["✓" if is_on else "・", str(rs.get("name", "")), eq_cnt, desc_txt], 12, Color("8ae0b2") if is_on else Color("b9d3e3")))
		add_child(set_card)

		var skin_card := _card(Color("ffcf5c"))
		skin_card.name = "HeroSkinsCard"
		var skbox := VBoxContainer.new()
		skbox.add_theme_constant_override("separation", 4)
		skin_card.add_child(skbox)
		var cur_sk := MetaProgress.get_equipped_skin()
		skbox.add_child(_text("★ 先鋒外觀塗裝（目前：%s｜戰鬥中看得到）" % str(cur_sk.get("name", "原初藍焰")), 13, Color("ffe38a")))
		for sk in SKINS.all_skins():
			var skid := str(sk.id)
			var owned: bool = MetaProgress.skins_owned.has(skid)
			var eq: bool = str(MetaProgress.skin_equipped) == skid
			var cost := int(sk.cost_shards)
			var sk_lbl := "【%s】%s｜%s" % [str(sk.name), "已穿戴" if eq else ("穿戴" if owned else ("解鎖 %d 殘響" % cost)), str(sk.desc)]
			var skb := _button(sk_lbl, 40.0)
			skb.name = "SkinBtn_" + skid
			skb.disabled = eq or (not owned and MetaProgress.shards < cost)
			skb.pressed.connect(func():
				var res := MetaProgress.unlock_or_equip_skin(skid)
				if bool(res.get("ok", false)):
					var act := str(res.get("action", "equipped"))
					last_action_note = ("解鎖並穿戴外觀：【%s】" if act == "unlocked" else "已換上外觀：【%s】") % str(sk.name)
				refresh())
			skbox.add_child(skb)
		add_child(skin_card)
		return

	if village_sub == "expedition":
		# Abyss Expedition Squad Dispatch (Daily limited — no infinite click-farm)
		var exp_power := ABYSS_EXPEDITION.compute_squad_power(MetaProgress)
		var vlv := int(vprog.level)
		var exp_rem := maxi(0, 2 - int(MetaProgress.daily_abyss_dispatch_count))
		add_child(_text("深淵遠征隊・每日派遣剩 %d／2 次（遠征戰力 %d｜累計 %d 次）" % [exp_rem, exp_power, int(MetaProgress.expedition_clears)], 14, Color("5ec8ff")))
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
			var ebtn := _button(("派遣遠征（今日剩 %d 次）" % exp_rem if exp_rem > 0 else "今日派遣已滿") if unlocked else "冒險等級 Lv.%d 解鎖" % req_lv, 42.0)
			ebtn.name = "Dispatch_" + rid
			ebtn.disabled = (not unlocked) or exp_rem <= 0
			ebtn.pressed.connect(func():
				var res := MetaProgress.dispatch_abyss_expedition(rid)
				if bool(res.get("ok", false)):
					last_action_note = "遠征凱旋（%.1f×）：殘響 +%d・券 +%d・核心 +%d" % [float(res.mult), int(res.shards), int(res.tickets), int(res.cores)]
				elif str(res.get("reason", "")) != "":
					last_action_note = str(res.reason)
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
	var b_ref_rem := maxi(0, 1 - int(MetaProgress.daily_bounty_refresh_count))
	var refresh_btn := _button("刷新懸賞" if b_ref_rem > 0 else "今日已刷新", 38.0)
	refresh_btn.name = "RefreshBounties"
	refresh_btn.disabled = b_ref_rem <= 0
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

	# Unified Era-A Archive inside Village Quests (Achievements + Tactical Medals + Biome Mastery + Village Side Quests)
	var arch_card := _card(Color("ffcf5c"))
	arch_card.name = "MasteryArchiveCard"
	var arch_box := VBoxContainer.new()
	arch_box.add_theme_constant_override("separation", 4)
	arch_card.add_child(arch_box)
	var medal_cnt := MetaProgress.get_tactical_medal_count() if MetaProgress.has_method("get_tactical_medal_count") else 0
	var medal_pct := roundi((MetaProgress.get_tactical_damage_bonus() if MetaProgress.has_method("get_tactical_damage_bonus") else 0.0) * 100.0)
	var exp_done := MetaProgress.expedition_claimed.size()
	var ach_done := 0
	var ach_total := 10
	if AchievementProgress != null and AchievementProgress.has_method("get_achievement_definitions"):
		var defs: Array = AchievementProgress.get_achievement_definitions()
		ach_total = defs.size()
		for d in defs:
			if AchievementProgress.is_unlocked(str(d.get("id", ""))):
				ach_done += 1
	arch_box.add_child(_text("★ 戰術收藏・區域精通・成就總覽", 14, Color("ffe38a")))
	arch_box.add_child(_text("戰術獎章：%d／30（永久傷害 +%d%%）｜區域精通：%d／22｜成就：%d／%d" % [medal_cnt, medal_pct, exp_done, ach_done, ach_total], 12, Color("d8eaf5")))
	var unclaimed_achs: Array[String] = MetaProgress.get_unclaimed_achievement_ids() if MetaProgress.has_method("get_unclaimed_achievement_ids") else []
	if not unclaimed_achs.is_empty():
		var pending_shards := 0
		var pending_tickets := 0
		for aid in unclaimed_achs:
			var rw: Dictionary = AchievementProgress.get_reward(aid) if AchievementProgress != null and AchievementProgress.has_method("get_reward") else {}
			pending_shards += int(rw.get("shards", 0))
			pending_tickets += int(rw.get("tickets", 0))
		var ach_btn := _button("領取成就獎勵（%d 項・+%d 殘響・+%d 券）" % [unclaimed_achs.size(), pending_shards, pending_tickets], 40.0)
		ach_btn.name = "AchievementClaimBtn"
		ach_btn.pressed.connect(func():
			var res: Dictionary = MetaProgress.claim_all_achievement_rewards()
			if bool(res.get("ok", false)) and GameManager != null and GameManager.has_method("show_toast"):
				GameManager.show_toast("已領取 %d 項成就獎勵：殘響 +%d・券 +%d！" % [int(res.get("claimed_count", 0)), int(res.get("shards", 0)), int(res.get("tickets", 0))])
			refresh())
		arch_box.add_child(ach_btn)
	var npc_ready_cnt := 0
	var sq_ready_cnt := 0
	for sq in VILLAGE_STORY.STORY_SIDE_QUESTS:
		if MetaProgress.has_method("is_story_side_quest_ready") and MetaProgress.is_story_side_quest_ready(str(sq.id)):
			sq_ready_cnt += 1
	for npc in preload("res://scripts/services/village_npc_catalog.gd").all_npcs():
		var nqid := str((npc.get("quest", {}) as Dictionary).get("id", ""))
		if nqid != "" and MetaProgress.has_method("is_village_npc_quest_ready") and MetaProgress.is_village_npc_quest_ready(nqid):
			npc_ready_cnt += 1
	if npc_ready_cnt + sq_ready_cnt > 0:
		arch_box.add_child(_text("村莊 NPC 與劇情支線待領：%d 項（可直接按上方「一鍵全領」或逛村莊對話領取）" % (npc_ready_cnt + sq_ready_cnt), 12, Color("8ae0b2")))
	add_child(arch_card)

func _locked_mode_card(card_name: String, title: String, mode_id: String, desc: String) -> PanelContainer:
	var card := _card(Color("3f566b"))
	card.name = card_name
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	box.add_child(_text("鎖 %s｜%s" % [title, STAGE_CATALOG.mode_unlock_text(mode_id)], 13, Color("a9bfd1")))
	box.add_child(_text(desc, 12, Color("7f99ad")))
	return card


func _build_portal_station(vlv: int) -> void:
	var clears: Array = GameManager.get("campaign_clears") if GameManager != null and GameManager.get("campaign_clears") is Array else []
	# Clean sub-filter inside Portal station: 主線地圖 / 主線副本 / 高塔王 / PvP
	var sub := GridContainer.new()
	sub.columns = 4
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.add_theme_constant_override("h_separation", 4)
	# R94B：「主線劇情」打開的是這個分頁，主線戰役放在最上面；分頁名稱照內容改成「主線副本」。
	for entry in [["maps", "換地圖"], ["dungeon", "主線副本"], ["tower", "高塔王"], ["pvp", "模擬對戰"]]:
		var key := str(entry[0])
		var is_on: bool = (portal_sub == key) or (key == "dungeon" and portal_sub == "bonus") or (key == "tower" and portal_sub == "boss")
		var btn := _tab_button(str(entry[1]), is_on)
		btn.name = "Portal_" + key
		btn.pressed.connect(func():
			portal_sub = key
			refresh())
		sub.add_child(btn)
	add_child(sub)

	if portal_sub == "maps":
		_build_stage_select()
		return

	if portal_sub in ["dungeon", "bonus"]:
		# R79: Main Story Campaign (6 Chapters synced with Mainline Stages 1-6)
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
				s_img.visible = not _short_view()
				s_img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				stbox.add_child(s_img)
		stbox.add_child(_text("★ 主線劇情戰役（已通關 %d／%d 章｜與主線關卡 1–10 同步解鎖）" % [MetaProgress.story_chapters_cleared.size(), STORY_CAMPAIGN.CHAPTERS.size()], 14, Color("ffe38a")))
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
			var linked_stage := STAGE_CATALOG.stage_id_for_chapter(cid)
			var cleared := MetaProgress.story_chapters_cleared.has(cid) or (linked_stage != "" and clears.has(linked_stage))
			var unlocked := STORY_CAMPAIGN.is_chapter_unlocked(cid, MetaProgress.story_chapters_cleared) or (linked_stage != "" and STAGE_CATALOG.is_stage_unlocked(linked_stage, clears))
			var status := "✓ 已通關（可重溫）" if cleared else ("▶ 進入劇情" if unlocked else "未解鎖・需通關前章")
			var cbtn := _button("%s｜%s（首通券+%d・核+%d）" % [str(ch.name), status, int(ch.tickets), int(ch.cores)], 42.0)
			cbtn.name = "StoryChapterBtn_" + cid
			cbtn.disabled = not unlocked
			cbtn.pressed.connect(func():
				STORY_OVERLAY.present(get_tree(), ch, func(conf_id: String, buff_id: String):
					story_chapter_launch_requested.emit(conf_id, buff_id)))
			stbox.add_child(cbtn)
		add_child(story_card)

		# Progressive mode gating: unlock modes sequentially as players clear Stages 2, 3, 5, 6 (with full old-save compatibility).
		var dungeon_unlocked := STAGE_CATALOG.is_mode_unlocked("dungeon", clears, MetaProgress.dungeon_best_floor > 0 or MetaProgress.dungeon_clears > 0)
		if dungeon_unlocked:
			var max_tier := clampi(int(MetaProgress.get("abyss_max_unlocked_tier")), 1, DUNGEON.MAX_TIER)
			var sel_tier := clampi(int(MetaProgress.get("abyss_selected_tier")), 1, max_tier)
			var tdef := DUNGEON.tier_def(sel_tier)
			add_child(_banner("banner_dungeon", "emblem_season", "裂隙地宮（最高 第 %d 層・%s）" % [MetaProgress.dungeon_best_floor, str(tdef.name)], "逐層破關取得地宮賜福，通關第 3 層解鎖更高深淵階數！", Color("6fd4ff")))
			var tier_card := _card(Color("6fd4ff"))
			tier_card.name = "AbyssTierCard"
			var tbox := VBoxContainer.new()
			tbox.add_theme_constant_override("separation", 4)
			tier_card.add_child(tbox)
			tbox.add_child(_text("深淵難度：%s（已解鎖 %d／%d 階）" % [str(tdef.name), max_tier, DUNGEON.MAX_TIER], 14, Color("ffe38a")))
			tbox.add_child(_text("敵人血量 %.2f×｜殘響 %.2f×｜第3層加碼核心 +%d・券 +%d" % [float(tdef.hp_mult), float(tdef.shard_mult), int(tdef.core_bonus), int(tdef.ticket_bonus)], 12, Color("d8eaf5")))
			var trow := HBoxContainer.new()
			trow.add_theme_constant_override("separation", 6)
			var prev_btn := _button("上一階", 38.0)
			prev_btn.name = "AbyssTierPrevBtn"
			prev_btn.disabled = sel_tier <= 1
			prev_btn.pressed.connect(func():
				if MetaProgress.has_method("select_abyss_tier"):
					MetaProgress.select_abyss_tier(sel_tier - 1)
				refresh())
			var next_btn := _button("下一階", 38.0)
			next_btn.name = "AbyssTierNextBtn"
			next_btn.disabled = sel_tier >= max_tier
			next_btn.pressed.connect(func():
				if MetaProgress.has_method("select_abyss_tier"):
					MetaProgress.select_abyss_tier(sel_tier + 1)
				refresh())
			trow.add_child(prev_btn)
			trow.add_child(next_btn)
			tbox.add_child(trow)
			add_child(tier_card)
			for fdef in DUNGEON.FLOORS:
				var floor_num := int(fdef.floor)
				var unlocked := floor_num == 1 or MetaProgress.dungeon_best_floor >= floor_num - 1
				var card := _card(Color("6fd4ff") if unlocked else Color("415568"))
				var box := VBoxContainer.new()
				box.add_theme_constant_override("separation", 4)
				card.add_child(box)
				var scaled_shards := int(round(float(fdef.shard_reward) * float(tdef.shard_mult)))
				var extra_txt := ""
				if floor_num == DUNGEON.MAX_FLOOR and (int(tdef.core_bonus) > 0 or int(tdef.ticket_bonus) > 0):
					extra_txt = "・核心 +%d・額外券 +%d" % [int(tdef.core_bonus), int(tdef.ticket_bonus)]
				box.add_child(_text("%s　獎勵：殘響 +%d・券 +%d%s" % [fdef.name, scaled_shards, int(fdef.ticket_reward), extra_txt], 14, Color("ffffff")))
				var go := _button("挑戰地宮第 %d 層" % floor_num if unlocked else "通關前一層解鎖", 40.0)
				go.disabled = not unlocked
				go.pressed.connect(func(): dungeon_launch_requested.emit(floor_num))
				box.add_child(go)
				add_child(card)
		else:
			add_child(_locked_mode_card("LockedMode_dungeon", "裂隙地宮（3 層刷寶副本）", "dungeon", "逐層攻略取得地宮賜福與大量契約券。"))

		var bonus_unlocked := STAGE_CATALOG.is_mode_unlocked("bonus", clears, MetaProgress.bonus_clears > 0 or not MetaProgress.daily_rift_cleared_ids.is_empty())
		if bonus_unlocked:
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
		else:
			add_child(_locked_mode_card("LockedMode_bonus", "星輝金庫 ＆ 每日詞條裂隙", "bonus", "60 秒狂刷殘響與每日加碼詞條突襲。"))

		var trials_unlocked := STAGE_CATALOG.is_mode_unlocked("special_trial", clears, not MetaProgress.special_trial_clears.is_empty() or not MetaProgress.special_drop_levels.is_empty())
		if trials_unlocked:
			add_child(_text("四大秘境試煉關卡（必掉抽卡池無法取得的專屬秘寶！）", 14, Color("8ae0b2")))
			for tdef in SPECIAL_TRIAL.all_trials():
				var tid := str(tdef.id)
				var req_lv := int(tdef.req_level)
				var t_ok := vlv >= req_lv or not MetaProgress.special_trial_clears.is_empty()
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
				var trow := HBoxContainer.new()
				trow.add_theme_constant_override("separation", 6)
				var tbtn := _button("挑戰 %s" % str(tdef.name) if t_ok else "冒險 Lv.%d 解鎖" % req_lv, 38.0)
				tbtn.name = "Launch_" + tid
				tbtn.disabled = not t_ok
				tbtn.pressed.connect(func(): special_trial_launch_requested.emit(tid))
				trow.add_child(tbtn)
				if t_ok:
					var cbtn := _button("契約高難", 38.0)
					cbtn.name = "ContractTrial_" + tid
					cbtn.custom_minimum_size.x = 96.0
					cbtn.size_flags_horizontal = Control.SIZE_SHRINK_END
					cbtn.pressed.connect(func():
						if GameManager != null and GameManager.has_method("start_contract_trial_run"):
							GameManager.start_contract_trial_run(tid))
					trow.add_child(cbtn)
				tbox.add_child(trow)
				add_child(tcard)
		else:
			add_child(_locked_mode_card("LockedMode_special_trial", "四大秘境試煉（專屬秘寶掉落）", "special_trial", "挑戰專屬秘境掉落抽卡池拿不到的永久被動秘寶。"))

		var elem_unlocked := STAGE_CATALOG.is_mode_unlocked("elemental", clears, not MetaProgress.elemental_clears.is_empty())
		if elem_unlocked:
			var elem_header := _card(Color("ffe38a"))
			elem_header.name = "ElementalStagesSection"
			var ehbox := VBoxContainer.new()
			ehbox.add_theme_constant_override("separation", 5)
			elem_header.add_child(ehbox)
			ehbox.add_child(_text("★ 元素關卡（光・暗・火・冰 4 大元素域｜通關大量送契約券）", 14, Color("ffe38a")))
			for edef in ELEMENTAL_STAGE.all_stages():
				var eid := str(edef.id)
				var eclears := int(MetaProgress.elemental_clears.get(eid, 0))
				var ebtn := _button("[%s] %s（已通關 %d 次・券+%d）" % [str(edef.element_label), str(edef.name), eclears, int(edef.tickets)], 42.0)
				ebtn.name = "ElemStageBtn_" + eid
				ebtn.pressed.connect(func(): elemental_stage_launch_requested.emit(eid))
				ehbox.add_child(ebtn)
			add_child(elem_header)
		else:
			add_child(_locked_mode_card("LockedMode_elemental", "元素關卡（光・暗・火・冰四域）", "elemental", "攻克元素領域賺取大量契約券與鍛造核心。"))

		var rush_unlocked := STAGE_CATALOG.is_mode_unlocked("boss_rush", clears, not MetaProgress.boss_rush_clears.is_empty())
		if rush_unlocked:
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
		else:
			add_child(_locked_mode_card("LockedMode_boss_rush", "首領車輪戰（三王／五王／七王連斬）", "boss_rush", "連斬歷代守關者解鎖專屬稱號與豐厚契約券。"))
		return

	if portal_sub in ["tower", "boss"]:
		var tower_ok := STAGE_CATALOG.is_mode_unlocked("tower", clears, MetaProgress.spire_best_floor > 0 or MetaProgress.world_boss_clears > 0)
		var next_floor := clampi(MetaProgress.spire_best_floor + 1, 1, SPIRE.MAX_FLOOR)
		var fdef := SPIRE.floor_def(next_floor)
		add_child(_banner("banner_tower", "emblem_tower", "無盡裂隙高塔（%d／%d 層）＆ 世界王討伐" % [MetaProgress.spire_best_floor, SPIRE.MAX_FLOOR], "%s，掉落大量鍛造核心！" % STAGE_CATALOG.mode_unlock_text("tower"), Color("5ec8ff")))
		var tcard := _card(Color("5ec8ff"))
		var tbox := VBoxContainer.new()
		tbox.add_theme_constant_override("separation", 4)
		tcard.add_child(tbox)
		tbox.add_child(_text("%s（目標 %d 擊殺｜殘響 +%d・核心 +%d）" % [str(fdef.name), int(fdef.target_kills), int(fdef.shards), int(fdef.cores)], 14))
		var tbtn := _button("攀登高塔第 %d 層" % next_floor if tower_ok else STAGE_CATALOG.mode_unlock_text("tower"), 42.0)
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
			var go := _button("單人討伐世界王" if tower_ok else STAGE_CATALOG.mode_unlock_text("world_boss"), 40.0)
			go.disabled = not tower_ok
			go.pressed.connect(func(): world_boss_launch_requested.emit(bid))
			box.add_child(go)
			add_child(card)
		return

	# portal_sub == "pvp"
	var pvp_ok := STAGE_CATALOG.is_mode_unlocked("pvp", clears, MetaProgress.pvp_wins > 0 or MetaProgress.pvp_losses > 0)
	if not pvp_ok:
		add_child(_locked_mode_card("LockedMode_pvp", "對決試煉", "pvp", "跟電腦對手比 60 秒內誰打倒的怪多。"))
	else:
		_build_pvp_cards()

func _build_altar_station() -> void:
	# R91: Clean 2-pill switcher inside Altar: 抽卡召喚 (default! pull buttons right at top!) | 突破・裝備
	var a_sub := HBoxContainer.new()
	a_sub.name = "AltarSubTabs"
	a_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_sub.add_theme_constant_override("separation", 6)
	for entry in [["pull", "★ 抽卡召喚"], ["upgrade", "突破・338全圖鑑"]]:
		var ak := str(entry[0])
		var ab := _tab_button(str(entry[1]), altar_sub == ak)
		ab.name = "AltarSub_" + ak
		ab.pressed.connect(func():
			altar_sub = ak
			refresh())
		a_sub.add_child(ab)
	add_child(a_sub)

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
			var ready := (not claimed) and int(ult_sum_u.get("milestone_owned", ult_sum_u.owned)) >= int(m.target)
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

	# R91: Pull buttons & Equipped Loadout RIGHT AT THE TOP — zero scrolling needed!
	var info := _card(Color("c98bff"))
	var ibox := VBoxContainer.new()
	ibox.add_theme_constant_override("separation", 5)
	info.add_child(ibox)
	var is_narrow := _avail_width() < 520.0
	# R93.3：窄畫面（手機、暫停裡的村莊頁）兩顆抽卡鈕改成上下兩排，「十連抽（契約券 ×1／0）」才放得下一行。
	var pull_row: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	pull_row.add_theme_constant_override("separation", 8)
	var pull1 := _button("單抽（%s）" % MetaProgress.gacha_cost_text(1, gacha_pool_filter), 46.0)
	pull1.name = "GachaPull1"
	pull1.disabled = not MetaProgress.can_pull_gacha(1, gacha_pool_filter)
	pull1.pressed.connect(func(): _do_pull(1))
	var pull10 := _button("十連抽（%s）" % MetaProgress.gacha_cost_text(10, gacha_pool_filter), 46.0)
	pull10.name = "GachaPull10"
	pull10.disabled = not MetaProgress.can_pull_gacha(10, gacha_pool_filter)
	pull10.pressed.connect(func(): _do_pull(10))
	pull_row.add_child(pull1)
	pull_row.add_child(pull10)
	ibox.add_child(pull_row)
	var special := _button("特殊連續十連抽　" + ("今日已領・回顧" if MetaProgress.series_done_today() else "看廣告 3 支，領 30 抽　%d / 3" % MetaProgress.series_step), 48.0)
	special.name = "SpecialSeriesEntry"
	special.pressed.connect(func(): preload("res://scripts/ui/series_summon.gd").present(get_tree()))
	ibox.add_child(special)
	var closet := _button("星契召喚　·　英雄與戰寵",46.0)
	closet.pressed.connect(func(): preload("res://scripts/ui/oath_wardrobe.gd").present(get_tree()))
	ibox.add_child(closet)
	var party := _button("戰寵編隊",46.0)
	party.name = "PetPartyEntry"
	party.pressed.connect(_open_pet_party)
	ibox.add_child(party)
	var ticket_limit := 10 if gacha_pool_filter == "celestial" else GACHA.PITY_SSR
	var guaranteed := maxi(1,ticket_limit - MetaProgress.gacha_pity_ssr)
	var pity_bar_box := VBoxContainer.new()
	pity_bar_box.name = "StandardPityBarBox"
	pity_bar_box.add_theme_constant_override("separation", 4)
	var by_ticket := gacha_pool_filter in ["abyss","celestial"]
	var using_shards := not by_ticket and MetaProgress.summon_tickets == 0
	var sr_left := maxi(1,GACHA.SHARD_PITY_SR-MetaProgress.shard_pity_sr)
	var pity_label := "契約券　再 %d 抽必出 SR+，%d 抽必出 SSR+" % [maxi(1,GACHA.PITY_SR-MetaProgress.gacha_pity_sr),guaranteed]
	if not by_ticket:
		pity_label += "\n殘響　再 %d 抽必出 SR+，沒有 SSR 保底" % sr_left
	var odds := "券抽 SSR 6%／SR 20%　殘響 SSR 0.05%／SR 3%"
	if by_ticket:
		odds = "SSS 3%%　其餘抽次 SSR %d%%／SR %d%%" % ([10,24] if gacha_pool_filter == "celestial" else [8,22])
	if gacha_pool_filter == "ad_limited":
		pull_row.visible = false
		pity_bar_box.visible = false
	var pool_labels := {"all":"綜合","relic":"聖物","gear":"神裝","follower":"隨從","skill":"技能","pet_junk":"寵物","abyss":"深淵","celestial":"星界","ad_limited":"限定"}
	var pool_heading := _text("目前卡池　%s" % str(pool_labels.get(gacha_pool_filter,"綜合")),16,Color("ffe38a"))
	ibox.add_child(pool_heading)
	ibox.move_child(pool_heading,0)
	if gacha_pool_filter != "ad_limited":
		var prize_odds:=_text(SUMMON_PRIZES.rate(),13,Color("ffdc91"))
		prize_odds.name="SummonKeepsakeOdds"
		ibox.add_child(prize_odds)
		# Keep both prices and the pull buttons above the fold on 667×375.
		# Put the bonus odds directly after the price row, before any ad offer.
		ibox.move_child(prize_odds,2)
	pity_bar_box.add_child(_text(pity_label,14,Color("c4f6ec")))
	var pity_bar := ProgressBar.new()
	pity_bar.name = "StandardPityProgressBar"
	pity_bar.min_value = 0.0
	pity_bar.max_value = float(GACHA.SHARD_PITY_SR if using_shards else ticket_limit)
	pity_bar.value = float(MetaProgress.shard_pity_sr if using_shards else MetaProgress.gacha_pity_ssr)
	pity_bar.show_percentage = false
	pity_bar.custom_minimum_size = Vector2(0.0,8.0)
	pity_bar_box.add_child(pity_bar)
	pity_bar_box.add_child(_text("基礎機率　"+odds,13,Color("e1d2ff")))
	pity_bar_box.add_child(_text("先用券，再用殘響。兩者分開計數。同稀有度優先給未滿星卡，該類沒有卡時由同級全池補足。" if not by_ticket else "只用契約券，和一般券抽共用保底。",13,Color("cadae3")))
	ibox.add_child(pity_bar_box)
	if gacha_pool_filter != "ad_limited" and not MetaProgress.can_pull_gacha(1, gacha_pool_filter) and (MetaProgress.remaining_supply_boxes_today() > 0 or MetaProgress.ready_ad_milestone_count() > 0):
		var short_btn := _button("主線首通可得契約券，也可查看自選補給", 48.0)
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
		ir.texture = EQUIP_ICONS.get_item_icon_for({"id": first_id, "category": cat_k, "rarity": "SSR"}) if first_id != "" else EQUIP_ICONS.get_item_icon(cat_k, "R", "")
		pill.add_child(ir)
		pill.add_child(_text("%s×%d" % [str(slot_info[1]), arr.size()], 12, Color("ffe38a") if not arr.is_empty() else Color("9db4c4")))
		eq_strip.add_child(pill)
	ibox.add_child(eq_strip)
	if MetaProgress.gear_loadout_locked():
		ibox.add_child(_text("冒險中仍可抽卡。神裝升星下局生效，完成冒險後才能換裝。", 13, Color("ffe38a")))
	add_child(info)

	# Core Banner #2: Ad-Exclusive Limited Top-Tier Pool (Independent 3/day quota + 5-pull SSR pity bar!)
	var pet_ad_sum := MetaProgress.get_pet_junk_and_ad_summary()
	var sss_sum := MetaProgress.get_elemental_sss_summary()
	var ad_banner_card := _card(Color("ffcf5c"))
	ad_banner_card.name = "AdLimitedBannerCard"
	var ad_lim_box := VBoxContainer.new()
	ad_lim_box.add_theme_constant_override("separation", 5)
	ad_banner_card.add_child(ad_lim_box)
	ad_lim_box.add_child(_text("限定召喚（%d／%d｜SSR 25%%・SR 40%%・R 35%%・5 抽必中 SSR｜保底 %d/%d｜限定券 %d）" % [
		int(pet_ad_sum.ad_limited_owned), int(pet_ad_sum.ad_limited_total),
		int(MetaProgress.ad_limited_pity_ssr), PET_JUNK_AD.AD_LIMITED_PITY_SSR,
		int(MetaProgress.ad_summon_tokens),
	], 13, Color("ffe38a")))
	var ad_pity_bar := ProgressBar.new()
	ad_pity_bar.name = "AdLimitedPityBar"
	ad_pity_bar.min_value = 0.0
	ad_pity_bar.max_value = float(PET_JUNK_AD.AD_LIMITED_PITY_SSR)
	ad_pity_bar.value = float(MetaProgress.ad_limited_pity_ssr)
	ad_pity_bar.show_percentage = false
	ad_pity_bar.custom_minimum_size = Vector2(0.0, 8.0)
	ad_lim_box.add_child(ad_pity_bar)
	ad_lim_box.add_child(_text("這 12 件用一般召喚也抽得到，能力和其他 SSR 一樣，不看廣告也不會少東西。\n每次領 1 抽，SSR 保底只算召喚卡。同一個稀有度裡，每一件的機率都一樣。"+SUMMON_PRIZES.rate(),13,Color("ffd993")))
	var ad_pull_row := HBoxContainer.new()
	ad_pull_row.add_theme_constant_override("separation", 6)
	var rem_gacha_ad := MetaProgress.remaining_ad_quota("gacha_limited")
	var ad_watch_label := "看廣告，抽 1 次\n今天剩 %d 次" % rem_gacha_ad
	if MetaProgress.limited_ad_pending():ad_watch_label="重試領取，不用重看"
	var ad_watch_btn := _button(ad_watch_label, 54.0)
	ad_watch_btn.name = "AdLimitedWatchPullBtn"
	ad_watch_btn.disabled = MetaProgress.limited_ad_busy or (rem_gacha_ad <= 0 and not MetaProgress.limited_ad_pending())
	ad_watch_btn.pressed.connect(func():
		ad_watch_btn.disabled=true
		MetaProgress.request_limited_summon(_on_limited_summon))
	var ad_tok_btn := _button("用限定券抽 1 次\n現有 %d 張" % int(MetaProgress.ad_summon_tokens), 54.0)
	ad_tok_btn.name = "AdLimitedTokenPullBtn"
	ad_tok_btn.disabled = int(MetaProgress.ad_summon_tokens) < 1
	ad_tok_btn.pressed.connect(func():
		var res := MetaProgress.pull_ad_limited_gacha(1, null, false)
		if bool(res.get("ok", false)):
			last_pull_results = res.results
			last_pull_note = "限定券・單抽"
			last_action_note = "限定券抽完了！（剩 %d 張）" % int(res.get("ad_tokens_left", 0))
			GACHA_REVEAL.present(get_tree(), last_pull_results, last_pull_note)
		elif res.get("reason","")=="save_failed":last_action_note="儲存失敗，未扣限定券。"
		if is_instance_valid(self):
			call_deferred("refresh"))
	ad_pull_row.add_child(ad_watch_btn)
	ad_pull_row.add_child(ad_tok_btn)
	ad_lim_box.add_child(ad_pull_row)
	add_child(ad_banner_card)
	if gacha_pool_filter == "ad_limited":
		move_child(ad_banner_card,info.get_index())

	add_child(_banner(
		"banner_gacha",
		"emblem_gacha",
		"裂隙祭壇・抽卡召喚",
		"選擇卡池後查看花費、機率與保底",
		Color("c98bff")
	))

	var pool_grid := GridContainer.new()
	pool_grid.columns = 2 if is_narrow else 4
	pool_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_grid.add_theme_constant_override("h_separation", 4)
	for pf in [["all", "綜合全池"], ["follower", "覺醒隨從"], ["skill", "極限技能"], ["gear", "永恆神裝"]]:
		var pbtn := _tab_button(pf[1], gacha_pool_filter == pf[0])
		pbtn.pressed.connect(func():
			gacha_pool_filter = pf[0]
			refresh())
		pool_grid.add_child(pbtn)
	add_child(pool_grid)

	var extra_pool_row := GridContainer.new()
	extra_pool_row.columns = 2 if is_narrow else 4
	extra_pool_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra_pool_row.add_theme_constant_override("h_separation", 4)
	var abyss_btn := _tab_button("深淵暗SSS（%d/%d）" % [int(sss_sum.dark_owned), int(sss_sum.dark_total)], gacha_pool_filter == "abyss")
	abyss_btn.name = "Pool_abyss"
	abyss_btn.pressed.connect(func():
		gacha_pool_filter = "abyss"
		refresh())
	var cel_btn := _tab_button("星界光SSS（%d/%d）" % [int(sss_sum.light_owned), int(sss_sum.light_total)], gacha_pool_filter == "celestial")
	cel_btn.name = "Pool_celestial"
	cel_btn.pressed.connect(func():
		gacha_pool_filter = "celestial"
		refresh())
	var junk_pet_btn := _tab_button("廢物寵 %d/%d" % [int(pet_ad_sum.junk_pets_owned), int(pet_ad_sum.junk_pets_total)], gacha_pool_filter == "pet_junk")
	junk_pet_btn.name = "Pool_pet_junk"
	junk_pet_btn.pressed.connect(func():
		gacha_pool_filter = "pet_junk"
		refresh())
	var ad_lim_btn := _tab_button("限定池 %d/%d" % [int(pet_ad_sum.ad_limited_owned), int(pet_ad_sum.ad_limited_total)], gacha_pool_filter == "ad_limited")
	ad_lim_btn.name = "Pool_ad_limited"
	ad_lim_btn.pressed.connect(func():
		gacha_pool_filter = "ad_limited"
		refresh())
	extra_pool_row.add_child(abyss_btn)
	extra_pool_row.add_child(cel_btn)
	extra_pool_row.add_child(junk_pet_btn)
	extra_pool_row.add_child(ad_lim_btn)
	add_child(extra_pool_row)
	# Keep pool choice and spend controls together, before equipment details.
	move_child(pool_grid, info.get_index()+1)
	move_child(extra_pool_row, pool_grid.get_index()+1)

	if not last_pull_results.is_empty():
		var res_card := _card(Color("ffcf5c"))
		var rbox := VBoxContainer.new()
		rbox.add_theme_constant_override("separation", 4)
		res_card.add_child(rbox)
		rbox.add_child(_text("本次祈願結果（%s）" % last_pull_note, 13, Color("ffe38a")))
		for item in last_pull_results:
			var extra:=SUMMON_PRIZES.from_card(item)
			if not extra.is_empty():SUMMON_PRIZES.present(rbox,extra)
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
			picon.texture = EQUIP_ICONS.get_item_icon_for(item)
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
		display_pool.append_array(PET_JUNK_AD.all_ad_exclusive())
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
		b_icon.texture = EQUIP_ICONS.get_item_icon_for(def)
		item_head.add_child(b_icon)
		item_head.add_child(_text("[%s・%s] %s Lv.%d｜%s" % [def.rarity, GACHA.category_label(cat), def.name, lv, def.desc], 12, GACHA.rarity_color(str(def.rarity)) if equipped else Color("d8eaf5")))
		vbox.add_child(item_head)
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		var locked := cat == "gear" and MetaProgress.gear_loadout_locked()
		if rid.begins_with("ad_pet_") or rid.begins_with("junk_pet_"):
			var companion:=_button("至戰寵編隊配置",44.0)
			companion.name="Party_"+rid
			companion.pressed.connect(_open_pet_party)
			btn_row.add_child(companion)
		else:
			var eq := _button(("已裝備" if equipped else "戰後裝備") if locked else ("卸下" if equipped else "裝備"), 36.0)
			eq.name = "BagEquip_" + rid
			eq.disabled = locked
			eq.pressed.connect(func():
				if MetaProgress.toggle_equip_relic(rid):
					last_action_note = ("已裝備　" if MetaProgress.is_gacha_item_equipped(rid) else "已卸下　") + str(def.name)
				else:
					last_action_note = "完成冒險後才能換裝。" if cat == "gear" and MetaProgress.gear_loadout_locked() else "無法更新裝備。"
				refresh())
			btn_row.add_child(eq)
		var rf_cost := "1 核心" if MetaProgress.forge_cores >= REFORGE.CORE_COST else ("%d 殘響" % REFORGE.SHARD_COST)
		var rf := _button("戰後精煉" if locked and equipped else "精煉（%s）" % rf_cost, 36.0)
		rf.name = "BagReforge_" + rid
		rf.disabled = not MetaProgress.can_reforge_relic(rid)
		rf.pressed.connect(func():
			var res := MetaProgress.reforge_relic(rid)
			if bool(res.get("ok", false)):
				last_action_note = "精煉成功：%s" % str(res.affix.label)
			refresh())
		btn_row.add_child(rf)
		vbox.add_child(btn_row)
		add_child(card)

func _build_honor_station() -> void:
	# 三個分頁：補給中心、里程碑、賽季軌跡
	var h_sub := HBoxContainer.new()
	h_sub.name = "HonorSubTabs"
	h_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_sub.add_theme_constant_override("separation", 6)
	for entry in [["ads", "補給中心"], ["rank", "里程碑"], ["season", "賽季軌跡"]]:
		var hk := str(entry[0])
		var hb := _tab_button(str(entry[1]), honor_sub == hk)
		hb.name = "HonorSub_" + hk
		hb.pressed.connect(func():
			honor_sub = hk
			refresh())
		h_sub.add_child(hb)
	add_child(h_sub)

	if honor_sub == "ads":
		var clears_n := (GameManager.get("campaign_clears") as Array).size() if GameManager != null and GameManager.get("campaign_clears") is Array else 0
		var mult := AD_REWARDS.progress_multiplier(clears_n)
		var rem_boxes := MetaProgress.remaining_supply_boxes_today()
		var watch_tot := int(MetaProgress.ad_watch_today_total)
		add_child(_banner("banner_ad_supply", "emblem_ad100x", "每日進度補給中心（主線倍率 ×%.2f）" % mult, AD_REWARDS.runtime_mode_label(), Color("ffcf5c")))

		# 1. Daily Cumulative Ad Watch Milestones (2 / 4 / 6 / 10)
		var ms_card := _card(Color("ffcf5c"))
		ms_card.name = "AdMilestoneCard"
		var ms_box := VBoxContainer.new()
		ms_box.add_theme_constant_override("separation", 5)
		ms_card.add_child(ms_box)
		ms_box.add_child(_text("★ 今天看滿幾次再送獎勵（今天 %d／%d 次，看哪一種都算）" % [watch_tot, AD_REWARDS.DAILY_MILESTONE_MAX], 13, Color("ffe38a")))
		var ms_bar := ProgressBar.new()
		ms_bar.name = "AdMilestoneProgressBar"
		ms_bar.min_value = 0.0
		ms_bar.max_value = float(AD_REWARDS.DAILY_MILESTONE_MAX)
		ms_bar.value = float(mini(watch_tot, AD_REWARDS.DAILY_MILESTONE_MAX))
		ms_bar.show_percentage = false
		ms_bar.custom_minimum_size = Vector2(0.0, 9.0)
		ms_box.add_child(ms_bar)
		var ms_grid := GridContainer.new()
		ms_grid.columns = 2 if _avail_width() < 520.0 else 4
		ms_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ms_grid.add_theme_constant_override("h_separation", 6)
		ms_grid.add_theme_constant_override("v_separation", 6)
		for m in AD_REWARDS.DAILY_MILESTONES:
			var mt := int(m.target)
			var claimed := MetaProgress.ad_milestones_claimed_today.has(mt)
			var ready := MetaProgress.can_claim_daily_ad_milestone(mt)
			var rw_txt := AD_REWARDS.milestone_reward_text(m)
			var lbl := "%d次 ✓已領" % mt if claimed else ("★ %d次領\n%s" % [mt, rw_txt] if ready else "%d次\n%s" % [mt, rw_txt])
			var mbtn := _button(lbl, 54.0)
			mbtn.name = "AdMilestoneBtn_%d" % mt
			mbtn.disabled = not ready
			mbtn.pressed.connect(func():
				var res := MetaProgress.claim_daily_ad_milestone(mt)
				if bool(res.get("ok", false)):
					last_action_note = "✓ 每日觀看 %d 次好禮入袋！%s" % [mt, rw_txt]
				refresh())
			ms_grid.add_child(mbtn)
		ms_box.add_child(ms_grid)
		add_child(ms_card)

		# 2. Three Dynamic Stage-Scaled Daily Supply Boxes
		for offer in AD_REWARDS.all_offers():
			var oid := str(offer.id)
			var dyn := AD_REWARDS.dynamic_offer(oid, clears_n)
			var claimed_box := MetaProgress.is_supply_box_claimed_today(oid)
			var card := _card(Color(str(dyn.color)) if not claimed_box else Color("49657a"))
			card.name = "AdOffer_" + oid
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 4)
			card.add_child(box)
			box.add_child(_text("[%s] %s（進度 ×%.2f）" % [str(dyn.badge), str(dyn.name), mult], 14, Color(str(dyn.color))))
			box.add_child(_text("獎勵：%s" % AD_REWARDS.offer_reward_summary(dyn), 12, Color("d8eaf5")))
			var btn := _button(AD_REWARDS.offer_button_label(rem_boxes, claimed_box), 44.0)
			btn.name = "AdBtn_" + oid
			btn.disabled = claimed_box or rem_boxes <= 0
			btn.pressed.connect(func():
				AD_REWARDS.request_rewarded_ad(get_tree(), oid, func(earned_id: String):
					var res := MetaProgress.claim_ad_reward(earned_id)
					if bool(res.get("ok", false)):
						last_action_note = "✓ 補給入袋！%s（今日補給箱剩 %d/%d）" % [str(res.name), int(res.get("remaining_today", 0)), AD_REWARDS.DAILY_SUPPLY_CAP] + _unsaved_note(res)
					elif str(res.get("reason", "")) in ["daily_cap", "claimed_today"]:
						last_action_note = "今日此補給箱已領取，明日重置！"
					if is_instance_valid(self):
						call_deferred("refresh")))
			box.add_child(btn)
			add_child(card)

		# 3. 6-Channel Independent Quota Overview
		var ch_card := _card(Color("6fd4ff"))
		ch_card.name = "AdChannelsOverviewCard"
		var ch_box := VBoxContainer.new()
		ch_box.add_theme_constant_override("separation", 4)
		ch_card.add_child(ch_box)
		ch_box.add_child(_text("每種獎勵今天還能領幾次（次數分開算）", 13, Color("9fe3ff")))
		var ch_grid := GridContainer.new()
		ch_grid.columns = 2
		ch_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch_grid.add_theme_constant_override("h_separation", 8)
		ch_grid.add_theme_constant_override("v_separation", 3)
		for ch_id in AD_REWARDS.CHANNEL_ORDER:
			var rem_c := MetaProgress.remaining_ad_quota(ch_id)
			var cap_c := AD_REWARDS.channel_cap(ch_id)
			ch_grid.add_child(_text("%s：剩 %d/%d" % [AD_REWARDS.channel_label(ch_id), rem_c, cap_c], 12, Color("8ae0b2") if rem_c > 0 else Color("8fa6b8")))
		ch_box.add_child(ch_grid)
		add_child(ch_card)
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

	# 里程碑：累計傷害和累計擊殺，都是玩家自己打出來的
	var gcard := _card(Color("ffcf5c"))
	gcard.name = "GuildRaidCard"
	var gbox := VBoxContainer.new()
	gbox.add_theme_constant_override("separation", 5)
	gcard.add_child(gbox)
	var assist_rem := maxi(0, 1 - int(MetaProgress.daily_guild_strike_count))
	gbox.add_child(_text("先鋒討伐里程碑（實戰累計總傷害 %d｜出擊 %d 次）" % [MetaProgress.guild_raid_damage, MetaProgress.guild_raid_strikes], 14, Color("ffe38a")))
	gbox.add_child(_text("每場真實戰鬥傷害皆自動累計總傷；每日另享 1 次免費助戰。", 12, Color("b9d3e3")))
	var strike_btn := _button(("每日免費助戰（傷害 +%d｜殘響 +140）" % GUILD_RAID.strike_damage(MetaProgress)) if assist_rem > 0 else "今日助戰已領（實戰持續累積傷害）", 42.0)
	strike_btn.name = "GuildRaidStrike"
	strike_btn.disabled = assist_rem <= 0
	strike_btn.pressed.connect(func():
		var res := MetaProgress.strike_guild_raid()
		if bool(res.get("ok", false)):
			last_action_note = "助戰完成！造成 %d 傷害，殘響 +%d" % [int(res.damage), int(res.shards)]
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
				last_action_note = "里程碑獎勵：殘響 +%d、券 +%d、核心 +%d" % [int(res.shards), int(res.tickets), int(res.cores)]
			refresh())
		gs_row.add_child(sbtn)
	gbox.add_child(gs_row)
	add_child(gcard)

	var lb_card := _card(Color("6fd4ff"))
	var lbox := VBoxContainer.new()
	lbox.add_theme_constant_override("separation", 5)
	lb_card.add_child(lbox)
	lbox.add_child(_text("累計打倒 %d 隻怪（單場最多 %d 隻）" % [MetaProgress.total_lifetime_kills, MetaProgress.best_run_kills], 14, Color("ffe38a")))
	var total_rank := int(MetaProgress.get_leaderboard_data("total").player_rank)
	var rw_row := HBoxContainer.new()
	rw_row.add_theme_constant_override("separation", 4)
	for rw in LEADERBOARD.RANK_REWARDS:
		var rid := str(rw.id)
		var claimed := MetaProgress.leaderboard_rewards_claimed.has(rid)
		var ready := (not claimed) and total_rank <= int(rw.max_rank)
		var rbtn := _button("已領" if claimed else ("%s隻領%d券" % [LEADERBOARD.kills_word(int(rw.max_rank)), int(rw.tickets)]), 38.0)
		rbtn.name = "RankReward_" + rid
		rbtn.disabled = not ready
		rbtn.pressed.connect(func():
			var res := MetaProgress.claim_leaderboard_reward(rid)
			if bool(res.get("ok", false)):
				last_action_note = "里程碑獎勵：殘響 +%d、券 +%d" % [int(res.shards), int(res.tickets)]
			refresh())
		rw_row.add_child(rbtn)
	lbox.add_child(rw_row)
	add_child(lb_card)

func _build_pvp_cards() -> void:
	var power := MetaProgress.get_squad_combat_power()
	var tier := PVP_ARENA.tier_for_rating(MetaProgress.pvp_rating)
	var inst_rem := maxi(0, 3 - int(MetaProgress.daily_pvp_instant_count))
	add_child(_banner("banner_world_boss", "emblem_boss", "對決試煉・%s（積分 %d｜戰力 %d）" % [str(tier.name), MetaProgress.pvp_rating, power], "勝 %d／敗 %d｜即時對決今日剩 %d/3・60 秒實戰不限次" % [MetaProgress.pvp_wins, MetaProgress.pvp_losses, inst_rem], Color(str(tier.color))))
	for opp in PVP_ARENA.match_opponents(power, MetaProgress.pvp_rating):
		var oid := str(opp.id)
		var card := _card(Color("ff8a65"))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)
		box.add_child(_text("[%s] %s（戰力 %d｜目標 %d 擊殺）" % [str(opp.tag), str(opp.name), int(opp.power), int(opp.target_kills)], 13, Color("ffe38a")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var instant_btn := _button(("即時對決(%d/3)" % inst_rem) if inst_rem > 0 else "今日已滿", 36.0)
		instant_btn.disabled = inst_rem <= 0
		instant_btn.pressed.connect(func():
			var res := MetaProgress.run_pvp_instant_duel(oid)
			if bool(res.get("ok", false)):
				last_action_note = "%s！積分 %+d・殘響 +%d" % ["勝出" if bool(res.won) else "惜敗", int(res.rating_delta), int(res.shards)]
			elif str(res.get("reason", "")) != "":
				last_action_note = str(res.reason)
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

func _open_pet_party() -> void:
	load("res://scripts/ui/pet_party_board.gd").present(get_tree())

func _on_limited_summon(res:Dictionary) -> void:
	if not is_inside_tree():return
	if bool(res.get("ok",false)):
		last_pull_results=res.results
		last_pull_note="限定召喚・單抽"
		last_action_note="已領取 1 抽，今天還可領 %d 次。"%int(res.remaining_today)
		GACHA_REVEAL.present(get_tree(),last_pull_results,last_pull_note)
	elif MetaProgress.limited_ad_pending():
		last_action_note="尚未儲存，請點重試領取，不用重看。"
	else:
		last_action_note="未完成領取，次數不變。"
	call_deferred("refresh")

func _do_pull(count: int) -> void:
	if _pull_in_flight:
		return
	_pull_in_flight = true
	var res := MetaProgress.pull_gacha(count, null, gacha_pool_filter)
	if not bool(res.get("ok", false)):
		_pull_in_flight = false
		if res.get("reason","")=="save_failed":
			last_action_note="儲存失敗，未扣契約券或殘響。"
			call_deferred("refresh")
		return
	last_pull_results = res.get("results", [])
	var refund := int(res.get("refund_shards", 0))
	last_pull_note = "%d 抽　券 −%d／殘響 −%d" % [count,int(res.tickets_used),int(res.shards_used)]
	if refund > 0:
		last_pull_note += "　返還 %d" % refund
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


# ---------- R94B：世界地圖選關 ----------
## 縮圖全用現有美術：前六關裁世界地圖上自己的浮島（座標就是關卡的 node_position），
## 後四關用 R38 地標圖（王陵、珊瑚殿、月華樹、時輪巨門）疊在自己的地面材質上。
const WORLD_MAP_ART := "res://assets/art/r34/world_map.png"
const LANDMARK_ART := "res://assets/art/r38/landmarks.png"
const WORLD_MAP_THEMES := ["rift_void", "wasteland_farm", "ember_rift", "storm_isles", "star_frost", "veil_court"]
const LANDMARK_THUMBS := {
	"sunken_dunes": {"cell": 0, "ground": "res://assets/art/r38/tile_desert.png"},
	"tidal_ruins": {"cell": 2, "ground": "res://assets/art/r38/tile_coral.png"},
	"moonbloom_grove": {"cell": 4, "ground": "res://assets/art/r36/tile_grass.png"},
	"clockwork_forge": {"cell": 6, "ground": "res://assets/art/r38/tile_clockwork.png"},
}


static func stage_status(stage_id: String, clears: Array, stages: Array) -> Dictionary:
	var recommended := STAGE_CATALOG.frontier_stage_id(clears)
	var all_cleared := true
	for st in stages:
		if not clears.has(str(st.get("id", ""))):
			all_cleared = false
			break
	if all_cleared:
		recommended = ""
	var cleared := clears.has(stage_id)
	var unlocked := STAGE_CATALOG.is_stage_unlocked(stage_id, clears) if stage_id != "" else false
	return {
		"cleared": cleared,
		"unlocked": unlocked,
		"recommended": stage_id != "" and stage_id == recommended,
		"endless_unlocked": cleared,
		"recommended_id": recommended,
	}


static func stage_thumb_source(stage: Dictionary) -> Dictionary:
	var theme := str(stage.get("theme_id", ""))
	if theme in WORLD_MAP_THEMES:
		var tex := load(WORLD_MAP_ART) as Texture2D
		if tex == null:
			return {}
		var map_size := Vector2(tex.get_width(), tex.get_height())
		var center: Vector2 = Vector2(stage.get("node_position", Vector2(0.5, 0.5))) * map_size
		var crop := Vector2(360.0, 270.0)
		var origin := Vector2(clampf(center.x - crop.x * 0.5, 0.0, map_size.x - crop.x), clampf(center.y - crop.y * 0.55, 0.0, map_size.y - crop.y))
		return {"kind": "world_map", "path": WORLD_MAP_ART, "region": Rect2(origin, crop)}
	if LANDMARK_THUMBS.has(theme):
		var info: Dictionary = LANDMARK_THUMBS[theme]
		var atlas := load(LANDMARK_ART) as Texture2D
		if atlas == null:
			return {}
		var cell := Vector2(atlas.get_width() / 4.0, atlas.get_height() / 2.0)
		var index := int(info.cell)
		return {"kind": "landmark", "path": LANDMARK_ART, "region": Rect2(Vector2(index % 4, index / 4) * cell, cell), "ground": str(info.ground)}
	return {}


## 縮圖先在記憶體裡縮成小圖（兩倍解析度）再顯示：直接拿 1672×941 的世界地圖縮成 84×58 會閃爍、也比較吃效能
## （軟體繪圖量到選關頁 40～50 格，主選單 60 格）。每關只做一次，之後用快取。
static var _thumb_cache: Dictionary = {}


static func _decoded(texture: Texture2D) -> Image:
	if texture == null:
		return null
	var image := texture.get_image()
	if image == null:
		return null
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


## 把圖裁成目標比例（取中間）再縮到目標大小。
static func _cover(image: Image, px: Vector2i) -> Image:
	var src := Vector2(image.get_width(), image.get_height())
	var aspect := float(px.x) / float(px.y)
	var crop := Vector2(src.x, src.x / aspect) if src.x / src.y < aspect else Vector2(src.y * aspect, src.y)
	var out := image.get_region(Rect2i(Vector2i((src - crop) * 0.5), Vector2i(crop)))
	out.resize(px.x, px.y, Image.INTERPOLATE_CUBIC)
	return out


static func stage_thumb_texture(stage: Dictionary, px: Vector2i) -> Texture2D:
	var key := "%s@%dx%d" % [str(stage.get("id", "")), px.x, px.y]
	if _thumb_cache.has(key):
		return _thumb_cache[key]
	var src := stage_thumb_source(stage)
	if src.is_empty():
		return null
	var art := _decoded(load(str(src.path)) as Texture2D)
	if art == null:
		return null
	art = art.get_region(Rect2i(src.region))
	var out: Image
	if str(src.kind) == "landmark":
		var ground := _decoded(load(str(src.ground)) as Texture2D)
		out = _cover(ground.get_region(Rect2i(0, 0, int(ground.get_width() * 0.4), int(ground.get_height() * 0.4))), px) if ground != null else Image.create(px.x, px.y, false, Image.FORMAT_RGBA8)
		var fit := minf(float(px.x) / float(art.get_width()), float(px.y) / float(art.get_height())) * 1.15
		var fit_size := Vector2i(maxi(1, int(art.get_width() * fit)), maxi(1, int(art.get_height() * fit)))
		art.resize(fit_size.x, fit_size.y, Image.INTERPOLATE_CUBIC)
		out.blend_rect(art, Rect2i(Vector2i.ZERO, fit_size), Vector2i((px.x - fit_size.x) / 2, px.y - fit_size.y))
	else:
		out = _cover(art, px)
	var texture := ImageTexture.create_from_image(out)
	_thumb_cache[key] = texture
	return texture


func _stage_thumb(stage: Dictionary, thumb_size: Vector2) -> Control:
	var frame := Panel.new()
	frame.name = "StageThumb_" + str(stage.get("id", ""))
	frame.custom_minimum_size = thumb_size
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("0a1622")
	frame_style.border_color = Color(stage.get("color", Color("6fd4ff")))
	frame_style.set_border_width_all(1)
	frame_style.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", frame_style)
	var src := stage_thumb_source(stage)
	if src.is_empty():
		return frame
	var art_rect := TextureRect.new()
	art_rect.name = "Art"
	art_rect.texture = stage_thumb_texture(stage, Vector2i(thumb_size * 2.0))
	art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_rect.stretch_mode = TextureRect.STRETCH_SCALE
	art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(art_rect)
	frame.set_meta("thumb_source", str(src.path))
	frame.set_meta("thumb_region", src.region)
	return frame


func _tag_chip(text_value: String, color: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, 0.18)
	style.border_color = color
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", type_size("caption"))
	label.add_theme_color_override("font_color", color.lightened(0.25))
	chip.add_child(label)
	return chip


func _stage_tags(status: Dictionary) -> HFlowContainer:
	var tags := HFlowContainer.new()
	tags.name = "StageTags"
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 4)
	var unlocked := bool(status.get("unlocked", true))
	if not unlocked:
		tags.add_child(_tag_chip("鎖 通關前關解鎖", Color("7a91a6")))
		return tags
	if bool(status.recommended):
		tags.add_child(_tag_chip("推薦", Color("ffcf5c")))
	if bool(status.cleared):
		tags.add_child(_tag_chip("已通關", Color("8ae0b2")))
	tags.add_child(_tag_chip("無盡已解鎖" if bool(status.endless_unlocked) else "通關後解鎖無盡", Color("6fd4ff") if bool(status.endless_unlocked) else Color("8fa6b8")))
	return tags


func _build_stage_select() -> void:
	var stages := STAGE_CATALOG.get_stages()
	var clears: Array = GameManager.get("campaign_clears") if GameManager != null else []
	var cleared_count := 0
	for st in stages:
		if clears.has(str(st.get("id", ""))):
			cleared_count += 1
	var recommended_id := str(stage_status("", clears, stages).recommended_id)
	if not _short_view():
		add_child(_text("主線地圖・已通關 %d／%d（依序通關解鎖新關卡與玩法）" % [cleared_count, stages.size()], 14, Color("ffe38a")))
	if recommended_id != "":
		var rec := STAGE_CATALOG.get_stage(recommended_id)
		var rec_card := _card(Color("ffcf5c"))
		rec_card.name = "RecommendedStageCard"
		var short_v := _short_view()
		var rbox := VBoxContainer.new()
		rbox.add_theme_constant_override("separation", 3 if short_v else 6)
		rec_card.add_child(rbox)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8 if short_v else 10)
		head.add_child(_stage_thumb(rec, STAGE_THUMB_SIZE * (0.72 if short_v else (1.25 if _tier_name != "desktop" else 1.0))))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 1 if short_v else 2)
		col.add_child(_text("推薦出擊：第 %d 關 %s" % [int(rec.get("difficulty", 1)), str(rec.get("name", ""))], 15, Color("ffe38a")))
		col.add_child(_text("守關：%s｜首通賞：%s" % [str(rec.get("boss_name", "")), STAGE_CATALOG.first_clear_summary_text(recommended_id)], 12, Color("d8eaf5")))
		var rec_unlock := str(rec.get("unlock_feature_label", ""))
		if rec_unlock != "" and not short_v:
			col.add_child(_text("通關解鎖：%s" % rec_unlock, 12, Color("8ae0b2")))
		head.add_child(col)
		rbox.add_child(head)
		var rec_btn_row := HBoxContainer.new()
		rec_btn_row.add_theme_constant_override("separation", 6)
		var rec_btn_h := 44.0 if short_v else 46.0
		var go := _button("出擊「%s」" % str(rec.get("name", "")), rec_btn_h)
		go.name = "RecommendedStartBtn"
		go.pressed.connect(func(): stage_launch_requested.emit(recommended_id))
		rec_btn_row.add_child(go)
		var rec_ch := STORY_CAMPAIGN.chapter_for_stage(recommended_id)
		if not rec_ch.is_empty():
			var story_go := _button("劇情對話出擊", rec_btn_h)
			story_go.name = "RecommendedStoryBtn"
			story_go.pressed.connect(func():
				STORY_OVERLAY.present(get_tree(), rec_ch, func(_cid: String, buff: String):
					if GameManager != null and GameManager.has_method("start_campaign_with_story_choice"):
						GameManager.start_campaign_with_story_choice(recommended_id, buff)))
			rec_btn_row.add_child(story_go)
		rbox.add_child(rec_btn_row)
		add_child(rec_card)
	if cleared_count > 0:
		var end_card := _card(Color("6fd4ff"))
		end_card.name = "EndlessQuickCard"
		var ebox := VBoxContainer.new()
		ebox.add_theme_constant_override("separation", 5)
		end_card.add_child(ebox)
		ebox.add_child(_text("★ 無盡遠征直達（已解鎖 %d 張地圖｜每 3 波輪換 9 大地形機制）" % cleared_count, 13, Color("ffe38a")))
		var erow := GridContainer.new()
		erow.columns = 2 if _tier_name == "phone" else 3
		erow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		erow.add_theme_constant_override("h_separation", 6)
		erow.add_theme_constant_override("v_separation", 6)
		for st in stages:
			var esid := str(st.get("id", ""))
			if clears.has(esid):
				var eb := _button("無盡・%s" % str(st.get("name", esid)), 44.0)
				eb.name = "EndlessMap_" + esid
				eb.autowrap_mode = TextServer.AUTOWRAP_OFF
				eb.clip_text = true
				eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				eb.pressed.connect(func():
					if GameManager != null and GameManager.has_method("start_endless_stage"):
						GameManager.start_endless_stage(esid))
				erow.add_child(eb)
		ebox.add_child(erow)
		add_child(end_card)
	var list := VBoxContainer.new()
	var trials := _button("回到關卡介紹" if trial_view else "星燈試煉　%d / 10 · 查看每關目標" % MetaProgress.relay_trials.size(),46)
	trials.name = "RelayTrialsToggle"
	trials.pressed.connect(func():
		trial_view = not trial_view
		refresh())
	add_child(trials)
	list.name = "StageSelectList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	for st in stages:
		var sid := str(st.get("id", "moon"))
		var status := stage_status(sid, clears, stages)
		var unlocked := bool(status.get("unlocked", true))
		var accent: Color = Color(st.get("color", Color("6fd4ff")))
		var border_col := Color("ffcf5c") if bool(status.recommended) else (Color("8ae0b2") if bool(status.cleared) else (accent.darkened(0.25) if unlocked else Color("3b4e60")))
		var card := _card(border_col)
		card.name = "StageCard_" + sid
		card.set_meta("stage_status", status)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", 4)
		side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var thumb := _stage_thumb(st, STAGE_THUMB_SIZE)
		if not unlocked:
			thumb.modulate = Color(0.55, 0.60, 0.68, 0.85)
		side.add_child(thumb)
		row.add_child(side)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		var title := _text("%d. %s" % [int(st.get("difficulty", 1)), str(st.get("name", sid))], 14, Color("ffffff") if unlocked else Color("8fa6b8"))
		title.name = "StageName"
		col.add_child(title)
		col.add_child(_stage_tags(status))
		var desc := _text(str(st.get("description", "")), 12, Color("b9d3e3") if unlocked else Color("7d94a6"))
		desc.name = "StageDescription"
		col.add_child(desc)
		var boss_line := "守關：%s" % str(st.get("boss_name", ""))
		if not bool(status.cleared) and int(st.get("first_clear_tickets", 0)) > 0:
			boss_line += "｜首通券+%d" % int(st.get("first_clear_tickets", 0))
		var boss := _text(boss_line, 12, Color("9fc3da") if unlocked else Color("7a91a6"))
		boss.name = "StageBoss"
		col.add_child(boss)
		if trial_view and unlocked:
			desc.text = STAGE_CATALOG.trial_text(sid,MetaProgress.relay_trials.has(sid))
			desc.add_theme_color_override("font_color",Color("91e7cc"))
		row.add_child(col)
		var go := _button("出擊" if unlocked else "未解鎖", 44.0)
		go.name = "StartMap_" + sid
		go.disabled = not unlocked
		go.custom_minimum_size.x = STAGE_THUMB_SIZE.x
		go.pressed.connect(func(): stage_launch_requested.emit(sid))
		side.add_child(go)
		list.add_child(card)
	add_child(list)


## 看完廣告的獎勵已經給了、但還沒寫進手機。
static func _unsaved_note(result: Dictionary) -> String:
	return "\n手機空間不夠，這筆還沒存起來。清出空間後會自動存好，先別關掉遊戲。" if bool(result.get("unsaved", false)) else ""
