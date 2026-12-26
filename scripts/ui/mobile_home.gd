extends Control
## Phone and tablet spatial navigation. Labels change with the save, never the location of an action.
signal action(key: String)
const ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const STAGES := preload("res://scripts/services/stage_catalog.gd")
const OATH := preload("res://scripts/services/oath_book.gd")
const MODE_NAMES := {
	"dungeon":"地宮", "spire":"高塔", "world_boss":"世界王", "pvp":"對決試煉",
	"daily_rift":"每日裂隙", "special_trial":"秘境試煉", "story":"劇情",
	"elemental":"元素關卡", "boss_rush":"首領連戰", "bonus":"星輝金庫"
}
const GOLD := Color("ffdf92")
const AQUA := Color("81ebea")
const INK := Color("0c182c")
const DOCK := ["tasks","prepare","map","gacha","more"]
const NAMES := {"armory":"軍械庫","wardrobe":"造型","tasks":"任務","prepare":"出擊整備","map":"地圖","gacha":"召喚","more":"更多","start":"主線出擊","login":"登入禮","gold":"金幣強化","settings":"設定","village":"村莊","profile":"戰力","echo":"殘響","goal":"任務"}
const NODE_NAMES := {"armory":"ArmoryBtn","wardrobe":"WardrobeBtn","tasks":"TaskListBtn","prepare":"PreparationMenuBtn","map":"QuickStoryBtn","gacha":"QuickGachaBtn","more":"OtherModes","start":"CampaignLaunch","login":"LoginGiftBtn","gold":"GoldUpgradeBtn","settings":"SettingsBtn","village":"RealmHubButton","profile":"PowerBtn","echo":"EchoBtn","goal":"MissionTracker"}
var buttons:Dictionary={}
var goal_title:Label
var goal_action:Label
var goal_key:=""
var resume:=false
var compact:=false
var tablet:=false
var roster := preload("res://scripts/ui/landscape_roster.gd").new()
var nav_rect:=Rect2()
var top_rect:=Rect2()
var shade:=GradientTexture2D.new()
var stage_line:Label
var class_hint: Label
var cover: TextureRect
const PATH_NAMES := {"captain":"先鋒隊長","necromancer":"死靈法師","storm":"雷鳴術士"}
var mark:=0
var _refresh_in:=0.0

func _skin(bg:Color, edge:Color,radius:int=11) -> StyleBoxFlat:
	var skin:=StyleBoxFlat.new()
	skin.bg_color=bg
	skin.border_color=edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	skin.content_margin_left=1
	skin.content_margin_right=1
	skin.content_margin_top=1
	skin.content_margin_bottom=1
	return skin

