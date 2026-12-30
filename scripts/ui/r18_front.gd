extends RefCounted
const GOLD:=Color("f5d295")
const IVORY:=Color("fff3da")
const MIST:=Color("c8d7e7")
const JADE:=Color("93edcb")
const IRON:=Color(.55,.57,.65)
const BRONZE:=Color(.92,.83,.76)
const INK:=Color(.17,.09,.04)
const ROW:=7
const RETURN_KEY:="r18_arrived"
var pending:Dictionary={}
var banner:Control
var age:=0.0

func _plate(u:CanvasLayer,at:Vector2,size:Vector2,edge:float) -> Control:
	var panel:Control=u.plate("panel",u.sheet,size,edge)
	panel.get_child(0).self_modulate=IRON
	u.put(panel,at)
	return panel

func _line(u:CanvasLayer,parent:Node,text:String,at:Vector2,px:int,width:float,color:Color,title:=false) -> Label:
	var l:Label=u.word(text,parent,px,u.serif if title else u.sans,color)
	if l.size.x>width:
		l.add_theme_font_size_override("font_size",maxi(20,floori(px*width/l.size.x)))
		l.reset_size()
		if l.size.x>width:
			l.clip_text=true
			l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			l.size.x=width
	u.put(l,at)
	return l

func _key(u:CanvasLayer,id:String,text:String,at:Vector2,size:Vector2,px:int,main:=false,icon:="") -> TextureRect:
	var button:TextureRect=u.button(id,"btn_main" if main else "btn_side",at,size,u.sheet)
	button.self_modulate=BRONZE if main else IRON
	var inset:=minf(50.0,size.y*.64) if icon!="" and size.x>=144 else 0.0
	if inset>0.0:
		u.put(u.pic(icon,button,Vector2.ONE*inset),Vector2(16+inset*.5,size.y*.5))
	var label:=_line(u,button,text,Vector2((size.x+inset)*.5,size.y*.5-2),px,size.x-inset-(34 if inset>0.0 else 18),INK if main else IVORY,true)
	if main:label.add_theme_color_override("font_shadow_color",Color(1,.9,.6,.4))
	return button

func prepare(g:Node2D,old:Dictionary,news:Dictionary) -> void:
	pending.clear()
	if g.save_locked or g.keep.get(RETURN_KEY,false):return
	g.keep[RETURN_KEY]=true
	if old.is_empty() and news.is_empty():return
	if not g._save():
		g.keep.erase(RETURN_KEY)
		return
	if not news.is_empty():
		pending={"page":"welcome","source":"與舊版相比",
			"atk":100.0*(float(news.new_atk)/maxf(.0001,float(news.old_atk))-1.0),
			"hp":100.0*(float(news.new_hp)/maxf(.0001,float(news.old_hp))-1.0)}
	elif g.camp.peak>0:
		var peak:Dictionary=g.camp.j.view(g.keep.r15)
		pending={"page":"home","source":"巔峰 %d 加成"%int(peak.rank),"atk":peak.attack,"hp":peak.hp}
	elif g.points.level>1:
		var base:Dictionary=g.growth.sources.get("lv:base",{})
		if base.has("atk.power") and base.has("hp"):
			pending={"page":"home","source":"%d 級加成"%int(g.points.level),
				"atk":100.0*(float(base["atk.power"][1])-1.0),"hp":100.0*(float(base.hp[1])-1.0)}

func close_banner() -> void:
	if not is_instance_valid(banner):return
	banner=null
	if age>0.0:pending.clear()

func show_return(u:CanvasLayer) -> void:
	if pending.is_empty() or u.page!=pending.page:return
	age=0.0
	var x:float=u.pad.x+217
	banner=_plate(u,Vector2(x,116 if u.page=="welcome" else 316),Vector2(384,188),36)
	banner.name="ReturnStrength"
	banner.modulate.a=0.0
	u.put(u.pic("ic_grow",banner,Vector2(58,68)),Vector2(60,54))
	_line(u,banner,"變強了",Vector2(190,44),37,214,GOLD,true)
	_line(u,banner,pending.source,Vector2(190,88),22,268,MIST)
	for i in 2:
		var caption:String=["攻擊","生命"][i]
		var amount:float=pending[["atk","hp"][i]]
		var l:=_line(u,banner,"%s +%.1f%%"%[caption,amount],Vector2(108+168*i,135),25,162,JADE,true)
		l.name=["AttackGain","HealthGain"][i]

