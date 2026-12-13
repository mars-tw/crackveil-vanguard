extends CanvasLayer

signal launch_requested
const CATALOG:=preload("res://scripts/services/starting_build_catalog.gd")
const ANIMATION:=preload("res://scripts/animation/true_animation_library.gd")
const FONT:=preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const PROBE:=preload("res://scripts/services/qa_bridge.gd")
const TAB_STYLE:=preload("res://scripts/ui/tab_style.gd")
const ORNAMENT:=preload("res://scripts/ui/rift_frame_ornament.gd")
# R52: portrait text keeps clear of the frame's 14 px band (4 px air) and no
# word on the page is smaller than the result's body text (12 px, the
# landscape result summary's floor). The choice buttons keep air around words.
const PORTRAIT_INSET:=18.0
const PORTRAIT_FLOOR:=12
const CHIP_PAD_X:=6.0
const CHIP_PAD_Y:=7.0
const CHIP_GAP:=6.0
# R53: on a narrow phone (panel under 360 px) the five choices sit 2 px apart
# (4 elsewhere), which gives their words the most air one row allows.
const NARROW_CHIP_SPACING:=2.0
const CHIP_SPACING:=4.0
# R53: the menu behind the page (its key art) is dimmed further.
# R94.3B：整頁蓋住主選單，改成完全不透明（0.992 時主選單的大字在上下空白處隱約看得到）。
const BACKDROP_ALPHA:=1.0
# R53: a landscape page with this much height under its title shows the
# chosen roster once, as the lineup, in the left column (it was listed on the
# left and drawn again on the right).
const LINEUP_LEFT_MIN_H:=150.0
var root: Control
var panel: Panel
var heading: Label
var wallet: Label
var rule_label: Label
var progress_label: Label
var title: Label
var detail: Label
var state_label: Label
var final_label: Label
var preview_label: Label
var swap_label: Label
var portraits: Array[TextureRect]=[]
var portrait_names: Array[Label]=[]
var preview_portraits: Array[TextureRect]=[]
# Lineup diagram fills the detail column with the real candidate starters.
var lineup: Control
var lineup_textures: Array[Texture2D]=[]
var lineup_names: PackedStringArray=[]
var preview_names: Array[Label]=[]
var controls: Dictionary={}
var tabs: Array[Button]=[]
var overview_buttons: Array[Button]=[]
var tab:=0
var index:=0
var notice:=""
var current_ids: Array=[]
var candidate_ids: Array=[]
var replaced_ids: Array=[]
var incoming_ids: Array=[]
# R53: set by _layout when the landscape lineup holds the roster (left column);
# the heroes it replaces are named under it.
var lineup_left:=false
var node_card: Panel
# R53: the node card's inner padding.
const CARD_PAD:=12.0
# R53: set by _layout for a narrow phone's unchanged roster (see strip).
var strip:=false
const STRIP_MAX:=48.0
var lineup_replaced:=PackedStringArray()
const TAP_GUARD_SECONDS:=1.2
const TAP_GUARD:=preload("res://scripts/ui/tap_guard.gd")
var tap_guard: Node

func _ready() -> void:
	process_mode=PROCESS_MODE_ALWAYS
	layer=24
	root=Control.new()
	root.add_theme_font_override("font",FONT)
	add_child(root)
	var backdrop:=ColorRect.new()
	backdrop.color=Color(0.015,0.025,0.045,BACKDROP_ALPHA)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)
	panel=Panel.new()
	panel.add_theme_stylebox_override("panel",_style(Color("101e30"),Color("77cdda"),2))
	root.add_child(panel)
	preload("res://scripts/ui/rift_frame_ornament.gd").attach(panel,true,Color("6fc4cf"),22.0)
	heading=_label("出擊整備",20)
	# R94.3B：白話（原本「三線共用一個起始節點」，第三次試玩 P2-9 看不懂）。隊員、羈絆、專精三頁的加成，每局只能帶一個。
	rule_label=_label("隊員／羈絆／專精共選一個",12)
	wallet=_label("",12)
	progress_label=_label("",12)
	title=_label("",17)
	detail=_label("",13)
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	state_label=_label("",12)
	final_label=_label("現役",12)
	preview_label=_label("選後",12)
	swap_label=_label("",12)
	for id in ["close","previous","next","action","clear","launch"]:controls[id]=_button(id)
	controls.close.text="返回"
	controls.close.pressed.connect(_close)
	controls.previous.text="上一項"
	controls.next.text="下一項"
	controls.previous.pressed.connect(func():index=posmod(index-1,3 if tab==0 else 5);notice="";_refresh())
	controls.next.pressed.connect(func():index=posmod(index+1,3 if tab==0 else 5);notice="";_refresh())
	controls.action.pressed.connect(_act)
	controls.clear.pressed.connect(_clear_or_retry)
	controls.launch.text="依此出擊"
	controls.launch.pressed.connect(func():launch_requested.emit())
	for number in range(4):
		var button:=_button("tab_"+str(number))
		button.text=["編成","隊員","羈絆","專精"][number]
		button.pressed.connect(func():tab=number;index=0;notice="";_refresh())
		tabs.append(button)
		controls["tab_"+str(number)]=button
	for number in range(5):
		var button:=_button("node_"+str(number))
		button.add_theme_font_size_override("font_size",12)
		button.pressed.connect(func():index=number;notice="";_refresh())
		overview_buttons.append(button)
	for number in range(3):
		portraits.append(_portrait())
		portrait_names.append(_label("",12))
		preview_portraits.append(_portrait())
		preview_names.append(_label("",12))
	lineup=Control.new()
	lineup.name="LineupDiagram"
	lineup.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lineup.draw.connect(_draw_lineup)
	panel.add_child(lineup)
	# R53: beside the landscape lineup, the node's words sit on a card as tall
	# as the lineup (drawn under them, over the frame).
	node_card=Panel.new()
	node_card.name="NodeCard"
	node_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var card_style:=_style(Color("0b1626"),Color("355a6e"),1)
	card_style.set_corner_radius_all(4)
	node_card.add_theme_stylebox_override("panel",card_style)
	node_card.visible=false
	panel.add_child(node_card)
	panel.move_child(node_card,1)
	MetaProgress.progress_changed.connect(_refresh)
	PlayerSettings.settings_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	# R93.2：結算連按「免費整備」會一路按到這頁的「依此出擊」，直接開下一局。
	# 這頁打開後 TAP_GUARD_SECONDS 內、以及打開時還按著的手指放開前，「依此出擊」不接受點擊。
	tap_guard=TAP_GUARD.new()
	tap_guard.watch=root
	# R93.4：點擊也會穿到「選用編成／免費解鎖」（改存檔、花免費次數）與「卸下節點」；會改存檔或花資源的按鈕都要擋。
	tap_guard.protect=[controls.launch,controls.action,controls.clear]
	add_child(tap_guard)
	_refresh()
	root.hide()

