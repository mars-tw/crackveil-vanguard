extends CanvasLayer
signal pressed(id:String)
const ART:="res://art/ui/"
const CREAM:=Color(.95,.92,.84)
const GOLD:=Color(1,.82,.50)
var sans:Font=load("res://fonts/sans.ttf")
var serif:Font=load("res://fonts/serif.ttf")
var root:=Control.new()
var hud:=Control.new()
var sheet:=Control.new()
var page:=""
var buttons:Array=[]          # {id,rect,node,down,up}
var hot:Dictionary={}         # 手指 → 按鈕
var stick_id:=-99
var _box_touch:Dictionary={}
var flick_at:=Vector2.ZERO
var flick_time:=-1.0
var flick_path:=0.0
var flick_last:=Vector2.ZERO
var stick_at:=Vector2.ZERO
var stick:=Vector2.ZERO
var aim_dir:=Vector2.ZERO
var view:=Vector2(1280,720)
var pad:=Vector2.ZERO
var parts:Dictionary={}
var line_t:=0.0
var class_keys:Array=[]
var map21:=preload("res://scripts/ui/r21_ui.gd").new()
var controls:=preload("res://scripts/ui/r20_controls.gd").new()
var loadout:=preload("res://scripts/ui/r20_loadout.gd").new()
var _loadout_back := false
var game:Node2D
var outing:RefCounted
var tips:Array=[]
var held:=0.0
var again:=0
var guard_t:=0.0               # 換頁 0.35 秒內忽略手指連點誤觸
const PART_NAME:={"mainhand":"主手","offhand":"副手","helm":"頭盔","guard":"護甲","gloves":"手套","belt":"腰帶","boots":"戰靴","cloak":"披風","core":"燈芯","amulet":"項鍊","ring1":"戒指","ring2":"戒指","relic":"聖物","lamp":"腰燈"}
var fake:=false                # 機器人在玩時，搖桿照它推的方向動

func _ready() -> void:
	layer=5
	for c:Control in [root,hud,sheet]:c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.add_child(hud)
	root.add_child(sheet)
	parts.tag=word("",hud,30,serif,CREAM)
	parts.tag.add_theme_constant_override("outline_size",7)
	parts.tag.add_theme_color_override("font_outline_color",Color("1a1015"))
	parts.line=word("",hud,30,sans)
	parts.who=word("",hud,28,serif,GOLD)

func pic(name_:String,parent:Node,size:=Vector2.ZERO) -> TextureRect:
	var t:=TextureRect.new()
	t.texture=load(name_ if name_.begins_with("res:") else ART+name_+".png")
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	t.size=size if size!=Vector2.ZERO else t.texture.get_size()*.5
	parent.add_child(t)
	return t

var prizes:=preload("res://scripts/ui/r19_prizes.gd").new()

func gear_pic(w:RefCounted,id:String,at:Vector2,size:float) -> Control:
	var hold:=Control.new()
	hold.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sheet.add_child(hold)
	put(hold,at)
	var is_u:bool=w.is_unid(id)
	var ab:String=w.ability_of(id)
	var tcol:Color=w.tier_color(id)
	var bcol:Color=w.ability_color(ab) if ab!="" and not is_u else tcol
	var rim:=pic("res://art/fx/glow.png",hold,Vector2.ONE*size*1.36)
	rim.position=-rim.size*.5
	rim.modulate=Color(bcol.r,bcol.g,bcol.b,.6 if w.tier_of(id)>=4 else .2)
	var ic:=pic(w.icon(id),hold,Vector2(size,size))
	ic.position=-Vector2(size,size)*.5
	if is_u:ic.modulate=Color(.36,.4,.54,.95)
	elif str(w.items[id].id).begins_with("junk_"):ic.modulate=Color(.91,.84,.76)
	if is_u:
		var qm:=word("？",hold,maxi(24,int(size*.48)),serif,tcol)
		qm.position=-qm.size*.5
	elif ab!="" and w.AB_META.has(ab) and w.tier_of(id)>=4:
		var pip:=pic("res://art/fx/ab_%s.png"%ab,hold,Vector2.ONE*minf(38.0,size*.42))
		pip.position=Vector2.ONE*(size*.5)-pip.size*.8
	return hold

func plate(name_:String,parent:Node,size:Vector2,edge:=46.0) -> Control:
	var hold:=Control.new()
	hold.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hold.size=size
	parent.add_child(hold)
	var n:=NinePatchRect.new()
	n.texture=load(ART+name_+".png")
	n.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for k in ["patch_margin_left","patch_margin_right","patch_margin_top","patch_margin_bottom"]:n.set(k,int(edge*2))
	n.scale=Vector2(.5,.5)
	n.size=size*2
	hold.add_child(n)
	return hold

func word(text:String,parent:Node,px:int,font:Font,tone:=CREAM,center:=true) -> Label:
	var l:=Label.new()
	l.text=text
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tone)
	l.add_theme_color_override("font_shadow_color",Color(0,0,0,.65))
	l.add_theme_constant_override("shadow_offset_y",2)
	l.add_theme_constant_override("line_spacing",4)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if center:l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	l.size=l.get_minimum_size()
	return l

func put(n:Control,center:Vector2) -> Control:
	n.position=center-n.size*.5
	n.pivot_offset=n.size*.5
	return n

func button(id:String,tex:String,center:Vector2,size:Vector2,parent:Node,text:="",px:=33) -> TextureRect:
	var t:=pic(tex,parent,size)
	t.stretch_mode=TextureRect.STRETCH_SCALE
	put(t,center)
	var has_down:=ResourceLoader.exists(ART+tex+"_down.png")
	if text!="":
		var l:=word(text,t,px,serif,Color(.20,.11,.03) if tex=="btn_main" else CREAM)
		if tex=="btn_main":l.add_theme_color_override("font_shadow_color",Color(1,.9,.6,.45))
		if l.size.x>size.x*.88:
			var ratio:=size.x*.88/l.size.x
			l.scale=Vector2(ratio,maxf(.72,ratio))
		l.position=(size-l.size*l.scale)*.5-Vector2(0,2)
	buttons.append({"id":id,"rect":Rect2(center-size*.5,size),"node":t,"tex":tex if has_down else "","page":parent!=hud})
	return t

func _build_hud() -> void:
	parts.stick_base=pic("stick_base",hud,Vector2(236,236))
	parts.stick_knob=pic("stick_knob",hud,Vector2(118,118))
	parts.pause=pic("pause",hud,Vector2(76,76))
	for k in ["hp","boss"]:
		var hold:=Control.new()
		hold.mouse_filter=Control.MOUSE_FILTER_IGNORE
		hud.add_child(hold)
		parts[k]=hold
		var size:=Vector2(136,19) if k=="hp" else Vector2(620,83)
		var f:=TextureProgressBar.new()
		f.texture_progress=load(ART+k+"_fill.png")
		f.nine_patch_stretch=true
		f.max_value=1.0
		f.step=.001
		f.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var fr:=pic(k+"_frame",hold,size)
		hold.add_child(f)
		f.size=Vector2(size.x*(.91 if k=="hp" else .90),size.y*(.52 if k=="hp" else .17))
		f.position=(size-f.size)*.5+Vector2(0,0 if k=="hp" else size.y*.165)
		parts[k+"_fill"]=f
		hold.size=size
		fr.position=Vector2.ZERO
	var rail:=pic("hp_frame",parts.hp,Vector2(126,13))
	rail.position=Vector2(5,16)
	var charge:=TextureProgressBar.new()
	charge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	charge.texture_progress=parts.hp_fill.texture_progress
	charge.nine_patch_stretch=true
	charge.self_modulate=Color(.44,3.3,5.9)
	charge.position=Vector2(6,3)
	charge.size=Vector2(114,7)
	rail.add_child(charge)
	parts.charge=charge
	parts.rail=rail
	parts.boss_name=word("蒼月石鬼",parts.boss,28,serif,GOLD)
	parts.boss_name.add_theme_color_override("font_outline_color",Color("160f1c"))
	parts.boss_name.add_theme_constant_override("outline_size",8)
	parts.boss_name.position=Vector2(310-parts.boss_name.size.x*.5,78)
	root.move_child(hud,0)

func layout() -> void:
	view=root.get_viewport_rect().size
	root.size=view
	var safe:=DisplayServer.get_display_safe_area()
	var win:=Vector2(DisplayServer.window_get_size())
	pad=Vector2.ZERO
	if OS.has_feature("mobile") and win.x>0 and win.y>0 and safe.has_area():
		pad.x=maxf(float(safe.position.x),win.x-safe.end.x)/win.x*view.x
		pad.y=maxf(0.0,win.y-safe.end.y)/win.y*view.y
	stick_at=Vector2(pad.x+168,view.y-168)
	if not parts.has("stick_base"):return
	put(parts.stick_base,stick_at)
	var pause_at:=Vector2(view.x-pad.x-62,58)
	put(parts.pause,pause_at)
	parts.boss.position=Vector2(view.x*.5-310,14)
	buttons=buttons.filter(func(b):return b.page)
	buttons.append({"id":"pause","rect":Rect2(pause_at-Vector2(46,46),Vector2(92,92)),"node":parts.pause,"tex":"","page":false})
	for id in hot.keys():
		if not hot[id].page:hot.erase(id)
	controls.arrange(self)
	game.r25.layout(self)

func _fold(t:String) -> String:
	if t.length()<=10:return t
	for i in range(t.length()-2,2,-1):
		if t[i] in "，！。？" and i<=10:return t.substr(0,i+1)+"\n"+t.substr(i+1)
	return t

func say(who:String,text:String,hold:=3.6) -> void:
	if game.in_combat():clear_tips()
	parts.who.text=who
	parts.line.text=_fold(text) if game.boss!=null and game.boss.alive else text
	for l in [parts.who,parts.line]:l.size=l.get_minimum_size()
	line_t=minf(hold,2.0) if game.in_combat() else hold

func clear_tips() -> void:
	for t in tips:
		t.n.hide()
		t.n.queue_free()
	tips.clear()

func tip(icon:String,text:String,reveal:=false) -> void:
	var fighting:bool=game.in_combat()
	if fighting and page=="":
		game.fervor.message(text,1.7)
		return
	if fighting:
		clear_tips()
		line_t=0.0
	else:
		for t in tips:t.y-=62
	var hold:=Control.new()
	hold.mouse_filter=Control.MOUSE_FILTER_IGNORE
	(root if reveal or page=="loadout" else hud).add_child(hold)
	var l:=word(text,hold,18 if fighting else 22,sans,CREAM,false)
	var bg:=plate("panel",hold,Vector2(l.size.x+92,56),18)
	hold.move_child(bg,0)
	put(pic(icon,hold,Vector2(42,42)),Vector2(38,28))
	l.position=Vector2(70,28-l.size.y*.5)
	var y:=view.y*(.27 if reveal else .36)
	if fighting:
		y=83
		hold.scale=Vector2.ONE*minf(1.0,(view.x*.5-pad.x-346)/bg.size.x)
	tips.append({"n":hold,"t":0.0,"y":y,"life":2.0 if fighting or reveal else 3.8,"reveal":reveal,"origin":page,"fight":fighting})

func _tips(dt:float) -> void:
	for i in range(tips.size()-1,-1,-1):
		var q:Dictionary=tips[i]
		q.t+=dt
		var k:=smoothstep(0,.25,q.t)*(1-smoothstep(q.life-.35,q.life,q.t))
		q.n.position=q.n.position.lerp(Vector2(pad.x+24,q.y),1-exp(-dt*12)) if q.t>dt else Vector2(-40,q.y)
		var eligible:bool=page==q.origin and (page=="home" or page.begins_with("iron")) if q.reveal else page in ["","loot"] or (page=="loadout" and q.origin==page)
		if q.fight and is_instance_valid(prizes.banner):eligible=false
		q.n.modulate.a=k if eligible and not game.trail.expanded else 0.0
		if q.t>=q.life:
			q.n.queue_free()
			tips.remove_at(i)
	var l:Dictionary=game.loot      # 地上那件的名牌：不用走過去就知道是什麼
	parts.tag.visible=not l.is_empty() and page=="" and l.t>.5
	if parts.tag.visible:
		if parts.tag.get_meta("id","")!=l.id:
			parts.tag.set_meta("id",l.id)
			var d:Dictionary=game.wardrobe.items[l.id]
			parts.tag.text=d.name if str(d.name).contains("・") else PART_NAME.get(d.slot,"")+"　"+d.name
			parts.tag.add_theme_color_override("font_color",[CREAM,Color(.62,.82,1),Color(1,.72,.34)][d.rank])
			parts.tag.size=parts.tag.get_minimum_size()
		var at:Vector2=game.to_screen(game.room.to_px(l.at,1.5))
		var margin:=pad+Vector2(20,20)
		var tag_size:Vector2=parts.tag.size
		var pos:Vector2=(at-tag_size*Vector2(.5,1)).clamp(margin,view-tag_size-margin)
		if pos.x+tag_size.x>view.x-margin.x-428:pos.y=minf(pos.y,view.y-margin.y-412-tag_size.y)
		if pos.x<margin.x+286:pos.y=minf(pos.y,view.y-margin.y-286-tag_size.y)
		var feet:Vector2=game.to_screen(game.hero.position)
		if Rect2(pos,tag_size).intersects(Rect2(feet-Vector2(68,view.y*.19),Vector2(136,view.y*.19+34))):
			pos.y=feet.y-view.y*.19-tag_size.y
		if absf(pos.x+tag_size.x*.5-view.x*.5)<tag_size.x*.5+115:pos.y=maxf(pos.y,142.0)
		parts.tag.position=pos.clamp(margin,view-tag_size-margin)

