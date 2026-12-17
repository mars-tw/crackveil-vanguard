extends CanvasLayer

signal restart_requested
signal continue_requested
signal main_menu_requested
# R52: the endless result's 回世界地圖 (the arena sends it to the world map).
signal world_map_requested
const FONT:=preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const CATALOG:=preload("res://scripts/services/starting_build_catalog.gd")
const PROBE:=preload("res://scripts/services/qa_bridge.gd")
const SUPPORT_MODEL:=preload("res://scripts/services/support_report_model.gd")
const ANIMATION:=preload("res://scripts/animation/true_animation_library.gd")
const TAB_STYLE:=preload("res://scripts/ui/tab_style.gd")
const AD_REWARDS:=preload("res://scripts/services/ad_reward_catalog.gd")
# R51: the gold detail lines never go below 11 px and the summary below 12 px;
# what still does not fit on the first page moves whole to a 紀錄 card.
const GOLD_MIN_FONT:=11
const SUMMARY_MIN_FONT:=12
# R52: on a portrait page no detail is smaller than the landscape result's
# body text (its summary floor, 12 px): the gold lines, the cards and the bar
# legends stop at CARD_MIN_FONT, and a page reserves the room its tallest card
# needs at that size instead of shrinking it. Landscape keeps R51's floors.
const CARD_MIN_FONT:=12
var column_gold_floor:=0
# R52: portrait text keeps clear of the frame's 14 px band (4 px air), and an
# 8 px gap separates the summary from the gold detail lines.
const PORTRAIT_INSET:=18.0
const PORTRAIT_GAP:=8.0
const BUTTON_PAD:=6.0
var victory:=false
var root: Control
# R93：結算出現後 TAP_GUARD_SECONDS 內不接受點擊。戰敗時手指常還按在技能鍵上，
# 連按會直接跳過結算和復活。R93.2：0.8 秒擋不住連按，改成 1.2 秒，
# 結算出現時還按著的那根手指放開前也不算（見 tap_guard.gd）。
const TAP_GUARD_SECONDS := 1.2
# R93.2：面板角飾 48px＋4px 空隙；最下面一排從這裡開始。
const CORNER_CLEAR := 52.0
const TAP_GUARD := preload("res://scripts/ui/tap_guard.gd")
var tap_guard: Node
var panel: Panel
var title_label: Label
var summary_scroll: ScrollContainer
var body_scroll: ScrollContainer
var body_content: VBoxContainer
var summary_label: Label
var achievements_label: RichTextLabel
var gain_label: Label
var progress_label: Label
var page_label: Label
var restart_button: Button
var continue_button: Button
var main_menu_button: Button
var copy_seed_button: Button
var ad_promo_button: Button
var _doubled_loot_claimed: bool = false
var summary_tween: Tween
var displayed_summary: Dictionary={}
var controls: Dictionary={}
var tabs: Array[Button]=[]
var cards: Array[Label]=[]
# Portrait + measured bars behind each card; values come from the same rows.
var card_art: Array[Control]=[]
var card_data: Array[Dictionary]=[{},{}]
var portrait_cache: Dictionary={}
var tab:=0
var page:=0
var rows: Array=[]
var page_capacity:=2
# R23: set when a portrait result has too little room for two readable cards;
# the pages then hold one card each instead of two cut to "…".
var portrait_single_card:=false
const PORTRAIT_CARD_MIN_H:=56.0
var support_rows: Array=[]
# R52: set while the shown summary is an endless run's end (see show_summary).
var endless_end:=false
const ENDLESS_RIM:=Color("bba2ff")
# R53: the panel's own 2 px border sits under the frame ornament, whose 14 px
# edge band is opaque, so R52's purple (and the defeat red) never showed. The
# state rim is drawn over the ornament, under every word: a 3 px line on the
# outer edge and a 2 px line over the band's gold strips.
const DEFEAT_RIM:=Color("f8a3a1")
const RIM_OUTER_INSET:=1.0
const RIM_OUTER_WIDTH:=3.0
const RIM_INNER_INSET:=9.0
const RIM_INNER_WIDTH:=2.0
const ENDLESS_TITLE:=Color("e4daff")
var state_rim: Control
# R53: support-card legends sit one per row with air between them, brighter
# than the bars so the thin strokes of 減傷 still read on the dark card.
const LEGEND_FONT:=13
const LEGEND_GAP:=5.0
const LEGEND_COLORS:={"回復":Color("c4ffd0"),"減傷":Color("f5fbff"),"傷害":Color("ffd3a8"),"承傷":Color("ffc4cc")}
# R55: an empty 減傷 bar still reads. The track is a light slate, and the legend
# is outlined so the pale word does not antialias into the card.
const BAR_TRACK:=Color("8eb6cc")
const LEGEND_OUTLINE:=Color("061018")
# R53: a card's words keep this much air from its left edge (the grouped
# support card had none and touched its box).
const CARD_TEXT_PAD:=10.0
# R53: portrait gold lines start with this much line spacing (landscape 4).
const PORTRAIT_GOLD_SPACING:=8
# R93: the portrait ad row (2x echoes / revive) under the footer: a 44 px button plus 6 px air.
const AD_ROW_H:=50.0

func _unhandled_input(event: InputEvent) -> void:
	if visible and root != null and root.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		# Result popup: Esc returns to the main menu (same as the on-screen button).
		main_menu_requested.emit()
		get_viewport().set_input_as_handled()


func _ready() -> void:
	process_mode=PROCESS_MODE_ALWAYS
	layer=25 if victory else 30
	root=Control.new()
	root.add_theme_font_override("font",FONT)
	add_child(root)
	tap_guard=TAP_GUARD.new()
	tap_guard.watch=root
	add_child(tap_guard)
	var dim:=ColorRect.new()
	# R94.3B：面板外的暗幕從 0.90 加深到 0.96，底下戰場 HUD 的字幾乎看不到；第三次試玩平 043 面板上方還看得到快選小卡。
	dim.color=Color(0.01,0.02,0.04,0.96)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	panel=Panel.new()
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("101e30")
	style.border_color=Color("77cdda") if victory else Color("f8a3a1")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel",style)
	root.add_child(panel)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(panel,true,Color("6fc4cf") if victory else Color("f8a3a1"),22.0)
	state_rim=Control.new()
	state_rim.name="StateRim"
	state_rim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	state_rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	state_rim.draw.connect(_draw_state_rim)
	panel.add_child(state_rim)
	title_label=_label(23)
	summary_scroll=ScrollContainer.new()
	summary_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	summary_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	panel.add_child(summary_scroll)
	body_scroll=summary_scroll
	summary_label=Label.new()
	summary_label.add_theme_font_size_override("font_size",14)
	summary_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	summary_scroll.add_child(summary_label)
	gain_label=_label(14)
	# R36: a little more air between the gold lines.
	gain_label.add_theme_constant_override("line_spacing",4)
	gain_label.add_theme_color_override("font_color",Color("ffdc82"))
	# R93：R78 把這顆按鈕錨在 root 右上角；root 在網頁與手機上是整個畫面大小，按鈕就壓在
	# 結算面板的標題與角飾上（320 寬時還超出面板邊框）。改成面板最底下獨立一列，
	# 由 _apply_responsive_layout 讓出空間，跟頁尾三顆按鈕同寬、不重疊。
	ad_promo_button = Button.new()
	ad_promo_button.name = "AdPromoResultBtn"
	ad_promo_button.visible = false
	ad_promo_button.custom_minimum_size = Vector2(44, 44)
	ad_promo_button.add_theme_font_size_override("font_size", 14)
	var astyle := StyleBoxFlat.new()
	astyle.bg_color = Color(0.24, 0.16, 0.03, 0.96)
	astyle.border_color = Color("ffcf5c")
	astyle.set_border_width_all(2)
	astyle.set_corner_radius_all(8)
	ad_promo_button.add_theme_stylebox_override("normal", astyle)
	ad_promo_button.add_theme_color_override("font_color", Color("ffe89e"))
	ad_promo_button.pressed.connect(_on_ad_promo_pressed)
	panel.add_child(ad_promo_button)
	progress_label=_label(12)
	page_label=_label(12)
	for number in range(3):
		var button:=_button("tab_"+str(number),["輸出","支援","紀錄"][number])
		button.pressed.connect(func():tab=number;page=0;_refresh())
		tabs.append(button)
	for number in range(2):
		var card_label := _label(14)
		card_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cards.append(card_label)
	for number in range(2):
		var art:=Control.new()
		art.name="CardArt%d" % number
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		art.draw.connect(_draw_card_art.bind(number))
		panel.add_child(art)
		panel.move_child(art,cards[number].get_index())
		card_art.append(art)
	_button("previous","上一頁").pressed.connect(func():page=clampi(page-1,0,_page_count()-1);_refresh())
	_button("next","下一頁").pressed.connect(func():page=clampi(page+1,0,_page_count()-1);_refresh())
	copy_seed_button=_button("copy","下一關" if victory else "戰力整備")
	copy_seed_button.pressed.connect(func():
		var is_special := str(displayed_summary.get("special_mode", "")) != "" or GameManager.special_mode != ""
		var nxt_story := str(displayed_summary.get("next_story_chapter_id", ""))
		if victory and nxt_story != "":
			var story_cat := preload("res://scripts/services/story_campaign_catalog.gd")
			var story_ov := preload("res://scripts/ui/story_dialogue_overlay.gd")
			story_ov.present(get_tree(), story_cat.chapter_by_id(nxt_story), func(cid: String, buff: String):
				GameManager.start_story_chapter_run(cid, buff))
		elif victory and is_special:
			var mode := str(displayed_summary.get("special_mode", GameManager.special_mode))
			var sub: String = str({"dungeon": "dungeon", "bonus": "bonus", "boss_rush": "boss", "world_boss": "boss", "spire": "tower", "pvp": "pvp"}.get(mode, "dungeon"))
			call_deferred("_go_to_menu_route", "realm", "portal", sub)
		elif victory:
			GameManager.start_next_stage()
		elif endless_end:
			_on_world_map_pressed()
		else:
			call_deferred("_go_to_menu_route", "realm", "village", "totem"))
	main_menu_button=_button("menu","回主選單")
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	var primary:=_button("primary","繼續無盡" if victory else "再來一局")
	primary.pressed.connect(_on_primary_pressed)
	if victory:continue_button=primary
	else:restart_button=primary
	get_viewport().size_changed.connect(_apply_responsive_layout)
	PlayerSettings.settings_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	root.hide()

func _label(font_size: int) -> Label:
	var label:=Label.new()
	label.add_theme_font_size_override("font_size",font_size)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(label)
	return label

