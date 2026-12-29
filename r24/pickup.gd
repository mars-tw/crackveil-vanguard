extends RefCounted
const CAPACITY:=240
const PICK:="r24_pick"
const WAIT:=12.0
var visuals:Dictionary={}
var button:TextureRect
var last_count:=-1

func _salute(g:Node,at:Vector2,beam:Node2D,dark:bool,suit:bool) -> void:
	var metre:float=g.room.metre(at)
	var amber:=Color("ffad35")
	var jade:=Color("54f9bd")
	var col:=amber if dark else jade
	var bright:float=g._vfx_bright()
	var height:=6.4 if dark else 5.35
	for child in beam.get_children():
		if not child is Sprite2D:continue
		if child.texture.resource_path==g.fx.BEAM:
			child.modulate=Color(col,minf(.95,.94*bright))
			child.scale=Vector2((1.72 if dark else 1.22)*metre/160.,height*metre/512.)
			child.position.y=-height*.46*metre
		elif child.texture==g.fx.GLOW:
			child.modulate=Color(jade if suit else amber,.68*bright)
		elif child.material==null:
			child.z_index=1
			child.scale*=1.22
	if suit:
		for side in [-1.,1.]:
			var ray:Sprite2D=g.fx._pic(g.fx.BEAM,true,beam)
			ray.position=Vector2(side*.51,-1.58)*metre
			ray.scale=Vector2(.42*metre/160.,3.45*metre/512.)
			ray.modulate=Color(jade,.86*bright)
	g.slow=maxf(g.slow,.62 if dark else .50)
	g.punch=maxf(g.punch,.032)
	g.fx.reveal_pillar(at,Color("fff3cf") if dark else Color("c6fff1"),.75,.58)
	g.fx.pool(at,.74,col,.72)
	g.fx.burst(at,Vector2.ZERO,"bronze",14 if dark else 9,1.65,1.0)

func _tag(g:Node,d:Dictionary,at:Vector2,s:Dictionary) -> void:
	var w:RefCounted=g.wardrobe
	var t:=int(d.tier)
	var proto:Dictionary=g.r24.table.catalog[d.id]
	var col:Color=w.TIER_COL[t]
	var beam:Node2D=g.fx.beam(at,t>=6,w.icon(d.id),t,str(proto.get("ability","")))
	if t<=3:
		var pillar:Sprite2D=g.fx._pic(g.fx.BEAM,true,beam)
		var m:float=g.room.metre(at)
		var h:=1.35+.28*t
		pillar.position=Vector2(0,-h*.46*m)
		pillar.scale=Vector2(.58*m/160.,h*m/512.)
		pillar.modulate=Color(col,.68)
		beam.move_child(pillar,0)
	var suit:bool=g.r24.table.set_ids.has(d.id)
	visuals[str(d.serial)]={"node":beam,"at":at,"age":0.}
	if t>=7 or suit:_salute(g,at,beam,t>=7,suit)
	elif t==6:g.fervor.treasure(g,at,t)
	var ears:Node=g.get_node_or_null("/root/Ears")
	if ears:ears.report_loot(at,t,suit)
	else:
		var bus:Node=g.get_node_or_null("/root/E")
		if bus:bus.loot_dropped.emit(at,t>=6,t)
	if d.source=="first":g.fervor.message("首勝史詩　"+str(proto.name),2.8)
	if s.get("waiting",[]).size()>0 and w.owned.size()>=CAPACITY:
		g.fervor.message("背包已滿，新裝先寄放。清出空位就會補進來。",2.5)

func drop(g:Node,d:Dictionary,at:Vector2) -> void:
	var s:Dictionary=g.r24.state(g)
	var line:Array=s.get_or_add("pending",[])
	s.serial=int(s.get("serial",0))+1
	d.serial=s.serial
	d.sell=bool(s.get("sell",false)) and int(d.tier)==1
	line.append(d)
	if line.size()>1:
		at=g.room.keep_inside(at+Vector2.from_angle(line.size()*2.4)*.85,.35)
	_tag(g,d,at,s)

func _clear_button(u:CanvasLayer) -> void:
	if is_instance_valid(button):
		button.hide()
		button.queue_free()
	button=null
	u.buttons=u.buttons.filter(func(b):return b.id!=PICK)
	last_count=-1