func _hide_atlas() -> void:
	if not is_instance_valid(game.trail.field):return
	var atlas:Control=game.trail.field.atlas
	if is_instance_valid(atlas):
		if atlas.expanded:atlas.set_expanded(false)
		atlas.hide()

func clear_page() -> void:
	_box_touch.clear()
	if page=="loadout":
		get_tree().quit_on_go_back=_loadout_back
	draw_result={}
	flick_time=-1.0
	front.close_banner()
	for finger in hot.keys():
		if hot[finger].page:hot.erase(finger)
	small_views.clear()
	small_clock=0.0
	page=""
	sheet.position=Vector2.ZERO
	sheet.scale=Vector2.ONE
	prizes.leave_page()
	buttons=buttons.filter(func(b):return not b.page)
	for c in sheet.get_children():
		sheet.remove_child(c)
		c.queue_free()

var front:=preload("res://scripts/ui/r18_front.gd").new()
var web_backup:=preload("res://scripts/ui/web_backup_page.gd").new()

func prepare_return(old:Dictionary,news:Dictionary) -> void:
	front.prepare(game,old,news)

func return_active() -> bool:
	return is_instance_valid(front.banner)

func open(name_:String,data:Dictionary={}) -> void:
	if page=="web_backup":web_backup.pending={}
	clear_page()
	page=name_
	if page=="loadout":
		_loadout_back=get_tree().quit_on_go_back
		get_tree().quit_on_go_back=false
	if page!="":
		_hide_atlas()
		game.r25.cancel()
		map21.hide(self)
		for q in tips:
			if q.reveal and page!="home":q.n.modulate.a=0.0
	if page!="loadout":loadout.selected=""
	if page not in ["","loot"]:
		for id in hot.keys():
			_down(hot[id],false)
		hot.clear()
		stick_id=-99
		stick=Vector2.ZERO
	guard_t=.35 if name_!="" else 0.0
	var c:=view*.5
	match name_:
		"home":
			front.home(self)
			if not game.intro.pending(game):loadout.entry(self,true)
			game.r25.entry(self,true)
			front.show_return(self)
			game.iron.menu.entry(self)
		"iron","iron_confirm","iron_dead","iron_scores":game.iron.menu.show_page(self,name_)
		"voyage":pass
		"r21_confirm":map21.confirm(self)
		"loadout":loadout.show_page(self,data)
		"loot":
			var at:=Vector2(c.x,view.y-178)
			var is_u:bool=bool(data.get("unid",false))
			var tn:int=int(data.get("tier_num",3))
			var tcol:Color=game.wardrobe.TIER_COL.get(tn,CREAM)
			var bg:=plate("panel",sheet,Vector2(660,212),30)
			put(bg,at+Vector2(0,10))
			put(pic("slot_%d"%data.rank,sheet,Vector2(108,108)),at+Vector2(-238,0))
			if str(data.get("icon",""))!="":
				var ic:=put(pic(data.icon,sheet,Vector2(84,84)),at+Vector2(-238,0))
				if is_u:
					ic.modulate=Color(.10,.12,.20,.92)
					put(word("？",sheet,42,serif,tcol),at+Vector2(-238,0))
			elif game.wardrobe.items.has(str(data.get("id",""))):
				gear_pic(game.wardrobe,str(data.get("id","")),at+Vector2(-238,0),84)
			else:
				put(word("？" if is_u else str(data.get("name","裝備")).substr(0,2),sheet,32,serif,tcol),at+Vector2(-238,0))
			var title_txt:String=("未鑑定・"+PART_NAME.get(data.slot,"裝備")) if is_u else str(data.name)
			var n:=word(title_txt,sheet,28,serif,tcol,false)
			n.position=at+Vector2(-172,-64)
			var ab_s:String=str(data.get("ability",""))
			var tag_txt:String="%s %d 級%s"%[game.wardrobe.TIER_NUM_NAME.get(tn,"精良"),int(data.get("level",1)),"・"+game.wardrobe.AB_META[ab_s].name if game.wardrobe.AB_META.has(ab_s) else ""]
			var kind_:=word(tag_txt,sheet,20,sans,game.wardrobe.AB_META[ab_s].col if game.wardrobe.AB_META.has(ab_s) else Color(.66,.74,.90),false)
			kind_.position=n.position+Vector2(n.size.x+14,n.size.y-kind_.size.y-4)
			var about_txt:String="用鑑定卷就能馬上看出裝備能力。先收著，回村可免費鑑定。" if is_u else str(data.text).replace("影偶","骨兵")
			var about:=word(about_txt,sheet,20,sans,CREAM,false)
			about.position=at+Vector2(-172,-18)
			about.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
			about.set_deferred("size",Vector2(268,76))
			if not is_u:
				var v:int=data.versus
				var mk:=pic(["mark_down","mark_same","mark_up"][v+1],sheet,Vector2(34,34))
				mk.position=at+Vector2(-172,64)
				word(["身上的比較好","跟身上差不多","比身上的好"][v+1],sheet,22,sans,[Color(1,.60,.52),CREAM,Color(.55,.95,.72)][v+1],false).position=at+Vector2(-132,66)
			else:
				word("鑑定卷庫存：%d"%int(game.wardrobe.purse.get("scroll",0)),sheet,20,sans,Color(.72,.88,1.0),false).position=at+Vector2(-172,66)
			button("wear","btn_main",at+Vector2(196,-32),Vector2(190,56),sheet,"立即鑑定" if is_u else "穿上",26)
			button("later","btn_side",at+Vector2(196,38),Vector2(160,56),sheet,"先收著",24)
			controls.fit_loot(self,at)
		"cards":
			var i:=0
			for id in data.ids:
				var d:Dictionary=data.book[id]
				var at:=Vector2(c.x+(i-1)*300,view.y*.60)
				put(plate("panel",sheet,Vector2(270,316),34),at)
				var t:=button("card:"+id,"pause",at,Vector2(270,316),sheet)
				t.self_modulate=Color(1,1,1,0)
				var picture:String=game.R3_ROOT+"icons/"+str(d.icon)+".png" if d.has("icon") else {"skill":"icon_spin","dodge":"icon_roll"}.get(d.move,"icon_dash")
				put(pic(picture,sheet,Vector2(112,112)),at+Vector2(0,-62))
				put(word(d.name,sheet,31,serif,GOLD),at+Vector2(0,24))
				put(word(d.text,sheet,23,sans),at+Vector2(0,88))
				t.set_meta("i",i)
				i+=1
			put(word("挑一張，這一趟有效",sheet,28,serif),Vector2(c.x,view.y*.60-196))
		"hunt":
			put(plate("panel",sheet,Vector2(942,620)),c)
			put(word("選一套想追的裝備",sheet,38,serif,GOLD),c+Vector2(0,-241))
			button("close","close",c+Vector2(407,-247),Vector2(70,70),sheet)
			var idx:=0
			for key in game.wardrobe.sets_data.sets:
				var suit:Dictionary=game.wardrobe.sets_data.sets[key]
				var found:int=game.wardrobe.set_collected.get(key,[]).size()
				var at:=c+Vector2((idx%4-1.5)*218,-169+idx/4*73)
				var card:=button("hunt:"+key,"btn_side",at,Vector2(208,68),sheet)
				put(word(suit.name,card,23,serif,GOLD),Vector2(104,20))
				put(word("第 %d 關　已收 %d／8"%[int(suit.stages[0]),found],card,18,sans),Vector2(104,46))
				idx+=1
			put(word("選好後可以調整難度再出擊。",sheet,22,sans,CREAM),c+Vector2(0,254))
		"result":
			var o:=front.result(self,data)
			var has_next:=str(data.get("next_id",""))!=""
			var has_home:=bool(data.get("home_btn",false))
			if data.get("endgame",false):
				button("back","btn_side",o+Vector2(-198,233),Vector2(180,76),sheet,"回村子",26)
				button("next_tier","btn_main",o+Vector2(0,233),Vector2(192,76),sheet,"提高難度" if game.rift_tier<10 else "選難度",25)
				button("hunt_set","btn_side",o+Vector2(198,233),Vector2(182,76),sheet,"指定追裝",25)
			else:
				button(data.id,"btn_main",o+Vector2(-150 if has_next or has_home else 0,233),Vector2(260,76),sheet,data.button,30)
			if has_next and not data.get("endgame",false):button(str(data.next_id),"btn_side",o+Vector2(150,233),Vector2(260,76),sheet,str(data.get("secondary64","下一趟")),30)
			elif has_home:button("back" if data.id=="campaign64" else "home","btn_side",o+Vector2(150,233),Vector2(260,76),sheet,"回村子",30)
			if int(data.get("ad_double",0))>0:
				button("ad_double","btn_main",o+Vector2(0,145),Vector2(420,66),sheet,"看廣告，再領 %d 金幣"%int(data.ad_double),24)
			elif bool(data.get("ad_revive",false)):
				button("ad_revive","btn_main",o+Vector2(0,145),Vector2(420,66),sheet,"看廣告，滿血站起來",24)
			elif str(data.get("share",""))!="":
				button("copy_daily","btn_side",o+Vector2(0,145),Vector2(360,64),sheet,"複製成績給朋友",24)
		"pause":
			if data.get("r24",false):return
			put(plate("panel",sheet,Vector2(844,600)),c)
			var portal:bool=game.fire.portal.available(game)
			var inside:bool=game.journey.inside()
			if bool(data.get("confirm",false)):
				var leaving:="這場撿到的金幣與鍛砂會留著。\n本趟進度會從村口重新開始。"
				if inside:leaving="先存下進度，再回村子。"
				elif portal:
					leaving="施法 3 秒後回村，挨打就會中斷。\n從村裡的傳送門可以回到原地。"
				put(word("確定回村子？",sheet,40,serif,GOLD),c+Vector2(0,-140))
				put(word(leaving,sheet,24,sans),c+Vector2(0,-30))
				button("pause_back","btn_main",c+Vector2(-135,110),Vector2(230,76),sheet,"先繼續",28)
				button("home","btn_side",c+Vector2(135,110),Vector2(230,76),sheet,"確定回村子",26)
			else:
				put(word("先停一下",sheet,40,serif,GOLD),c+Vector2(0,-239))
				var sec:=int(data.get("time",0))
				front._line(self,sheet,"用時 %d:%02d　擊殺 %d　金幣 +%d　鍛砂 +%d"%[sec/60,sec%60,int(data.get("kills",0)),int(data.get("gold",0)),int(data.get("sand",0))],c+Vector2(0,-183),23,734,Color(.74,.82,.95))
				if inside:
					front._line(self,sheet,game.journey.caption(),c+Vector2(0,-143),24,734,GOLD)
				elif game.haven22._available and not game.daily_mode and not game.intro.running:
					front._line(self,sheet,game.haven22.chain.tracker(),c+Vector2(0,-143),24,734,GOLD)
				var ld:Dictionary=data.get("loud",{"music":8,"sound":8})
				for k in ["music","sound"]:
					var mid:=c+Vector2(-188 if k=="music" else 188,-75)
					put(word(("音樂 " if k=="music" else "音效 ")+str(int(ld.get(k,8))),sheet,25,serif),mid)
					button(k+"_less","btn_side",mid-Vector2(117,0),Vector2(80,68),sheet,"－",28)
					button(k+"_more","btn_side",mid+Vector2(117,0),Vector2(80,68),sheet,"＋",28)
				loadout.entry(self,false)
				game.r25.entry(self,false)
				button("r24_odds","btn_side",c+Vector2(-250,108),Vector2(230,82),sheet,"掉寶與撿取",26)
				button("help_from_pause","btn_side",c+Vector2(0,108),Vector2(230,82),sheet,"怎麼玩",26)
				button("pause_leave","btn_side",c+Vector2(250,108),Vector2(230,82),sheet,"開回城門" if portal else "回村子",26)
				button("resume","btn_main",c+Vector2(0,212),Vector2(270,86),sheet,"繼　續",31)
		"help":_help(data)
		"stage":_stage(data)
		"gear":_gear(data)
		"growth":_growth(data)
		"welcome":
			_welcome(data)
			front.show_return(self)
		"summon":_summon(data)
		"got":_got(data)
		"set":_settings(data)
		"locale67":_language_options()
		"web_backup":web_backup.show_page(self,data)
		"mates":_mates(data)
		"codex":_codex(data)
		"ritual":prizes.identify(self,data)
		"reid":_reid(data)
		"adwait":
			put(plate("panel",sheet,Vector2(620,320)),view*.5)
			put(word(data.text,sheet,30,serif,GOLD),view*.5+Vector2(0,-60))
			button("ad_cancel","btn_side",view*.5+Vector2(0,60),Vector2(240,70),sheet,"取消",28)
		"gift":
			put(plate("panel",sheet,Vector2(620,400)),c)
			put(word("第 %d 天登入禮"%data.day,sheet,38,serif,GOLD),c+Vector2(0,-140))
			var x:=-180.0
			for t in [["召喚券",data.r[0]],["金幣",data.r[1]],["鍛砂",data.r[2]]]:
				put(word("＋"+comma(int(t[1])),sheet,36,serif),c+Vector2(x,-46))
				put(word(t[0],sheet,20,sans,Color(.66,.74,.90)),c+Vector2(x,-8))
				x+=180
			put(word("七天都領完為止，不用連續登入。" if data.day<7 else "七天都領到了。",sheet,21,sans,Color(.66,.74,.90)),c+Vector2(0,48))
			button("close","btn_main",c+Vector2(0,122),Vector2(260,72),sheet,"收下",30)
		"falling":
			var t:=button("skip","pause",c,view,sheet)
			t.self_modulate=Color(1,1,1,0)
			put(word("點一下跳過",sheet,20,sans,Color(.66,.74,.90)),Vector2(c.x,view.y-40))