func tick_return(u:CanvasLayer,dt:float) -> void:
	if not is_instance_valid(banner):return
	if age<.60 and age+dt>=.60:
		var g:Node2D=u.game
		g.fx.reveal_pillar(g.hero.spot,Color(.98,.74,.35)*g._vfx_bright(),1.45,1.15)
		E.ui.emit("card_pick")
	age+=dt
	banner.modulate.a=smoothstep(.15,.55,age)*(1.0-smoothstep(3.68,4.1,age))
	banner.get_node("AttackGain").modulate.a=smoothstep(.57,.85,age)
	banner.get_node("HealthGain").modulate.a=smoothstep(.81,1.1,age)
	if age>=4.1:
		banner.queue_free()
		close_banner()

var trip:Dictionary={}

func _level_stats(g:Node2D) -> Dictionary:
	var stats:Dictionary=g.growth.sources.get("lv:base",{})
	return {"level":g.points.level,"base":float(stats.get("atk.power",["x",1.0])[1]),
		"part":g.points.part,"pets":g.mates.own.size(),"items":g.wardrobe.owned.size()}

func start_trip(g:Node2D) -> void:
	trip=_level_stats(g)

func goal(g:Node2D) -> Array:
	if g.mode=="village" and g.intro.pending(g):return g.intro.goal(g)
	if g.mode=="village" and g.keep.has("return21"):
		var energy:=clampi(int(g.keep.return21.map.energy),0,100)
		if g.keep.return21.map.get("revision")==2:
			var m:Dictionary=g.keep.return21.map
			var bag:Dictionary=g.keep.get("r26",{}).get("gates",{}).get(str(int(m.stage)),{})
			var rows:Array=bag.get("specs",[])
			var got:=rows.filter(func(row):return row.taken).size()
			if bag.get("bypass",false) or (got==rows.size() and got>0):return ["回戰場，進王門挑戰首領",1,1]
			return ["回戰場，打倒守鑰者拿王門碎片",got,maxi(1,rows.size())]
		return ["回戰場，挑戰首領" if energy==100 else "回戰場，打怪集滿能量",energy,100]
	if g.iron.active:
		var n:int=g.iron.run.clears
		for level in [3,6,10]:
			if n<level and not g.iron.profile.medals.has(str(level)):
				return ["通過第 %d 關，永久提升%s"%[level,{3:"生命",6:"攻擊",10:"技能傷害"}[level]],n,level]
		return ["一條命挑戰十關",n,10]
	if not g.feature_open(1):
		return ["打倒第一隻王，學會"+str(g.skill_book()[2].name) if not g.skill_slot_open(3) else "打倒第一隻王，回村探險",0,1]
	if g.first.active(g) and g.mates.own.is_empty():
		var sec:=clampi(floori(float(g.keep.r20_first.get("play",0))),0,449)
		if sec>=360:return ["再玩 %d 秒，焰尾靈狐加入"%(450-sec),sec,450]
	if not g.feature_open(2):
		return ["再過 1 關，解鎖死靈法師" if g.jobs.has("necromancer") else "再過 1 關，就能自己選關",g.home_lamp,2]
	if g.points.level<5:return ["升到 5 級，帶四招上場",g.points.level,5]
	if g.points.level<8:return ["升到 8 級，學會大招",g.points.level,8]
	for step in [3,4,5]:
		if not g.feature_open(step):return ["再過 1 關，解鎖"+["召喚","今日挑戰","遠征"][step-3],g.home_lamp,step]
	var w:RefCounted=g.wardrobe
	var current:Array=[]
	for key in w.stage_sets(g.next_stage()):
		var suit:Dictionary=w.sets_data.sets[key]
		var have:int=w.set_collected.get(key,[]).size()
		var need:int=suit.members.size()
		if have>=need or (not current.is_empty() and have<=current[1]):continue
		current=["再收 %d 件，集齊「%s」套裝"%[need-have,suit.name],have,need]
	if not current.is_empty():return current
	var tasks:int=g.daily_done_count()
	if tasks<3:
		var logbook:Dictionary=g.keep.dgoals
		if "boss" not in logbook.done:return ["今天打倒一隻王，領 500 金幣",0,1]
		if "kills" not in logbook.done:return ["今天打倒 30 隻怪，領 300 金幣",int(logbook.kills),30]
		return ["完成今日挑戰，領 400 金幣",0,1]
	if g.points.level<g.points.TOP:
		var pct:=clampi(floori(100.0*g.points.part/(.35+.016*g.points.level)),0,99)
		return ["升到 %d 級，再拿一點成長點數"%(g.points.level+1),pct,100]
	return ["今天的三個目標都完成了",tasks,3]

