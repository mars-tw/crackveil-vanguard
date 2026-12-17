extends Control
## Phone and tablet spatial navigation. Labels change with the save, never the location of an action.
signal action(key: String)
const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const STAGES := preload("res://scripts/services/stage_catalog.gd")
const GOLD := Color("ffdf92")
const AQUA := Color("81ebea")
const INK := Color("0c182c")
const DOCK := ["tasks","prepare","map","gacha","more"]
const NAMES := {"tasks":"任務","prepare":"出擊整備","map":"地圖","gacha":"召喚","more":"更多","online":"真人連線","start":"主線出擊","login":"登入禮","gold":"金幣強化","settings":"設定","village":"村莊","profile":"戰力","echo":"殘響","goal":"任務"}
const NODE_NAMES := {"tasks":"TaskListBtn","prepare":"PreparationMenuBtn","map":"QuickStoryBtn","gacha":"QuickGachaBtn","more":"OtherModes","online":"OnlineEntry","start":"CampaignLaunch","login":"LoginGiftBtn","gold":"GoldUpgradeBtn","settings":"SettingsBtn","village":"RealmHubButton","profile":"PowerBtn","echo":"EchoBtn","goal":"MissionTracker"}
var buttons:Dictionary={}
var wallet:Label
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
var mark:=0
var _refresh_in:=0.0

