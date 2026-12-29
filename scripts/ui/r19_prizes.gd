extends RefCounted
const AMBER:=Color("ffd579")
const MINT:=Color("9df6cf")
const GLOW:="res://art/fx/glow.png"
var lines:Array=[]
var elapsed:=0.0
var gleam:TextureRect
var queue:Array=[]
var banner:Control
var age:=0.0
var shine:TextureRect
var detail:Label
var card:RefCounted
var nameplate:Array[Label]=[]

func priority(result:Dictionary) -> int:
	var tier:=int(result.get("tier_num",0))
	var score:=tier*2+int(bool(result.get("top",false)))
	if tier>=7:score+=40
	if str(result.get("set",""))!="":score+=20
	return score

func leave_page() -> void:
	lines.clear()
	nameplate.clear()
	card=null
	gleam=null
	elapsed=0.0

func identify(u:CanvasLayer,d:Dictionary) -> void:
	var r:Dictionary=d.ritual
	var w:RefCounted=d.wardrobe
	var o:=Vector2(u.view.x-u.pad.x-398,u.view.y*.5)
	var key:String=r.key
	var top:bool=r.get("top",false)
	var sk:=str(r.get("set",""))
	var suit:bool=sk!=""
	var dark:bool=int(r.tier_num)>=7
	var col:Color=w.tier_color(key)
	var accent:=MINT if suit and not dark else AMBER if top else col.lightened(.28)
	u.put(u.plate("panel",u.sheet,Vector2(740,640)),o)
	u.put(u.pic("ribbon",u.sheet,Vector2(530,74)),o+Vector2(0,-251))
	var title:="鑑定完成" if not top else "頂級鑑定"
	if dark:title="暗金套裝" if suit else "暗金裝備"
	elif suit:title="套裝鑑定"
	if int(r.get("total",1))>1:title="鑑定 %d 件　頂級 %d 件"%[r.total,r.top_count]
	u.front._line(u,u.sheet,title,o+Vector2(0,-251),35,410,accent,true)
	var origin:=o+Vector2(-231,-130)
	gleam=u.put(u.pic(GLOW,u.sheet,Vector2(305,228)),origin)
	gleam.modulate=accent
	var frame:Control=u.put(u.pic("slot_pick",u.sheet,Vector2(148,148)),origin)
	var face:Control=u.gear_pic(w,key,origin,122)
	if suit or dark:
		if suit:frame.modulate=Color("b7ffdd")
		card=preload("res://scripts/run/u61_loot_card.gd").new()
		card.build(u,origin,frame,face,load(w.icon(key)),suit)
	var ab:String=r.get("ability","")
	var ability:String="　"+str(w.AB_META[ab].name) if w.AB_META.has(ab) else ""
	var details:Dictionary=w.sets_data.sets.get(sk,{})
	var lift:=18. if not details.is_empty() else 0.
	nameplate.append(u.front._line(u,u.sheet,str(r.name),o+Vector2(90,-155-lift),33,444,accent,true))
	nameplate.append(u.front._line(u,u.sheet,str(r.tier_name)+"　"+u.PART_NAME.get(w.items[key].slot,"")+ability,o+Vector2(90,-102-lift),26,434,u.CREAM))
	if not details.is_empty():
		var note:="%s　已收集 %d／%d 件"%[details.name,w.set_collected.get(sk,[]).size(),details.members.size()]
		nameplate.append(u.front._line(u,u.sheet,note,o+Vector2(90,-79),23,434,MINT))
	if card:
		for label in nameplate:label.modulate.a=0.
	var y:=-28.0
	for text in r.get("affixes",[]):
		var label:Label=u.front._line(u,u.sheet,str(text),o+Vector2(0,y),27,604,AMBER if top else MINT,true)
		label.modulate.a=0
		lines.append(label)
		y+=36
	var hint:String=r.get("hidden_hint","")
	if not hint.is_empty():
		var l:Label=u.word("隱藏能力　"+hint,u.sheet,21,u.sans,Color("dccbff"),false)
		l.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
		l.position=o+Vector2(-302,y-12)
		l.set_deferred("size",Vector2(604,82))
		l.modulate.a=0
		lines.append(l)
	if r.get("unsaved",false):
		u.front._line(u,u.sheet,"尚未存檔，請保留遊戲並確認可用空間。",o+Vector2(0,202),20,630,AMBER)
	var action_label:="收下並查看"
	if u.game.mode!="village":
		action_label="穿上再繼續" if w.can_wear(key) and w.versus(key)>0 else "收進背包"
	u.button("ritual_ok","btn_main",o+Vector2(0,254),Vector2(286,68),u.sheet,action_label,27)