static func comma(n:int) -> String:
	var s:=str(n)
	for i in range(s.length()-3,0,-3):s=s.insert(i,",")
	return s

func _welcome(d:Dictionary) -> void:
	var q:Dictionary=d.news
	var o:=Vector2(view.x-392,view.y*.5)
	var grey:=Color(.66,.74,.90)
	put(plate("panel",sheet,Vector2(740,640)),o)
	var veteran:bool=int(q.level)>=100
	var title:="隊長，歡迎回來" if not veteran else "%d 級隊長，歡迎回來"%int(q.level)
	put(word(title,sheet,36,serif,GOLD),o+Vector2(0,-272))
	var w:RefCounted=d.wardrobe
	var stage:int=game.next_stage()
	var hand:String=w.worn.get("mainhand","")
	var hand_name:String=w.items.get(hand,{}).get("name","尚未裝備")
	var extra:int=maxi(0,w.owned.size()-int(q.gear)-int(q.cards))
	var summary:="舊裝 %d 件　收藏轉換 %d 件　職業裝 %d 件　共 %d 件"%[q.gear,q.cards,extra,w.owned.size()]
	var gift:String="登入禮已領 %d／7 天"%int(game.keep.get("gift",{}).get("days",0))
	if not game.gift_now.is_empty():
		var r:Array=game.gift_now[1]
		gift="登入禮另領召喚券 %d 張、金幣 %d、鍛砂 %d"%[r[0],r[1],r[2]]
	front._line(self,sheet,"主手　%s　・　第 %d 關　%s"%[hand_name,stage,game.stage_catalog()[stage-1].name],o+Vector2(0,-219),25,638,GOLD,true)
	front._line(self,sheet,summary,o+Vector2(0,-181),21,643,CREAM)
	var detail:="收藏卡 %d 張　已配 %d 點，可免費重配"%[q.all_cards,q.points]
	if q.glow>0:detail+="　餘光 %d"%q.glow
	if not q.lost.is_empty():detail+="　未對應 %d 件"%q.lost.size()
	front._line(self,sheet,detail,o+Vector2(0,-149),20,641,grey)
	front._line(self,sheet,gift,o+Vector2(0,-118),20,641,Color(.55,.95,.72))
	var x:=-240.0
	for t in [["金幣",q.sum[0]],["鍛砂",q.sum[1]],["召喚券",q.sum[2]],["月壇",q.sum[3]]]:
		put(word(comma(int(t[1])),sheet,28,serif,GOLD),o+Vector2(x,-66))
		put(word(t[0],sheet,18,sans,grey),o+Vector2(x,-30))
		x+=160
	var leaves:=maxi(1,ceili(q.rows.size()/7.0))
	var leaf:=int(d.get("leaf",0))%leaves
	var y:=-4.0
	for r in q.rows.slice(leaf*7,leaf*7+7):
		word(str(r[0]),sheet,21,sans,CREAM,false).position=o+Vector2(-318,y)
		word("%s %s"%[comma(int(r[1])),r[2]],sheet,21,sans,grey,false).position=o+Vector2(-118,y)
		var got:=[]
		for i in 4:
			if int(r[3+i])>0:got.append("%s %s"%[comma(int(r[3+i])),["金幣","鍛砂","召喚券","月壇"][i]])
		var g:=word("＋"+"、".join(got),sheet,21,sans,Color(.55,.95,.72),false)
		g.position=o+Vector2(318-g.size.x,y)
		y+=30
	if leaves>1:button("welcome_more","btn_side",o+Vector2(-240,266),Vector2(170,60),sheet,"明細 %d／%d"%[leaf+1,leaves],21)
	button("help_from_welcome","btn_side",o+Vector2(-60,266),Vector2(170,60),sheet,"舊模式去哪",21)
	button("legacy_hand","btn_side",o+Vector2(110,266),Vector2(150,60),sheet,"看主手",22)
	if veteran:
		button("close","close",o+Vector2(332,-280),Vector2(62,62),sheet)
		button("stage","btn_main",o+Vector2(265,266),Vector2(140,64),sheet,"選關出戰",21)
	else:button("close","btn_main",o+Vector2(265,266),Vector2(140,64),sheet,"回村",24)

var small_views:Array=[]
var small_clock:=0.0

func _small_pet(id:String,at:Vector2) -> void:
	var folder:="res://art/pets/small/"+id
	var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder+"/sheet.json"))
	var cells:Array=book.cells.idle[0]
	var left:=0.0
	var right:=0.0
	var above:=0.0
	var below:=0.0
	for c in cells:
		left=maxf(left,c[5])
		right=maxf(right,c[3]-c[5])
		above=maxf(above,c[6])
		below=maxf(below,c[4]-c[6])
	var k:=60.0/maxf(left+right,above+below)
	var sprite:=Sprite2D.new()
	sprite.texture=load(folder+"/"+book.pages[0])
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.region_enabled=true
	sprite.region_filter_clip_enabled=true
	sprite.centered=false
	sprite.scale=Vector2.ONE*k
	sprite.position=at+Vector2(left-right,above-below)*(.5*k)
	sheet.add_child(sprite)
	small_views.append([sprite,cells])
	_small_pose(sprite,cells[0])

func _small_pose(sprite:Sprite2D,c:Array) -> void:
	sprite.region_rect=Rect2(c[1],c[2],c[3],c[4])
	sprite.offset=-Vector2(c[5],c[6])

func _tick_small(dt:float) -> void:
	var prev:=int(small_clock*4)
	small_clock=fmod(small_clock+dt,1.0)
	var frame:=int(small_clock*4)
	if prev==frame:return
	for entry in small_views:
		if entry[0].is_visible_in_tree():_small_pose(entry[0],entry[1][frame])

func _mates(d:Dictionary) -> void:
	var m:RefCounted=d.m
	var o:=Vector2(view.x-392,view.y*.5)
	var grey:=Color(.66,.74,.90)
	put(plate("panel",sheet,Vector2(740,640)),o)
	button("close","close",o+Vector2(334,-284),Vector2(72,72),sheet)
	var i:=0
	for t in [["pet","戰寵"],["small","小寵物"],["look","造型"]]:
		button("tab:"+t[0],"tab_on" if d.tab==t[0] else "tab_off",o+Vector2(-250+i*170,-272),Vector2(158,58),sheet,t[1],24)
		i+=1
	i=0
	if d.tab=="pet":
		put(word("帶一隻出門：幫你撿東西，你倒下時守在旁邊。不加戰力。",sheet,20,sans,grey),o+Vector2(0,-212))
		if m.own.is_empty():put(word("再玩 %d 秒，焰尾靈狐就會加入。"%maxi(1,ceili(450-float(game.keep.r20_first.get("play",0)))) if game.first.active(game) else "還沒有能跟著出門的戰寵。",sheet,24,serif),o)
		for id in m.own:
			var at:=o+Vector2(-240+(i%4)*160,-116+(i/4)*166)
			var ok:bool=m.ready(id)
			var icon_p:="res://art/pets/%s/icon.png"%id
			var has_icon:bool=ResourceLoader.exists(icon_p)
			put(plate("panel",sheet,Vector2(150,154),20),at)
			if has_icon:put(pic(icon_p,sheet,Vector2(84,84)),at+Vector2(0,-30))
			put(word(m.book.pets[id].name.get_slice("・",0),sheet,18,serif,CREAM if (ok or has_icon) else grey),at+Vector2(0,22 if has_icon else -20))
			if not ok:put(word("動作製作中" if has_icon else "還在，重畫中",sheet,18,sans,grey),at+Vector2(0,50 if has_icon else 16))
			else:button("pet:"+id,"btn_main" if m.out==id else "btn_side",at+Vector2(0,54),Vector2(118,44),sheet,"跟著你" if m.out==id else "帶牠",18)
			i+=1
	elif d.tab=="small":
		if not m.small.is_empty():put(word("這裡收藏的是從舊版帶回的小寵物。",sheet,22,sans,Color(.55,.95,.72)),o+Vector2(0,-214))
		if m.small.is_empty():put(word("這裡放舊版小寵物。跟著你戰鬥的夥伴請看「戰寵」。",sheet,26,serif),o)
		for k in m.small:
			if not m.book.small.has(k):continue
			var at:=o+Vector2(-300+(i%7)*100,-152+(i/7)*94)
			_small_pet(k,at+Vector2(0,-12))
			put(word(m.book.small[k]+("" if m.small[k]<2 else "×%d"%m.small[k]),sheet,18,sans),at+Vector2(0,32))
			i+=1
	else:
		var palette:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/coats/palette.json"))
		for id in m.book.coats:
			var portrait:=pic("res://art/coats/"+palette[id].portrait,sheet,Vector2(110,98))
			put(portrait,o+Vector2(-190+i*146,-183))
			var has:bool=id in m.coats
			var b:=button("coat:"+id if has else "none","btn_main" if m.coat==id and m.dye==0 else "btn_side",o+Vector2(-190+i*146,-96),Vector2(140,60),sheet,m.book.coats[id].name,19)
			if not has:
				b.modulate=Color(.55,.57,.66)
				portrait.modulate=b.modulate
			i+=1
		i=0
		for q in m.book.dyes:
			button("dye:%d"%i,"btn_main" if m.dye==i else "btn_side",o+Vector2(-200+i*118,-22),Vector2(110,60),sheet,q.name,20)
			i+=1
		var y:=52.0
		for q in [["head","頭冠",["銀月","燼火","夜羽"]],["back","披風",["銀月","燼火","夜羽"]],["suit","全身",["銀月劍士","熔岩戰將","幽夜鴉使"]]]:
			button("lk:%s:-1"%q[0],"btn_main" if m.on[q[0]]<0 else "btn_side",o+Vector2(-190,y),Vector2(140,60),sheet,"照裝備",20)
			for n in 3:
				var has:bool=n in m.looks[q[0]]
				var b:=button("lk:%s:%d"%[q[0],n] if has else "none","btn_main" if m.on[q[0]]==n else "btn_side",o+Vector2(-44+n*146,y),Vector2(140,60),sheet,q[2][n],20)
				if not has:b.modulate=Color(.55,.57,.66)
			y+=74
		y=-96.0
		for t in ["塗裝","染色","頭冠","披風","全身"]:
			put(word(t,sheet,24,serif),o+Vector2(-316,y))
			y+=74
		put(word("蓋在裝備外面，只換樣子，能力照身上的裝備算。暗的還沒拿到。",sheet,19,sans,grey),o+Vector2(0,266))

var field:LineEdit
func typed() -> String:
	return field.text if field and is_instance_valid(field) else ""

func _language_options()->void:
	var o:=view*.5
	put(plate("panel",sheet,Vector2(944,506)),o)
	button("locale_back","close",o+Vector2(416,-201),Vector2(72,72),sheet)
	put(word("語言",sheet,39,serif,GOLD),o+Vector2(0,-172))
	for i in L67.OPTIONS.size():
		var key:String=L67.OPTIONS[i]
		button("locale67:"+key,"btn_main" if L67.preference==key else "btn_side",o+Vector2(-192+384*(i%2),-67+108*floori(i/2.0)),Vector2(344,84),sheet,L67.TITLES[i],29)