class Glyph:
	extends Control
	var key:=""
	var tint:=Color("9fe4ef")
	func _line(coords:Array) -> void:
		var points:=PackedVector2Array()
		for xy in coords:
			points.append(xy as Vector2)
		draw_polyline(points,tint,1.7,true)
	func _draw() -> void:
		draw_set_transform(size*0.5,0.0,Vector2.ONE*minf(size.x,size.y)/26.0)
		match key:
			"tasks":
				_line([Vector2(-4,-9),Vector2(-9,-9),Vector2(-9,10),Vector2(9,10),Vector2(9,-9),Vector2(4,-9)])
				draw_rect(Rect2(-4,-11,8,5),tint,false,1.8)
				_line([Vector2(-5,1),Vector2(-2,4),Vector2(5,-2)])
			"prepare":
				_line([Vector2(-10,-7),Vector2(0,-11),Vector2(10,-7),Vector2(8,4),Vector2(0,11),Vector2(-8,4),Vector2(-10,-7)])
				_line([Vector2(0,-7),Vector2(4,-1),Vector2(0,5),Vector2(-4,-1),Vector2(0,-7)])
			"map":
				draw_arc(Vector2.ZERO,10,0,TAU,40,tint,1.6,true)
				draw_colored_polygon(PackedVector2Array([Vector2(6,-7),Vector2(2,2),Vector2(-6,7),Vector2(-2,-2)]),tint)
				draw_circle(Vector2.ZERO,1.4,Color("16263a"))
			"gacha":
				_line([Vector2(0,-11),Vector2(3,-3),Vector2(10,0),Vector2(3,3),Vector2(0,11),Vector2(-3,3),Vector2(-10,0),Vector2(-3,-3),Vector2(0,-11)])
				draw_line(Vector2(7,-8),Vector2(12,-8),tint,1.7,true)
				draw_line(Vector2(9.5,-10.5),Vector2(9.5,-5.5),tint,1.7,true)
			"more":
				for x in [-9,2]:
					for y in [-9,2]:
						draw_rect(Rect2(x,y,7,7),tint,false,1.7,true)
			"settings":
				draw_arc(Vector2.ZERO,7.4,0,TAU,30,tint,2.4,true)
				for i in 8:
					var dir:=Vector2.from_angle(i*PI/4)
					draw_line(dir*7,dir*11,tint,3,true)
				draw_circle(Vector2.ZERO,2.5,tint)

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
		elif k=="online":
			bg=Color("11415a")
			edge=AQUA
			fg=Color("d4ffff")
		elif k in ["gold","echo","profile","settings"]:
			bg=Color.TRANSPARENT
			edge=Color.TRANSPARENT
			fg={"gold":GOLD,"echo":Color("cdb7ff"),"settings":Color("cedfee"),"profile":Color("a2e9fd")}[k]
		elif k=="login":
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
			var icon:=Glyph.new()
			icon.key=k
			icon.name="Glyph"
			icon.tint=GOLD if k in ["gacha","map"] else AQUA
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
	stage_line.add_theme_color_override("font_shadow_color",Color.BLACK)
	stage_line.add_theme_constant_override("shadow_offset_y",2)
	stage_line.add_theme_constant_override("outline_size",4)
	stage_line.add_theme_color_override("font_outline_color",Color("091528"))
	wallet=_label(self,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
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
	buttons.login.visible=not login.complete
	buttons.login.text="登入禮 %d／7\n%s" % [login.claimed_days,"今天可領" if login.claimable else ("日期不符" if str(login.reason)=="rolled_back" else "明天再來")]
	buttons.login.get_node("Ready").visible=bool(login.claimable)
	buttons.tasks.get_node("Ready").visible=mark>0
	buttons.more.get_node("Ready").visible=MetaProgress.ready_ad_milestone_count()>0
	var stage:=STAGES.get_stage(GameManager.selected_stage_id)
	var idx:=1+STAGES.stage_index(GameManager.selected_stage_id)
	var route:="第 %d 關　%s" % [idx,str(stage.get("name",""))]
	if resume:
		buttons.start.text="繼續戰鬥"
		var saved:Dictionary=MetaProgress.saved_run_snapshot
		stage_line.text="上次戰鬥　Lv.%d　擊殺 %d" % [saved.get("level",1),saved.get("kills",0)]
	else:
		buttons.start.text="主線出擊"
		stage_line.text=route
	var q:Dictionary=quests[0] if not quests.is_empty() else {}
	if mark>0:
		goal_title.text=task_name(q)
		goal_key="tasks"
		goal_action.text="%d 項可領" % mark
	elif MetaProgress.beacon_routes==0 and not resume:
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
	if compact:
		buttons.start.text="繼續戰鬥" if resume else "第 %d 關出擊" % idx
	wallet.text="裂 隙 先 鋒"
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
		var side:=21.0 if k=="settings" else (27.0 if tablet else 24.0)
		icon.size=Vector2(side,side)
		icon.position=Vector2((b.size.x-side)*.5,maxf(1.0,(b.size.y-side-px*1.4)*.5-1.0)).round()
	var dot:=b.get_node_or_null("Ready") as Control
	if dot:
		dot.position=Vector2(b.size.x-12,3)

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
	var unit:=(width-gear_w)/3.0
	top_rect=Rect2(x,top,width,top_h)
	nav_rect=Rect2(x,nav_y,width,nav_h)
	for i in 3:
		var k:String=["profile","gold","echo"][i]
		place(k,Rect2(x+unit*i,top,unit,top_h),tsize)
	place("settings",Rect2(x+3*unit,top,gear_w,top_h),12 if not tablet else 15)
	var gif_w:=115.0 if tablet else (97.0 if compact else 104.0)
	var can_fit:=gift_y+44<=goal_y-2
	roster.visible = view.x > view.y and usable-width >= 217
	if roster.visible:
		var inset := 0.0 if can_fit else 100.0
		roster.arrange(Rect2(x+width+12, top+inset, usable-width-12, h-inset))
	if not can_fit and compact and usable-width>176:
		# Narrow landscape. Keep the actions reachable without shrinking touch targets.
		place("login",Rect2(x+width+gap,top,gif_w,44),tsize)
		place("village",Rect2(right-68,top,68,44),tsize)
	else:
		place("login",Rect2(x,gift_y,gif_w,44),tsize)
		place("village",Rect2(x+width-70,gift_y,70,44),tsize)
	wallet.visible=not compact and width>=285
	wallet.position=Vector2(x+gif_w,gift_y)
	wallet.size=Vector2(maxf(1,width-gif_w-70),44)
	wallet.add_theme_font_size_override("font_size",22 if tablet else (14 if mini else 17))
	wallet.add_theme_constant_override("outline_size",3)
	wallet.add_theme_color_override("font_outline_color",Color("091528"))
	wallet.add_theme_color_override("font_shadow_color",Color("000810"))
	wallet.add_theme_constant_override("shadow_offset_y",2)
	stage_line.visible=goal_y>=gift_y+86
	stage_line.position=Vector2(x,goal_y-39)
	stage_line.size=Vector2(width,37)
	stage_line.add_theme_font_size_override("font_size",21 if tablet else 17)
	place("goal",Rect2(x,goal_y,width,goal_h),tsize)
	var hint_w:=97.0 if tablet else 70.0
	goal_action.position=Vector2(width-hint_w-12,0)
	goal_action.size=Vector2(hint_w,goal_h)
	goal_action.add_theme_font_size_override("font_size",tsize+1)
	goal_title.position=Vector2(12,0)
	goal_title.size=Vector2(width-hint_w-28,goal_h)
	var multi_w:=floorf(width*.40)
	place("online",Rect2(x,action_y,multi_w,action_h),22 if tablet else (17 if mini else 19))
	place("start",Rect2(x+multi_w+gap,action_y,width-multi_w-gap,action_h),28 if tablet else (20 if mini else 22))
	for i in DOCK.size():
		var k:String=DOCK[i]
		place(k,Rect2(x+i*width/5,nav_y,width/5,nav_h),20 if tablet else (12 if mini else 14))
	refresh()

func _draw() -> void:
	if buttons.is_empty():
		return
	for band in [top_rect,nav_rect]:
		draw_style_box(_skin(Color("09172bf7"),Color("526986"),12),band)
		draw_line(band.position+Vector2(15,1),Vector2(band.end.x-15,band.position.y+1),Color("c9b48585"),1)
	var height:=minf(100.0,buttons.goal.position.y*0.7)
	draw_texture_rect(shade,Rect2(nav_rect.position.x,buttons.goal.position.y-height,nav_rect.size.x,height),false)
	for k in ["gold","echo","settings"]:
		var edge:float=buttons[k].position.x
		draw_line(Vector2(edge,top_rect.position.y+11),Vector2(edge,top_rect.end.y-11),Color("6789a572"),1)
	for i in 4:
		var x:=nav_rect.position.x+nav_rect.size.x/5*(i+1)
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
		for dir in [-1,1]:
			var a:=Vector2(rect.get_center().x+dir*minf(114,rect.size.x*.31),mid)
			var b:=Vector2(rect.get_center().x+dir*(rect.size.x*.5-10),mid)
			draw_line(a,b,Color("f8d48eb0"),1.5)