func _goal_panel(u:CanvasLayer,left:float,right:float,caption:String) -> void:
	var width:=minf(616.0,right-left-690.0)
	var panel:=_plate(u,Vector2(left+width*.5,98),Vector2(width,162),30)
	var aim:=goal(u.game)
	_line(u,panel,caption,Vector2(width*.5,34),23,width-60,MIST)
	_line(u,panel,aim[0],Vector2(width*.5,80),32,width-52,GOLD,true)
	var gauge:=Vector2((width-104)*.5,124)
	var frame:TextureRect=u.pic("hp_frame",panel,Vector2(width-160,26))
	frame.stretch_mode=TextureRect.STRETCH_SCALE
	u.put(frame,gauge)
	var fill:=TextureProgressBar.new()
	fill.texture_progress=load("res://art/ui/hp_fill.png")
	fill.nine_patch_stretch=true
	fill.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fill.max_value=float(aim[2])
	fill.value=float(aim[1])
	panel.add_child(fill)
	fill.size=Vector2(frame.size.x*.90,14)
	u.put(fill,gauge)
	_line(u,panel,"%d／%d"%[aim[1],aim[2]],Vector2(width-73,124),22,94,IVORY)

func _strength(g:Node2D) -> String:
	var now:=_level_stats(g)
	var before:int=trip.get("level",now.level)
	var growth:=100.0*(float(now.base)-float(trip.get("base",now.base)))
	if growth>.001:
		var levels:="%d 級升到 %d 級"%[before,now.level] if before<now.level else "%d 級"%now.level
		return "%s　攻擊和生命加成各增加 %.1f%%"%[levels,growth]
	var new_items:=int(now.items)-int(trip.get("items",now.items))
	if new_items>0:return "帶回 %d 件新裝備，回村就能換上。"%new_items
	var part:=maxf(0.0,float(now.part)-float(trip.get("part",now.part)))
	if part>0:return "升級進度增加 %.1f%%，目前 %d 級。"%[100.0*part/(.35+.016*before),now.level]
	return "目前 %d 級，這次等級不變。"%now.level

func result(u:CanvasLayer,data:Dictionary) -> Vector2:
	var g:Node2D=u.game
	var o:=Vector2(minf(u.view.x*.66,u.view.x-u.pad.x-402),u.view.y*.5)
	_plate(u,o,Vector2(760,660),40)
	var title:String="打倒首領" if data.title=="封住了" else data.title
	_line(u,u.sheet,title,o+Vector2(0,-273),41,670,GOLD,true)
	var lines:=str(data.text).split("\n")
	for i in lines.size():
		var total:=i==lines.size()-1
		_line(u,u.sheet,lines[i],o+Vector2(0,-217+i*36),26 if total else 22,676,IVORY if total else MIST,total)
	_line(u,u.sheet,_strength(g),o+Vector2(0,-99),26,672,JADE,true)
	var ahead:="下一步　"+str(goal(g)[0])
	if data.has("destination64"):ahead="下一站　"+str(data.destination64)
	elif data.get("id","")=="checkpoint64":ahead="裝備和進度都在，滿血再出發"
	_line(u,u.sheet,ahead,o+Vector2(0,-54),28,672,GOLD,true)
	var note:=str(data.get("note","")).replace("；","　")
	if g.mates.own.size()>int(trip.get("pets",g.mates.own.size())) and g.mates.out=="fire_fox":
		note="焰尾靈狐加入，會幫你撿東西。　"+note
	if not note.is_empty():
		var size:=17 if note.length()>120 else 18 if note.length()>86 else 20
		var text:Label=u.word("",u.sheet,size,u.sans,IVORY)
		text.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
		text.position=o+Vector2(-337,-23)
		text.size=Vector2(674,125)
		text.text=note
		text.clip_text=true
		text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return o