func _label(parent:Control, color:Color, align:=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l:=Label.new()
	l.clip_text=true
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment=align
	l.add_theme_color_override("font_color",color)
	l.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _ready() -> void:
	name="MobileHome"
	shade.gradient=Gradient.new()
	shade.gradient.colors=PackedColorArray([Color("08132600"),Color("081326c9")])
	shade.fill_from=Vector2(0,0)
	shade.fill_to=Vector2(0,1)
	mouse_filter=MOUSE_FILTER_IGNORE
	set_meta(MOBILE.META_KEEP_OWN_SIZES,true)
	for item in NAMES:
		var k:=str(item)
		var b:=Button.new()
		b.name=NODE_NAMES[k]
		b.text=NAMES[k]
		b.clip_text=true
		b.focus_mode=Control.FOCUS_NONE
		b.set_meta(MOBILE.META_KEEP_OWN_SIZES,true)
		b.pressed.connect(_on_action.bind(k))
		add_child(b)
		buttons[k]=b
		var dock:=k in DOCK
		var edge:=Color("4a6682")
		var bg:=Color("0d2035ee")
		var fg:=Color("f1f5ff")
		if dock:
			bg=Color.TRANSPARENT
			edge=Color.TRANSPARENT
		elif k=="start":
			bg=Color("ffd47a")
			edge=Color("ffeeb6")
			fg=INK
		elif k in ["gold","echo","profile","settings"]:
			bg=Color.TRANSPARENT
			edge=Color.TRANSPARENT
			fg={"gold":GOLD,"echo":Color("cdb7ff"),"settings":Color("cedfee"),"profile":Color("a2e9fd")}[k]
		elif k in ["login","wardrobe","armory"]:
			fg=GOLD
			edge=Color("c9914b")
		for state in ["normal","hover","pressed","focus"]:
			var base:=bg
			if state=="pressed":
				base=Color("e8b258") if k=="start" else Color("295470")
			var style:=_skin(base,edge,12)
			if dock:
				style.content_margin_top=26
			if k=="settings":
				style.content_margin_top=21
			b.add_theme_stylebox_override(state,style)
			b.add_theme_color_override("font_"+state+"_color",fg)
		b.add_theme_color_override("font_color",fg)
		if dock or k=="settings":
			var icon:=TextureRect.new()
			icon.name="Glyph"
			icon.texture=ICONS.painted("nav_"+k)
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			icon.mouse_filter=MOUSE_FILTER_IGNORE
			b.add_child(icon)
		if k in ["tasks","login","more"]:
			var dot:=Panel.new()
			dot.name="Ready"
			dot.mouse_filter=MOUSE_FILTER_IGNORE
			dot.add_theme_stylebox_override("panel",_skin(Color("fc5e50"),Color("ffdfab"),7))
			dot.size=Vector2(10,10)
			dot.hide()
			b.add_child(dot)
	var goal:=buttons.goal as Button
	goal.text=""
	goal.accessibility_name="追蹤任務"
	goal_title=_label(goal,Color("eaf4ff"))
	goal_action=_label(goal,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	stage_line=_label(self,Color("fff1c5"),HORIZONTAL_ALIGNMENT_CENTER)
	class_hint = _label(self, AQUA, HORIZONTAL_ALIGNMENT_CENTER)
	cover = TextureRect.new()
	cover.name = "CampaignArt"
	cover.texture = preload("res://assets/art/r102/vanguard.png")
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cover)
	stage_line.add_theme_color_override("font_shadow_color",Color.BLACK)
	stage_line.add_theme_constant_override("shadow_offset_y",2)
	stage_line.add_theme_constant_override("outline_size",4)
	stage_line.add_theme_color_override("font_outline_color",Color("091528"))
	add_child(roster)
	roster.action.connect(_on_action)
	refresh()

func _on_action(key:String) -> void:
	if not is_visible_in_tree():
		return
	if key=="goal":
		action.emit(goal_key)
	elif key=="start" and resume:
		action.emit("resume")
	else:
		action.emit(key)

func _process(delta:float) -> void:
	if not is_visible_in_tree():
		return
	_refresh_in-=delta
	if _refresh_in<=0:
		_refresh_in=10.0
		refresh()

# 還沒開始養成的新玩家，首頁先收掉用不到的入口；過了第一關、抽過卡或手上有東西就打開。
static func opened(key:String) -> bool:
	if not GameManager.campaign_clears.is_empty() or MetaProgress.gacha_total_pulls>0 or int(MetaProgress.persistent_hero_level)>=5:
		return true
	match key:
		"prepare","wardrobe","village","map":
			return false
		"gacha":
			return MetaProgress.summon_tickets>0
		"gold":
			return MetaProgress.gold_wallet()>0
		"echo":
			return MetaProgress.shards>0
		"armory":
			var state:Dictionary=MetaProgress.armory.state
			return state.bag.size()+state.bags.size()+state.boxes.size()+state.mail.size()>0
	return true

static func dock_shown() -> Array:
	return DOCK.filter(func(key): return opened(key))

static func compact_number(value:int) -> String:
	if value<10000:
		return str(value)
	if value<100000000:
		return "%.1f萬" % (floorf(value/1000.0)/10.0)
	return "%.1f億" % (floorf(value/10000000.0)/10.0)

static func task_name(row:Dictionary) -> String:
	return str(row.name).get_slice("：",1) if str(row.name).contains("：") else str(row.name)

static func task_dest(row:Dictionary) -> String:
	return {"newbie_pack":"login","gacha_pulls":"gacha","relic_reforges":"growth","dungeon_or_tower":"dungeon","spire_best_floor":"tower","world_boss_clears":"boss","breakthrough_rank":"growth"}.get(row.metric,"tasks")

static func priority_tasks() -> Array:
	var ready:Array=[]
	var todo:Array=[]
	for q in MetaProgress.get_campaign_quest_rows():
		if q.claimed:
			continue
		if q.claimable:
			ready.append(q)
		else:
			todo.append(q)
	return ready+todo
func refresh() -> void:
	if buttons.is_empty():
		return
	resume=MetaProgress.has_saved_run()
	roster.refresh()
	var level:=int(MetaProgress.persistent_hero_level)
	var power:=MetaProgress.get_squad_combat_power()
	var login:=MetaProgress.login_gift_status()
	var quests:=priority_tasks()
	mark=0
	for q in quests:
		if q.claimable:
			mark+=1
	buttons.profile.text="Lv.%d\n戰力 %s" % [level,compact_number(power)]
	var coins:=MetaProgress.gold_wallet()
	buttons.gold.text="金幣強化\n"+(preload("res://scripts/services/gold_upgrade_catalog.gd").format_gold(coins) if coins<1000000 else compact_number(coins))
	buttons.echo.text="殘響\n"+compact_number(MetaProgress.shards)
	for k in buttons:
		if k not in ["login","armory","wardrobe"]:
			buttons[k].visible=opened(k)
	buttons.login.visible=not login.complete and (login.claimable or opened("prepare"))
	buttons.login.text="登入禮 %d／7\n%s" % [int(login.claimed_days), "今天可領" if login.claimable else ("日期不符" if str(login.reason)=="rolled_back" else "明天再來")]
	var role: String = MetaProgress.captain_path
	var draws := MetaProgress.gacha_total_pulls
	var credits := OATH.credits(MetaProgress.wardrobe, false, draws) + OATH.credits(MetaProgress.wardrobe, true, draws)
	var suit := MetaProgress.current_suit()
	var hero: String = OATH.NAMES[suit.hero] if suit.hero >= 0 else PATH_NAMES[role]
	var party:=MetaProgress.pet_lineup()
	var pet: String = "未帶戰寵" if party.is_empty() else str(MetaProgress.PET_PARTY.pet(party[0]).get("name","戰寵"))
	if party.size()>1:pet="戰寵 %d / %d"%[party.size(),MetaProgress.pet_capacity()]
	elif pet.length()>8:pet=pet.get_slice("・",0)
	class_hint.text = "%s　·　%s" % [hero, pet]
	buttons.wardrobe.text = "造型"
	if credits > 0:
		buttons.wardrobe.text += ("　星契可抽 %d 次" if buttons.wardrobe.size.x >= 216 else "\n星契可抽 %d 次" if buttons.wardrobe.size.x>=88 else "\n可抽%d 次" if buttons.wardrobe.size.x>=63 else "\n抽%d 次") % credits
	buttons.wardrobe.accessibility_name = buttons.wardrobe.text.replace("\n","，") + "，" + class_hint.text
	buttons.login.get_node("Ready").visible=bool(login.claimable)
	buttons.tasks.get_node("Ready").visible=mark>0
	buttons.more.get_node("Ready").visible=MetaProgress.ready_ad_milestone_count()>0
	var stage:=STAGES.get_stage(GameManager.selected_stage_id)
	var idx:=1+STAGES.stage_index(GameManager.selected_stage_id)
	var route:="第 %d 關　%s" % [idx,str(stage.get("name",""))]
	if resume:
		buttons.start.text="繼續戰鬥"
		var saved:Dictionary=MetaProgress.saved_run_snapshot
		var location := str(MODE_NAMES.get(saved.get("special_mode",""),""))
		if location.is_empty():
			location = "無盡模式" if saved.get("run_mode") == "endless" else str(STAGES.get_stage(str(saved.stage_id)).get("name","上次戰鬥"))
		var floor_id := int(saved.get("spire_floor",saved.get("dungeon_floor",0)))
		if floor_id > 0:
			location += " %d 層" % floor_id
		stage_line.text="%s　Lv.%d　擊殺 %d" % [location,saved.get("level",1),saved.get("kills",0)]
	else:
		buttons.start.text="主線出擊"
		stage_line.text=route
	var q:Dictionary=quests[0] if not quests.is_empty() else {}
	if mark>0:
		goal_title.text=task_name(q)
		goal_key="tasks"
		goal_action.text="%d 項可領" % mark
	elif MetaProgress.beacon_routes==0 and GameManager.campaign_clears.is_empty() and not resume:
		goal_title.text="主線目標　點亮三盞星燈"
		goal_key="beacons"
		goal_action.text="看指引"
	elif login.claimable:
		var day:=clampi(int(login.claimed_days)+1,1,7)
		var gift:Dictionary=preload("res://scripts/services/login_gift_catalog.gd").REWARDS[day-1]
		goal_title.text="第 %d 天登入禮　契約券 ×%d" % [day,gift.tickets]
		goal_key="login"
		goal_action.text="去領取"

	elif not q.is_empty():
		goal_title.text=task_name(q)+"  %d/%d" % [q.progress,q.target]
		goal_key=task_dest(q)
		goal_action.text="前往"
	else:
		goal_title.text="遠征任務與成就收藏"
		goal_key="journal"
		goal_action.text="查看"
	var bag:Dictionary=MetaProgress.armory.state
	var pending:int=bag.bags.size()+bag.boxes.size()+bag.mail.size()
	buttons.armory.text="軍械庫"+("\n待領 %d"%pending if pending>0 else "")
	if not resume and bag.track!="":
		var target:=preload("res://scripts/services/armory_catalog.gd").tracking(bag)
		if target!="":
			goal_key="armory"
			goal_title.text=target
			goal_action.text="追蹤中"
			buttons.goal.tooltip_text=target
	else:
		buttons.goal.tooltip_text=""
	if compact:
		buttons.start.text="繼續戰鬥" if resume else "第 %d 關出擊" % idx
	buttons.start.accessibility_name = buttons.start.text + "，" + stage_line.text
	var stage_px := 21 if tablet else 17
	var face := stage_line.get_theme_font("font")
	while stage_px > 12 and face.get_string_size(stage_line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,stage_px).x > stage_line.size.x-8:
		stage_px -= 1
	stage_line.add_theme_font_size_override("font_size",stage_px)
	buttons.goal.accessibility_name=goal_title.text+" "+goal_action.text
	_fit_goal()
	queue_redraw()

func _fit_goal() -> void:
	if not goal_title or goal_title.size.x<=0:
		return
	var font:=goal_title.get_theme_font("font")
	var px:=18 if tablet else 15
	while px>12 and font.get_string_size(goal_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>goal_title.size.x:
		px-=1
	goal_title.add_theme_font_size_override("font_size",px)
	goal_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func place(k:String,box:Rect2,px:int) -> void:
	var b:Button=buttons[k]
	b.position=box.position.round()
	var extent:=box.end.round()-b.position
	b.add_theme_font_size_override("font_size",px)
	b.size=extent
	var icon:=b.get_node_or_null("Glyph") as Control
	if icon:
		var side:=24.0 if k=="settings" else (32.0 if tablet else 28.0)
		icon.size=Vector2(side,side)
		icon.position=Vector2((b.size.x-side)*.5,maxf(1.0,(b.size.y-side-px*1.4)*.5-1.0)).round()
	var dot:=b.get_node_or_null("Ready") as Control
	if dot:
		dot.position=Vector2(b.size.x-12,1)

func arrange(view:Vector2, pad:Dictionary, is_tablet:bool) -> void:
	size=view
	tablet=is_tablet
	var left:=float(pad.left)+8
	var right:=view.x-float(pad.right)-8
	var top:=float(pad.top)+5
	var end:=view.y-float(pad.bottom)-5
	var usable:=right-left
	var h:=end-top
	compact=h<455.0 or view.x>view.y
	var width:=minf(usable,840.0 if tablet else 540.0)
	if compact:
		width=minf(usable,maxf(272.0,usable*0.46))
	var x:=left+(0.0 if compact else (usable-width)*0.5)
	var short:=h<340
	var top_h:=56.0 if tablet else (46.0 if short else 50.0)
	var nav_h:=74.0 if tablet else (54.0 if short else 63.0)
	var action_h:=76.0 if tablet else (49.0 if short else 59.0)
	var goal_h:=58.0 if tablet else (44.0 if short else 49.0)
	var nav_y:=end-nav_h
	var action_y:=nav_y-action_h-(4 if short else 10)
	var goal_y:=action_y-goal_h-(5 if short else 8)
	var gift_y:=top+top_h+6
	var gap:=8.0
	var mini:=width<350
	var tsize:=16 if tablet else (12 if mini or short else 14)
	var gear_w:=57.0 if tablet else 46.0
	# 還沒有金幣、殘響的新玩家只看得到等級，不留空格
	var purse:=["profile","gold","echo"].filter(func(k): return opened(k))
	var unit:=(width-gear_w)/purse.size()
	top_rect=Rect2(x,top,width,top_h)
	nav_rect=Rect2(x,nav_y,width,nav_h)
	for i in purse.size():
		place(purse[i],Rect2(x+unit*i,top,unit,top_h),tsize)
	place("settings",Rect2(x+width-gear_w,top,gear_w,top_h),12 if not tablet else 15)
	var gif_w:=124.0 if tablet else (102.0 if compact else 108.0)
	var can_fit:=gift_y+44<=goal_y-2
	var split := view.x > view.y and usable-width >= 217
	var stacked_h := goal_y - gift_y - 100
	var stacked := not split and width >= 260 and stacked_h >= 160
	roster.visible = split or stacked
	if split:
		var inset := 0.0 if can_fit else 54.0
		roster.arrange(Rect2(x+width+12, top+inset, usable-width-12, h-inset))
	elif stacked:
		roster.arrange(Rect2(x, gift_y+56, width, stacked_h))
	var band_width := width-gif_w-76
	var room := goal_y-gift_y-52
	buttons.armory.visible = can_fit and band_width >= 96 and opened("armory")
	buttons.wardrobe.visible = can_fit and band_width >= 76 and opened("wardrobe")
	if buttons.armory.visible:
		var armory_width := minf(91.0, floorf(band_width*0.45))
		armory_width = maxf(44,armory_width)
		band_width -= armory_width + 3
		place("armory",Rect2(x+gif_w+6+band_width,gift_y,armory_width,44),12 if armory_width<64 else tsize)
	if buttons.wardrobe.visible:
		var px := (tsize + 1) if band_width >= 216 else mini(14, int((band_width-4)/6.8))
		place("wardrobe",Rect2(x+gif_w+3,gift_y,band_width,44),maxi(12,px))
	cover.visible = split and room>=204
	cover.position = Vector2(x+4,gift_y+55)
	cover.size = Vector2(width-8,maxf(1,room-78))
	class_hint.visible = split and room>=66
	class_hint.position = Vector2(x,goal_y-69)
	class_hint.size = Vector2(width,29)
	class_hint.add_theme_font_size_override("font_size",17 if tablet else 13)
	if not can_fit and compact and usable-width>176:
		# Narrow landscape. Keep the actions reachable without shrinking touch targets.
		place("login",Rect2(x+width+gap,top,gif_w,44),tsize)
		place("village",Rect2(right-68,top,68,44),tsize)
	else:
		var alone:bool=not opened("village") and not buttons.armory.visible and not buttons.wardrobe.visible
		place("login",Rect2(x,gift_y,width if alone else gif_w,44),tsize)
		place("village",Rect2(x+width-70,gift_y,70,44),tsize)
	stage_line.visible=goal_y>=gift_y+86
	stage_line.position=Vector2(x,goal_y-39)
	stage_line.size=Vector2(width,37)
	place("goal",Rect2(x,goal_y,width,goal_h),tsize)
	var hint_w:=97.0 if tablet else 70.0
	goal_action.position=Vector2(width-hint_w-12,0)
	goal_action.size=Vector2(hint_w,goal_h)
	goal_action.add_theme_font_size_override("font_size",tsize+1)
	goal_title.position=Vector2(12,0)
	goal_title.size=Vector2(width-hint_w-28,goal_h)
	# 第一眼只有一個大按鈕：出擊
	place("start",Rect2(x,action_y,width,action_h),32 if tablet else (22 if mini else 26))
	var shown:=dock_shown()
	for i in shown.size():
		place(shown[i],Rect2(x+i*width/shown.size(),nav_y,width/shown.size(),nav_h),20 if tablet else (12 if mini else 14))
	refresh()

func _draw() -> void:
	if buttons.is_empty():
		return
	if roster.visible:
		draw_rect(Rect2(Vector2.ZERO,size),Color("061225f7"))
		draw_style_box(_skin(Color("10223a"),Color("294764"),12),Rect2(top_rect.position,Vector2(top_rect.size.x,nav_rect.end.y-top_rect.position.y)))
	for band in [top_rect,nav_rect]:
		draw_style_box(_skin(Color("09172bf7"),Color("526986"),12),band)
		draw_line(band.position+Vector2(15,1),Vector2(band.end.x-15,band.position.y+1),Color("c9b48585"),1)
	var height:=minf(100.0,buttons.goal.position.y*0.7)
	draw_texture_rect(shade,Rect2(nav_rect.position.x,buttons.goal.position.y-height,nav_rect.size.x,height),false)
	for k in ["gold","echo","settings"]:
		if not buttons[k].visible:
			continue
		var edge:float=buttons[k].position.x
		draw_line(Vector2(edge,top_rect.position.y+11),Vector2(edge,top_rect.end.y-11),Color("6789a572"),1)
	var slots:=dock_shown().size()
	for i in slots-1:
		var x:=nav_rect.position.x+nav_rect.size.x/slots*(i+1)
		draw_line(Vector2(x,nav_rect.position.y+13),Vector2(x,nav_rect.end.y-13),Color("45618673"),1)
	if buttons.login.visible:
		var card:Rect2=buttons.login.get_rect()
		var step:=(card.size.x-18.0)/7.0
		var days:=int(MetaProgress.login_gift_days)
		for i in 7:
			draw_rect(Rect2(card.position.x+10+i*step,card.end.y+2,step-2,3),GOLD if i<days else Color("5c728b"))
	if stage_line.visible:
		var rect:=stage_line.get_rect()
		var mid:=rect.get_center().y
		var text_w := stage_line.get_theme_font("font").get_string_size(stage_line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,stage_line.get_theme_font_size("font_size")).x
		var inner := text_w * 0.5 + 14
		if inner >= rect.size.x * 0.5 - 18:
			return
		for dir in [-1,1]:
			var a:=Vector2(rect.get_center().x+dir*inner,mid)
			var b:=Vector2(rect.get_center().x+dir*(rect.size.x*.5-10),mid)
			draw_line(a,b,Color("f8d48eb0"),1.5)