func complete(u:CanvasLayer,info:Dictionary) -> void:
	queue.append({"name":info.name+"　全套到齊","sub":"獲得稱號　"+str(info.title),"color":MINT,"items":info.members})
	_show(u)

func gold(u:CanvasLayer,key:String) -> void:
	var item:Dictionary=u.game.wardrobe.items[key]
	queue.append({"name":"暗金掉落","sub":str(item.name),"color":AMBER,"items":[key]})
	_show(u)

func _show(u:CanvasLayer) -> void:
	if is_instance_valid(banner) or queue.is_empty():return
	var a:Dictionary=queue.pop_front()
	var suit:bool=a.items.size()>1
	age=0.0
	banner=u.plate("panel",u.root,Vector2(386,170 if suit else 132),30)
	banner.name="SetComplete" if suit else "DarkGold"
	banner.position=Vector2(u.pad.x+26,150 if suit or u.page=="home" else 132)
	banner.modulate.a=0.0
	shine=u.put(u.pic(GLOW,banner,Vector2(345,142)),Vector2(193,65))
	shine.modulate=a.color
	if suit:
		E.ui.emit("card_pick")
		for i in a.items.size():
			u.put(u.pic(u.game.wardrobe.icon(a.items[i]),banner,Vector2(40,40)),Vector2(49+41*i,83))
		u.front._line(u,banner,a.name,Vector2(193,35),30,348,a.color,true)
		detail=u.front._line(u,banner,a.sub,Vector2(193,130),24,342,u.CREAM)
	else:
		u.put(u.pic(u.game.wardrobe.icon(a.items[0]),banner,Vector2(86,90)),Vector2(64,66))
		u.front._line(u,banner,a.name,Vector2(235,42),31,248,a.color,true)
		detail=u.front._line(u,banner,a.sub,Vector2(235,87),23,253,u.CREAM)
	detail.modulate.a=0

func tick(u:CanvasLayer,dt:float) -> void:
	if is_instance_valid(gleam):
		elapsed+=dt
		var reveal:=elapsed
		if card:
			card.advance(elapsed)
			for label in nameplate:label.modulate.a=smoothstep(.39,.62,elapsed)
			reveal=maxf(0.,elapsed-.45)
		gleam.modulate.a=(.24+.62*(1.0-smoothstep(.08,.68,reveal)))*u.game._vfx_bright()
		for i in lines.size():
			lines[i].modulate.a=smoothstep(.12+i*.15,.32+i*.15,reveal)
	if not is_instance_valid(banner):return
	banner.visible=u.page in ["","home","loot"] and not u.game.trail.expanded
	if u.game.mode in ["room","boss"]:
		var w:float=u.view.x*.5-u.pad.x-352
		var h:float=u.view.y-u.pad.y-552
		banner.scale=Vector2.ONE*minf(1,minf(w/banner.size.x,h/banner.size.y))
		banner.position=Vector2(u.pad.x+24,20)
	age+=dt
	banner.modulate.a=smoothstep(0,.16,age)*(1-smoothstep(2.35,2.78,age))
	detail.modulate.a=smoothstep(.23,.47,age)
	shine.modulate.a=(.14+.54*(1-smoothstep(.06,.56,age)))*u.game._vfx_bright()
	if age>=2.78:
		banner.queue_free()
		banner=null
		_show(u)