func home(u:CanvasLayer) -> void:
	var g:Node2D=u.game
	if g.intro.pending(g):
		g.intro.show_home(g)
		return
	var w:RefCounted=g.wardrobe
	var left:float=u.pad.x+24.0
	var right:float=u.view.x-left
	var bottom:float=u.view.y-25.0
	var job:String=g.hero.job.get("name","先鋒隊長")
	var caption:="%s　%d 級"%[job,g.points.level]
	if g.iron.active:caption="孤燈守誓者　"+caption
	if g.camp.peak>0:caption+="　巔峰 %d"%g.camp.peak
	_goal_panel(u,left,right,caption)
	var purse:=_plate(u,Vector2(right-414,56),Vector2(522,78),24)
	_wallet(u,purse,Vector2(42,39),161)
	_line(u,purse,"鑑定卷 %d"%int(w.purse.get("scroll",0)),Vector2(425,39),22,155,MIST)
	_key(u,"set","設定",Vector2(right-68,56),Vector2(136,76),26)
	var on:Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/home.json")).buttons.filter(func(b):return b.on)
	var resume:bool=g.keep.has("return21")
	var stage:int=clampi(int(g.keep.return21.map.get("stage",1)),1,10) if resume else g.next_stage()
	var destination:String=g.stage_catalog()[stage-1].name
	var launch:TextureRect=u.button("r21_return" if resume else "go","btn_main",Vector2(right-161,bottom-56),Vector2(322,112),u.sheet)
	launch.self_modulate=BRONZE
	var title:=_line(u,launch,"回戰場" if resume else on[0].text,Vector2(161,34),40,234,INK,true)
	title.add_theme_color_override("font_shadow_color",Color(1,.9,.6,.4))
	var subtitle:=_line(u,launch,"第 %d 關　%s"%[stage,destination],Vector2(161,78),28,260,IVORY)
	subtitle.add_theme_color_override("font_outline_color",Color("25150c"))
	subtitle.add_theme_constant_override("outline_size",6)
	if g.feature_open(1) or g.keep.has("r22"):
		_key(u,"town","回村子",Vector2(right-101,bottom-251),Vector2(202,74),26,false,"ic_lantern")
	if resume:
		_key(u,"r21_new","另開新局",Vector2(right-101,bottom-164),Vector2(202,76),26)
	elif g.feature_open(2):
		var options:="職業・關卡・挑戰・遠征" if g.feature_open(5) else "職業・關卡・挑戰" if g.feature_open(4) else "職業・關卡"
		if g.iron.active:options="切換職業"
		_key(u,"stage",options,Vector2(right-161,bottom-164),Vector2(322,76),25)
	var pitch:=minf(200.0,(right-left-336.0)/4.0)
	var x:=right-336.0-pitch*.5
	var icons:={"gear":"ic_gear","growth":"ic_grow","summon":"ticket","mates":"res://art/pets/fire_fox/icon.png"}
	for row in on.slice(1):
		if row.id=="stage" or g.points.level<int(row.get("from",1)):continue
		if row.get("need","")=="summon" and not g.summon_open():continue
		if row.get("need","")=="mates" and g.mates.own.is_empty() and g.mates.small.is_empty() and g.mates.coats.size()<2 and g.points.level<10:continue
		var label:String="抽裝備" if row.id=="summon" else row.text.replace("　","")
		if row.id=="growth" and g.points.unused()>0:label+=" +%d"%g.points.unused()
		_key(u,row.id,label,Vector2(x,bottom-54),Vector2(pitch-14,88),30,false,icons.get(row.id,""))
		x-=pitch

func _wallet(u:CanvasLayer,parent:Node,origin:Vector2,pitch:float) -> void:
	var purse:Dictionary=u.game.wardrobe.purse
	for i in 2:
		var at:=origin+Vector2(i*pitch,0)
		u.put(u.pic(["coin","sand"][i],parent,Vector2(42,42)),at)
		_line(u,parent,u.comma(int(purse[["gold","sand"][i]])),at+Vector2(pitch*.5+4,0),24,pitch-46,GOLD)