func _style(background: Color,border: Color,width: int=1) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=background
	style.border_color=border
	style.set_border_width_all(width)
	style.set_corner_radius_all(7)
	style.content_margin_left=4
	style.content_margin_right=4
	style.content_margin_top=2
	style.content_margin_bottom=2
	return style

func _button(id: String) -> Button:
	var button:=Button.new()
	button.name=id
	button.focus_mode=Control.FOCUS_ALL
	button.custom_minimum_size=Vector2(44,44)
	button.add_theme_font_size_override("font_size",14)
	button.add_theme_stylebox_override("normal",_style(Color("14283b"),Color("77cdda")))
	button.add_theme_stylebox_override("hover",_style(Color("203a4b"),Color("eaf2f3"),2))
	button.add_theme_stylebox_override("focus",_style(Color("203a4b"),Color("ffdc82"),2))
	button.add_theme_stylebox_override("pressed",_style(Color("203a4b"),Color("ffdc82"),2))
	button.add_theme_stylebox_override("disabled",_style(Color("101c29"),Color("56697d")))
	panel.add_child(button)
	return button

func _label(text: String,font_size: int) -> Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",font_size)
	label.clip_text=true
	panel.add_child(label)
	return label

func _portrait() -> TextureRect:
	var image:=TextureRect.new()
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_child(image)
	return image

func _fill_roster(ids: Array,images: Array[TextureRect],names: Array[Label],preview: bool) -> void:
	for number in range(3):
		var hero: Resource=load("res://resources/heroes/%s.tres" % ids[number])
		var frames:=ANIMATION.get_sprite_frames(str(hero.get("sprite_path")))
		images[number].texture=frames.get_frame_texture(&"idle",0) if frames!=null else null
		var changed: bool=not current_ids.has(ids[number]) if preview else not candidate_ids.has(ids[number])
		names[number].text=("先發 " if preview and changed else "換下 " if changed else "留隊 ")+str(hero.get("display_name"))
		names[number].add_theme_color_override("font_color",Color("ffdc82") if preview and changed else Color("f8a3a1") if changed else Color("eaf2f3"))

func open() -> void:
	if not MetaProgress.starting_ready:MetaProgress.load_progress()
	if not GameManager.pending_starting_settlements.is_empty():notice="結算進度已保存" if GameManager.retry_starting_settlements() else "結算尚未保存，請按重試保存"
	root.show()
	tap_guard.arm(TAP_GUARD_SECONDS)
	_refresh()

func _close() -> void:
	root.hide()
	_publish()

func _clear_or_retry() -> void:
	if not GameManager.pending_starting_settlements.is_empty():notice="結算進度已保存" if GameManager.retry_starting_settlements() else "無法保存，請稍後重試"
	else:notice="" if MetaProgress.equip_starting_node("") else "無法保存，請稍後重試"
	_refresh()

func _current() -> Dictionary:
	if tab==0:
		var id: String=["assault","escort","legacy"][index]
		var row: Dictionary=CATALOG.TEAMS[id].duplicate(true)
		row["id"]=id
		return row
	return CATALOG.NODES[(tab-1)*5+index].duplicate(true)