func _settings(d:Dictionary) -> void:
	var k:Node=d.cloud
	var o:=view*.5
	var grey:=Color(.66,.74,.90)
	put(plate("panel",sheet,Vector2(1080,600)),o)
	button("close","close",o+Vector2(500,-262),Vector2(72,72),sheet)
	put(word("設定",sheet,42,serif,GOLD),o+Vector2(-440,-246))
	button("hints26","btn_side",o+Vector2(-297,-244),Vector2(165,54),sheet,"提示・"+preload("res://r26/gates.gd").preferences(game.keep).mode(),24)
	button("damage61","btn_side",o+Vector2(-98,-244),Vector2(212,54),sheet,"傷害說明　"+("開" if game.show_damage() else "關"),24)
	var y:=-173.0
	for q in [["music","音樂"],["sound","音效"]]:
		put(word(q[1],sheet,28,serif),o+Vector2(-460,y))
		button(q[0]+"_less","btn_side",o+Vector2(-370,y),Vector2(64,58),sheet,"－",30)
		put(word(str(int(d.loud[q[0]])),sheet,30,serif,GOLD),o+Vector2(-300,y))
		button(q[0]+"_more","btn_side",o+Vector2(-230,y),Vector2(64,58),sheet,"＋",30)
		y+=66
	var vb:float=float(d.get("vfx_bright",0.85))
	var vlbl:String="柔和" if vb<0.60 else "鮮明" if vb>1.00 else "標準"
	put(word("特效亮度",sheet,24,serif),o+Vector2(-460,y))
	button("vfx_less","btn_side",o+Vector2(-370,y),Vector2(56,52),sheet,"－",26)
	put(word(vlbl,sheet,22,serif,GOLD),o+Vector2(-300,y))
	button("vfx_more","btn_side",o+Vector2(-230,y),Vector2(56,52),sheet,"＋",26)
	y+=66
	var step:int=game.camera_step
	put(word("鏡頭遠近",sheet,24,serif),o+Vector2(-460,y))
	button("camera_less","btn_side",o+Vector2(-370,y),Vector2(56,52),sheet,"－",26)
	put(word(["遠","標準","近"][step],sheet,22,serif,GOLD),o+Vector2(-300,y))
	button("camera_more","btn_side",o+Vector2(-230,y),Vector2(56,52),sheet,"＋",26)
	y+=66
	if d.privacy:button("ad_privacy","btn_side",o+Vector2(-340,y),Vector2(260,54),sheet,"廣告隱私設定",22)
	button("help_from_set","btn_side",o+Vector2(-340,y+64),Vector2(260,54),sheet,"怎麼玩・舊版對照",21)
	button("policy","btn_side",o+Vector2(-423,228),Vector2(166,56),sheet,"隱私政策",22)
	button("support","btn_side",o+Vector2(-242,228),Vector2(166,56),sheet,"遊戲支援",22)
	button("report_ad","btn_side",o+Vector2(-52,228),Vector2(188,56),sheet,"檢舉廣告",22)
	button("pick_locale67","btn_side",o+Vector2(369,-232),Vector2(166,56),sheet,L67.TITLES[L67.OPTIONS.find(L67.active)]+" ▼",23)
	var R:=o+Vector2(170,0)
	if game.iron.active:
		put(word("此角色只存於本機。",sheet,29,serif,GOLD),R)
		return
	put(word("雲端備份",sheet,32,serif),R+Vector2(0,-226))
	if d.sure!="":
		var ask:Array={"up":["用這台的進度蓋掉雲端那份？","雲端那份會不見。"],"down":["換成雲端的進度？","這台現在的進度會先留一份，同一頁可以換回來。"],"erase":["刪掉雲端的備份？","刪了就拿不回來。這台的進度還在。"]}[d.sure]
		put(word(ask[0],sheet,28,serif,Color(1,.80,.45)),R+Vector2(0,-80))
		put(word(ask[1],sheet,21,sans),R+Vector2(0,-36))
		button("cloud_no","btn_side",R+Vector2(-150,60),Vector2(240,70),sheet,"不要",28)
		button("cloud_yes","btn_main",R+Vector2(150,60),Vector2(240,70),sheet,"確定",28)
		return
	if d.typing:
		put(word("輸入另一台手機給你的 24 碼換機碼",sheet,23,sans),R+Vector2(0,-120))
		field=LineEdit.new()
		field.add_theme_font_override("font",sans)
		field.add_theme_font_size_override("font_size",26)
		field.max_length=32
		field.alignment=HORIZONTAL_ALIGNMENT_CENTER
		sheet.add_child(field)
		field.size=Vector2(520,58)
		put(field,R+Vector2(0,-50))
		field.grab_focus()
		button("cloud_no","btn_side",R+Vector2(-150,50),Vector2(240,70),sheet,"返回",28)
		button("cloud_use","btn_main",R+Vector2(150,50),Vector2(240,70),sheet,"用這組碼",26)
	elif k.token=="":
		put(word("打開後，回到村子會自動備份。換手機也找得回來。",sheet,22,sans),R+Vector2(0,-150))
		put(word("沒打開就完全不連線。內容在手機上先加密，我們看不到。",sheet,19,sans,grey),R+Vector2(0,-112))
		button("cloud_start","btn_main",R+Vector2(0,-30),Vector2(330,76),sheet,"開始備份",30)
		button("cloud_type","btn_side",R+Vector2(0,60),Vector2(330,66),sheet,"我有換機碼",26)
	elif k.conflict:
		put(word("雲端和這台的進度不一樣，要用哪一份？",sheet,23,sans,Color(1,.80,.45)),R+Vector2(0,-130))
		if k.remote_time>0:put(word("雲端那份存在 "+Time.get_datetime_string_from_unix_time(k.remote_time+Time.get_time_zone_from_system().bias*60,true).substr(0,16),sheet,20,sans,grey),R+Vector2(0,-92))
		button("cloud_theirs","btn_main",R+Vector2(-160,-20),Vector2(290,74),sheet,"用雲端那份",26)
		button("cloud_mine","btn_side",R+Vector2(160,-20),Vector2(290,74),sheet,"用這台的",26)
	else:
		button("cloud_now","btn_main",R+Vector2(-160,-130),Vector2(290,70),sheet,"現在備份",27)
		button("cloud_auto","btn_side",R+Vector2(160,-130),Vector2(290,70),sheet,"自動備份：%s"%("開" if k.info.get("auto",false) else "關"),23)
		button("cloud_code","btn_side",R+Vector2(-160,-44),Vector2(290,66),sheet,"產生換機碼",23)
		button("cloud_erase","btn_side",R+Vector2(160,-44),Vector2(290,66),sheet,"刪掉雲端備份",23)
		if k.pair_code!="":
			var t:=""
			for i in 6:t+=k.pair_code.substr(i*4,4)+("-" if i<5 else "")
			put(word(t,sheet,30,serif,GOLD),R+Vector2(0,30))
	if k.can_undo() and not d.typing:button("cloud_undo","btn_side",R+Vector2(0,120),Vector2(420,62),sheet,"換回這台原本的進度",23)
	if k.note!="":put(word(k.note,sheet,21,sans,Color(.55,.95,.72)),R+Vector2(0,178))
	if not d.typing:
		button("web_open","btn_side",o+Vector2(290,236),Vector2(382,64),sheet,"匯入網頁版備份",24)
	else:put(word("版本 %s　通行碼只存在這台手機"%ProjectSettings.get_setting("application/config/version"),sheet,18,sans,grey),o+Vector2(291,246))

const RANKS:=["一般","稀有","史詩"]
func _summon(d:Dictionary) -> void:
	var s:RefCounted=d.s
	var w:RefCounted=d.w
	var o:=Vector2(view.x-392,view.y*.5)
	var grey:=Color(.66,.74,.90)
	put(plate("panel",sheet,Vector2(740,640)),o)
	button("close","close",o+Vector2(334,-284),Vector2(72,72),sheet)
	put(word("抽裝備",sheet,38,serif,GOLD),o+Vector2(-253,-270))
	var sp:=word("召喚券 %s　金幣 %s"%[comma(w.purse.ticket),comma(w.purse.gold)],sheet,21,sans,Color(.86,.80,.62),false)
	sp.position=o+Vector2(286-sp.size.x,-284)
	if d.view!="":
		_rates(d,o)
		return
	for k in ["lamp","moon"]:
		var b:Dictionary=s.book[k]
		var x:=o+Vector2(-184 if k=="lamp" else 184,0)
		var p:Array=s.pity[k]
		put(word(b.name,sheet,36,serif),x+Vector2(0,-206))
		if k=="lamp":put(pic("ic_lantern",sheet,Vector2(84,84)),x+Vector2(0,-138))
		else:
			for i in 5:      # 每抽一次亮一個，第五個滿月就是保底
				put(pic("moon_%d"%(i+3),sheet,Vector2(52,52)),x+Vector2(-120+i*60,-138)).modulate=Color.WHITE if i<p[0]+1 else Color(.35,.38,.50)
		put(word("史詩 %d%%　稀有 %d%%　一般 %d%%"%[b.rate[2],b.rate[1],b.rate[0]],sheet,22,sans),x+Vector2(0,-74))
		put(word("再抽 %d 次內必得史詩"%(int(b.sure_top)-p[0]),sheet,20,sans,Color(.55,.95,.72)),x+Vector2(0,-44))
		put(word(b.say,sheet,18,sans,grey),x+Vector2(0,-14))
		button("rates:"+k,"tab_off",x+Vector2(0,26),Vector2(190,46),sheet,"每件多少機率",18)
	var L:=o+Vector2(-184,0)
	button("lamp1","btn_main" if s.can("lamp") else "btn_side",L+Vector2(0,102),Vector2(290,66),sheet,"第一次免費，抽 1 次" if s.free else "抽 1 次　1 張券",24)
	button("lamp10","btn_main" if s.can("lamp",10) else "btn_side",L+Vector2(0,176),Vector2(290,66),sheet,"抽 10 次　10 張券",24)
	button("buy_ticket","btn_side",L+Vector2(0,248),Vector2(290,58),sheet,"%s 金幣買 1 張，剩 %d 次"%[comma(int(s.book.buy_gold)),int(s.book.buy_a_day)-s.bought],19)
	var R:=o+Vector2(184,0)
	if w.purse.moon>0:
		button("moon1","btn_main",R+Vector2(0,102),Vector2(290,66),sheet,"抽 1 次　還有 %d 次"%w.purse.moon,24)
	elif s.ads_left()<=0:put(word("今天的 %d 次看完了，明天再來"%int(s.book.ad_a_day),sheet,21,sans,grey),R+Vector2(0,102))
	elif d.ads:
		put(word("看廣告抽 1 次＋送 %d 券（剩 %d 次）"%[int(s.book.ad_tickets),s.ads_left()],sheet,18,sans),R+Vector2(0,72))
		button("watch","btn_main",R+Vector2(0,122),Vector2(290,66),sheet,"看廣告抽 1 次",24)
		button("close","btn_side",R+Vector2(0,196),Vector2(290,66),sheet,"不用",24)
	else:put(word("現在沒有廣告可以看，晚點再來。",sheet,21,sans,grey),R+Vector2(0,102))
	if d.note!="":put(word(d.note,sheet,22,sans,Color(1,.80,.45)),o+Vector2(184,262))

func _rates(d:Dictionary,o:Vector2) -> void:
	var s:RefCounted=d.s
	var b:Dictionary=s.book[d.view]
	put(word("%s　每件多少機率"%b.name,sheet,28,serif),o+Vector2(0,-220))
	var y:=-186.0
	for rank in [2,1,0]:
		var list:Array=s.pool(d.view,rank)
		word("%s %d%%　%d 件，每件 %.2f%%"%[RANKS[rank],b.rate[rank],list.size(),float(b.rate[rank])/maxi(1,list.size())],sheet,21,sans,[CREAM,Color(.62,.82,1),Color(1,.72,.34)][rank],false).position=o+Vector2(-318,y)
		var t:=word("、".join(list.map(func(i):return d.w.items[i].name)),sheet,18,sans,CREAM,false)
		t.position=o+Vector2(-318,y+30)
		t.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
		t.max_lines_visible=3
		t.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		t.set_deferred("size",Vector2(640,82))
		y+=126
	put(word("以上機率不含保底。一般為 1～3 階，兩座祭壇最高都抽到史詩。",sheet,18,sans,Color(.66,.74,.90)),o+Vector2(0,208))
	button("rates:","btn_side",o+Vector2(0,264),Vector2(200,60),sheet,"返回",24)