func gear(u:CanvasLayer,d:Dictionary) -> void:
	var w:RefCounted=d.wardrobe
	var o:=Vector2(u.view.x-u.pad.x-424,u.view.y*.5)
	if d.get("card","")=="forge":
		u._gear_card(d,w,o)
		return
	var panel:=_plate(u,o,Vector2(808,680),46)
	_line(u,panel,"裝備",Vector2(84,53),38,110,GOLD,true)
	_wallet(u,panel,Vector2(231,54),168)
	_line(u,panel,"鑑定卷 %d"%int(w.purse.get("scroll",0)),Vector2(621,54),22,172,MIST)
	u.button("close","close",o+Vector2(347,-286),Vector2(66,66),u.sheet)
	var only:String=d.get("slot","")
	var pick:String=d.get("pick",w.worn.get("mainhand",""))
	_slots(u,w,o,only)
	_inventory(u,w,o,d,only,pick)
	if w.items.has(pick):
		_item(u,w,o,pick)
	else:
		_line(u,u.sheet,"點選裝備查看能力",o+Vector2(202,-134),26,330,MIST)
	var keys:Array=[["undress","換回原裝",true] if w.can_undress() else ["fit","一鍵配裝",true],
			["restore","全部買回",false] if w.can_restore() else ["junk","一鍵清理",false],
			["id_all","全部鑑定",true] if w.unid_list().size()>0 else ["codex","套裝與樣式",false],
			["forge","指定打造",false]]
	if u.game.mode=="village" and u.game.camp.unlocked(u.game):
		keys.append(["camp:"+pick,"裂隙鍛堂",false])
	var pitch:=750.0/keys.size()
	for i in keys.size():
		var info:Array=keys[i]
		_key(u,info[0],info[1],o+Vector2((i+.5)*pitch-375,282),Vector2(pitch-14,68),23,info[2])
	if d.get("card","")!="":
		u._gear_card(d,w,o)
	elif d.get("note","")!="":
		var nw:=minf(420.0,o.x-444.0-u.pad.x)
		var notice:=_plate(u,Vector2(u.pad.x+20+nw*.5,u.view.y-76),Vector2(nw,110),24)
		var body:Label=u.word(str(d.note),notice,21,u.sans,JADE)
		body.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
		body.max_lines_visible=2
		body.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		body.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		body.position=Vector2(15,13)
		body.size=Vector2(nw-30,84)

func _slots(u:CanvasLayer,w:RefCounted,o:Vector2,only:String) -> void:
	var parts:=["mainhand","helm","guard","cloak","lamp","offhand","gloves","belt","boots","relic"]
	var extra:=["amulet","ring1","ring2","core"]
	if w.owned.any(func(k):return w.items[k].slot in extra):parts.append_array(extra)
	for i in parts.size():
		var slot:String=parts[i]
		var at:=o+Vector2(-338+(i%5)*81,(-207+(i/5)*81) if parts.size()>10 else (-182+(i/5)*100))
		var id:String=w.worn.get(slot,"")
		var empty:bool=not w.items.has(id)
		var slot_tex:String="none_"+slot if slot not in ["lamp","relic"] and slot not in extra else "slot_none"
		if not empty:slot_tex="slot_%d"%w.items[id].rank
		u.button("slot:"+slot,slot_tex,at,Vector2(68,68),u.sheet)
		if slot==only:u.put(u.pic("slot_pick",u.sheet,Vector2(78,78)),at).modulate.a=.84
		if not empty:u.gear_pic(w,id,at,57)
		elif slot_tex=="slot_none":
			var empty_icon:TextureRect=u.pic(w.slot_icon(slot),u.sheet,Vector2(48,48))
			empty_icon.modulate=Color(.72,.81,.94,.62)
			u.put(empty_icon,at)