func _act() -> void:
	var row:=_current()
	var success:=false
	if tab==0:success=MetaProgress.select_starting_team(row.id)
	elif not MetaProgress.starting_owned.has(row.id):success=MetaProgress.purchase_starting_node(row.id)
	else:success=MetaProgress.equip_starting_node(row.id)
	notice="已保存" if success else "無法保存或殘響不足，請確認後重試"
	_refresh()

func _progress_hint() -> String:
	var free_text: String
	# R52 (A line): plain words (was 第二次免費 0/4・契約槽+1差60 殘響).
	if not MetaProgress.starting_second_granted:
		free_text="再打 %d 局送免費" % maxi(0,4-MetaProgress.starting_settlements.size())
	elif MetaProgress.starting_vouchers>0:
		free_text="免費 %d 次可用" % MetaProgress.starting_vouchers
	else:
		free_text="免費已用完"
	var goal: Dictionary=MetaProgress.get_next_progress_goal()
	if goal.get("kind","")=="complete":return free_text+"・局外強化已滿級"
	return free_text+"・%s差%d 殘響" % [str(goal.get("name","下一強化")).replace(" ",""),goal.get("remaining",0)]

func _refresh() -> void:
	if not is_instance_valid(root):return
	var row:=_current()
	var equipped: Dictionary=CATALOG.node(MetaProgress.starting_equipped)
	wallet.text="殘響%d 免費%d" % [MetaProgress.shards,MetaProgress.starting_vouchers]
	progress_label.text=_progress_hint()
	controls.clear.text="重試保存" if not GameManager.pending_starting_settlements.is_empty() else "卸下加成"
	current_ids=CATALOG.roster(MetaProgress.starting_team,MetaProgress.starting_equipped)
	candidate_ids=CATALOG.roster(row.id,MetaProgress.starting_equipped) if tab==0 else CATALOG.roster(MetaProgress.starting_team,row.id)
	_fill_roster(current_ids,portraits,portrait_names,false)
	_fill_roster(candidate_ids,preview_portraits,preview_names,true)
	lineup_textures.clear()
	lineup_names.clear()
	for id in candidate_ids:
		var hero: Resource=load("res://resources/heroes/%s.tres" % id)
		var frames:=ANIMATION.get_sprite_frames(str(hero.get("sprite_path")))
		lineup_textures.append(frames.get_frame_texture(&"idle",0) if frames!=null else null)
		lineup_names.append(str(hero.get("display_name")))
	final_label.text="現役・"+str(CATALOG.TEAMS[MetaProgress.starting_team].name)
	# R52: an unchanged roster is listed once (the 選後 column is hidden).
	if same_roster():final_label.text="選後名單不變・"+str(CATALOG.TEAMS[MetaProgress.starting_team].name)
	preview_label.text="選後・"+str(row.name)
	replaced_ids=[]
	incoming_ids=[]
	for id in current_ids:
		if not candidate_ids.has(id):replaced_ids.append(id)
	for id in candidate_ids:
		if not current_ids.has(id):incoming_ids.append(id)
	# R94.3B：「起始節點」改叫「開局加成」，沒帶寫「沒帶」。
	var selected_node: String=str(equipped.get("name","沒帶")) if tab==0 else str(row.name)
	swap_label.text="開局加成：%s → %s" % [equipped.get("name","沒帶"),selected_node]
	if tab==0:
		title.text=str(row.name)
		detail.text=str(row.trade)+("\n已帶的加成會指定先發隊員，名單如上" if equipped.has("roster") else "\n可再帶一個開局加成")
		controls.action.text="目前編成" if MetaProgress.starting_team==row.id else "選用編成"
		controls.action.disabled=MetaProgress.starting_team==row.id
		state_label.text=notice if notice!="" else "這裡只是預覽，按「選用編成」才會換"
	else:
		var owned: bool=MetaProgress.starting_owned.has(row.id)
		var active: bool=MetaProgress.starting_equipped==row.id
		title.text=("%s・首次免費・之後 %d 殘響" % [row.name,row.cost]) if not MetaProgress.starting_owned.has(row.id) and MetaProgress.starting_vouchers>0 else ("%s・已解鎖" % row.name) if MetaProgress.starting_owned.has(row.id) else "%s・成本 %d 殘響" % [row.name,row.cost]
		var cost: String=str(row.cost_text).replace("和聲回復僅限護圈 96 內","只回復淡藍護圈內隊友").replace("改 390 範圍槍","改用中距離直線貫槍")
		detail.text="收益：%s\n代價：%s" % ["護盾＋星焰直線貫槍" if row.id=="crew_guard" else row.benefit,"少電弧連鎖，換中距離貫槍" if row.id=="crew_guard" else cost]
		controls.action.text="已裝備" if active else "裝備這個加成" if owned else "免費解鎖" if MetaProgress.starting_vouchers>0 else "解鎖 %d 殘響" % row.cost
		controls.action.disabled=active or (not owned and MetaProgress.starting_vouchers<=0 and MetaProgress.shards<int(row.cost))
		state_label.text=notice if notice!="" else "已裝備・本局生效" if active else "已解鎖・尚未裝備" if owned else "未解鎖・首次免費（之後 %d 殘響）" % row.cost if MetaProgress.starting_vouchers>0 else "未解鎖・殘響不足" if MetaProgress.shards<int(row.cost) else "未解鎖・可購買"
		if bool(row.get("campaign_only",false)):state_label.text+="・封隙專用（無盡停用）"
	for number in range(5):
		var button:=overview_buttons[number]
		var available: bool=number<(3 if tab==0 else 5)
		button.visible=available
		controls.erase("node_"+str(number))
		if not available:continue
		controls["node_"+str(number)]=button
		var option: Dictionary=CATALOG.TEAMS[["assault","escort","legacy"][number]] if tab==0 else CATALOG.NODES[(tab-1)*5+number]
		var name: String=str(option.name)
		var id: String=["assault","escort","legacy"][number] if tab==0 else str(option.id)
		var badge:="用" if (tab==0 and MetaProgress.starting_team==id) or (tab>0 and MetaProgress.starting_equipped==id) else "備" if tab>0 and MetaProgress.starting_owned.has(id) else "鎖" if tab>0 else "選"
		button.text=(name.substr(0,2)+str(option.cost)+"\n"+("已裝備" if badge=="用" else "未裝備" if badge=="備" else "未解鎖")) if tab>0 else name+"\n"+("目前編成" if badge=="用" else "可選編成")
		button.add_theme_stylebox_override("normal",_style(Color("253b4d") if index==number else Color("102235"),Color("ffdc82") if index==number else Color("77cdda") if badge in ["用","備"] else Color("56697d"),2 if index==number else 1))
	for number in range(4):TAB_STYLE.apply(tabs[number],tab==number)
	if not MetaProgress.starting_ready:
		state_label.text="無法保存，請稍後重開整備"
		controls.action.disabled=true
	_layout()