func _button(id: String,text: String) -> Button:
	var button:=Button.new()
	button.text=text
	button.custom_minimum_size=Vector2(44,44)
	button.add_theme_font_size_override("font_size",14)
	# R51: a disabled pager (only one page) is dimmed, not drawn like an active one.
	button.add_theme_color_override("font_disabled_color",Color("6f8494"))
	for state in ["normal","hover","focus","pressed","disabled"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("101c29") if state=="disabled" else Color("1a3144")
		style.border_color=Color("ffdc82") if state in ["focus","pressed"] else Color("3c5160") if state=="disabled" else Color("77cdda")
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		style.content_margin_left=6;style.content_margin_right=6
		style.content_margin_top=3;style.content_margin_bottom=3
		button.add_theme_stylebox_override(state,style)
	panel.add_child(button)
	controls[id]=button
	return button

func show_summary(summary: Dictionary) -> void:
	if is_inside_tree() and get_tree() != null and get_tree().root != null:
		var fg := get_tree().root.find_child("FirstRunGuide", true, false)
		if fg != null and fg.has_method("coach_active") and bool(fg.call("coach_active")) and fg.has_method("_finish_coach"):
			fg.call("_finish_coach")
	displayed_summary=summary.duplicate(true)
	rows=summary.get("contribution_rows",[]).duplicate(true)
	# Legacy callers may construct a summary themselves. The live ledger remains
	# the authoritative fallback; no values are manufactured by the view.
	if rows.is_empty():
		for id in GameManager.contribution:
			var row: Dictionary=GameManager.contribution[id].duplicate(true)
			row["id"]=id
			rows.append(row)
	# R27: the output tab reads top to bottom by damage dealt.
	rows.sort_custom(func(a, b): return float(a.get("damage", 0.0)) > float(b.get("damage", 0.0)))
	support_rows=SUPPORT_MODEL.build(rows)
	tab=0
	page=0
	portrait_single_card=false
	title_label.text=(str(summary.get("stage_name","封隙出擊"))+"・通關") if victory else "任務失敗"
	# R52: endless opens only after the stage is cleared, so its end is not a
	# failed mission: the title says 無盡結束, the frame drops the defeat red, and
	# the first footer button goes back to the world map (where the practice
	# advice for the next endless run is shown).
	endless_end=not victory and is_endless_summary(summary)
	if endless_end:title_label.text=endless_title(summary)
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color=Color("77cdda") if victory else ENDLESS_RIM if endless_end else Color("f8a3a1")
	# R53: the rim colour is drawn over the frame (see _draw_state_rim).
	if endless_end:title_label.add_theme_color_override("font_color",ENDLESS_TITLE)
	else:title_label.remove_theme_color_override("font_color")
	state_rim.queue_redraw()
	var is_special := str(summary.get("special_mode", "")) != "" or GameManager.special_mode != ""
	controls.primary.text=("再戰一場" if is_special else "繼續無盡") if victory else ("重試保存" if not GameManager.pending_starting_settlements.is_empty() else "再來一局")
	copy_seed_button.text=("下一章劇情" if str(summary.get("next_story_chapter_id",""))!="" else ("回冒險地圖" if is_special else ("下一關" if str(summary.get("next_stage_id",""))!="" else "冒險地圖"))) if victory else ("回世界地圖" if endless_end else "戰力整備")
	main_menu_button.text="回主選單"
	_refresh()
	_doubled_loot_claimed = false
	if ad_promo_button != null:
		if victory:
			var v2x_rem: int = MetaProgress.remaining_ad_quota("victory_2x") if MetaProgress.has_method("remaining_ad_quota") else MetaProgress.remaining_ad_rewards_today()
			ad_promo_button.visible = v2x_rem > 0
			ad_promo_button.disabled = false
			ad_promo_button.text = "看廣告領加倍獎勵"
		else:
			var rev_rem: int = MetaProgress.remaining_ad_quota("revive") if MetaProgress.has_method("remaining_ad_quota") else MetaProgress.remaining_ad_rewards_today()
			ad_promo_button.visible = (not endless_end) and (not GameManager.run_revive_used) and rev_rem > 0
			ad_promo_button.disabled = false
			ad_promo_button.text = "看廣告滿血復活"
	root.show()
	_apply_responsive_layout()
	tap_guard.arm(TAP_GUARD_SECONDS)


## 結算剛出現的這段時間，點擊與觸控在進到按鈕之前就吃掉（用真實時間，暫停中也照算）。
func is_tap_guard_active() -> bool:
	return tap_guard!=null and tap_guard.is_active()


## 頁尾按鈕的 x 與寬度：按比重分配，按鈕之間留 4 px。
func _footer_slots(left: float, width: float, weights: Array) -> Array[Vector2]:
	var total:=0.0
	for weight in weights:total+=float(weight)
	var room:=width+4.0
	var slots: Array[Vector2]=[]
	var x:=left
	for weight in weights:
		var slot:=room*float(weight)/total
		slots.append(Vector2(x,slot-4.0))
		x+=slot
	return slots


func _on_ad_promo_pressed() -> void:
	if ad_promo_button == null or ad_promo_button.disabled:
		return
	if victory:
		if _doubled_loot_claimed:
			return
		AD_REWARDS.request_rewarded_ad(get_tree(), "victory_2x_loot", func(_id: String):
			if _doubled_loot_claimed:
				return
			if MetaProgress.has_method("consume_ad_channel"):
				MetaProgress.consume_ad_channel("victory_2x")
			elif MetaProgress.has_method("consume_ad_quota"):
				MetaProgress.consume_ad_quota()
			_doubled_loot_claimed = true
			var bonus_shards := maxi(50, int(displayed_summary.get("echo_shards_earned", 50)))
			var bonus_gold := maxi(50, int(displayed_summary.get("gold_earned", 0)))
			MetaProgress.shards += bonus_shards
			MetaProgress.lifetime_shards += bonus_shards
			MetaProgress.summon_tickets += 1
			MetaProgress.save_progress()
			if GameManager != null:
				GameManager.wallet_gold = maxi(0, int(GameManager.wallet_gold) + bonus_gold)
				GameManager.gold = maxi(int(GameManager.gold), int(GameManager.wallet_gold))
				if GameManager.has_method("save_campaign_progress"):
					GameManager.save_campaign_progress()
			MetaProgress.progress_changed.emit()
			ad_promo_button.disabled = true
			ad_promo_button.text = "✓ 已領 殘響+%d 金幣+%d 券+1" % [bonus_shards, bonus_gold]
			displayed_summary["echo_progress"] = MetaProgress.get_progress_summary()
			_refresh())
	else:
		if GameManager.run_revive_used:
			return
		AD_REWARDS.request_rewarded_ad(get_tree(), "defeat_revive", func(_id: String):
			if GameManager.revive_leader_in_place():
				root.hide())

func _page_count() -> int:
	var count: int=_records().size() if tab==2 else support_rows.size() if tab==1 else rows.size()
	return maxi(1,ceili(float(count)/_per_page()))


func _per_page() -> int:
	var view:=MobileTuning.page_layout_size(get_viewport().get_visible_rect().size)
	if portrait_single_card and view.y>view.x:return 1
	if view.y>view.x and view.y<640:return 1
	if view.x<=900 and view.y<=430 and int(PlayerSettings.get("ui_scale_index"))>=2:return 1
	return 2

# R38: set by the landscape layout when the progress line moved to 紀錄.
var progress_in_records:=false
func _records(include_details: bool=true) -> Array[String]:
	var data:=displayed_summary
	var echo: Dictionary=data.get("echo_progress",MetaProgress.get_progress_summary())
	var goal: Dictionary=echo.get("next_goal",MetaProgress.get_next_progress_goal())
	var source_lines: Array[String]=[]
	var sources: Dictionary=data.get("echo_shard_sources",{})
	for source in ["金幣","擊殺","等級","菁英","Boss","出擊保底","驗證固定增量","其他已保存收益"]:
		var amount:=int(sources.get(source,0))
		if amount>0:source_lines.append("%s +%d" % [source,amount])
	var result: Array[String]=[
		"戰利與成長\n金幣 %d・等級 %d\n殘響 +%d・裝備 %d 件\n來源：%s" % [data.get("gold",0),data.get("level",1),data.get("echo_shards_earned",0),data.get("equipment_collected",0),"／".join(source_lines) if not source_lines.is_empty() else "本局沒有已保存收入"],
		"關卡紀錄\n擊殺 %d・菁英 %d\n守門者：%s" % [data.get("kills",0),data.get("elites_killed",0),"已擊破" if data.get("boss_killed",false) else "尚未擊破"]]
	# R51: an endless run's record card covers both parts; it says so.
	if not (data.get("endless_rotation", {}) as Dictionary).is_empty():
		result[1] = result[1].replace("關卡紀錄\n擊殺 %d" % int(data.get("kills",0)), "本局紀錄\n擊殺 %d（無盡段 %d）" % [int(data.get("kills",0)), clampi(int(data.get("endless_kills", data.get("kills",0))), 0, int(data.get("kills",0)))])
	var expedition: Dictionary = data.get("expedition_result", {})
	if expedition.get("status") == "save_failed":
		result.insert(0, "遠征任務尚未保存\n獎勵未入帳。回主選單的遠征任務重試保存。")
	elif int(expedition.get("reward", 0)) > 0:
		var mission_names: Array[String] = []
		for mission in MetaProgress.get_expedition_rows():
			if expedition.get("completed", []).has(mission.id): mission_names.append(str(mission.name))
		result.insert(0, "遠征任務完成\n%s\n殘響 +%d 已保存" % ["／".join(mission_names), int(expedition.reward)])
	if goal.get("kind","")=="lifetime":result.append("局外目標\n%s：永久殘響 %d/%d\n還差 %d" % [goal.get("name","下一解鎖"),goal.get("current",0),goal.get("target",0),goal.get("remaining",0)])
	elif goal.get("kind","")=="spendable":result.append("局外目標\n%s：可用殘響 %d/%d\n還差 %d" % [goal.get("name","下一強化"),goal.get("current",0),goal.get("target",0),goal.get("remaining",0)])
	else:result.append("局外目標\n"+str(goal.get("name","目前強化已完成")))
	for achievement in data.get("achievement_unlocks",[]):result.append("本局新解鎖\n"+str(achievement.get("name","")))
	# R38: the setup progress line when it had no room on the first page.
	if progress_in_records:result.insert(0,"整備進度\n"+progress_label.text)
	# R51: gold lines with no room on the first page, whole and in order.
	var details:=detail_cards() if include_details else ([] as Array[String])
	for index in range(details.size()-1,-1,-1):result.insert(0,details[index])
	# R36: the squad catch-up and every stage hazard tally, one card.
	var tally := PackedStringArray()
	var catch_line := catch_up_line(data.get("seal_state",{}))
	if catch_line != "":tally.append(catch_line)
	# R48: a forge run gets its own core card (first), so the tally skips the core line.
	var forge := forge_card(data.get("seal_state",{}))
	var hazards := vine_line(data.get("seal_state",{}), forge != "")
	if hazards != "":tally.append(hazards)
	if not tally.is_empty():result.insert(0,"戰況統計\n"+"\n".join(tally))
	if forge != "":result.insert(0,forge)
	var rotation: Dictionary = data.get("endless_rotation", {})
	for index in range(rotation.get("rules", []).size() - 1, -1, -1):
		var rule: Dictionary = rotation.rules[index]
		result.insert(0, "無盡第 %s 波\n%s\n%s" % [rule.waves, rule.name, GameManager.ENDLESS_ROTATION.tally_text(rule.rule, rule)])
	return result

func _hero_display_name(hero_id: String) -> String:
	var path := "res://resources/heroes/%s.tres" % hero_id
	if hero_id != "" and ResourceLoader.exists(path):
		return str(load(path).get("display_name"))
	return hero_id
func bond_condition_for(present_ids: Array) -> String:
	var tables: GDScript = load("res://scripts/heroes/squad_manager.gd")
	var present := {}
	for id in present_ids:
		present[str(id)] = true
	var best_missing: Array = []
	var best_name := ""
	for definition in tables.BOND_DEFINITIONS:
		var missing: Array = []
		for hero_id in definition.get("hero_ids", []):
			if not present.has(str(hero_id)):
				missing.append(str(hero_id))
		if missing.is_empty():
			return "羈絆「%s」已成立" % str(definition.get("name", ""))
		if best_missing.is_empty() or missing.size() < best_missing.size():
			best_missing = missing
			best_name = str(definition.get("name", ""))
	if best_missing.is_empty():
		return "尚未成立羈絆"
	var names := PackedStringArray()
	for hero_id in best_missing:
		names.append(_hero_display_name(hero_id))
	return "再招募 %s 可成立「%s」" % ["、".join(names), best_name]
# R12: the first bond the roster forms, or "" when none forms.
func formed_bond_id(present_ids: Array) -> String:
	var tables: GDScript = load("res://scripts/heroes/squad_manager.gd")
	var present := {}
	for id in present_ids:
		present[str(id)] = true
	for definition in tables.BOND_DEFINITIONS:
		var formed := true
		for hero_id in definition.get("hero_ids", []):
			if not present.has(str(hero_id)):
				formed = false
		if formed:
			return str(definition.get("id", ""))
	return ""
func _bond_name(bond_id: String) -> String:
	var tables: GDScript = load("res://scripts/heroes/squad_manager.gd")
	for definition in tables.BOND_DEFINITIONS:
		if str(definition.get("id", "")) == bond_id:
			return str(definition.get("name", ""))
	return ""
# R12: bonds other than 星盾和聲 apply their effect as soon as they form, so a
# zero healing/prevention total does not mean they did nothing this run.
func formed_bond_note(bond_id: String) -> String:
	var tables: GDScript = load("res://scripts/heroes/squad_manager.gd")
	var effect := str(tables.BOND_BASE_EFFECT.get(bond_id, ""))
	var resonance: Dictionary = tables.BOND_FORMATION_RESONANCE.get(bond_id, {})
	var formation := str({"wedge":"楔形","ring":"圓陣","scatter":"散兵"}.get(str(resonance.get("formation","")), ""))
	if bond_id == "bond_guard_echo":
		return "%s・隊員受傷時才計入" % effect
	# A fact, not an instruction: the run may already have used that formation.
	return "%s・成立起生效；%s時另加傷害 +8%%" % [effect, formation]
func _roster_ids() -> Array:
	var present: Array = []
	for row in rows:
		if str(row.get("id", "")) == "support_zero_group":
			present.append_array(row.get("member_ids", []))
		else:
			present.append(str(row.get("id", "")))
	return present
func bond_zero_reason_text() -> String:
	var condition := bond_condition_for(_roster_ids())
	# A bond that formed but never fired must not read as "not formed".
	if condition.ends_with("已成立"):
		var bond_id := formed_bond_id(_roster_ids())
		if bond_id != "" and bond_id != "bond_guard_echo":
			return "%s・%s" % [condition, formed_bond_note(bond_id)]
		return "%s・本局未觸發加成" % condition
	return "羈絆未成立：%s" % condition
# One summary line, as short as the 0/0 line it replaces, so portrait
# result cards keep their height; the support tab holds the full condition.
func summary_bond_line() -> String:
	var condition := bond_condition_for(_roster_ids())
	if condition.ends_with("已成立"):
		# R12: say what the formed bond did instead of a bare "0"; only 星盾和聲
		# waits for incoming damage before it can show a gain.
		var bond_id := formed_bond_id(_roster_ids())
		if bond_id != "" and bond_id != "bond_guard_echo":
			return "羈絆收益・%s已生效" % _bond_name(bond_id)
		return "羈絆收益・已成立待觸發"
	if condition.begins_with("再招募 "):
		return "羈絆收益 0・再招募%s可成立" % condition.trim_prefix("再招募 ").get_slice(" ", 0).get_slice("、", 0)
	return "羈絆收益 0・尚未成立"
static func name_line_fits(name: String, font: Font, font_size: int, width: float) -> bool:
	if font == null:
		return true
	return font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width
func _refresh() -> void:
	page_capacity=_per_page()
	var build: Dictionary=displayed_summary.get("starting_build",{})
	var team: String=str(build.get("team",GameManager.active_starting_team))
	var node: Dictionary=CATALOG.node(str(build.get("node",GameManager.active_starting_node)))
	var bond: Dictionary=displayed_summary.get("bond_benefits",GameManager.bond_benefits)
	var outcome: String=victory_outcome(displayed_summary,str(displayed_summary.get("boss_name",GameManager.STAGE_CATALOG.get_stage(GameManager.selected_stage_id).get("boss_name","守門者")))) if victory else defeat_cause(displayed_summary)
	var echo: Dictionary=displayed_summary.get("echo_progress",MetaProgress.get_progress_summary())
	var goal: Dictionary=echo.get("next_goal",MetaProgress.get_next_progress_goal())
	summary_label.text="%s｜%s\n%s・%s\n擊殺 %d・存活 %d/%d\n羈絆收益（全隊加成）回%d／減%d HP\n殘響 +%d・現有 %d\n下一步 %s・%s" % [CATALOG.TEAMS.get(team,CATALOG.TEAMS.legacy).name,node.get("name","沒帶開局加成"),outcome,GameManager.format_time(float(displayed_summary.get("elapsed_time",0))),displayed_summary.get("kills",0),displayed_summary.get("squad_alive",0),displayed_summary.get("squad_total",rows.size()),bond.get("healing",0),bond.get("prevented",0),displayed_summary.get("echo_shards_earned",0),echo.get("shards",MetaProgress.shards),goal.get("name","強化完成"),("還差 %d" % int(goal.get("remaining",0))) if int(goal.get("remaining",0))>0 else ("可在整備兌換" if goal.get("kind","")=="spendable" else "已達成")]
	if int(bond.get("healing",0)) == 0 and int(bond.get("prevented",0)) == 0:
		summary_label.text = summary_label.text.replace("羈絆收益（全隊加成）回0／減0 HP", summary_bond_line())
	var expedition: Dictionary = displayed_summary.get("expedition_result", {})
	if int(expedition.get("reward", 0)) > 0:
		summary_label.text += "\n遠征任務完成・額外殘響 +%d" % int(expedition.reward)
	elif expedition.get("status") == "save_failed":
		summary_label.text += "\n任務尚未保存・回遠征任務可重試"
	var badges := victory_badges(displayed_summary) if victory else ""
	if badges != "":
		var lines := summary_label.text.split("\n")
		lines.insert(2, badges)
		summary_label.text = "\n".join(lines)
	if victory:
		# R94 合併：過關方式已由 victory_outcome 寫在結果那一行；這裡只補封隙金幣，不重複寫過關方式。
		var bonus_gold := int(displayed_summary.get("seal_bonus_gold", 0))
		if not str(displayed_summary.get("legend", "")).is_empty():
			summary_label.text += "\n首領掉落　" + str(displayed_summary.legend)
		if bonus_gold > 0:
			summary_label.text += "\n封隙金幣 +%d" % bonus_gold
		var sr_info: Dictionary = displayed_summary.get("special_reward", {})
		if not sr_info.is_empty():
			var sr_parts: Array[String] = []
			if int(sr_info.get("gold", 0)) > 0: sr_parts.append("金幣+%d" % int(sr_info.gold))
			if int(sr_info.get("shards", 0)) > 0: sr_parts.append("殘響+%d" % int(sr_info.shards))
			if int(sr_info.get("tickets", 0)) > 0: sr_parts.append("券+%d" % int(sr_info.tickets))
			if int(sr_info.get("cores", 0)) > 0: sr_parts.append("核心+%d" % int(sr_info.cores))
			if int(sr_info.get("wheel_keys", 0)) > 0: sr_parts.append("鑰匙+%d" % int(sr_info.wheel_keys))
			if str(sr_info.get("drop_name", "")) != "": sr_parts.append("掉落「%s」" % str(sr_info.drop_name))
			if not sr_parts.is_empty():
				summary_label.text += "\n★ 副本獎勵：%s" % "・".join(sr_parts)
		if bool(displayed_summary.get("first_clear", false)):
			var fcr: Dictionary = displayed_summary.get("first_clear_reward", {})
			var fc_parts: Array[String] = []
			if int(fcr.get("gold", 0)) > 0: fc_parts.append("金幣+%d" % int(fcr.gold))
			if int(fcr.get("shards", 0)) > 0: fc_parts.append("殘響+%d" % int(fcr.shards))
			if int(fcr.get("tickets", 0)) > 0: fc_parts.append("券+%d" % int(fcr.tickets))
			if int(fcr.get("cores", 0)) > 0: fc_parts.append("核心+%d" % int(fcr.cores))
			if not fc_parts.is_empty():
				summary_label.text += "\n★ 首通賞：%s" % "・".join(fc_parts)
			var unlock_parts: Array[String] = []
			var nxt_st := str(displayed_summary.get("next_stage_name", ""))
			var feat_lbl := str(displayed_summary.get("unlocked_feature_label", ""))
			if nxt_st != "": unlock_parts.append("新關卡「%s」" % nxt_st)
			if feat_lbl != "": unlock_parts.append(feat_lbl)
			if not unlock_parts.is_empty():
				summary_label.text += "\n★ 解鎖：%s" % "＋".join(unlock_parts)
	var rotation: Dictionary = displayed_summary.get("endless_rotation", {})
	if not rotation.is_empty():
		# R51: the endless result names the wave reached and splits the kills.
		var summary_lines := summary_label.text.split("\n")
		for index in range(summary_lines.size()):
			if summary_lines[index].begins_with("擊殺 "):
				summary_lines[index] = endless_reach_lines(displayed_summary, int(displayed_summary.get("squad_alive", 0)), int(displayed_summary.get("squad_total", rows.size())))
				break
		summary_label.text = "\n".join(summary_lines)
		summary_label.text += "\n" + GameManager.ENDLESS_ROTATION.summary_lines(rotation)
	elif not victory:
		var advice:=_defeat_advice(displayed_summary.get("seal_state",{}))
		if advice!="":summary_label.text+="\n"+advice
		if MetaProgress != null and (int(MetaProgress.summon_tickets) > 0 or (MetaProgress.has_method("remaining_ad_quota") and MetaProgress.remaining_ad_quota("gacha_limited") > 0)):
			summary_label.text += "\n建議：可前往抽卡召喚提升戰力再戰"
		else:
			summary_label.text += "\n建議：可用金幣強化隊伍再挑戰"
	gain_label.text=_measured_gain(node,build.get("benefits",{}))
	var read_line := formation_read_line(displayed_summary.get("seal_state",{})) if rotation.is_empty() else campaign_segment_line(displayed_summary.get("seal_state",{}))
	if read_line != "":gain_label.text += "\n" + read_line
	var share_line := damage_share_line(rows)
	if share_line != "":gain_label.text += "\n" + share_line
	gain_base_text=gain_label.text
	gain_lines=gain_base_text.split("\n",false)
	key_parts=key_contribution_parts(rows)
	var key_line := key_contribution_line(rows)
	if key_line != "":gain_label.text += "\n" + key_line
	# R36: catch-up and hazard tallies are listed under 紀錄 (see _records).
	progress_label.text=MetaProgress.starting_choice_progress_text()
	if not GameManager.pending_starting_settlements.is_empty():progress_label.text="進度未保存・整備可重試"
	page=clampi(page,0,_page_count()-1)
	page_label.text="%d / %d 頁" % [page+1,_page_count()]
	var records:=_records()
	for number in range(2):
		var i:=page*page_capacity+number
		cards[number].text=""
		card_data[number]={}
		cards[number].visible=number<page_capacity
		if number>=page_capacity:continue
		if tab==2:
			if i<records.size():cards[number].text=records[i]
		else:
			var displayed_rows: Array=support_rows if tab==1 else rows
			if i>=displayed_rows.size():continue
			var row: Dictionary=displayed_rows[i]
			card_data[number]=_card_visual(row,displayed_rows)
			cards[number].text=card_text(row,tab)

	for number in range(3):TAB_STYLE.apply(tabs[number],tab==number)
	# R51: with a single page there is nowhere to turn to.
	# R52: nor before the first page or after the last one; the pager no longer
	# wraps, so a dimmed 上一頁 on page 1 says this is the start.
	controls.previous.disabled=_page_count()<=1 or page<=0
	controls.next.disabled=_page_count()<=1 or page>=_page_count()-1
	_apply_responsive_layout()

# R52: one hero card's words for the output (0) or support (1) tab, shared by
# the page and by the room a portrait page keeps for its tallest card.
func card_text(row: Dictionary,for_tab: int) -> String:
	var text:=str(row.get("name",row.get("id","隊員")))+"\n"
	if for_tab==0:text+="傷害 %d HP・擊殺 %d\n承傷 %d HP" % [row.get("damage",0),row.get("kills",0),row.get("taken",0)]
	# One header line keeps the full zero-support roster inside its card.
	elif str(row.get("id",""))=="support_zero_group":
		# R12: this card lists members with no support total; it must not
		# also claim a bond effect, so a formed bond adds nothing here.
		# A formed bond is already stated in the summary column, so the card
		# keeps only a head count and the names, at a readable size.
		# R12: this page counts healing and damage prevention only; say so, so
		# members of a damage bond are not read as "bond not triggered".
		var member_names: Array = row.get("member_names",[])
		var formed := formed_bond_id(_roster_ids())
		var note := ("・%s計入輸出" % _bond_name(formed)) if formed != "" and formed != "bond_guard_echo" else ""
		var heading := "無回復／減傷 %d 人%s" % [member_names.size(), note]
		# The bond condition is already in the summary column; the card keeps
		# to three lines so it never shrinks or trims a name.
		var lines := PackedStringArray()
		for start in range(0, member_names.size(), 5):
			lines.append("、".join(member_names.slice(start, start + 5)))
		text=heading+"\n"+"\n".join(lines)
	# R14: two lines, so narrow portrait cards never trim the numbers.
	else:text+="回復 %d・減傷 %d HP（含羈絆）" % [row.get("healing",0),row.get("prevented",0)]
	return text

func _portrait_size(card_h: float) -> float:
	return clampf(card_h-14.0,30.0,64.0)

func _portrait(hero_id: String) -> Texture2D:
	if portrait_cache.has(hero_id):return portrait_cache[hero_id]
	var path:="res://resources/heroes/%s.tres" % hero_id
	var texture: Texture2D=null
	if hero_id!="" and ResourceLoader.exists(path):
		var hero: Resource=load(path)
		var frames:=ANIMATION.get_sprite_frames(str(hero.get("sprite_path")))
		texture=frames.get_frame_texture(&"idle",0) if frames!=null else null
	portrait_cache[hero_id]=texture
	return texture

static func bar_fraction(value: float, top: float) -> float:
	return clampf(value / maxf(1.0, top), 0.0, 1.0)

func _card_visual(row: Dictionary,displayed_rows: Array) -> Dictionary:
	var ids: Array=row.get("member_ids",[]) if str(row.get("id",""))=="support_zero_group" else [str(row.get("id",""))]
	var bars: Array=[]
	if tab==0:
		var top_damage:=1.0
		var top_taken:=1.0
		for other in displayed_rows:
			top_damage=maxf(top_damage,float(other.get("damage",0)))
			top_taken=maxf(top_taken,float(other.get("taken",0)))
		# One shared scale: damage and damage taken stay comparable even on a
		# single-row page, where per-stat scales made every bar full length.
		var top_output:=maxf(top_damage,top_taken)
		bars=[[bar_fraction(float(row.get("damage",0)),top_output),Color("ffb36b"),"傷害"],[bar_fraction(float(row.get("taken",0)),top_output),Color("ff7a8a"),"承傷"]]
	elif str(row.get("id",""))!="support_zero_group":
		var top:=1.0
		for other in displayed_rows:top=maxf(top,float(other.get("healing",0))+float(other.get("prevented",0)))
		bars=[[bar_fraction(float(row.get("healing",0)),top),Color("8ff0a4"),"回復"],[bar_fraction(float(row.get("prevented",0)),top),Color("d7f6ff"),"減傷"]]
	return {"ids":ids,"bars":bars,"group":str(row.get("id",""))=="support_zero_group"}

func _draw_card_art(number: int) -> void:
	var art:=card_art[number]
	var data: Dictionary=card_data[number]
	if data.is_empty():return
	var box:=Rect2(Vector2.ZERO,art.size)
	art.draw_rect(box,Color("0d1a2a"),true)
	art.draw_rect(box,Color("2f5568"),false,1.0)
	var size:=_portrait_size(box.size.y)
	var ids: Array=data.get("ids",[])
	if bool(data.get("group",false)):
		# The grouped roster is already listed by name; keep the card text-only.
		return
	if ids.size()==1:
		var frame:=Rect2(6,(box.size.y-size)*0.5,size,size)
		art.draw_rect(frame,Color("14283b"),true)
		art.draw_rect(frame,Color("77cdda"),false,1.0)
		var texture:=_portrait(str(ids[0]))
		if texture!=null:art.draw_texture_rect(texture,frame.grow(-2),false)
	else:
		var small:=minf(size*0.55,(box.size.x*0.3)/maxf(1,ids.size()))
		for i in range(ids.size()):
			var texture:=_portrait(str(ids[i]))
			var frame:=Rect2(6+i*(small+3),(box.size.y-small)*0.5,small,small)
			art.draw_rect(frame,Color("14283b"),true)
			if texture!=null:art.draw_texture_rect(texture,frame.grow(-1),false,Color(1,1,1,0.55))
	var bars: Array=data.get("bars",[]) if bool(data.get("show_bars",false)) else []
	# Short legend before each bar; the scale is the top value on this screen.
	# R53: one legend per row (LEGEND_GAP apart, they touched at 13 px rows),
	# centred on its bar, in a light tint of the bar colour.
	var legend_w:=FONT.get_string_size("減傷",HORIZONTAL_ALIGNMENT_LEFT,-1,LEGEND_FONT).x
	var bar_x:=size+12.0+legend_w+10.0
	var bar_w:=box.size.x-bar_x-10
	var row:=legend_row_height()
	var ascent:=FONT.get_ascent(LEGEND_FONT)
	var glyph_h:=FONT.get_height(LEGEND_FONT)
	for i in range(bars.size()):
		var top:=box.size.y-4-(bars.size()-i)*row
		var word:=str(bars[i][2])
		var legend_color: Color=LEGEND_COLORS.get(word,Color(bars[i][1],1.0))
		art.draw_string_outline(FONT,Vector2(size+12,top+ascent),word,HORIZONTAL_ALIGNMENT_LEFT,legend_w+2,LEGEND_FONT,3,LEGEND_OUTLINE)
		art.draw_string(FONT,Vector2(size+12,top+ascent),word,HORIZONTAL_ALIGNMENT_LEFT,legend_w+2,LEGEND_FONT,legend_color)
		var y:=top+glyph_h*0.5-2.5
		art.draw_rect(Rect2(bar_x,y,bar_w,5),BAR_TRACK,true)
		art.draw_rect(Rect2(bar_x-0.5,y-0.5,bar_w+1.0,6),Color("c5dcea"),false,1.0)
		art.draw_rect(Rect2(bar_x,y,maxf(0,bar_w*clampf(float(bars[i][0]),0,1)),5),bars[i][1],true)

# R53: one legend row: the legend's line height plus LEGEND_GAP.
static func legend_row_height() -> float:
	return ceilf(FONT.get_height(LEGEND_FONT))+LEGEND_GAP

# One concrete next-run hint from the real seal state; nothing is invented.
# R19: the first line of a defeat says what ended the run and where.
static func defeat_cause(summary: Dictionary) -> String:
	# R53: an endless run that ends is not a failed mission (the title says
	# 無盡結束), so its first line says why it ended, not why it failed.
	var head := "結束原因：" if is_endless_summary(summary) else "失敗原因："
	var cause := head + ("隊長倒下" if bool(summary.get("captain_dead", false)) else "先鋒的殘響耗盡")
	var seal: Dictionary = summary.get("seal_state", {})
	if bool(summary.get("boss_active", false)):
		return cause + "・首領戰"
	# R51: an endless defeat is not at a seal; the wave reached has its own line.
	if not (summary.get("endless_rotation", {}) as Dictionary).is_empty():
		return cause
	if not seal.is_empty():
		return cause + ("・三道已封" if bool(seal.get("completed", false)) else "・第 %d 道" % mini(int(seal.get("step", 0)) + 1, 3))
	return cause

func _defeat_advice(seal: Dictionary) -> String:
	if seal.is_empty():return ""
	var names:={"wedge":"楔形","ring":"圓陣","scatter":"散兵"}
	var step:=int(seal.get("step",0))
	if bool(seal.get("completed",false)):return "下次：三道已封，趁封隙後的反擊增傷集火守門者"
	var need:=str(names.get(str(seal.get("required","")),""))
	var held:=str(names.get(str(seal.get("formation","")),""))
	# R23: only call the formation wrong when the one held at defeat really was;
	# a run that held an accepted formation reads "陣形對了" instead of "需散兵，當時散兵".
	var accepted: Array = seal.get("accepted", [seal.get("required","")])
	var held_ok := accepted.has(str(seal.get("formation","")))
	# R94.3B：白話（原本「錯陣反噬 N 次」）。
	if int(seal.get("wrong",0))>0 and not held_ok:return "下次：倒在第 %d 道時需%s、當時%s，陣形不對扣血 %d 次；先看危險區上的陣形圖示" % [mini(step+1,3),need,held,int(seal.get("wrong",0))]
	if int(seal.get("wrong",0))>0:return "下次：倒在第 %d 道時%s陣形對了，但之前陣形不對扣血 %d 次；攻擊空檔帶兩名隊友站進封隙" % [mini(step+1,3),held,int(seal.get("wrong",0))]
	return "下次：倒在第 %d 道・封隙 %d/3，攻擊空檔帶兩名隊友站進封隙" % [mini(step+1,3),step]

# R13: how well the squad read the attack waves this run, from real timers:
# share of attack-wave time spent in an accepted formation, and backlashes.
static func formation_read_line(seal: Dictionary) -> String:
	var total := float(seal.get("pressure_seconds", 0.0))
	# R14: a run that met under ten seconds of attack waves has no read to report.
	if total < 10.0:
		return ""
	var share := roundi(100.0 * clampf(float(seal.get("matched_seconds", 0.0)) / total, 0.0, 1.0))
	# R94.3B：白話，原本「攻勢中對陣 N%・錯陣反噬 N 次」，第三次試玩 P2-9 看不懂。
	var line := "來襲時陣形對 %d%%・陣形不對扣血 %d 次" % [share, int(seal.get("wrong", 0))]
	# R15: which answer each seal used, fast (primary) or slow (secondary).
	var fast := int(seal.get("fast_seals", 0))
	var slow := int(seal.get("slow_seals", 0))
	if fast + slow > 0:
		# R94.3B：白話，原本「快封 N・慢封 N」；和戰鬥中「最快的陣形／較慢的陣形」同一套說法。
		line += "\n封隙：最快陣形 %d 道・較慢 %d 道" % [fast, slow]
		# R20: how long the members fought with the formation synergy bonus.
		# R94.3B：白話，原本「隊員協同 N 秒」；和戰鬥中「陣形正確・隊員增傷」同一個說法。
		line += "・隊員增傷 %d 秒" % roundi(float(seal.get("matched_seconds", 0.0)))
		# R21: and how much damage the synergy actually added.
		if float(seal.get("synergy_damage", 0.0)) >= 1.0:
			line += "，多打 %d 傷害" % roundi(float(seal.get("synergy_damage", 0.0)))
	return line

# R51: the endless result's reach and kill lines. Kills split into the
# campaign part (before 繼續無盡) and the endless part; the endless part is the
# number the world map keeps as the best endless run ("擊殺（無盡段）").
static func endless_reach_lines(summary: Dictionary, alive: int, squad_total: int) -> String:
	var rotation: Dictionary = summary.get("endless_rotation", {})
	var wave := int(summary.get("endless_wave", rotation.get("final_wave", 0)))
	var total := int(summary.get("kills", 0))
	var endless_kills := clampi(int(summary.get("endless_kills", total)), 0, total)
	var campaign_kills := total - endless_kills
	var kill_line := ("擊殺 %d：關卡段 %d・無盡段 %d" % [total, campaign_kills, endless_kills]) if campaign_kills > 0 else ("擊殺 %d（無盡段）" % endless_kills)
	return "到達第 %d 波・存活 %d/%d\n%s" % [wave, alive, squad_total, kill_line]

# R51: in an endless result the seal waves belong to the campaign part before
# 繼續無盡. The line says 關卡段 and counts waves the way the endless rules are
# counted (處理成功 X/Y 次), so it never reads as contradicting the endless
# line; the fast/slow seal detail stays on the campaign victory result.
static func campaign_segment_line(seal: Dictionary) -> String:
	if seal.has("waves"):
		var waves := int(seal.get("waves", 0))
		if waves <= 0:
			return ""
		return "關卡段：封隙攻勢處理成功 %d/%d 次・陣形不對 %d 次" % [clampi(int(seal.get("waves_ok", 0)), 0, waves), waves, int(seal.get("wrong", 0))]
	# A summary without wave counts keeps the time share, labelled.
	var line := formation_read_line(seal)
	return ("關卡段：" + line.get_slice("\n", 0)) if line != "" else ""

# R23: how the run's damage split between the captain and the members, so the
# squad's share reads at a glance instead of only from page after page of cards.
static func damage_share_line(contribution_rows: Array) -> String:
	var total := 0.0
	var captain := 0.0
	var members := 0.0
	var member_count := 0
	for row in contribution_rows:
		var damage := float(row.get("damage", 0.0))
		total += damage
		if str(row.get("role", "")) == "captain":
			captain += damage
		elif str(row.get("role", "")) == "member":
			members += damage
			# R24: count every member who fought, so the head count matches the
			# squad line (存活 7/8 → 隊員 7 人), not only those who landed a hit.
			member_count += 1
	if total < 1.0 or member_count == 0:
		return ""
	return "輸出：隊長 %d%%・隊員合計 %d%%（%d 人）" % [roundi(100.0 * captain / total), roundi(100.0 * members / total), member_count]

# R33: members by name for what is not damage: longest on the seal, most hits
# taken for the squad, most healing and prevention. Each member is named once.
static func key_contribution_line(contribution_rows: Array) -> String:
	var parts := key_contribution_parts(contribution_rows)
	if parts.is_empty():
		return ""
	return "關鍵貢獻：" + "・".join(parts)

# R39: each part ("潮汐魔導 封隙 29 秒") stays whole; the page wraps between
# parts by measured width (see _rewrap_key_line), so a row never starts with
# a lone 「秒」.
static func key_contribution_parts(contribution_rows: Array) -> PackedStringArray:
	var used := {}
	var parts := PackedStringArray()
	# R34: support first (healers are rare), then seal time, then hits taken; each
	# needs a real amount, so a token 8 HP never stands as a key contribution.
	for spec in [["support", "回復減傷 %d", 30.0], ["seal", "封隙 %d 秒", 3.0], ["taken", "承傷 %d", 30.0]]:
		var best: Dictionary = {}
		var best_value := 0.0
		for row in contribution_rows:
			if str(row.get("role", "")) != "member" or used.has(str(row.get("name", ""))):
				continue
			var value: float = float(row.get("healing", 0.0)) + float(row.get("prevented", 0.0)) if spec[0] == "support" else float(row.get(spec[0], 0.0))
			if value > best_value:
				best_value = value
				best = row
		if best.is_empty() or best_value < float(spec[2]):
			continue
		used[str(best.get("name", ""))] = true
		parts.append("%s %s" % [str(best.get("name", "")), str(spec[1]) % int(best_value)])
	return parts

# R94：過關方式寫進結果那一行，不多佔一行：打倒最終頭目，或三道封隙提早叫出最終頭目再打倒（R94.3）。
static func victory_outcome(summary: Dictionary, boss_name: String) -> String:
	match str(summary.get("clear_route", "")):
		"final_boss":
			return "擊破最終頭目・" + boss_name
		"seals":
			return "封隙提早叫出・擊破最終頭目・" + boss_name
	return "擊破" + boss_name

# R32: the run's tactical achievements as one line under the outcome, so a
# clean victory reads as a feat before the numbers.
static func victory_badges(summary: Dictionary) -> String:
	var seal: Dictionary = summary.get("seal_state", {})
	var out := PackedStringArray()
	# R94.3B：白話（原本「零錯陣」「三道全快封」）。
	if not seal.is_empty() and int(seal.get("wrong", 0)) == 0:
		out.append("陣形全對")
	if int(seal.get("fast_seals", 0)) >= 3 and int(seal.get("slow_seals", 0)) == 0:
		out.append("三道都用最快陣形")
	if int(summary.get("squad_total", 0)) > 0 and int(summary.get("squad_alive", 0)) >= int(summary.get("squad_total", 0)):
		out.append("全員生還")
	# R34: a hazard is a feat only when the squad beat it at least once.
	if int(seal.get("ember_clean", 0)) > 0:
		out.append("躲過熔火環 %d/%d" % [int(seal.get("ember_clean", 0)), int(seal.get("ember_rings", 0))])
	if int(seal.get("storm_grounded", 0)) > 0:
		out.append("雷柱分流 %d/%d" % [int(seal.get("storm_grounded", 0)), int(seal.get("storm_pylons", 0))])
	if int(seal.get("frost_clean", 0)) > 0:
		out.append("全員穿過霜牆 %d/%d" % [int(seal.get("frost_clean", 0)), int(seal.get("frost_walls", 0))])
	if int(seal.get("veil_blocked", 0)) > 0:
		out.append("隊長護住影槍 %d/%d" % [int(seal.get("veil_blocked", 0)), int(seal.get("veil_lances", 0))])
	if int(seal.get("sand_solved", 0)) > 0:
		out.append("解開王陵雙印 %d/%d" % [int(seal.get("sand_solved", 0)), int(seal.get("sand_glyphs", 0))])
	if int(seal.get("tide_matched", 0)) > 0:
		out.append("潮紋換陣 %d/%d" % [int(seal.get("tide_matched", 0)), int(seal.get("tide_sigils", 0))])
	if int(seal.get("bloom_cut", 0)) > 0:
		out.append("斬開月華 %d/%d" % [int(seal.get("bloom_cut", 0)), int(seal.get("moon_blooms", 0))])
	# R47: the forge's gear cores set in a socket.
	if int(seal.get("forge_set", 0)) > 0:
		out.append("校準時輪 %d/%d" % [int(seal.get("forge_set", 0)), int(seal.get("forge_cores", 0))])
	if out.is_empty():
		return ""
	return "戰績：" + "・".join(out)

# R30: how the squad handled the garden vine snares (fewer hits = spread well).
# R48: skip_forge leaves out the gear cores when the forge card already lists them.
static func vine_line(seal: Dictionary, skip_forge: bool = false) -> String:
	var parts := PackedStringArray()
	if int(seal.get("vine_snares", 0)) > 0:
		parts.append("荊藤纏地 %d 次・隊員被纏 %d 下" % [int(seal.get("vine_snares", 0)), int(seal.get("vine_hits", 0))])
	# R31: the forge's ember ring, the same way.
	if int(seal.get("ember_rings", 0)) > 0:
		parts.append("熔火環爆 %d 次・全員躲過 %d 次・被燒 %d 人次" % [int(seal.get("ember_rings", 0)), int(seal.get("ember_clean", 0)), int(seal.get("ember_hits", 0))])
	# R33: the storm's pylons, the same way.
	if int(seal.get("storm_pylons", 0)) > 0:
		parts.append("雷柱分流 %d 次・成功分流 %d 次・被電 %d 人次" % [int(seal.get("storm_pylons", 0)), int(seal.get("storm_grounded", 0)), int(seal.get("storm_hits", 0))])
	# R35: the frost wall, the same way.
	if int(seal.get("frost_walls", 0)) > 0:
		parts.append("霜牆穿縫 %d 次・全員穿過 %d 次・被凍 %d 人次" % [int(seal.get("frost_walls", 0)), int(seal.get("frost_clean", 0)), int(seal.get("frost_hits", 0))])
	# R37: the veil's shadow lances, the same way.
	if int(seal.get("veil_lances", 0)) > 0:
		parts.append("影槍鎖定 %d 次・隊長護住 %d 次・隊員被刺 %d 次" % [int(seal.get("veil_lances", 0)), int(seal.get("veil_blocked", 0)), int(seal.get("veil_hits", 0))])
	# R38: the tomb glyphs, the same way.
	if int(seal.get("sand_glyphs", 0)) > 0:
		parts.append("王陵雙印 %d 次・解開 %d 次・砂暴打中 %d 人次" % [int(seal.get("sand_glyphs", 0)), int(seal.get("sand_solved", 0)), int(seal.get("sand_hits", 0))])
	# R39: the tide sigils, the same way.
	if int(seal.get("tide_sigils", 0)) > 0:
		parts.append("潮紋換陣 %d 次・換對 %d 次・潮浪打中 %d 人次" % [int(seal.get("tide_sigils", 0)), int(seal.get("tide_matched", 0)), int(seal.get("tide_hits", 0))])
	# R40: the moon blooms, the same way.
	if int(seal.get("moon_blooms", 0)) > 0:
		parts.append("月華花蕾 %d 次・斬開 %d 次・長出靈花 %d 隻" % [int(seal.get("moon_blooms", 0)), int(seal.get("bloom_cut", 0)), int(seal.get("bloom_sprouts", 0))])
	# R47: the forge's gear cores, the same way.
	if int(seal.get("forge_cores", 0)) > 0 and not skip_forge:
		parts.append("時輪齒核 %d 次・送進基座 %d 次（遠座 %d）・過載打中 %d 人次" % [int(seal.get("forge_cores", 0)), int(seal.get("forge_set", 0)), int(seal.get("forge_far", 0)), int(seal.get("forge_hits", 0))])
	return "\n".join(parts)

# R48: the forge's gear cores on one card under 紀錄: cores dropped and knocked
# loose, sets per socket, overload hits and delayed reaper volleys, then one
# thing to do next time. Older summaries without the R48 keys read 0 there.
static func forge_card(seal: Dictionary) -> String:
	var cores := int(seal.get("forge_cores", 0))
	if cores <= 0:
		return ""
	var far := int(seal.get("forge_far", 0))
	var near := int(seal.get("forge_near", maxi(0, int(seal.get("forge_set", 0)) - far)))
	var drops := int(seal.get("forge_drops", 0))
	var head := "時輪齒核 %d 枚" % cores + ("・搬運脫手 %d 次" % drops if drops > 0 else "")
	return "%s\n送進近座 %d 次・遠座 %d 次\n過載打中 %d 人次・彈幕延後 %d 次\n%s" % [head, near, far, int(seal.get("forge_hits", 0)), int(seal.get("forge_boss_delays", 0)), forge_tip(seal)]

# R48: one concrete change for the next forge run, from the counts only.
static func forge_tip(seal: Dictionary) -> String:
	var set_count := int(seal.get("forge_set", 0))
	var far := int(seal.get("forge_far", 0))
	var drops := int(seal.get("forge_drops", 0))
	if int(seal.get("forge_overloads", 0)) > 0:
		if drops > 0:
			return "下次：搬運時繞開敵群，被打中齒核會脫手"
		return "下次：齒核一掉下就走過去撿，%d 秒內送進基座" % int(load("res://scripts/vfx/forge_core.gd").LIMIT_SECONDS)
	if far < set_count:
		return "下次：多送遠座，緩速更久還有易傷"
	if drops > 0:
		return "下次：搬運時繞開敵群，被打中齒核會脫手"
	if int(seal.get("forge_boss_delays", 0)) == 0:
		return "下次：首領進到遠座範圍再送，彈幕會延後"
	return "下次：照樣送遠座，首領在範圍內時再送"

# R27: what the squad catch-up did this run (peak multiplier and added damage).
static func catch_up_line(seal: Dictionary) -> String:
	var peak := float(seal.get("catch_up_peak", 1.0))
	var added := float(seal.get("catch_up_damage", 0.0))
	if peak < 1.05 or added < 1.0:
		return ""
	return "隊員傷害加成最高 ×%.1f・多打 %d HP" % [peak, roundi(added)]

func _measured_gain(node: Dictionary,measured: Dictionary) -> String:
	# R94.3B：白話（原本「未裝起始節點・本局無節點增益」等；起始節點在整備頁改叫「開局加成」）。
	if node.is_empty():return "這局沒帶開局加成（在出擊整備選）"
	if bool(node.get("campaign_only",false)) and str(displayed_summary.get("starting_mode",GameManager.run_mode))=="endless":return "只在封隙關卡有效，無盡不再觸發（代價也停用）"
	var key: String={"crew_singer":"hymn_casts","bond_harmony":"healing","bond_rail":"moving_hits","bond_relay":"relay_blasts","spec_shield":"shield_damage","spec_escort":"alternative_hold","spec_step":"step_seconds","spec_prepare":"counter_hits"}.get(node.id,"")
	if key!="":
		var amount: float=float(measured.get(key,0))
		if amount<=0:return "%s：這局未觸發" % node.name
		return {"crew_singer":"療唱施放 %d 次","bond_harmony":"護圈額外回復 %d HP","bond_rail":"機動命中 %d 次","bond_relay":"延後範圍爆炸 %d 次","spec_shield":"實際破盾增傷 %d HP","spec_escort":"圓陣實際封正面封隙 %.1f 秒","spec_step":"借步實際移動 %.1f 秒","spec_prepare":"延長反擊命中 %d 次"}[node.id] % amount
	if node.id=="spec_collect":return "散兵拾取 +35%%（選散兵時生效）\n散兵實際封包抄封隙 %.1f 秒" % float(measured.get("alternative_hold",0))
	if node.id=="bond_construct":return "裂傀壽命 +40% 已生效・編隊上限 8 人"
	if node.id=="bond_reserve":return "候補提前 1 級可招募・同系不重複"
	if node.id in ["crew_guard","crew_scout","crew_gunner","crew_shepherd"]:
		var ids: Array=node.get("roster",[])
		var damage:=0.0
		var healing:=0.0
		var prevented:=0.0
		for row in rows:
			if str(row.get("id","")) in ids and str(row.get("id",""))!="rift_captain":
				damage+=float(row.get("damage",0));healing+=float(row.get("healing",0));prevented+=float(row.get("prevented",0))
		return "加成指定的先發隊員：傷害 %d HP\n回復 %d HP／減傷 %d HP（含羈絆）" % [damage,healing,prevented]
	return "開局加成已帶上・隊員表現看「輸出」「支援」分頁"

func _apply_responsive_layout() -> void:
	if not is_instance_valid(panel):return
	if root.visible and page_capacity!=_per_page():
		_refresh()
		return
	var view:=MobileTuning.apply_web_canvas_scale(self,get_viewport().get_visible_rect().size,root)
	# R94.3B：平板整頁放大，字原本只有 12～14px；頁面照放大前的尺寸排。
	view=MobileTuning.apply_page_zoom(root,view)
	var moved_before:=[gain_moved,key_moved,progress_in_records,detail_card_room]
	# R51: a tall phone gives the page up to 760 px (it was 620 with ~110 px of
	# empty dim above and below), so the gold lines keep 11 px and stay on it.
	# R93.2：面板放在系統安全區內（瀏海、動態島、手勢條）。
	var insets:=MobileTuning.safe_insets(view)
	var safe_origin:=Vector2(float(insets.left),float(insets.top))
	var safe_size:=view-Vector2(float(insets.left)+float(insets.right),float(insets.top)+float(insets.bottom))
	var size:=Vector2(minf(920,safe_size.x-16),minf(760.0 if view.y>view.x else 620.0,safe_size.y-16))
	panel.position=safe_origin+(safe_size-size)*0.5
	panel.size=size
	var portrait:=view.y>view.x
	# R52: portrait content (text, tabs, cards, pager, footer) starts
	# PORTRAIT_INSET from the panel edge, clear of the frame band.
	var inset:=PORTRAIT_INSET if portrait else 12.0
	column_gold_floor=CARD_MIN_FONT if portrait else 0
	var w:=size.x-inset*2
	var scale:=PlayerSettings.get_ui_scale_multiplier()
	# R93：廣告鈕（2 倍殘響／原地復活）。直向放在固定操作列上方（頁尾、翻頁、卡片往上讓出 AD_ROW_H）；
	# 橫向左欄與卡片都已經很擠，放在返回與次要操作之間，其他區塊不動。
	var ad_shown:=ad_promo_button!=null and ad_promo_button.visible
	var ad_row:=AD_ROW_H if ad_shown and portrait else 0.0
	title_label.add_theme_font_size_override("font_size",roundi(23*scale))
	summary_label.add_theme_font_size_override("font_size",roundi((12 if portrait and view.x<=360 else 14)*scale))
	for label in [gain_label]:label.add_theme_font_size_override("font_size",roundi(14*scale))
	for label in [progress_label,page_label]:label.add_theme_font_size_override("font_size",roundi(12*scale))
	for id in controls:controls[id].add_theme_font_size_override("font_size",roundi(14*scale))
	_place(title_label,54,8,w-42,30)
	# R52: the title stays between the two top corner seals; a long one
	# (「蒼月空庭・無盡結束」 on a 320 px phone) steps down from 23 px.
	var title_room:=size.x-54.0-46.0-4.0
	var title_font:=roundi(23*scale)
	while title_font>16 and FONT.get_string_size(title_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title_font).x>title_room:
		title_font-=1
	title_label.add_theme_font_size_override("font_size",title_font)
	title_label.size.x=minf(title_label.size.x,title_room)
	var left_w:=w if portrait else w*0.46-8
	summary_label.custom_minimum_size=Vector2(left_w,0)
	var tab_y:=44.0
	if portrait:
		# Stack the portrait summary from its real line count so the echo and
		# next-goal lines are never hidden behind the measured-gain line.
		# R51: the single card below keeps room for the tallest 紀錄 card, so
		# the tabs may not rise into it; the column above fits that room.
		var record_room:=_record_need(w)
		var tab_cap:=minf(size.y-226-ad_row,size.y-108-ad_row-4-record_room-50)
		# R52: the column gives up PORTRAIT_GAP for the air under the summary.
		tab_cap-=PORTRAIT_GAP
		_fit_column(left_w,left_w,tab_cap-58.0,0.0,size.y-300-ad_row)
		var summary_h:=column_summary_h
		var gain_h:=column_gain_h
		_place(summary_scroll,inset,50,left_w,summary_h)
		_place(gain_label,inset,52+summary_h+PORTRAIT_GAP,left_w,gain_h)
		var progress_h:=column_progress_h
		progress_label.visible=not progress_in_records
		_place(progress_label,inset,54+summary_h+gain_h+PORTRAIT_GAP,left_w,progress_h)
		tab_y=minf(tab_cap,58+summary_h+gain_h+progress_h)+PORTRAIT_GAP
		detail_card_room=Vector2(w,(size.y-108-ad_row-4-tab_y-50)/float(page_capacity)-4)
	else:
		# Same real-line stacking in landscape; maximum UI scale needs more
		# than the old fixed 150 px for six summary lines.
		# R27: the left column (summary, gain lines, progress line) must fit
		# above the footer buttons. Shrink the gain lines first, then the
		# summary, so nothing is ever drawn over another line.
		# R37: 8 px clear of the footer buttons.
		var column_bottom:=size.y-56.0-8.0
		# R51: gold lines stop at 11 px, the summary at 12 px; then the progress
		# line (R38) and then whole gold lines move to 紀錄 (see _fit_column).
		_fit_column(left_w,left_w-8,column_bottom-56.0,2.0,INF,24.0)
		var summary_h:=column_summary_h
		var gain_h:=maxf(24.0,_gain_height(left_w-8)) if gain_label.text!="" else 0.0
		var progress_line_h:=column_progress_h
		var gain_y:=56+summary_h
		_place(summary_scroll,20,50,left_w-8,summary_h)
		_place(gain_label,20,gain_y,left_w-8,gain_h)
		# R38: when the gains still do not leave room for the progress line at
		# the smallest fonts, the line moves to the 紀錄 page instead of being
		# drawn into the footer buttons (the shrink loop can run out of room).
		var progress_fits:=not progress_in_records and gain_y+gain_h+2+progress_line_h<=column_bottom
		progress_label.visible=progress_fits
		progress_in_records=not progress_fits
		_place(progress_label,20,gain_y+gain_h+2,left_w-8,maxf(18.0,progress_line_h))
		var landscape_cards:=_per_page()
		detail_card_room=Vector2(w-left_w-12,(size.y-108-94-4)/float(landscape_cards)-6)
	var right_x:=inset if portrait else 24+left_w
	var right_w:=w if portrait else w-left_w-12
	# R52: a button's words keep BUTTON_PAD from its rim; a long one (回世界地圖
	# at the largest UI size on a 320 px phone) steps down, not below 12 px.
	# Fitted before placing, so a smaller word never leaves a wider button.
	for number in range(3):_fit_button(tabs[number],(right_w-8)/3)
	for id in ["previous","next"]:_fit_button(controls[id],right_w*0.34)
	# Keep the exit on the left and the next playable action at the right.
	# TapGuard still covers held fingers and repeated combat input.
	var is_story:=str(displayed_summary.get("next_story_chapter_id",""))!=""
	var normal_stage:=str(displayed_summary.get("special_mode",""))=="" and GameManager.special_mode==""
	var advance:=victory and (is_story or (normal_stage and str(displayed_summary.get("next_stage_id",""))!=""))
	var forward:Button=copy_seed_button if advance else controls.primary
	var alternative:Button=controls.primary if advance else copy_seed_button
	main_menu_button.text="回主選單"
	if victory:
		copy_seed_button.text="下一章劇情" if is_story else ("回冒險地圖" if not normal_stage else ("下一關" if advance else "冒險地圖"))
	else:
		copy_seed_button.text="回世界地圖" if endless_end else "戰力整備"
		controls.primary.text="重試保存" if not GameManager.pending_starting_settlements.is_empty() else "再來一局"
	var footer:Array=[main_menu_button,alternative,forward]
	var footer_weights:Array=[1.0,1.14,1.24]
	if ad_shown and not portrait:
		footer.insert(1,ad_promo_button)
		footer_weights=[1.0,1.4,1.1,1.25]
	for btn in [forward,alternative]:
		for state in ["normal","hover","focus","pressed"]:
			var style:=btn.get_theme_stylebox(state) as StyleBoxFlat
			if style:
				style.bg_color=(Color("ffcf71") if state!="pressed" else Color("e7ad56")) if btn==forward else Color("1a3144")
				style.border_color=Color("ffe6ae") if btn==forward else Color("77cdda")
			btn.add_theme_color_override("font_"+state+"_color",Color("102136") if btn==forward else Color("edf5ff"))
		btn.add_theme_color_override("font_color",Color("102136") if btn==forward else Color("edf5ff"))
	# R93.2：最下面那一排讓開面板四角 48px 的角飾；原本按鈕壓在框角上。
	var bottom_left:=maxf(inset,CORNER_CLEAR)
	var bottom_w:=size.x-bottom_left*2.0
	# Keep the forward action to the right of the other buttons, but clear of
	# the old slash hot zone. Do not shrink the smallest phone below 44 pt.
	if MobileTuning.use_mobile_ui(view):
		var protected_edge:=safe_origin.x+safe_size.x-panel.position.x-88.0
		bottom_w=minf(bottom_w,maxf(170.0,protected_edge-bottom_left))
	if portrait and bottom_w<216:
		main_menu_button.text="大廳"
		if not victory:
			copy_seed_button.text="地圖" if endless_end else "整備"
			controls.primary.text="重試保存" if not GameManager.pending_starting_settlements.is_empty() else "重試"
		elif copy_seed_button.text=="回冒險地圖":
			copy_seed_button.text="地圖"
	var footer_slots:=_footer_slots(bottom_left,bottom_w,footer_weights)
	for number in range(footer.size()):_fit_button(footer[number],footer_slots[number].y)
	for number in range(3):_place(tabs[number],right_x+number*(right_w+4)/3,tab_y,(right_w-8)/3,44)
	var pager_y:=size.y-108-ad_row
	var card_y:=tab_y+50
	var card_h: float=(pager_y-card_y-4)/page_capacity
	if portrait and page_capacity>1 and card_h<PORTRAIT_CARD_MIN_H*scale and not portrait_single_card:
		portrait_single_card=true
		_refresh()
		return
	# R51: two cards also give way to one when the tallest 紀錄 card would not
	# fit half the room (its text would run past the card at 10 px).
	if portrait and page_capacity>1 and card_h-2<_record_need(right_w) and not portrait_single_card:
		portrait_single_card=true
		_refresh()
		return
	for number in range(2):
		var card_rect:=Rect2(right_x,card_y+number*card_h,right_w,card_h-2)
		_place(card_art[number],card_rect.position.x,card_rect.position.y,card_rect.size.x,card_rect.size.y)
		card_art[number].visible=cards[number].visible and not card_data[number].is_empty()
		var group: bool=bool(card_data[number].get("group",false))
		# R53: a card drawn as a box keeps CARD_TEXT_PAD between its words and
		# its left edge (the grouped support card had none).
		var indent:=_portrait_size(card_rect.size.y)+12.0 if card_art[number].visible and not group else CARD_TEXT_PAD if card_art[number].visible else 0.0
		# Bars need a wide card; narrow portrait cards keep the full text instead.
		var bars_h:=float(card_data[number].get("bars",[]).size())*legend_row_height()+4.0 if card_art[number].visible else 0.0
		# Bars only where the real wrapped text still fits above them.
		if bars_h>0 and _text_height(cards[number],card_rect.size.x-indent-4)+bars_h>card_rect.size.y-2:bars_h=0.0
		card_data[number]["show_bars"]=bars_h>0
		var name_line: String = cards[number].text.split("\n")[0] if cards[number].text != "" else ""
		var card_font: Font = cards[number].get_theme_font("font")
		var fitted_size: int = roundi(14*scale)
		while fitted_size > 10 and not name_line_fits(name_line, card_font, fitted_size, card_rect.size.x-indent-8):
			fitted_size -= 1
		# R12: the grouped untriggered-member card shrinks until its whole wrapped
		# roster fits, instead of the last line being trimmed with "…".
		cards[number].add_theme_font_size_override("font_size", fitted_size)
		# R22: every card (not only the grouped one) shrinks until its text fits,
		# so narrow portrait support cards never end in "…".
		while fitted_size > 10 and _text_height(cards[number], card_rect.size.x-indent-4) > card_rect.size.y-bars_h-4:
			fitted_size -= 1
			cards[number].add_theme_font_size_override("font_size", fitted_size)
		_place(cards[number],card_rect.position.x+indent,card_rect.position.y+2,card_rect.size.x-indent-4,card_rect.size.y-bars_h-2)
		card_art[number].queue_redraw()
	_place(controls.previous,right_x,pager_y,right_w*0.34,44)
	_place(page_label,right_x+right_w*0.34+4,pager_y+12,right_w*0.32-8,22)
	# R53: 「1 / 1 頁」 sits centred between the two pager buttons.
	page_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_place(controls.next,right_x+right_w*0.66,pager_y,right_w*0.34,44)
	var footer_y:=size.y-(58.0 if portrait else 56.0)
	for number in range(footer.size()):_place(footer[number],footer_slots[number].x,footer_y,footer_slots[number].y,44)
	if ad_row>0.0:
		_fit_button(ad_promo_button,w)
		_place(ad_promo_button,inset,footer_y-ad_row,w,44)
	# Card font sizes are fitted per-card above so names never wrap.
	# R51: lines that moved to (or back from) 紀錄 change its cards and pages.
	if root.visible and not _relaying and moved_before!=[gain_moved,key_moved,progress_in_records,detail_card_room]:
		_relaying=true
		_refresh()
		_relaying=false
		return
	_publish()

var gain_base_text := ""
var key_parts := PackedStringArray()
# R51: the gold lines above the key contributions, and how many of them (from
# the top) the first page had no room for; key_moved when even the key
# contributions went to 紀錄. Measured heights of the last fitted column.
var gain_lines := PackedStringArray()
var gain_moved := 0
var key_moved := false
var column_summary_h := 0.0
var column_gain_h := 0.0
var column_progress_h := 0.0
var detail_card_room := Vector2.ZERO
var _relaying := false
# R39: rebuild the key-contribution line for this width and font size, wrapping
# only between whole parts.
func _rewrap_key_line(width: float) -> void:
	var font: Font=gain_label.get_theme_font("font")
	var font_size: int=gain_label.get_theme_font_size("font_size")
	var lines := PackedStringArray()
	# R51: a long gold line also breaks between its 「・」 parts, so a narrow
	# phone never leaves 「HP）」 alone on the next row.
	for line in gain_lines.slice(gain_moved):
		if font != null and line.contains("・") and font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > width-4.0:
			lines.append(wrap_parts("",line.split("・"),font,font_size,width-4.0))
		else:
			lines.append(line)
	if not key_parts.is_empty() and not key_moved:
		lines.append(wrap_parts("關鍵貢獻：",key_parts,font,font_size,width-4.0))
	gain_base_text="\n".join(gain_lines.slice(gain_moved))
	gain_label.text="\n".join(lines)

# R51: fit the first page's summary, gold lines and progress line into room.
# Fonts shrink first (gold to GOLD_MIN_FONT, then the summary to
# SUMMARY_MIN_FONT, then the gold line gap); when that is not enough the
# progress line moves to 紀錄 (R38), then whole gold lines from the top, and
# last the key contributions. Each step starts again from the largest fonts.
func _fit_column(summary_w: float,gain_w: float,room: float,gap: float,summary_cap: float,gain_floor: float=0.0) -> void:
	var scale:=PlayerSettings.get_ui_scale_multiplier()
	var summary_start:=int(summary_label.get_theme_font_size("font_size"))
	var steps:=gain_lines.size()+(3 if not key_parts.is_empty() else 2)
	for step in range(steps):
		progress_in_records=step>=1
		gain_moved=clampi(step-1,0,gain_lines.size())
		key_moved=step-1>gain_lines.size()
		var gain_font:=maxi(GOLD_MIN_FONT,roundi(14*scale))
		var summary_font:=summary_start
		# R53: a portrait page starts the gold lines further apart.
		var spacing:=PORTRAIT_GOLD_SPACING if column_gold_floor>0 else 4
		while true:
			gain_label.add_theme_font_size_override("font_size",gain_font)
			gain_label.add_theme_constant_override("line_spacing",spacing)
			summary_label.add_theme_font_size_override("font_size",summary_font)
			column_summary_h=minf(summary_cap,_text_height(summary_label,summary_w))
			_rewrap_key_line(gain_w)
			column_gain_h=maxf(gain_floor,_gain_height(gain_w)) if gain_label.text!="" else 0.0
			column_progress_h=0.0 if progress_in_records else _text_height(progress_label,summary_w)
			if column_summary_h+column_gain_h+(gap+column_progress_h if not progress_in_records else 0.0)<=room:
				return
			# R52: a portrait column stops the gold lines at its own floor.
			if gain_font<=column_gold_floor:
				if summary_font>SUMMARY_MIN_FONT:summary_font-=1
				elif spacing>2:spacing-=1
				else:break
				continue
			if gain_font>GOLD_MIN_FONT:gain_font-=1
			elif summary_font>SUMMARY_MIN_FONT:summary_font-=1
			elif spacing>2:spacing-=1
			else:break

# R51: height the tallest 紀錄 card needs at the cards' smallest font (10 px,
# R22), so a portrait page leaves the single card that much room.
func _record_need(width: float) -> float:
	var font: Font=cards[0].get_theme_font("font")
	var spacing:=float(cards[0].get_theme_constant("line_spacing"))
	var need:=0.0
	# R52: measured at CARD_MIN_FONT (was 10 px), and the hero cards of the
	# 輸出／支援 tabs count too: their text sits right of the portrait.
	for record in _records(false):
		need=maxf(need,_lines_height(str(record),font,CARD_MIN_FONT,width-4.0,spacing))
	for row in rows:
		need=maxf(need,_lines_height(card_text(row,0),font,CARD_MIN_FONT,width-HERO_INDENT-4.0,spacing))
	for row in support_rows:
		var group:=str(row.get("id",""))=="support_zero_group"
		need=maxf(need,_lines_height(card_text(row,1),font,CARD_MIN_FONT,width-(CARD_TEXT_PAD if group else HERO_INDENT)-4.0,spacing))
	return need+8.0

# R52: the widest portrait indent of a hero card (64 px portrait + 12).
const HERO_INDENT:=76.0

static func _lines_height(text: String,font: Font,font_size: int,width: float,spacing: float) -> float:
	var count:=0
	for part in text.split("\n"):
		count+=maxi(1,ceili(font.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x/maxf(1.0,width-2.0)))
	return count*(font.get_height(font_size)+spacing)+6.0

# R51: the gold lines the first page could not hold, as 紀錄 cards that each
# fit one card at the gold lines' 11 px. The key contributions go one per line.
func detail_cards() -> Array[String]:
	var moved:=PackedStringArray(gain_lines.slice(0,gain_moved))
	if key_moved and not key_parts.is_empty():
		moved.append("關鍵貢獻")
		moved.append_array(key_parts)
	var result: Array[String]=[]
	if moved.is_empty():
		return result
	var font: Font=cards[0].get_theme_font("font")
	var spacing:=float(cards[0].get_theme_constant("line_spacing"))
	var chunk:=PackedStringArray()
	for line in moved:
		var trial:=chunk.duplicate()
		trial.append(line)
		if not chunk.is_empty() and detail_card_room.y>0 and _lines_height("本局細項\n"+"\n".join(trial),font,maxi(GOLD_MIN_FONT,column_gold_floor),detail_card_room.x-4.0,spacing)>detail_card_room.y:
			result.append("\n".join(chunk))
			chunk=PackedStringArray([line])
		else:
			chunk=trial
	result.append("\n".join(chunk))
	for index in range(result.size()):
		result[index]=("本局細項" if result.size()==1 else "本局細項 %d/%d" % [index+1,result.size()])+"\n"+result[index]
	return result

static func wrap_parts(prefix: String,parts: PackedStringArray,font: Font,font_size: int,width: float) -> String:
	var lines := PackedStringArray()
	var line := prefix + parts[0]
	for index in range(1,parts.size()):
		var candidate := line + "・" + parts[index]
		if font != null and font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > width:
			# R53: the break replaces the 「・」; no row ends on a dangling dot.
			lines.append(line)
			line = parts[index]
		else:
			line = candidate
	lines.append(line)
	return "\n".join(lines)

func _gain_height(width: float) -> float:
	_rewrap_key_line(width)
	return _text_height(gain_label,width)

func _text_height(label: Label,width: float) -> float:
	# Real wrapped line count x font line height (incl. theme line spacing),
	# so maximum UI scale and CJK glyph height are measured, not estimated.
	label.size=Vector2(width,label.size.y)
	var font: Font=label.get_theme_font("font")
	var font_size: int=label.get_theme_font_size("font_size")
	var spacing: float=float(label.get_theme_constant("line_spacing"))
	var lines:=maxi(label.get_line_count(),label.text.count("
")+1)
	# R37: the label's own line count can lag one frame behind a font-size
	# change; count the wrapped lines from the font so a long line (關鍵貢獻)
	# that wraps is never measured as one, which pushed the progress line
	# under the footer buttons.
	var wrapped:=0
	for part in label.text.split("
"):
		var line_w: float=font.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		wrapped+=maxi(1,ceili(line_w/maxf(1.0,width-2.0)))
	lines=maxi(lines,wrapped)
	return lines*(font.get_height(font_size)+spacing)+6.0

func _fit_button(button: Button,width: float) -> void:
	var button_font:=roundi(14*PlayerSettings.get_ui_scale_multiplier())
	while button_font>CARD_MIN_FONT and FONT.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button_font).x+BUTTON_PAD*2.0>width:
		button_font-=1
	button.add_theme_font_size_override("font_size",button_font)

func _place(control: Control,x: float,y: float,w: float,h: float) -> void:
	control.position=Vector2(x,y)
	control.size=Vector2(w,h)

func _publish() -> void:
	var visible_support_members: Array=[]
	if tab==1:
		for slot in range(page_capacity):
			var index:=page*page_capacity+slot
			if index>=support_rows.size():continue
			var item: Dictionary=support_rows[index]
			if str(item.get("id",""))=="support_zero_group":
				for i in range(item.get("member_ids",[]).size()):visible_support_members.append({"id":item.member_ids[i],"name":item.member_names[i],"grouped":true})
			else:visible_support_members.append({"id":item.get("id",""),"name":item.get("name",item.get("id","隊員")),"grouped":false})
	PROBE.publish("result",MobileTuning.ui_layout_size(get_viewport().get_visible_rect().size),controls,{"visible":root.visible,"victory":victory,"tab":tab,"page":page,"pages":_page_count(),"summary":summary_label.text,"gain":gain_label.text,"progress":progress_label.text,"rows":rows,"support_rows":support_rows,"visible_support_members":visible_support_members,"cards":[cards[0].text,cards[1].text]})

func _process(_delta: float) -> void:
	if is_instance_valid(root) and root.visible:_publish()

func _go_to_menu_route(panel_id: String, tab_id: String, sub_id: String) -> void:
	if not is_inside_tree():
		return
	root.hide()
	GameManager.return_to_main_menu_route(panel_id, tab_id, sub_id)

func _on_main_menu_pressed() -> void:
	root.hide()
	if GameManager.active_starting_formal and not GameManager.pending_starting_settlements.is_empty():
		GameManager.open_preparation_on_menu=true
	main_menu_requested.emit()

func _on_world_map_pressed() -> void:
	root.hide()
	world_map_requested.emit()

# R52: an endless summary carries the rotation (R49) or says it started as
# endless; older summaries without either stay a campaign result.
static func is_endless_summary(summary: Dictionary) -> bool:
	return not (summary.get("endless_rotation", {}) as Dictionary).is_empty() or str(summary.get("starting_mode", "")) == "endless"

# R53: the frame colour a player sees: none on a victory (the frame's own
# teal and gold), purple for an endless end, red for a campaign defeat.
func rim_color() -> Color:
	if victory:return Color(0,0,0,0)
	return ENDLESS_RIM if endless_end else DEFEAT_RIM

func _draw_state_rim() -> void:
	var color:=rim_color()
	if color.a<=0.0:return
	var box:=Rect2(Vector2.ZERO,state_rim.size)
	state_rim.draw_rect(box.grow(-RIM_OUTER_INSET-RIM_OUTER_WIDTH*0.5),color,false,RIM_OUTER_WIDTH)
	# The inner line runs between the corner seals (the frame's 48 px corners),
	# over the gold strips of the band, never into the content.
	var corner:=48.0
	var y_top:=RIM_INNER_INSET+RIM_INNER_WIDTH*0.5
	var y_bottom:=box.size.y-y_top
	var x_left:=y_top
	var x_right:=box.size.x-y_top
	var inner:=Color(color,0.9)
	if box.size.x>corner*2.0:
		state_rim.draw_line(Vector2(corner,y_top),Vector2(box.size.x-corner,y_top),inner,RIM_INNER_WIDTH)
		state_rim.draw_line(Vector2(corner,y_bottom),Vector2(box.size.x-corner,y_bottom),inner,RIM_INNER_WIDTH)
	if box.size.y>corner*2.0:
		state_rim.draw_line(Vector2(x_left,corner),Vector2(x_left,box.size.y-corner),inner,RIM_INNER_WIDTH)
		state_rim.draw_line(Vector2(x_right,corner),Vector2(x_right,box.size.y-corner),inner,RIM_INNER_WIDTH)

static func endless_title(summary: Dictionary) -> String:
	var stage := str(summary.get("stage_name", ""))
	if stage == "":
		stage = str(GameManager.STAGE_CATALOG.get_stage(GameManager.selected_stage_id).get("name", ""))
	return (stage + "・無盡結束") if stage != "" else "無盡結束"

func _on_primary_pressed() -> void:
	root.hide()
	var is_special := str(displayed_summary.get("special_mode", "")) != "" or GameManager.special_mode != ""
	if victory and is_special:
		GameManager.restart_current_run_mode()
	elif victory:
		continue_requested.emit()
	else:
		restart_requested.emit()

func hide_screen() -> void:
	root.hide()

func _update_summary_count(_progress_ratio: float) -> void:
	_refresh()