var draw_result:Dictionary={}

func _draw_column(w:RefCounted,id:String,at:Vector2,title:String) -> void:
	front._line(self,sheet,title,at+Vector2(0,-208),24,300,Color("c8d9ee"))
	if not w.items.has(id):
		put(pic("slot_none",sheet,Vector2.ONE*118),at+Vector2(0,-121))
		put(word("這一格還沒裝備",sheet,24,sans),at+Vector2(0,-22))
		return
	var item:Dictionary=w.items[id]
	put(pic("slot_%d"%int(item.rank),sheet,Vector2.ONE*118),at+Vector2(0,-121))
	gear_pic(w,id,at+Vector2(0,-121),94)
	front._line(self,sheet,str(item.name),at+Vector2(0,-34),27,302,w.tier_color(id),true)
	front._line(self,sheet,w.main_text(item),at+Vector2(0,4),23,304,GOLD)
	var detail:String=w.about(id)
	var body:=word("",sheet,18 if detail.length()>52 else 20,sans)
	body.position=at+Vector2(-154,29)
	body.size=Vector2(308,120)
	body.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
	body.max_lines_visible=5 if detail.length()>52 else 4
	body.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	body.text=detail

func _got(d:Dictionary) -> void:
	draw_result=d
	var list:Array=d.got
	var w:RefCounted=d.w
	var o:=Vector2(view.x-pad.x-392,view.y*.5)
	put(plate("panel",sheet,Vector2(740,640)),o)
	var one:=list.size()==1
	var ix:=0 if one else int(d.get("inspect",-1))
	if ix>=0 and ix<list.size():
		var q:Dictionary=list[ix]
		var item:Dictionary=w.items[q.id]
		var slot:String=item.slot
		var old:String=w.worn.get(slot,"")
		var part:String=PART_NAME.get(slot,slot)
		if slot in ["ring1","ring2"]:part="攻擊戒指" if slot=="ring1" else "生命戒指"
		var tag:="換成 %d 鍛砂"%q.sand if q.sand>0 else "升到 %d 星"%q.stars if q.stars>1 else "新裝備"
		front._line(self,sheet,part+"　"+tag,o+Vector2(0,-263),34,640,GOLD,true)
		var verdict:="這一格還是空的"
		var tone:=Color("9ff4d3")
		if old==q.id:
			_draw_column(w,q.id,o,"目前穿著")
			verdict="已經穿在身上，不必再換。"
		else:
			_draw_column(w,old,o+Vector2(-167,0),"目前穿著")
			_draw_column(w,q.id,o+Vector2(167,0),"本次抽到")
			if w.items.has(old):
				var diff:int=w.versus(q.id)
				verdict=["綜合評分比身上低","綜合評分差不多","綜合評分比身上高"][diff+1]
				tone=[Color("ffb89b"),CREAM,Color("9ff4d3")][diff+1]
			if not w.can_wear(q.id):verdict="目前職業不能穿，已放進背包。"
			elif not one:verdict+="，回村點「裝備」就能換上。"
		front._line(self,sheet,verdict,o+Vector2(0,176),23,650,tone)
		if not one:
			button("got_back","btn_main",o+Vector2(0,252),Vector2(288,72),sheet,"回到抽取結果",26)
			return
		if old!=q.id and w.can_wear(q.id):
			button("wear_got","btn_main",o+Vector2(-226,252),Vector2(200,68),sheet,"換上",28)
	else:
		put(word("抽到 %d 件裝備"%list.size(),sheet,34,serif,GOLD),o+Vector2(0,-268))
		put(word("點圖示，和身上的裝備比較",sheet,22,sans),o+Vector2(0,-220))
		for i in list.size():
			var q:Dictionary=list[i]
			var at:=o+Vector2(-264+(i%5)*132,-133+int(i/5)*185)
			button("got_view:%d"%i,"slot_%d"%int(q.rank),at,Vector2.ONE*112,sheet)
			buttons.back().rect=Rect2(at-Vector2(62,56),Vector2(124,166))
			gear_pic(w,q.id,at,84)
			front._line(self,sheet,w.items[q.id].name,at+Vector2(0,69),19,124,w.tier_color(q.id),true)
			var tag:="鍛砂 +%d"%q.sand if q.sand>0 else "升到 %d 星"%q.stars if q.stars>1 else "新裝備"
			front._line(self,sheet,tag,at+Vector2(0,95),18,124,Color("9ff4d3"))
	if d.more:button("again_draw","btn_side",o+Vector2(0,252),Vector2(220,64),sheet,"再抽 %d 次"%list.size(),24)
	button("summon","btn_side",o+Vector2(230,252),Vector2(200,64),sheet,"先收著" if one else "收下",24)

func _gear(d:Dictionary) -> void:
	front.gear(self,d)

func _growth(d:Dictionary) -> void:
	var p:RefCounted=d.points
	var o:=Vector2(view.x-392,view.y*.5)
	put(plate("panel",sheet,Vector2(740,640)),o)
	button("close","close",o+Vector2(334,-284),Vector2(72,72),sheet)
	put(word("成長",sheet,42,serif,GOLD),o+Vector2(-282,-270))
	put(word("%d 級"%p.level,sheet,30,serif),o+Vector2(-150,-268))
	put(word("還有 %d 點"%p.unused(),sheet,28,sans,Color(.55,.95,.72) if p.unused()>0 else Color(.66,.74,.90)),o+Vector2(20,-268))
	var y:=-204.0
	for a in p.book.attrs:
		var n:=int(p.spent.get(a.id,0))
		put(word(a.name,sheet,30,serif),o+Vector2(-300,y))
		put(word(str(n),sheet,30,serif,GOLD if n>0 else Color(.66,.74,.90)),o+Vector2(-232,y))
		var f:=TextureProgressBar.new()
		f.texture_progress=load(ART+"hp_fill.png")
		f.tint_progress=Color(1.0,.80,.42)
		f.nine_patch_stretch=true
		f.max_value=float(p.book.cap)
		f.value=n
		f.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var fr:=pic("hp_frame",sheet,Vector2(240,22))
		fr.stretch_mode=TextureRect.STRETCH_SCALE
		put(fr,o+Vector2(-76,y-14))
		sheet.add_child(f)
		f.size=Vector2(218,11)
		put(f,o+Vector2(-76,y-14))
		var now:=word(a.does+" "+str(a.unit)%(float(a.rate)*n),sheet,20,sans,CREAM if n>0 else Color(.66,.74,.90),false)
		now.position=o+Vector2(60,y-28)
		var nx:Dictionary=p.next_of(a.id)
		var tell:=word("再 %d 點：%s"%[nx.n,nx.text] if nx.size() else "做好的變化都拿到了",sheet,19,sans,Color(.66,.74,.90),false)
		tell.position=o+Vector2(-194,y+4)
		if p.unused()>0 and n<int(p.book.cap):
			var b:=button("plus:"+a.id,"btn_main",o+Vector2(306,y),Vector2(74,58),sheet,"＋",34)
			b.modulate=Color.WHITE
		y+=74
	var st:Dictionary=p.book.styles[int(d.get("style",0))]
	button("style","btn_side",o+Vector2(-212,204),Vector2(210,58),sheet,"%s流　換"%st.name,23)
	word("%s。\n點數分給%s和%s，2 比 1。"%[st.say,p.attr(st.main).name,p.attr(st.sub).name],sheet,20,sans,CREAM,false).position=o+Vector2(-92,176)
	button("regrow","btn_side",o+Vector2(-212,268),Vector2(210,56),sheet,"重來，免費",22)
	if p.level>1:button("take","btn_main",o+Vector2(168,266),Vector2(270,64),sheet,"套用這套配點",27)
	if d.get("note","")!="":put(word(d.note,sheet,22,sans,Color(.55,.95,.72)),o+Vector2(0,150))