func _layout() -> void:
	if not is_instance_valid(panel):return
	var view:=MobileTuning.apply_web_canvas_scale(self,get_viewport().get_visible_rect().size,root)
	# R94.3B：平板整頁放大，整頁原本幾乎都是 12px；頁面照放大前的尺寸排。
	view=MobileTuning.apply_page_zoom(root,view)
	var size:=Vector2(minf(view.x-16,920),minf(view.y-16,640))
	panel.position=(view-size)*0.5
	panel.size=size
	var portrait: bool=view.y>view.x
	# R52: portrait content keeps PORTRAIT_INSET from the panel edge, clear of
	# the frame's 14 px band; landscape keeps its 12 px.
	var x0:=PORTRAIT_INSET if portrait else 12.0
	var w:=size.x-x0*2
	var scale:=PlayerSettings.get_ui_scale_multiplier()
	# R52: a portrait text line's box is as tall as its words at this UI size
	# (12 px boxes of 17-18 px let the largest size's lines cross).
	var line_h:=ceilf(FONT.get_height(roundi(12*scale)))+1.0 if portrait else 18.0
	for label in [rule_label,wallet,progress_label,state_label,final_label,preview_label,swap_label]:label.add_theme_font_size_override("font_size",roundi(12*scale))
	detail.add_theme_font_size_override("font_size",roundi(13*scale))
	title.add_theme_font_size_override("font_size",roundi(17*scale))
	for id in controls:controls[id].add_theme_font_size_override("font_size",roundi((12 if str(id).begins_with("node_") else 14)*scale))
	# R51: a short landscape top keeps the heading at 18 px so the subtitle
	# fits under it, right of the corner seal and above the tabs.
	# R52: a narrow phone (panel under 360 px) keeps 18 px too, and its 返回 is
	# 50 px wide, so a four- or five-digit wallet line fits at 12 px.
	var narrow:=portrait and size.x<360.0
	heading.add_theme_font_size_override("font_size",20 if portrait and not narrow else 18)
	var heading_w: float=FONT.get_string_size(heading.text,HORIZONTAL_ALIGNMENT_LEFT,-1,heading.get_theme_font_size("font_size")).x+4.0
	_place(heading,54,8,heading_w,26)
	var wallet_x: float=maxf(124.0 if portrait else 240.0,54.0+heading_w+8.0)
	var close_w:=50.0 if narrow else 56.0
	_place(controls.close,size.x-x0-close_w,8,close_w,44)
	# R36: starts clear of the frame's corner ornament (it touched 「三」).
	# R51: x=24 still put 「三」 on the seal at 1366x600; start right of it
	# (TITLE_SAFE_LEFT + 8, the heading's own x), under the heading.
	var rule_x:=ORNAMENT.title_safe_left()+8.0
	var rule_y:=38.0 if portrait else 34.0
	_place(rule_label,rule_x,rule_y,size.x-x0-close_w-8-rule_x if portrait else 240.0-8.0-rule_x,line_h)
	if not portrait:
		var rule_size:=roundi(12*scale)
		# R94.3B：說明改白話後字多了幾個，最大介面字級時也要放得下（原本只看高度）。
		while rule_size>10 and (rule_y+FONT.get_height(rule_size)>52.0 or FONT.get_string_size(rule_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,rule_size).x>rule_label.size.x):
			rule_size-=1
		rule_label.add_theme_font_size_override("font_size",rule_size)
	# R52: in portrait the wallet line runs up to the 返回 button.
	_place(wallet,wallet_x,12,size.x-x0-close_w-6-wallet_x if portrait else w-60-wallet_x,line_h)
	# Text metrics differ slightly between platforms (the Linux CI measures this
	# line wider than Windows); shrink the wallet line until it fits its slot.
	_fit_font(wallet,roundi(12*scale),PORTRAIT_FLOOR if portrait else 8)
	var progress_y:=rule_y+line_h+1.0 if portrait else 32.0
	_place(progress_label,x0 if portrait else 240,progress_y,w if portrait else w-300,line_h)
	var tabs_y:=maxf(80.0,progress_y+line_h+2.0) if portrait else 52.0
	for number in range(4):_place(tabs[number],x0+number*(w+4)/4,tabs_y,(w-12)/4,44)
	var overview_y:=tabs_y+50
	var count:=3 if tab==0 else 5
	# R52: each choice keeps CHIP_PAD_X / CHIP_PAD_Y of air around its two lines;
	# the words step down to the page floor first, then take two rows.
	# R53: a narrow phone keeps its choices 2 px apart, and each choice gets its
	# font before it is placed (placed first, a 14 px minimum width pushed two
	# choices past the right edge at the largest UI size).
	var chip_spacing:=NARROW_CHIP_SPACING if narrow else CHIP_SPACING
	var chips:=_fit_chips(count,w,portrait,scale,chip_spacing)
	var per_row: int=int(chips.per_row)
	var chip_h: float=float(chips.h)
	for number in range(count):
		var line:=number/per_row
		var slot:=number%per_row
		overview_buttons[number].add_theme_font_size_override("font_size",int(chips.size))
		_place(overview_buttons[number],x0+slot*(w+chip_spacing)/per_row,overview_y+line*(chip_h+CHIP_GAP),(w-chip_spacing*(per_row-1))/per_row,chip_h)
	var chips_h: float=int(chips.rows)*chip_h+(int(chips.rows)-1)*CHIP_GAP
	var bottom:=size.y-(14.0 if portrait else 12.0)
	_place(controls.clear,x0,bottom-44,w*0.36,44)
	_place(controls.launch,x0+8+w*0.36,bottom-44,w*0.64-8,44)
	_place(controls.previous,x0,bottom-94,w*0.24,44)
	_place(controls.action,x0+8+w*0.24,bottom-94,w*0.5-16,44)
	_place(controls.next,x0+w*0.76,bottom-94,w*0.24,44)
	var body_y:=overview_y+chips_h+4
	var roster_w:=w if portrait else w*0.52
	# R52: when the roster does not change, one column shows it once.
	var same:=same_roster()
	var col: float=roster_w if same else (roster_w-8)*0.5
	# R53: a narrow phone drops the title row: the node's name is in the 選後
	# heading and the 起始節點 line, its price in the choice and the state
	# line. The row goes to the roster portraits.
	var title_shown:=not narrow
	title.visible=title_shown
	var roster_y:=(body_y+32 if title_shown else body_y) if portrait else body_y
	_place(title,x0 if portrait else 24+roster_w,body_y,w if portrait else w-roster_w-12,28)
	var title_size: int = roundi(17*scale)
	while title_size > (PORTRAIT_FLOOR if portrait else 10) and FONT.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x > title.size.x - 4:
		title_size -= 1
	title.add_theme_font_size_override("font_size",title_size)
	# R52: the state line keeps the page floor in portrait. The cost it repeats
	# from the title goes first; then it takes a second line.
	# R53: without the title row the state line keeps its cost and wraps.
	var state_w:=w if portrait else w-roster_w-12
	var state_size: int = roundi(12*scale)
	var state_floor:=PORTRAIT_FLOOR if portrait else 9
	state_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	while state_size > state_floor and FONT.get_string_size(state_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,state_size).x > state_w - 4:
		state_size -= 1
	var state_extra:=0.0
	if portrait and title_shown and FONT.get_string_size(state_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,state_size).x > state_w - 4:
		state_label.text=short_state(state_label.text)
	if portrait and FONT.get_string_size(state_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,state_size).x > state_w - 4:
		state_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		state_extra=ceilf(FONT.get_height(state_size))+2.0
	var state_h:=maxf(20.0,line_h) if portrait else 20.0
	state_label.add_theme_font_size_override("font_size",state_size)
	var foot:=bottom-120-state_extra
	# R53: the landscape lineup takes the left column when it has the room.
	lineup_left=not portrait and foot-roster_y>=LINEUP_LEFT_MIN_H
	lineup_replaced=hero_names(replaced_ids) if lineup_left else PackedStringArray()
	_place(final_label,x0,roster_y,roster_w if lineup_left else col,line_h if portrait else 17.0)
	_place(preview_label,x0+8+col,roster_y,col,line_h if portrait else 17.0)
	var roster_top:=roster_y+(line_h+2.0 if portrait else 19.0)
	preview_label.visible=not same and not lineup_left
	if lineup_left and not same:final_label.text="選後・"+str(_current().name)
	# R52: in portrait an unchanged roster is one line of names, which frees two
	# rows for the benefit/cost text (the lineup shows portraits when it fits).
	# R53: not on a narrow phone, where the lineup never fits: there the three
	# keep their portrait rows.
	var compact:=same and portrait and not narrow
	# R53: ...and only while the lineup below it still draws the three at least
	# STRIP_MAX px (a long benefit text left a 390 px phone 31 px cells).
	if compact:
		var lineup_room:=minf(220.0,foot-4.0-(roster_top+2.0*line_h+11.0+_detail_height(w,roundi(13*scale),0)))
		var lineup_font:=roundi(12*scale)
		compact=lineup_room>=110.0 and minf((lineup_room-16.0-lineup_font-8.0-lineup_font)*0.62,w*0.24)-6.0>=STRIP_MAX
	# R53: on a narrow phone (or when the lineup would be small) an unchanged
	# roster is one strip of three cells, portrait over name: one row, and the
	# portraits stay large.
	strip=same and portrait and not compact
	# A layout from a resize keeps no joined line (compact) or bare name (strip)
	# from a page before.
	if not compact:_fill_roster(current_ids,portraits,portrait_names,false)
	for label in portrait_names:label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var row_h:=minf(72,maxf(22,(foot-17-roster_y)/3))
	if compact:
		row_h=line_h
	elif portrait:
		# Larger portraits only use space the full benefit/cost text does not need.
		var text_need:=FONT.get_multiline_string_size(detail.text,HORIZONTAL_ALIGNMENT_LEFT,w-4,roundi(13*scale)).y+8
		row_h=clampf((foot-text_need-roster_top-(line_h+3.0))/3.0,24.0 if narrow else 26.0,40.0)
	# Portraits grow only into width the longest roster name does not need.
	# R53: in portrait the names step down (not below the page floor) before
	# the portraits give up width: R52's 18 px inset left a 320 px phone at the
	# largest UI size with 19 px portraits (R51: 25).
	var name_size:=roundi(12*scale)
	var name_need:=_name_need(name_size,same)
	# R53: 3 px between a portrait and its name, 4 px to the column's end.
	while portrait and not compact and name_size>PORTRAIT_FLOOR and col-name_need-7<minf(64.0,row_h-2):
		name_size-=1
		name_need=_name_need(name_size,same)
	var image_cap:=clampf(col-name_need-7,18.0,64.0)
	for number in range(3):
		var y:=roster_top+number*row_h
		var image_size:=minf(minf(64,row_h-2),image_cap)
		_place(portraits[number],x0,y,image_size,image_size)
		_place(portrait_names[number],x0+3+image_size,y,col-image_size-4,image_size)
		_place(preview_portraits[number],x0+8+col,y,image_size,image_size)
		_place(preview_names[number],x0+11+col+image_size,y,col-image_size-4,image_size)
		preview_portraits[number].visible=not same and not lineup_left
		preview_names[number].visible=not same and not lineup_left
		portraits[number].visible=not compact and not lineup_left
		portrait_names[number].visible=(not compact or number==0) and not lineup_left
		for label in [portrait_names[number],preview_names[number]]:label.add_theme_font_size_override("font_size",name_size)
	if compact:
		portrait_names[0].text="・".join(hero_names(current_ids))
		_place(portrait_names[0],x0,roster_top,w,line_h)
	var strip_h:=0.0
	if strip:
		var area:=foot-_detail_height(w,roundi(13*scale),0)-roster_top-(line_h+3.0)
		var image:=clampf(area-line_h-4.0,24.0,STRIP_MAX)
		var cell_w:=w/3.0
		var names:=hero_names(current_ids)
		var strip_size:=roundi(12*scale)
		while strip_size>PORTRAIT_FLOOR and Array(names).any(func(n):return FONT.get_string_size(n,HORIZONTAL_ALIGNMENT_LEFT,-1,strip_size).x>cell_w-8):
			strip_size-=1
		for number in range(3):
			_place(portraits[number],x0+number*cell_w+(cell_w-image)*0.5,roster_top,image,image)
			portrait_names[number].text=names[number]
			portrait_names[number].horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			portrait_names[number].add_theme_font_size_override("font_size",strip_size)
			_place(portrait_names[number],x0+number*cell_w,roster_top+image+2.0,cell_w,line_h)
		strip_h=image+2.0+line_h+2.0
	var swap_y:=roster_top+strip_h if strip else roster_top+(1 if compact else 3)*row_h+(2.0 if compact else 0.0)
	_place(swap_label,x0,swap_y,w if portrait else roster_w,line_h if portrait else 22.0)
	var detail_y:=swap_y+line_h+3.0 if portrait else body_y+32
	var detail_w:=w if portrait else w-roster_w-12
	var detail_room:=maxf(28,foot-detail_y)
	# R52: on a portrait page the benefit/cost text steps down to fit its room,
	# not below the normal UI size's 13 px.
	# R53: beside a landscape lineup the text column has the room for 15 px.
	var detail_size:=roundi((17 if lineup_left else 13)*scale)
	var detail_gap:=10 if lineup_left else 0
	detail.add_theme_constant_override("line_spacing",detail_gap)
	var detail_text_w:=detail_w-CARD_PAD*2.0 if lineup_left else detail_w
	while (portrait or lineup_left) and detail_size>maxi(13,PORTRAIT_FLOOR) and _detail_height(detail_text_w,detail_size,detail_gap)+(30 if lineup_left else 0)>detail_room:
		detail_size-=1
	detail.add_theme_font_size_override("font_size",detail_size)
	var detail_h:=minf(detail_room,_detail_height(detail_text_w,detail_size,detail_gap))
	_place(detail,x0 if portrait else 24+roster_w,detail_y,detail_w,detail_room if detail_room-detail_h<110 and not lineup_left else detail_h)
	node_card.visible=lineup_left
	if lineup_left:
		# The node card runs as tall as the lineup; its words sit CARD_PAD in.
		var card_x:=24+roster_w
		var card_h:=foot-4-body_y
		_place(node_card,card_x,body_y,detail_w,card_h)
		# The title, the benefit/cost text and the 起始節點 line sit as one
		# block, centred in the card.
		var block_h:=34.0+detail_h+10.0+22.0
		var block_y:=body_y+maxf(CARD_PAD*0.5,(card_h-block_h)*0.5)
		title.add_theme_font_size_override("font_size",roundi(19*scale))
		_place(title,card_x+CARD_PAD,block_y,detail_w-CARD_PAD*2.0,30)
		while title.get_theme_font_size("font_size")>10 and FONT.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x>title.size.x-4:
			title.add_theme_font_size_override("font_size",title.get_theme_font_size("font_size")-1)
		_place(detail,card_x+CARD_PAD,block_y+34.0,detail_w-CARD_PAD*2.0,detail_h)
		_place(swap_label,card_x+CARD_PAD,block_y+34.0+detail_h+10.0,detail_w-CARD_PAD*2.0,22.0)
		_place(lineup,x0,roster_top,roster_w,foot-4-roster_top)
		lineup.visible=true
	else:
		var lineup_y:=detail_y+detail_h+6
		var lineup_h:=foot-4-lineup_y
		# R53: the lineup is the only drawing of the chosen three: in portrait
		# it shows only beside the one-line roster (compact).
		lineup.visible=lineup_h>=110 and (compact or not portrait and same)
		_place(lineup,x0 if portrait else 24+roster_w,lineup_y,detail_w,minf(lineup_h,220))
	lineup.queue_redraw()
	_place(state_label,x0 if portrait else 24+roster_w,bottom-118-state_extra,state_w,state_h+state_extra)
	_publish()

