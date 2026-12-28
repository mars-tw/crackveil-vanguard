extends RefCounted
## 先選要看的招式，再按下方一格換上。只有第二步發出 equip，點已裝備的招式可對調。
const KEYS:=preload("res://scripts/ui/r20_controls.gd")
const AMBER:=Color("ffe09a")
const MINT:=Color("9ff4d3")
const MIST:=Color("c4ccdf")
const GREY:=Color(.58,.61,.69)
const PITCH:=214.0
const SIZE:=Vector2(204,120)
var selected:=""

func entry(u:CanvasLayer,home:bool) -> void:
	var alert:=false
	for slot in range(1,6):
		if u.game.skill_alert(slot):
			alert=true
			break
	var at:Vector2=Vector2(u.view.x-u.pad.x-125,146) if home else u.view*.5+Vector2(250,15)
	var btn:TextureRect=u.button("loadout","btn_main" if alert else "btn_side",at,Vector2(202,78) if home else Vector2(230,82),u.sheet,"技能" if not alert else "技能・新招",28)
	if not alert:btn.self_modulate=Color(.84,.87,.95)

func _tile(u:CanvasLayer,host:Control,cid:String,id:String,at:Vector2,size:float) -> TextureRect:
	var icon:=TextureRect.new()
	icon.texture=KEYS.art(cid,id)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	icon.size=Vector2.ONE*size
	host.add_child(icon)
	u.put(icon,at)
	return icon

func _line(u:CanvasLayer,host:Node,txt:String,at:Vector2,px:int,col:Color,width:float) -> Label:
	var label:Label=u.word(txt,host,px,u.sans,col)
	if label.size.x>width:label.scale=Vector2.ONE*width/label.size.x
	u.put(label,at)
	return label

func show_page(u:CanvasLayer,d:Dictionary) -> void:
	var g:Node2D=u.game
	var cid:String=g.active_class
	var center:Vector2=u.view*.5
	var book:Array=g.skill_book()
	var trial:=KEYS.trial_id(g)
	var worn:Array=g.hero.job.skills
	var by_id:Dictionary={}
	for skill in book:by_id[skill.id]=skill
	if not by_id.has(selected):
		selected=book[0].id
		for skill in book:
			if skill.open and not worn.has(skill.id):
				selected=skill.id
				break
	var focus:Dictionary=by_id[selected]
	var ultimate:bool=book.find(focus)>=8
	u.put(u.plate("panel",u.sheet,Vector2(1148,664),38),center)
	_line(u,u.sheet,"技能　"+str(g.hero.job.name),center+Vector2(-378,-270),34,AMBER,332)
	_line(u,u.sheet,"先選一招，再點下方要換的位置。",center+Vector2(94,-270),25,MIST,590)
	u.button("loadout_back","close",center+Vector2(494,-267),Vector2(76,76),u.sheet)
	for i in 10:
		var item:Dictionary=book[i]
		var big:bool=i>=8
		var in_slot:int=worn.find(item.id)+1
		var x:float=2.0 if big else float(i%4-2)
		var y:float=-166.0+128.0*(i%2 if big else int(i/4))
		var lit:bool=selected==item.id
		var card:TextureRect=u.button("preview:"+str(item.id),"tab_on" if lit else "tab_off",center+Vector2(PITCH*x,y),SIZE,u.sheet)
		if not item.open:card.self_modulate=GREY
		if lit:u.put(u.pic("slot_pick",card,Vector2.ONE*87),Vector2(50,60))
		var pic:=_tile(u,card,cid,item.id,Vector2(50,60),76)
		if not item.open:pic.modulate=GREY
		_line(u,card,item.name,Vector2(143,39),24,AMBER if lit or big else u.CREAM,104)
		var hint:="大招" if big else "可上場"
		if in_slot>0:hint="大招已帶" if big else "已帶 %d"%in_slot
		elif not item.open:hint=item.hint
		if trial==item.id:hint="試用 %d"%in_slot if in_slot>0 else "試用"
		_line(u,card,hint,Vector2(143,79),20,MINT if in_slot>0 else MIST,108)
	var detail:String=focus.desc
	if focus.id==trial:detail+="　試用中，打過第一關就能保留。"
	elif focus.id==book[2].id and not focus.open and g.first.active(g):detail+="　戰鬥中能先試用，過關就能保留。"
	elif not focus.open:detail+="　"+str(focus.hint)
	_line(u,u.sheet,str(focus.name)+"　"+detail,center+Vector2(0,67),27,AMBER,1040)
	var note:String=d.get("note","")
	if note=="":note="點下方亮著的格子換招，已帶的兩招也能對調。" if focus.open else "這招還沒解鎖，可以先看看其他招。"
	if ultimate and focus.open and d.get("note","")=="":note="兩個大招選一招。點右下角換上。"
	_line(u,u.sheet,note,center+Vector2(0,113),23,MIST,1030)
	for i in 5:
		var slot:=i+1
		var id:String=worn[i]
		var can_swap:bool=focus.open and g.skill_slot_open(slot) and (slot==5)==ultimate and id!=selected
		var place:Vector2=center+Vector2(PITCH*(i-2),215)
		var host:TextureRect
		if can_swap:
			host=u.button("equip:%d:%s"%[slot,selected],"btn_side",place,SIZE,u.sheet)
		else:
			host=u.pic("tab_off",u.sheet,SIZE)
			host.stretch_mode=TextureRect.STRETCH_SCALE
			u.put(host,place)
			host.self_modulate=GREY
		_tile(u,host,cid,id,Vector2(50,60),72)
		var title:="大招" if slot==5 else "第 %d 招"%slot
		if trial!="" and id==trial:title="試用"
		var now:String=by_id[id].name if id!="" else "待選" if g.skill_slot_open(slot) else KEYS.LOCKS[i]
		_line(u,host,title,Vector2(143,38),22,MINT if can_swap else MIST,106)
		_line(u,host,now,Vector2(143,79),23,AMBER if can_swap else u.CREAM,106)