func _gear_card(d:Dictionary,w:RefCounted,o:Vector2) -> void:
	for b in buttons:
		if b.page:b.rect=Rect2()      # 小卡開著時，後面的按不到
	var modal:=Control.new()
	modal.name="GearModal"
	modal.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sheet.add_child(modal)
	var old_sheet:=sheet
	sheet=modal
	put(plate("panel",sheet,Vector2(700,470)),o)
	var pid:String=d.get("pick",w.worn.get("mainhand",""))
	if d.card=="info" and w.items.has(pid):
		var g:Dictionary=w.items[pid]
		var is_u:bool=w.is_unid(pid)
		var tcol:Color=w.tier_color(pid)
		put(pic("slot_%d"%g.rank,sheet,Vector2(120,120)),o+Vector2(-250,-138))
		gear_pic(w,pid,o+Vector2(-250,-138),94)
		word(("未鑑定・"+PART_NAME.get(g.slot,"")) if is_u else str(g.name),sheet,28,serif,tcol,false).position=o+Vector2(-170,-198)
		var ab_s:String=w.ability_of(pid)
		var ab_info:String=("　能力：%s"%w.AB_META[ab_s].name) if (not is_u and w.AB_META.has(ab_s)) else ""
		word(PART_NAME.get(g.slot,"")+"　"+w.label(g)+ab_info,sheet,19,sans,Color(.66,.74,.90),false).position=o+Vector2(-170,-152)
		word("鑑定後顯露詞條" if is_u else w.main_text(g),sheet,23,serif,Color(1,.80,.45),false).position=o+Vector2(-170,-120)
		var body_txt:String=w.about(pid)
		if not is_u and w.affix_text(g)!="":body_txt+="\n詞條："+w.affix_text(g)
		var hi:Dictionary=w.hidden_info(pid)
		if not is_u and not hi.is_empty():
			if hi.unlocked:body_txt+="\n【隱藏能力・%s】%s"%[hi.name,hi.effect]
			else:body_txt+="\n【隱藏能力・？？？】提示：%s（%d／%d）"%[hi.hint,int(hi.cur),int(hi.need)]
		if not is_u and g.has("drop_source"):
			var reading:bool=d.get("story_of","")==pid
			button("legend_story:"+pid,"btn_side",o+Vector2(224,-182),Vector2(164,52),sheet,"看能力" if reading else "來歷與出處",20)
			if reading:
				body_txt="%s\n\n第 %d 關　%s　・　%s\n擊敗首領有機會額外取得，回村可免費鑑定。"%[g.story,int(g.drop_source.stage),g.drop_source.name,g.drop_source.boss]
		var t:=word(body_txt,sheet,18 if g.has("drop_source") else 19,sans,CREAM,false)
		t.position=o+Vector2(-310,-72)
		t.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
		t.set_deferred("size",Vector2(620,210))
		if w.can_reroll(pid) and (int(w.purse.scroll)>0 or (game.offer_ready() and w.reidentify_left()>0)):
			var left_r:int=w.reidentify_left()
			put(word("再鑑定一次，可從新舊詞條中選一組。",sheet,19,sans,GOLD),o+Vector2(0,140))
			button("nocard","btn_side",o+Vector2(-260,192),Vector2(124,58),sheet,"返回",23)
			if int(w.purse.scroll)>0:
				button("reid_scroll:"+pid,"btn_side",o+Vector2(-76,192),Vector2(222,58),sheet,"使用 1 張鑑定卷",21)
			if left_r>0 and game.offer_ready():
				button("reid_ad:"+pid,"btn_main",o+Vector2(186,192),Vector2(270,58),sheet,"看廣告　今日剩 %d／3 次"%left_r,20)
		else:
			button("nocard","btn_side",o+Vector2(0,192),Vector2(200,60),sheet,"返回",24)
	elif d.card=="fit":
		var taste:String=d.get("taste","fast")
		var list:Array=w.plan(taste)
		button("taste:fast","tab_on" if taste=="fast" else "tab_off",o+Vector2(-200,-186),Vector2(190,52),sheet,"打得快",24)
		button("taste:tough","tab_on" if taste=="tough" else "tab_off",o+Vector2(10,-186),Vector2(190,52),sheet,"撐得住",24)
		if list.is_empty():put(word("身上這套已經最好了",sheet,28,sans),o)
		var y:=-126.0
		for q in list.slice(0,5):
			put(word(PART_NAME[q.slot],sheet,21,sans,Color(.66,.74,.90)),o+Vector2(-290,y))
			if q.from!="":gear_pic(w,q.from,o+Vector2(-220,y),50)
			put(pic("mark_up",sheet,Vector2(28,28)),o+Vector2(-166,y)).rotation=PI/2
			gear_pic(w,q.to,o+Vector2(-112,y),50)
			var n:=word(w.items[q.to].name,sheet,23,serif,[CREAM,Color(.62,.82,1),Color(1,.72,.34)][w.items[q.to].rank],false)
			n.position=o+Vector2(-74,y-n.size.y*.5)
			y+=62
		if list.size()>5:put(word("還有 %d 件"%(list.size()-5),sheet,20,sans,Color(.66,.74,.90)),o+Vector2(240,y-62))
		button("nocard","btn_side",o+Vector2(-160,188),Vector2(200,60),sheet,"先不要",24)
		if list.size():button("dress:"+taste,"btn_main",o+Vector2(130,188),Vector2(260,64),sheet,"換上 %d 件"%list.size(),26)
	elif d.card=="upgrade" and w.items.has(pid):
		var g:Dictionary=w.items[pid]
		var uc:Dictionary=w.upgrade_cost(pid)
		put(word("裝備強化・追等",sheet,34,serif,GOLD),o+Vector2(0,-192))
		put(pic("slot_%d"%g.rank,sheet,Vector2(108,108)),o+Vector2(-220,-80))
		gear_pic(w,pid,o+Vector2(-220,-80),84)
		word(g.name,sheet,30,serif,[CREAM,Color(.62,.82,1),Color(1,.72,.34)][g.rank],false).position=o+Vector2(-140,-140)
		if uc.is_empty():
			word("已強化到最高等級（+%d）"%int(g.get("plus",0)),sheet,24,sans,Color(.55,.95,.72),false).position=o+Vector2(-140,-84)
		else:
			word("強化：+%d → +%d　物等：%d → %d"%[uc.cur_plus,uc.next_plus,uc.cur_level,uc.next_level],sheet,21,sans,CREAM,false).position=o+Vector2(-140,-92)
			var attr_n:="攻擊" if w.ATK.has(g.slot) else "生命"
			var before:=String.num(float(uc.cur_main)*100,2)
			var after:=String.num(float(uc.next_main)*100,2)
			if before==after and uc.cur_main!=uc.next_main:
				before=String.num(float(uc.cur_main)*100,4)
				after=String.num(float(uc.next_main)*100,4)
			word("%s加成　+%s%% → +%s%%"%[attr_n,before,after],sheet,23,serif,Color(.55,.95,.72),false).position=o+Vector2(-140,-54)
			var can:bool=w.can_upgrade(pid)
			word("花費：金幣 %s（現有 %s）　鍛砂 %s（現有 %s）"%[comma(int(uc.gold)),comma(w.purse.gold),comma(int(uc.sand)),comma(w.purse.sand)],sheet,20,sans,Color(1,.84,.48) if can else Color(1,.58,.52),false).position=o+Vector2(-296,20)
			button("up:"+pid,"btn_main" if can else "btn_side",o+Vector2(130,178),Vector2(240,64),sheet,"強化 +1",26)
		button("nocard","btn_side",o+Vector2(-150,178),Vector2(200,60),sheet,"返回",24)
	elif d.card=="forge":
		var pool:Array=w.craft_pool()
		var per:=8
		var fls:=maxi(1,ceili(pool.size()/float(per)))
		var fl:=clampi(int(d.get("fleaf",0)),0,fls-1)
		put(word("指定打造（最高史詩，不含套裝）",sheet,28,serif,GOLD),o+Vector2(0,-196))
		put(word("金幣 %s　鍛砂 %s　第 %d／%d 頁"%[comma(w.purse.gold),comma(w.purse.sand),fl+1,fls],sheet,19,sans,Color(.86,.80,.62)),o+Vector2(0,-156))
		var i:=0
		for cid in pool.slice(fl*per,(fl+1)*per):
			var cg:Dictionary=w.items[cid]
			var cc:Dictionary=w.craft_cost(cid)
			var cx:=-168.0 if i%2==0 else 168.0
			var cy:=-96.0+(i/2)*70.0
			var afford:bool=w.purse.gold>=int(cc.gold) and w.purse.sand>=int(cc.sand)
			gear_pic(w,cid,o+Vector2(cx-124,cy),52)
			word(cg.name,sheet,19,serif,[CREAM,Color(.62,.82,1),Color(1,.72,.34)][cg.rank],false).position=o+Vector2(cx-92,cy-26)
			word("%d金 %d砂"%[cc.gold,cc.sand],sheet,18,sans,Color(.75,.82,.94),false).position=o+Vector2(cx-92,4+cy)
			button("craft:"+cid,"btn_main" if afford else "btn_side",o+Vector2(cx+92,cy),Vector2(94,48),sheet,"打造",20)
			i+=1
		button("nocard","btn_side",o+Vector2(-190,192),Vector2(180,58),sheet,"返回",23)
		if fls>1:button("fleaf:%d"%posmod(fl+1,fls),"btn_side",o+Vector2(170,192),Vector2(200,58),sheet,"下一頁",23)
	else:
		var ids:Array=w.junk()
		put(word("清掉 %d 件比身上差的"%ids.size() if ids.size() else "沒有要清的",sheet,30,serif,GOLD),o+Vector2(0,-190))
		put(word("穿著的、鎖住的、傳說以上都不會動。清完可以全部買回來。",sheet,20,sans),o+Vector2(0,-146))
		var i:=0
		for id in ids.slice(0,14):
			put(pic("slot_%d"%w.items[id].rank,sheet,Vector2(76,76)),o+Vector2(-258+(i%7)*86,-76+(i/7)*84))
			gear_pic(w,id,o+Vector2(-258+(i%7)*86,-76+(i/7)*84),58)
			i+=1
		if ids.size()>14:put(word("還有 %d 件"%(ids.size()-14),sheet,20,sans,Color(.66,.74,.90)),o+Vector2(0,76))
		button("nocard","btn_side",o+Vector2(-240,188),Vector2(170,60),sheet,"先不要",24)
		if ids.size():
			button("sell:gold","btn_main",o+Vector2(-30,188),Vector2(210,62),sheet,"換 %d 金幣"%w.worth(ids,"gold"),23)
			button("sell:sand","btn_main",o+Vector2(210,188),Vector2(210,62),sheet,"換 %d 鍛砂"%w.worth(ids,"sand"),23)
	sheet=old_sheet

func _stage(d:Dictionary) -> void:
	load("res://art/r3/selection/class_stage.gd").new().mount(sheet,game.jobs[game.active_class],view,pad)
	var class_center:=(view.x-762.0+pad.x)*.5
	var profile:Control=front._plate(self,Vector2(class_center,82),Vector2(478,132),26)
	var roles:={"vanguard":"衝撞躍擊","necromancer":"骨矛召兵","storm":"連鎖落雷"}
	var row_index:=0
	for job_id in game.jobs:
		var key:String=game.wardrobe.preview_mainhand(game.jobs[job_id],game.keep.get("class_hands",{}))
		var gear_name:String=game.wardrobe.items.get(key,{}).get("name","尚未裝備")
		var desc:String="%s　%.1f m　%s　%s"%[game.jobs[job_id].name,float(game.jobs[job_id].aim_range),roles.get(job_id,""),gear_name]
		front._line(self,profile,desc,Vector2(239,31+row_index*35),21,445,GOLD if job_id==game.active_class else Color(.79,.85,.92),false)
		row_index+=1
	var o:=Vector2(view.x-392,view.y*.5)
	var grey:=Color(.66,.74,.90)
	put(plate("panel",sheet,Vector2(740,640)),o)
	button("close","close",o+Vector2(334,-284),Vector2(72,72),sheet)
	put(word("超級地獄級・切換職業" if game.iron.active else "選關卡與難度" if game.feature_open(4) else "選職業與關卡",sheet,34,serif,GOLD),o+Vector2(-130,-278))
	if not game.iron.active and game.feature_open(5) and ResourceLoader.exists(game.HALL):button("expeditions","btn_main",o+Vector2(196,-281),Vector2(162,48),sheet,"遠征",22)
	if game.jobs.size()==1:
		put(word("出戰職業：先鋒隊長（拾燈人）",sheet,21,sans,CREAM),o+Vector2(-150,-222))
	else:
		var i:=0
		for cid in game.jobs:
			button("pickclass:"+cid,"btn_main" if game.active_class==cid else "btn_side",o+Vector2(-219+i*219,-222),Vector2(206,54),sheet,str(game.jobs[cid].name),21)
			i+=1
	if game.iron.active:
		game.iron.menu.stage(self,d,o)
		return
	var st_all:Array=d.get("stages",game.stage_catalog())
	var leaf:int=int(d.get("leaf",0))%maxi(1,ceili(st_all.size()/5.0))
	var start_idx:=leaf*5
	button("pickrun:0","btn_main" if int(d.run)==0 else "btn_side",o+Vector2(-264,-158),Vector2(138,54),sheet,"照進度",20)
	if st_all.size()>5:
		button("stageleaf:%d"%(1-leaf),"tab_off",o+Vector2(252,-158),Vector2(162,48),sheet,"看第 6～%d 關"%st_all.size() if leaf==0 else "看第 1～5 關",18)
	var cur_id:int=game.next_stage()
	put(word("目前：第 %d 關 %s（開放 %d 關）"%[cur_id,str(st_all[clampi(cur_id-1,0,st_all.size()-1)].name),st_all.size()],sheet,19,sans,Color(.86,.92,1)),o+Vector2(-12,-158))
	var show_n:=mini(5,st_all.size()-start_idx)
	var gap:=minf(180.0,640.0/maxf(1.0,float(show_n)))
	var x0:=-gap*(show_n-1)*0.5
	for k in show_n:
		var idx:=start_idx+k
		var st:Dictionary=st_all[idx]
		var on:bool=int(d.run)==int(st.id)
		button("pickrun:%d"%int(st.id),"btn_main" if on else "btn_side",o+Vector2(x0+k*gap,-88),Vector2(minf(168.0,gap-10.0),62),sheet,"第%d關\n%s"%[int(st.id),str(st.name)],18)
	var cur_st:Dictionary=st_all[clampi(cur_id-1,0,st_all.size()-1)]
	put(word(str(cur_st.get("desc","")),sheet,18,sans,grey),o+Vector2(0,-38))
	if cur_st.has("sets_hint"):
		put(word("本關主掉套裝："+str(cur_st.sets_hint),sheet,18,sans,Color(1,.86,.52)),o+Vector2(0,-14))
	if game.feature_open(4):
		put(word("難度",sheet,22,serif),o+Vector2(-286,28))
		button("rift_less","btn_side",o+Vector2(-214,28),Vector2(54,48),sheet,"－",26)
		put(word("第 %d 階"%int(d.rift),sheet,24,serif,GOLD),o+Vector2(-132,28))
		button("rift_more","btn_side",o+Vector2(-50,28),Vector2(54,48),sheet,"＋",26)
		var tier:Dictionary=game.camp.j.tier(int(d.rift))
		var r_desc:String="%s　%s　通關 +%d 金幣"%[tier.name,tier.affix,tier.gold]
		put(word(r_desc,sheet,18,sans,grey),o+Vector2(158,28))
		var dr:Dictionary=d.daily
		put(plate("panel",sheet,Vector2(668,120),20),o+Vector2(0,126))
		put(word("今日挑戰：%s"%dr.name,sheet,23,serif,GOLD),o+Vector2(-120,96))
		put(word(str(dr.text),sheet,19,sans,CREAM),o+Vector2(-120,128))
		var bsec:=int(d.best)
		put(word("最佳 %d:%02d"%[bsec/60,bsec%60] if bsec>0 else "離線可挑戰",sheet,18,sans,Color(.55,.95,.72)),o+Vector2(-120,160))
		button("go_daily","btn_main",o+Vector2(214,126),Vector2(174,62),sheet,"打今日挑戰",21)
	else:
		put(word(game.next_goal(),sheet,24,sans,GOLD),o+Vector2(0,104))
	if str(d.get("note",""))!="":put(word(str(d.note),sheet,19,sans,Color(.55,.95,.72)),o+Vector2(0,204))
	var armed:=bool(game.keep.get("next_boost",false))
	var offer:bool=not armed and game.offer_ready()
	if offer:
		button("ad_boost","btn_side",o+Vector2(-164,264),Vector2(312,66),sheet,"看廣告，下一場一般關卡\n普攻和技能直擊傷害＋8%",19)
	var label:="出擊第 %d 關"%cur_id
	if armed:label+="　直擊傷害＋8%"
	button("go","btn_main",o+Vector2(164 if offer else 0,264),Vector2(414 if armed else 312,66),sheet,label,24)