func _inventory(u:CanvasLayer,w:RefCounted,o:Vector2,d:Dictionary,only:String,pick:String) -> void:
	var bag:Array=w.bag(only)
	bag.sort_custom(func(a,b):return w.FIT.score(w.items[a],{})>w.FIT.score(w.items[b],{}))
	var leaves:=maxi(1,ceili(bag.size()/float(ROW*2)))
	var leaf:=clampi(int(d.get("leaf",0)),0,leaves-1)
	var caption:String="背包" if only=="" else u.PART_NAME[only]
	_line(u,u.sheet,"%s　%d 件"%[caption,bag.size()],o+Vector2(-283,21),25,182,GOLD,true)
	if not only.is_empty():
		_key(u,"slot:","看全部",o+Vector2(-121,21),Vector2(122,48),21)
	elif w.unid_list().size()>0:
		_line(u,u.sheet,"待鑑定 %d"%w.unid_list().size(),o+Vector2(-107,21),21,146,JADE)
	if leaves>1:
		if leaf>0:_key(u,"leaf:%d"%(leaf-1),"上一頁",o+Vector2(96,21),Vector2(112,48),21)
		_line(u,u.sheet,"%d／%d"%[leaf+1,leaves],o+Vector2(206,21),21,90,MIST)
		if leaf+1<leaves:_key(u,"leaf:%d"%(leaf+1),"下一頁",o+Vector2(316,21),Vector2(112,48),21)
	if bag.is_empty():_line(u,u.sheet,"還沒拿到這個部位的裝備",o+Vector2(0,146),25,600,MIST)
	var i:=0
	for id in bag.slice(leaf*ROW*2,(leaf+1)*ROW*2):
		var at:=o+Vector2(-324+(i%ROW)*108,98+(i/ROW)*95)
		u.button("item:"+id,"slot_%d"%w.items[id].rank,at,Vector2(82,82),u.sheet)
		if id==pick:u.put(u.pic("slot_pick",u.sheet,Vector2(94,94)),at).modulate.a=.8
		u.gear_pic(w,id,at,68)
		if not w.worn.values().has(id):
			var diff:int=w.versus(id)
			if diff!=0:u.put(u.pic("mark_up" if diff>0 else "mark_down",u.sheet,Vector2(25,25)),at+Vector2(30,-28))
		if w.locked.has(id):u.put(u.pic("ic_lock",u.sheet,Vector2(25,27)),at+Vector2(-28,-28))
		i+=1

func _item(u:CanvasLayer,w:RefCounted,o:Vector2,id:String) -> void:
	var g:Dictionary=w.items[id]
	var on:bool=w.worn.values().has(id)
	var unid:bool=w.is_unid(id)
	var name_:String=("未鑑定・"+u.PART_NAME.get(g.slot,"")) if unid else str(g.name)
	var at:=o+Vector2(207,-225)
	_line(u,u.sheet,name_,at,28,340,w.tier_color(id),true)
	var ab:String=w.ability_of(id)
	var tag:String="・"+w.AB_META[ab].name if (not unid and w.AB_META.has(ab)) else ""
	_line(u,u.sheet,w.label(g)+tag,at+Vector2(0,38),22,338,JADE if on else MIST)
	var main:String="鑑定後可穿戴" if unid else w.main_text(g)
	_line(u,u.sheet,main,at+Vector2(0,72),24,339,GOLD,true)
	var body:Label=u.word(w.about(id) if not unid else "回村就能免費鑑定。",u.sheet,20,u.sans,IVORY)
	body.position=at+Vector2(-170,94)
	body.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
	body.max_lines_visible=2
	body.add_theme_constant_override("line_spacing",0)
	body.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	body.size=Vector2(340,57)
	var cy:=at+Vector2(0,179)
	if unid:
		_key(u,"id_one:"+id,"免費鑑定" if u.game.mode=="village" else "鑑定",cy+Vector2(-88,0),Vector2(164,56),23,true)
	else:
		if not on and w.can_wear(id):
			_key(u,"put:"+id,"穿上",cy+Vector2(-132,0),Vector2(76,56),23,true)
		else:
			_line(u,u.sheet,"已穿" if on else "他職",cy+Vector2(-132,0),22,76,JADE if on else MIST)
		if not w.upgrade_cost(id).is_empty():
			_key(u,"upgrade","強化",cy+Vector2(-44,0),Vector2(76,56),23,on)
		elif not g.has("look_only"):_line(u,u.sheet,"滿級",cy+Vector2(-44,0),21,76,MIST)
	_key(u,"info:"+id,"詳情",cy+Vector2(44,0),Vector2(76,56),23)
	_key(u,"lock:"+id,"解鎖" if w.locked.has(id) else "鎖定",cy+Vector2(132,0),Vector2(76,56),23)


const LINKS:={
	"policy":"https://mars-tw.github.io/crackveil-vanguard/privacy.html",
	"support":"https://mars-tw.github.io/crackveil-vanguard/support.html",
	"report_ad":"https://mars-tw.github.io/crackveil-vanguard/support.html"
}

func open_link(id:String) -> void:
	if not LINKS.has(id):return
	var url:String=LINKS[id]
	if DisplayServer.get_name()=="headless" or OS.is_debug_build() or not OS.has_feature("mobile") or OS.has_feature("web") or OS.has_feature("qa") or ProjectSettings.has_setting("autoload/MarsLab") or ResourceLoader.exists("res://LabHost.tscn") or OS.get_cmdline_user_args().size()>0 or not OS.has_feature("release"):
		print(url)
		return
	if OS.shell_open(url)!=OK:
		print(url)