# R53: the widest roster name at this size (the 選後 column only when shown).
func _name_need(font_size: int,same: bool) -> float:
	var need:=0.0
	var labels: Array[Label]=portrait_names.duplicate()
	if not same:labels.append_array(preview_names)
	for label in labels:
		need=maxf(need,FONT.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	return need

# R53: the benefit/cost text's height at this size and line gap.
func _detail_height(width: float,font_size: int,gap: int) -> float:
	var text_size:=FONT.get_multiline_string_size(detail.text,HORIZONTAL_ALIGNMENT_LEFT,width-4,font_size)
	var lines:=maxi(1,roundi(text_size.y/maxf(1.0,FONT.get_height(font_size))))
	return text_size.y+8.0+float((lines-1)*gap)

# R52: the choices' size and rows. Landscape keeps one 50 px row at the base
# size; portrait steps the words down to the floor, then splits into two rows.
func _fit_chips(count: int,w: float,portrait: bool,scale: float,spacing: float=CHIP_SPACING) -> Dictionary:
	var start:=roundi(12*scale)
	if not portrait:
		return {"size":start,"per_row":count,"rows":1,"h":50.0}
	for per_row: int in [count,ceili(count/2.0)]:
		var cell: float=(w-spacing*(per_row-1))/per_row
		var font_size:=start
		while true:
			if chips_fit(count,font_size,cell):
				return {"size":font_size,"per_row":per_row,"rows":ceili(float(count)/per_row),"h":maxf(50.0,ceilf(2.0*FONT.get_height(font_size)+CHIP_PAD_Y*2.0))}
			if font_size<=PORTRAIT_FLOOR:
				break
			font_size-=1
	var half:=ceili(count/2.0)
	return {"size":PORTRAIT_FLOOR,"per_row":half,"rows":2,"h":maxf(50.0,ceilf(2.0*FONT.get_height(PORTRAIT_FLOOR)+CHIP_PAD_Y*2.0))}

func chips_fit(count: int,font_size: int,cell: float) -> bool:
	for number in range(count):
		for line in overview_buttons[number].text.split("\n"):
			if FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x+CHIP_PAD_X*2.0>cell:
				return false
	return true

func hero_names(ids: Array) -> PackedStringArray:
	var names:=PackedStringArray()
	for id in ids:
		names.append(str(load("res://resources/heroes/%s.tres" % id).get("display_name")))
	return names

# R52: 現役 and 選後 hold the same three heroes (any order).
func same_roster() -> bool:
	if current_ids.size()!=candidate_ids.size():return false
	for id in candidate_ids:
		if not current_ids.has(id):return false
	return true

# R52: 「未解鎖・首次免費（之後 12 殘響）」 repeats the title's cost; a narrow
# page drops that bracket instead of shrinking the line below the floor.
static func short_state(text: String) -> String:
	var open:=text.find("（之後 ")
	if open<0:return text
	var close:=text.find("）",open)
	return text if close<0 else text.substr(0,open)+text.substr(close+1)

func _draw_lineup() -> void:
	var box:=Rect2(Vector2.ZERO,lineup.size)
	lineup.draw_rect(box,Color("0b1626"),true)
	lineup.draw_rect(box,Color("355a6e"),false,1.0)
	var scale:=PlayerSettings.get_ui_scale_multiplier()
	var font_size:=roundi(12*scale)
	lineup.draw_string(FONT,Vector2(10,8+font_size),"選後站位（隊長在前，下一場實際先發）",HORIZONTAL_ALIGNMENT_LEFT,box.size.x-20,font_size,Color("9fc6d4"))
	# R53: beside the lineup the heroes it replaces are named on its last line.
	var replaced_room:=float(font_size)+8.0 if not lineup_replaced.is_empty() else 0.0
	var cell:=lineup_cell(box.size,font_size)
	var centers:=lineup_centers(box.size,font_size)
	for number in range(mini(3,lineup_textures.size())):
		var center: Vector2=centers[number]
		var incoming:=not current_ids.has(candidate_ids[number])
		var frame:=Rect2(center-Vector2(cell,cell)*0.5,Vector2(cell,cell))
		lineup.draw_rect(frame,Color("14283b"),true)
		lineup.draw_rect(frame,Color("ffdc82") if incoming else Color("77cdda"),false,2.0 if incoming else 1.0)
		if lineup_textures[number]!=null:
			lineup.draw_texture_rect(lineup_textures[number],frame.grow(-3),false)
		var tag:=("先發 " if incoming else "")+lineup_names[number]
		# R53: the left-column lineup names its heroes at 14 px.
		var name_size:=roundi((14 if lineup_left else 12)*scale)
		lineup.draw_string(FONT,Vector2(frame.position.x-20,frame.end.y+name_size+2),tag,HORIZONTAL_ALIGNMENT_CENTER,cell+40,name_size,Color("ffdc82") if incoming else Color("eaf2f3"))
	if replaced_room>0.0:
		lineup.draw_string(FONT,Vector2(10,box.size.y-8),"換下："+"、".join(lineup_replaced),HORIZONTAL_ALIGNMENT_LEFT,box.size.x-20,font_size,Color("f8a3a1"))

# R53: the lineup's cell size and centres (shared by the drawing and tests).
func lineup_cell(box_size: Vector2,font_size: int) -> float:
	var top:=16.0+font_size
	var replaced_room:=float(font_size)+8.0 if not lineup_replaced.is_empty() else 0.0
	# R53: the left-column lineup may use more of its width (the formation is
	# 3.3 cells wide).
	return minf((box_size.y-top-8-font_size-replaced_room)*0.62,box_size.x*(0.27 if lineup_left else 0.24))

# R53: the formation sits centred between the caption and the bottom line.
func lineup_centers(box_size: Vector2,font_size: int) -> Array:
	var top:=16.0+font_size
	var cell:=lineup_cell(box_size,font_size)
	var replaced_room:=float(font_size)+8.0 if not lineup_replaced.is_empty() else 0.0
	var formation_h:=cell*1.45+font_size+4.0
	top+=maxf(0.0,(box_size.y-8.0-replaced_room-top-formation_h)*0.5)
	return [Vector2(box_size.x*0.5,top+cell*0.5),Vector2(box_size.x*0.5-cell*1.15,top+cell*0.95),Vector2(box_size.x*0.5+cell*1.15,top+cell*0.95)]

func _fit_font(label: Label,start: int,minimum: int) -> void:
	var font_size:=start
	while font_size>minimum and FONT.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>label.size.x:
		font_size-=1
	label.add_theme_font_size_override("font_size",font_size)

func _place(control: Control,x: float,y: float,w: float,h: float) -> void:
	control.position=Vector2(x,y)
	control.size=Vector2(maxf(1,w),maxf(1,h))

func _process(_delta: float) -> void:
	if is_instance_valid(root) and root.visible:_publish()

func _publish() -> void:
	PROBE.publish("build_preparation",MobileTuning.ui_layout_size(get_viewport().get_visible_rect().size),controls,{"visible":root.visible,"tab":tab,"index":index,"node":_current().id,"equipped":MetaProgress.starting_equipped,"team":MetaProgress.starting_team,"owned":MetaProgress.starting_owned,"vouchers":MetaProgress.starting_vouchers,"roster":current_ids,"candidate_roster":candidate_ids,"replaced":replaced_ids,"incoming":incoming_ids,"title":title.text,"detail":detail.text,"state":state_label.text,"final":final_label.text,"comparison":swap_label.text,"shared_slot_rule":rule_label.text,"progress":progress_label.text,"detail_lines":detail.get_line_count(),"detail_visible_lines":detail.get_visible_line_count(),"overview_visible":3 if tab==0 else 5,"ui_scale_index":PlayerSettings.ui_scale_index})

func _unhandled_input(event: InputEvent) -> void:
	if root.visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