func _reid(d:Dictionary) -> void:
	var o:=Vector2(view.x-392,view.y*.5)
	put(plate("panel",sheet,Vector2(740,560)),o)
	put(word("再鑑定二選一（今日廣告剩 %d／3 次）"%int(d.get("left",0)),sheet,28,serif,GOLD),o+Vector2(0,-232))
	put(plate("panel",sheet,Vector2(316,320),20),o+Vector2(-172,-10))
	put(plate("panel",sheet,Vector2(316,320),20),o+Vector2(172,-10))
	put(word("原本結果",sheet,26,serif,CREAM),o+Vector2(-172,-132))
	put(word("新鑑定結果",sheet,26,serif,Color(.55,.95,.72)),o+Vector2(172,-132))
	var oy:=-82.0
	for ln in d.get("old_lines",[]):
		word("• "+str(ln),sheet,20,sans,CREAM,false).position=o+Vector2(-310,oy)
		oy+=40
	var ny:=-82.0
	for ln in d.get("new_lines",[]):
		word("• "+str(ln),sheet,20,sans,Color(.62,1.0,.78),false).position=o+Vector2(34,ny)
		ny+=40
	button("reid_old","btn_side",o+Vector2(-172,214),Vector2(260,64),sheet,"保留原本",24)
	button("reid_new","btn_main",o+Vector2(172,214),Vector2(260,64),sheet,"換成新結果",24)

func _codex(d:Dictionary) -> void:
	var w:RefCounted=d.wardrobe
	var tab:String=str(d.get("tab","sets"))
	var o:=Vector2(view.x-392,view.y*.5)
	var grey:=Color(.66,.74,.90)
	put(plate("panel",sheet,Vector2(740,640)),o)
	button("close","close",o+Vector2(334,-284),Vector2(72,72),sheet)
	button("codex_tab:sets","tab_on" if tab=="sets" else "tab_off",o+Vector2(-240,-272),Vector2(180,50),sheet,"套裝圖鑑",24)
	button("codex_tab:looks","tab_on" if tab=="looks" else "tab_off",o+Vector2(-48,-272),Vector2(188,50),sheet,"樣式幻化",24)
	button("codex_tab:hidden","tab_on" if tab=="hidden" else "tab_off",o+Vector2(146,-272),Vector2(180,50),sheet,"隱藏能力",24)
	if tab=="sets":
		var keys:Array=w.sets_data.sets.keys()
		var skey:String=str(d.get("set_key",keys[0]))
		if not w.sets_data.sets.has(skey):skey=keys[0]
		var cur:Dictionary=w.sets_data.sets[skey]
		var have:Array=w.set_collected.get(skey,[])
		var cost:=int(w.sets_data.get("shard_cost",4))
		var shards:=int(w.purse.get("set_shard",0))
		var bonus:=int(d.get("bonus",2))
		var page_no:=keys.find(skey)/12
		var start:=page_no*12
		for i in mini(12,keys.size()-start):
			var key:String=keys[start+i]
			var at:=o+Vector2(-285+(i%6)*114,-207+(i/6)*58)
			button("codex_set:"+key,"btn_main" if key==skey else "btn_side",at,Vector2(106,50),sheet,w.sets_data.sets[key].name,22)
		var where:="、".join(cur.stages.map(func(x):return str(int(x))))
		put(word("%s　%d／8　　第 %s 關　　%s"%[cur.name,have.size(),where,cur.title],sheet,26,serif,GOLD),o+Vector2(0,-94))
		for i in cur.members.size():
			var id:String=cur.members[i]
			var at:=o+Vector2(-294+i*84,-27)
			if id in have:
				put(pic("slot_pick",sheet,Vector2(76,76)),at)
			else:
				button("codex_ex:%s:%s"%[skey,id],"slot_none",at,Vector2(76,76),sheet)
			var icon:=put(pic(w.icon(id),sheet,Vector2(62,62)),at)
			if id not in have:
				icon.modulate=Color(.78,.83,.92,.80)
				if shards>=cost:put(pic("mark_up",sheet,Vector2(25,25)),at+Vector2(25,-24))
		var hint:="全套已收齊" if have.size()==cur.members.size() else "點暗色圖示，花 %d 片換一件"%cost
		if str(d.get("note",""))!="":hint=str(d.note)
		front._line(self,sheet,"碎片 %d　　%s"%[shards,hint],o+Vector2(0,39),23,658,front.JADE)
		var tabs:=[2,4,6,0]
		for i in tabs.size():
			var part:int=tabs[i]
			button("codex_bonus:"+str(part),"tab_on" if part==bonus else "tab_off",o+Vector2(-249+166*i,92),Vector2(156,50),sheet,"來歷" if part==0 else "%d 件效果"%part,23)
		var copy:String=cur.lore if bonus==0 else cur.get("desc_"+str(bonus),cur.desc_2)
		var body:=word(copy.trim_prefix("【改變玩法】"),sheet,23,sans,CREAM,false)
		body.position=o+Vector2(-321,133)
		body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.set_deferred("size",Vector2(642,100))
		put(word("收藏 %d／%d 套　加成 +%.1f%%　上限 5%%"%[w.completed_sets().size(),keys.size(),w.set_collection_bonus()*100.0],sheet,19,sans,grey),o+Vector2(-114,268))
		if keys.size()>12:
			var other:=0 if page_no==1 else 12
			button("codex_set:"+str(keys[other]),"btn_side",o+Vector2(223,264),Vector2(224,52),sheet,"前十二套　1／2" if page_no==1 else "新十二套　2／2",21)
	elif tab=="looks":
		var lt:int=int(d.get("look_tier",7))
		var ls:String=str(d.get("look_slot","head"))
		var lp:String=str(d.get("look_pick",""))
		put(word("已解鎖外觀樣式：%d／%d 種　金幣 %s（套用幻化 50 金幣）"%[w.collected_looks_count(),w.total_tier_looks_count(),comma(w.purse.gold)],sheet,18,sans,Color(.88,.86,.64)),o+Vector2(-10,-226))
		for t_i in range(1,8):
			var tx:=-300.0+(t_i-1)*100.0
			button("codex_tier:%d"%t_i,"btn_main" if lt==t_i else "btn_side",o+Vector2(tx,-178),Vector2(94,46),sheet,"%d%s"%[t_i,w.TIER_NUM_NAME[t_i]],18)
		var slots:Dictionary={"head":"頭盔","top":"上衣","bottom":"褲甲","gloves":"護手","shoes":"靴子","back":"披風","weapon":"主手","offhand":"副手","neck":"項鍊","ring1":"右戒","ring2":"左戒","lamp":"腰燈","core":"燈芯","relic":"聖物"}
		for i in slots.size():
			var part:String=slots.keys()[i]
			button("codex_slot:"+part,"tab_on" if ls==part else "tab_off",o+Vector2(-300+i%7*100,-122+i/7*52),Vector2(94,46),sheet,slots[part],19)
		var arr:Array=w.looks_manifest.tiers.get(ls,{}).get(str(lt),[])
		var title:="%s・%s　共 %d 款"%[w.TIER_NUM_NAME[lt],slots.get(ls,ls),arr.size()]
		put(word(title,sheet,20,serif,w.TIER_COL[lt]),o+Vector2(0,-17))
		for i in arr.size():
			var lk:String=str(arr[i])
			var unl:bool=w.unlocked_looks.has(lk)
			var at:=o+Vector2(-168.0 if i%2==0 else 168.0,37.0+(i/2)*68.0)
			var gj:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/hero/gear/%s.json"%lk))
			var caption:="%s　%s"%["已收" if unl else "未收",str(gj.label)]
			button("codex_look:%s:%s"%[ls,lk],"btn_main" if lp==lk else "btn_side",at,Vector2(316,58),sheet,caption,18)
		var note:=str(d.get("note",""))
		if note.is_empty():note="收過同階、同部位的裝備，就能選一款來穿。"
		front._line(self,sheet,note,o+Vector2(0,176),20,650,front.JADE)
		if lp in arr:
			var can_t:bool=w.unlocked_looks.has(lp)
			button("transmog:%s:%s"%[ls,lp],"btn_main" if can_t else "btn_side",o+Vector2(-132,245),Vector2(282,58),sheet,"套用外觀（50 金幣）" if can_t else "還沒收過這件",20)
		button("transmog:%s:"%ls,"btn_side",o+Vector2(171,245),Vector2(204,58),sheet,"恢復原外觀",20)
	else:
		var leaf:int=int(d.get("hleaf",0))
		var per:=6
		var leaves:=maxi(1,ceili(w.hidden_list.size()/float(per)))
		leaf=clampi(leaf,0,leaves-1)
		put(word("隱藏 %d／%d　擊倒 %d／150　主線 %d／3"%[w.hidden_done.size(),w.hidden_list.size(),int(w.hidden_prog.get("kills_total",0)),int(w.hidden_prog.get("clears_total",0))],sheet,20,serif,GOLD),o+Vector2(-10,-222))
		var hy:=-174.0
		for h in w.hidden_list.slice(leaf*per,(leaf+1)*per):
			var done_h:bool=w.hidden_done.has(h.id)
			var cur_p:int=int(w.hidden_prog.get(h.track,0))
			var col:Color=Color(.55,.95,.72) if done_h else Color(.78,.82,.92)
			var title_h:String=("✓ 【%s】%s"%[h.name,h.effect]) if done_h else ("？？？　提示：%s（%d／%d）"%[h.hint,mini(cur_p,int(h.need)),int(h.need)])
			if w.items.has(h.track):title_h=str(w.items[h.track].name)+"　"+title_h
			var hl:=word(title_h,sheet,17 if w.items.has(h.track) else 19,sans,col,false)
			hl.position=o+Vector2(-330,hy)
			hl.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
			hl.set_deferred("size",Vector2(660,54))
			hy+=64
		button("codex_hleaf:%d"%posmod(leaf-1,leaves),"btn_side",o+Vector2(-186,248),Vector2(182,58),sheet,"上一頁",22)
		put(word("%d／%d"%[leaf+1,leaves],sheet,21,sans,GOLD),o+Vector2(0,248))
		button("codex_hleaf:%d"%posmod(leaf+1,leaves),"btn_side",o+Vector2(186,248),Vector2(182,58),sheet,"下一頁",22)
	if tab!="sets" and str(d.get("note",""))!="":put(word(str(d.note),sheet,19,sans,Color(.55,.95,.72)),o+Vector2(0,290))

func _help(d:Dictionary) -> void:
	var o:=view*.5
	var leaf:=int(d.get("leaf",0))%2
	put(plate("panel",sheet,Vector2(960,600)),o)
	put(word("怎麼玩與掉落物說明" if leaf==0 else "1.x 舊功能搬去哪裡了",sheet,38,serif,GOLD),o+Vector2(0,-242))
	var lines_txt:=""
	if leaf==0:
		lines_txt="• 推左邊的搖桿移動，靠近敵人就會自動打。右邊的招式按下就放，引導技要按住。\n• 打倒守鑰者才能開王門。點全圖的「帶我去」找路，推搖桿就能接手。\n• 點暫停可開回城門、換招或看技能樹。在技能樹拖曳招式就能換位。\n• 裂度越高，怪物越強，過關的金幣也越多。\n• 鍛砂是打鐵的材料。花金幣和鍛砂可以強化或打造裝備。\n• 鑑定卷能讓你在戰鬥中立刻看出裝備能力，回村鑑定則免費。\n• 青綠圈能擊碎，金圈能開箱。紅圈有陷阱，開啟才會引來敵人。\n• 獎勵廣告由你決定看不看。打怪和打造也能拿到裝備。"
	else:
		lines_txt="• 首次更新會帶入 1.x 進度。請在回村後查看裝備、戰寵、外觀和資源明細，原始存檔仍保留。\n• 到選關頁切換先鋒隊長、死靈法師或雷鳴術士。回村或暫停後點「技能」，可以帶四招和一個大招。\n• 從選關頁的「遠征」進入無盡裂隙、世界王、協力和成就。單機進度保存在這台裝置上。\n• 協力需要連線。雲端備份與換機碼在「設定」。\n• 舊版天賦、圖騰、突破與轉生的加成和資源已換算，可到「成長」重新配點，或在「裝備」強化武器和防具。"
	if game.iron.active:
		lines_txt=lines_txt.replace("雲端備份與換機碼在「設定」。","此角色只存於本機。")
	var t:=word(lines_txt,sheet,22,sans,CREAM,false)
	t.position=o+Vector2(-424,-182)
	t.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
	t.set_deferred("size",Vector2(848,360))
	button("help_next","btn_side",o+Vector2(-150,234),Vector2(240,64),sheet,"看「舊模式去哪」" if leaf==0 else "看「玩法與掉落」",22)
	button("help_back","btn_main",o+Vector2(160,234),Vector2(220,64),sheet,"返回",26)

func rect_of(id:String) -> Rect2:
	if id in ["r21_map","r21_map_close"]:return map21.rect_of(id)
	for b in buttons:
		if b.id==id:return b.rect
	return Rect2()

func _hit(p:Vector2) -> Dictionary:
	for i in range(buttons.size()-1,-1,-1):
		var b:Dictionary=buttons[i]
		if page!="" and page!="loot" and not b.page:continue
		if not b.page and not hud.visible:continue
		if not b.rect.has_area():continue
		if b.rect.has_point(p):return b
	if page.begins_with("iron") or page in ["loot","stage","gear","codex","loadout","got"]:return {}
	for i in range(buttons.size()-1,-1,-1):
		var b:Dictionary=buttons[i]
		if page!="" and not b.page:continue
		if not b.page and not hud.visible:continue
		if b.rect.has_area() and b.rect.grow(6).has_point(p):return b
	return {}