func _show_button(g:Node,count:int) -> void:
	var u:CanvasLayer=g.ui
	var wanted:bool=count>0 and u.page=="" and g.mode in ["room","boss"] and not g.hero.dead() and not g.trail.expanded
	if not wanted:
		if last_count!=-1:_clear_button(u)
		return
	if count==last_count and is_instance_valid(button) and u.rect_of(PICK).has_area():return
	_clear_button(u)
	var size:=Vector2(236,76)
	var at:=Vector2(u.pad.x+160,u.view.y-u.pad.y-475)
	for y in [475.,561.,648.]:
		var p:=Vector2(at.x,u.view.y-u.pad.y-y)
		var rect:=Rect2(p-size*.5,size)
		if rect.position.y<8:continue
		if not u.buttons.any(func(b):return not b.page and b.rect.has_area() and rect.intersects(b.rect)):
			at=p
			break
	button=u.button(PICK,"btn_main",at,size,u.hud,"全部撿起（%d）"%count,25)
	last_count=count

func _retire(k:String,linger:=false) -> void:
	var v:Dictionary=visuals.get(k,{})
	if not v.is_empty() and is_instance_valid(v.node):
		if linger and v.node.is_inside_tree():
			var fade:Tween=v.node.create_tween()
			fade.tween_interval(1.25)
			fade.tween_property(v.node,"modulate:a",0.,.3)
			fade.tween_callback(v.node.queue_free)
		else:v.node.queue_free()
	visuals.erase(k)

func restock(g:Node) -> int:
	var s:Dictionary=g.keep.get("r24",{})
	var waiting:Array=s.get("waiting",[])
	var moved:=0
	while not waiting.is_empty() and g.wardrobe.owned.size()<CAPACITY:
		var d:Dictionary=waiting.front()
		if not g.r24.table.catalog.has(d.id):break
		waiting.pop_front()
		g.r24._grant(g.wardrobe,d)
		moved+=1
	return moved

func collect(g:Node,all_items:=true,dt:=0.,silent:=false) -> Dictionary:
	var s:Dictionary=g.keep.get("r24",{})
	var line:Array=s.get("pending",[])
	var result:={"picked":0,"gold":0,"stored":0}
	if line.is_empty():return result
	var w:RefCounted=g.wardrobe
	var left:=[]
	var ready:=[]
	for d:Dictionary in line:
		var key:=str(int(d.serial))
		var v:Dictionary=visuals.get(key,{})
		if not v.is_empty():v.age+=dt
		if not all_items and not v.is_empty() and v.age<WAIT and (v.age<.85 or g.hero.spot.distance_squared_to(v.at)>2.89):
			left.append(d)
			continue
		if not g.r24.table.catalog.has(d.id):
			left.append(d)
			continue
		ready.append(d)
		_retire(key,d.source in ["boss","first"] or int(d.tier)>=7 or g.r24.table.set_ids.has(d.id))
	if ready.is_empty():return result
	s.pending=left
	ready.sort_custom(func(a,b):return int(a.tier)>int(b.tier))
	var stored:Array=s.get_or_add("waiting",[])
	for d:Dictionary in ready:
		if int(d.tier)==1 and d.get("sell",false) and not g.r24.table.set_ids.has(d.id):
			var value:int=w.worth([d.id],"gold")
			w.purse.gold+=value
			g.run_gold+=value
			result.gold+=value
		elif w.owned.size()>=CAPACITY:
			stored.append(d)
			result.stored+=1
		else:
			g.r24._grant(w,d)
			result.picked+=1
		g._record14("loot")
	if not silent:
		var report:=PackedStringArray()
		if result.picked:report.append("撿到 %d 件"%result.picked)
		if result.gold:report.append("賣掉廢物，金幣 ＋%d"%result.gold)
		if result.stored:report.append("背包滿了，寄放 %d 件。清出空位就會補進來。"%result.stored)
		g.fervor.message("　".join(report),2.1)
		_show_button(g,left.size())
	return result

func tick(g:Node,dt:float) -> void:
	var s:Dictionary=g.keep.get("r24",{})
	if not s.get("pending",[]).is_empty() and dt>0 and g.ui.page=="":collect(g,false,dt)
	_show_button(g,s.get("pending",[]).size())

func flush(g:Node) -> void:
	if is_instance_valid(g.ui):
		if last_count!=-1:_clear_button(g.ui)
	if not g.keep.get("r24",{}).get("pending",[]).is_empty():collect(g,true,0.,true)
	for k in visuals.keys():_retire(k)