func _down(b:Dictionary,on:bool) -> void:
	if not is_instance_valid(b.node):return
	if b.tex!="":b.node.texture=load(ART+b.tex+("_down.png" if on else ".png"))
	b.node.modulate=Color(.78,.80,.88) if on else Color.WHITE
	b.node.scale=Vector2.ONE*(.955 if on else 1.0)

func _box_at(p:Vector2) -> int:
	if page!="" or not hud.visible or not is_instance_valid(game.trail.field):return -1
	if game.trail.expanded or game.trail.restoring or game.next.is_valid() or game.ad_on:return -1
	if not game.loot.is_empty() or game.fire.portal.left>0 or stick_id!=-99:return -1
	if p.distance_to(stick_at)<=114:return -1
	return game.room.chest_at(p)

func press(p:Vector2,id:int) -> void:
	_box_touch.erase(id)
	if map21.press(p,id) or game.trail.expanded:return
	if outing and outing.press(p,id):return
	var b:=_hit(p)
	if b.size():
		if b.page and guard_t>0.0 and b.id!="loadout_back":return      # 換頁 0.35 秒內防連點誤觸
		hot[id]=b
		_down(b,true)
		if b.has("slot") and (b.slot>5 or game.hero.job.skills[b.slot-1]!=""):
			pressed.emit(b.id)
		return
	if page=="" and is_instance_valid(game.trail.field) and game.mode=="room" and not game.hero.dead():
		var chest:=_box_at(p)
		if chest>=0:
			_box_touch[id]={"chest":chest,"from":p,"room":game.room.get_instance_id()}
			return
		var arrow:Control=game.energy_hud.pointer
		if is_instance_valid(arrow) and arrow.is_visible_in_tree() and p.distance_to(arrow.global_position)<48:
			game.room.following=not game.room.following
			return
	if page in ["","loot"] and hud.visible and p.x<view.x*.5 and stick_id==-99:
		stick_id=id
		flick_at=p
		flick_last=p
		flick_path=0.0
		flick_time=0.0 if page=="" and game.in_combat() and p.distance_to(stick_at)<=112 else -1.0
		_pull(p)

func _pull(p:Vector2) -> void:
	stick=((p-stick_at)/104.0).limit_length(1.0)

func move(p:Vector2,id:int) -> void:
	map21.move(p,id)
	if _box_touch.has(id) and p.distance_squared_to(_box_touch[id].from)>32.*32.:
		_box_touch.erase(id)
	if id==stick_id:
		if flick_time>=0:
			flick_path+=flick_last.distance_to(p)
			flick_last=p
		_pull(p)

func release(p:Vector2,id:int) -> void:
	if _box_touch.has(id):
		var tap:Dictionary=_box_touch[id]
		_box_touch.erase(id)
		if p.distance_squared_to(tap.from)<=32.*32. and _box_at(p)==tap.chest \
				and game.room.get_instance_id()==tap.room and _hit(p).is_empty():
			E.ui.emit("ui_tap")
			game.room.interact()
		return
	if map21.release(p,id) or game.trail.expanded:return
	if outing and outing.release(p,id):return
	if id==stick_id:
		var delta:=p-flick_at
		var length:=delta.length()
		if flick_time>=0 and flick_time<=.22 and page=="" and game.in_combat() and not game.hero.dead() and length>=88 and length>=flick_time*580 and flick_path+flick_last.distance_to(p)<=length*1.16:
			stick=delta.normalized()
			pressed.emit("dodge")
		flick_time=-1.0
		stick_id=-99
		stick=Vector2.ZERO
	if hot.has(id):
		var b:Dictionary=hot[id]
		hot.erase(id)
		_down(b,false)
		if b.has("slot"):
			if page not in ["","loot"] or not b.rect.has_point(p) or b.id=="dodge":return
			if b.slot<=5 and game.hero.job.skills[b.slot-1]=="":
				if page=="":pressed.emit("loadout")
				return
			return
		elif b.rect.grow(0 if page in ["loot","stage","gear","codex","loadout","got","r21_confirm"] or b.id in ["site26","r23_third","r23_alt"] or str(b.id).begins_with("r21_") or str(b.id).begins_with("iron_") else 24).has_point(p):
			E.ui.emit("ui_tap")
			if str(b.id).begins_with("web_"):
				web_backup.press(self,b.id)
			elif page=="loadout" and str(b.id).begins_with("preview:"):
				loadout.selected=str(b.id).get_slice(":",1)
				open("loadout",{})
				guard_t=.08
			elif page=="got" and (b.id=="got_back" or str(b.id).begins_with("got_view:")):
				var index:=-1 if b.id=="got_back" else int(str(b.id).get_slice(":",1))
				open("got",draw_result.merged({"inspect":index},true))
			elif b.id=="r21_new" and page=="home":
				open("r21_confirm")
			elif b.id=="r21_cancel" and page=="r21_confirm":
				open("home")
			elif b.id=="ritual_ok" and page=="ritual" and game.mode!="village":
				var gear_id:=str(game.shelf.get("pick",""))
				var w:RefCounted=game.wardrobe
				var had:bool=gear_id in w.worn.values()
				pressed.emit(b.id)
				if not had and gear_id!="" and gear_id in w.worn.values() and tips.is_empty():
					tip("ic_gear","已穿上「%s」"%w.items[gear_id].name)
			else:pressed.emit(b.id)

func _cancel_touch(id:int) -> void:
	_box_touch.erase(id)
	if map21.held==id:map21.held=-99
	if id==stick_id:
		stick_id=-99
		stick=Vector2.ZERO
		flick_time=-1.0
	if hot.has(id):
		_down(hot[id],false)
		hot.erase(id)
	if outing:outing.held.erase(id)

func _input(e:InputEvent) -> void:
	if game.r25.handle(e):
		get_viewport().set_input_as_handled()
		return
	if page=="loadout" and e.is_action_pressed("ui_cancel"):
		pressed.emit("loadout_back")
		get_viewport().set_input_as_handled()
		return
	if game.trail.expanded and e.is_action_pressed("ui_cancel"):
		if is_instance_valid(game.trail.field):game.trail.field.atlas.set_expanded(false)
		map21.close_map()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		var p:Vector2=e.position
		if e.canceled:_cancel_touch(e.index)
		elif e.pressed:press(p,e.index)
		else:release(p,e.index)
	elif e is InputEventScreenDrag:move(e.position,e.index)
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION:
		if e.pressed:press(e.position,-1)
		else:release(e.position,-1)
	elif e is InputEventMouseMotion and e.device!=InputEvent.DEVICE_ID_EMULATION:move(e.position,-1)

func tick(dt:float) -> void:
	if flick_time>=0.0:
		flick_time+=dt
		if flick_time>.22:flick_time=-1.0
	if return_active():front.tick_return(self,dt)
	if not small_views.is_empty():_tick_small(dt)
	guard_t=maxf(0.0,guard_t-dt)
	if root.get_viewport_rect().size!=view:
		layout()
	if not parts.has("stick_base") and game.mode in ["room","boss"]:
		_build_hud()
		layout()
	if parts.has("stick_base"):_tick_hud(dt)
	map21.tick(self)
	var crowded:bool=is_instance_valid(map21.action) and rect_of("first_wear").has_area()
	if crowded and is_instance_valid(controls.cue):controls.cue.hide()
	_tips(dt)
	prizes.tick(self,dt)
	for k in hot:      # 按住加號：越按越快
		var b:Dictionary=hot[k]
		if str(b.id).begins_with("plus:"):
			held+=dt
			if held>.40+again*.09:
				again+=1
				game.shelf.fast=1 if again<12 else 3
				pressed.emit(b.id)
			break
	if hot.is_empty():
		held=0
		again=0
		if game.shelf.has("fast"):game.shelf.erase("fast")
	line_t-=dt
	var a:=0.0 if crowded else clampf(line_t*4,0,1)
	var wide:float=parts.who.size.x+18+parts.line.size.x
	var y:=view.y-(46 if page!="home" else 176)-(220 if page=="loot" else 0)-pad.y
	var boss_line:bool=game.boss and game.boss.alive and page==""
	var fight_line:bool=game.in_combat() and not boss_line
	var left:=pad.x+294.0 if fight_line else 0.0
	var right:=view.x-(pad.x+436.0 if fight_line else 0.0)
	var fit:=clampf((right-left)/maxf(1.0,wide),.68,1.0)
	var x0:float=(left+right-wide*fit)*.5
	parts.who.scale=Vector2.ONE*fit
	parts.line.scale=Vector2.ONE*fit
	parts.who.position=Vector2(x0,y-parts.who.size.y*.5*fit)
	parts.line.position=Vector2(x0+(parts.who.size.x+18)*fit,y-parts.line.size.y*.5*fit)
	if boss_line:
		var room:float=view.x*.5-pad.x-348
		var k:=minf(1.0,room/maxf(1,parts.line.size.x))
		parts.line.scale=Vector2.ONE*k
		parts.who.position=Vector2(pad.x+26,129)
		parts.line.position=Vector2(pad.x+26,131+parts.who.size.y)
		if game.boss.state in ["tell","charge","strike"] or rect_of("r24_pick").has_area() or is_instance_valid(prizes.banner):a=0
	if fight_line or boss_line:a=0.0
	parts.who.modulate.a=a
	parts.line.modulate.a=a if page in ["","home","loot"] else 0.0
	parts.who.visible=page in ["","home","loot"]

func _bearing(v:Vector2) -> String:
	var step:=posmod(roundi(v.angle()/(PI*.25)),8)
	return ["右","右下","下","左下","左","左上","上","右上"][step]

func _boss_warning(b:Node2D,move:Dictionary) -> String:
	if move.move in ["逆鳴","鐘槌橫掃"]:
		var at:Vector2=game.room.to_px(b.start)
		var aim:Vector2=game.room.to_px(b.start+b.face)-at
		if not aim.is_zero_approx():
			if move.move=="鐘槌橫掃":return "鐘槌橫掃　繞到王的%s方"%_bearing(-aim)
			var side:Vector2=game.room.to_px(b.start+b.face.orthogonal())-at
			return "逆鳴　往%s震%d次，向%s或%s閃"%[_bearing(aim),b.beats.size(),_bearing(side),_bearing(-side)]
	return "%s　%s"%[move.move,move.evade]

func _tick_hud(dt:float) -> void:
	put(parts.stick_knob,stick_at+Vector2(stick.x,stick.y)*62)
	var hero:Node2D=game.hero
	parts.hp_fill.value=lerpf(parts.hp_fill.value,hero.hp/hero.hp_max,1-exp(-dt*14))
	var at:Vector2=game.to_screen(hero.position)
	parts.hp.position=(at+Vector2(-parts.hp.size.x*.5,14)).clamp(pad+Vector2(12,12),view-pad-parts.hp.size-Vector2(12,12))
	parts.hp.visible=not hero.dead() and game.mode in ["room","boss"] and page in ["","loot"]
	var fight:bool=game.mode in ["room","boss"]
	for k in ["pause","stick_base","stick_knob"]:parts[k].visible=fight and (page in ["","loot"])
	controls.tick(self,fight and page in ["","loot"],dt)
	game.r25.draw(self)
	parts.rail.visible=is_instance_valid(game.r25.bar) and game.r25.bar.visible
	if parts.rail.visible:parts.charge.value=game.r25.battle.energy
	parts.boss.visible=game.boss!=null and game.boss.alive and not game.boss.state in ["wait"] and fight
	if game.boss:
		var bn:String=str(game.plan.final.get("boss_name",game._foe(game.boss.kind).name))
		var warning:bool=game.boss.state in ["tell","charge"] and game.plan.final.has("guardian")
		if warning:
			var move:Dictionary=game.boss.move
			bn=_boss_warning(game.boss,move)
		if not warning and game.plan.final.has("guardian"):bn+="　%d／3"%game.boss.phase
		if parts.boss_name.get_meta("who","")!=bn:
			parts.boss_name.add_theme_color_override("font_color",Color("fff3c6") if warning else GOLD)
			parts.boss_name.add_theme_font_size_override("font_size",35 if warning else 28)
			parts.boss_name.set_meta("who",bn)
			parts.boss_name.text=bn
			parts.boss_name.reset_size()
			parts.boss_name.position.x=310-parts.boss_name.get_minimum_size().x*.5
	if game.boss:parts.boss_fill.value=lerpf(parts.boss_fill.value,game.boss.hp/game.boss.hp_max,1-exp(-dt*10))
