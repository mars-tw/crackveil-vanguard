extends RefCounted
## 一組同時只唱一招，施法者輪流上。目標在預警時就鎖定，玩家能移開、翻滾或打斷。
## 名牌、傷害、狀態和分身都跟 go_ 走，不開計時器。離場取消，沒有跨地圖回呼。
const NAMES := ["冰封","熔岩","瞬移","分身","鐵壁","連鎖雷","冰牆","吸血",
	"毒霧","狂暴","震地","勾魂","落石","戰鼓","衝鋒","夾擊"]
const HINTS := [
	"寒氣會凍腳，離開藍光", "地上要冒火了，先繞開", "要繞到背後了，留意紫光", "影子要出手了，離開白光",
	"正面有盾，繞背打", "雷會往兩側跳，往前或往後閃", "冰牆要升起了，翻過去", "別站在紅光裡，牠會吸血",
	"毒霧往前飄，往旁邊閃", "要加速了，拉開距離", "地面要震了，退到外面", "鎖鏈會拉人，離開紫光",
	"落石連砸兩次，別急著回頭", "戰鼓一響就會補血，快打斷", "要衝過來了，往旁邊閃", "兩邊都有火，留在中間"
]
# 既有四格圖集表現起手，地面、命中及持續狀態另用場內素材。
const ART := ["frost","lava","blink","mirror","shield","storm","frost","leech",
	"poison","rage","split","link","split","shield","rage","lava"]
const LEAD := [.98,1.05,.86,1.06,.78,1.08,1.05,1.08,1.,.84,1.05,1.10,1.02,1.2,1.10,1.]
const SPAN := [.1,2.16,.1,.66,2.55,.78,2.3,.1,2.55,2.6,.1,.1,.76,.1,.38,.1]
const BLUE := Color(.41,.8,1.)
const GOLD := Color(1.,.84,.3)
const TONES := [Color(.25,.88,1.),Color(1.,.23,.04),Color(.68,.35,1.),Color(.87,.89,1.),
	Color(.43,.70,1.),Color(1.,.9,.19),Color(.52,.92,1.),Color(1.,.11,.24),
	Color(.55,1.,.17),Color(1.,.28,.12),Color(1.,.66,.26),Color(.83,.36,1.),
	Color(.92,.51,.28),Color(.28,1.,.57),Color(1.,.38,.16),Color(1.,.58,.05)]
var _groups:Dictionary={}
var _cast:Dictionary={}
var _gap:=.0
var _last:=-1

func attach(g:Node,f:Node2D,rank:String,ids:Array,group_id:int) -> void:
	if rank not in ["elite","rare"] or ids.is_empty():return
	var titles:=PackedStringArray()
	for i in ids:
		if int(i)<0 or int(i)>=NAMES.size():return
		titles.append(NAMES[int(i)])
	var q:Dictionary=_groups.get_or_add(group_id,{"list":[],"ids":ids.duplicate(),"next":0,
		"delay":.46,"turn":0,"caption":" · ".join(titles)})
	var tone:=GOLD if rank=="rare" else BLUE
	var title:=str(f.data.get("name",f.kind))
	var nameplate:Label=g.ui.word(title,f,20,g.ui.sans,tone)
	nameplate.add_theme_constant_override("outline_size",5)
	nameplate.add_theme_color_override("font_outline_color",Color(.035,.027,.065,.97))
	nameplate.z_index=15
	q.list.append({"f":f,"title":title,"node":nameplate})
	f.equip_affix(ART[int(ids[0])])

func reset() -> void:
	_finish()
	for q in _groups.values():
		for m in q.list:
			if is_instance_valid(m.node):m.node.queue_free()
	_groups.clear()
	_last=-1
	_gap=0.

static func _live(f:Variant) -> bool:
	return is_instance_valid(f) and f.alive and not f.is_queued_for_deletion()

func _finish() -> void:
	if _cast.is_empty():return
	var c:=_cast
	if is_instance_valid(c.f):
		if c.has("previous"):c.f.data=c.previous
		if _live(c.f):c.f.equip_affix(ART[c.first])
	for node in c.props:
		if is_instance_valid(node):node.queue_free()
	_cast={}
	_gap=.82

## 藍名共用一行詞綴，黃名顯示自己的詞綴。近身擠在一起時錯開名牌。
func _labels(g:Node,m:Dictionary,caption:String,used:Array) -> void:
	var f:Node2D=m.f
	var l:Label=m.node
	var zoom:=maxf(.1,float(g.cam.zoom.x))
	var head:Vector2=f.position+f.look.body.position-Vector2(0,f.look.idle_px*absf(f.look.body.scale.y))
	var p:Vector2=g.to_screen(head)
	l.visible=Rect2(Vector2.ZERO,g.ui.view).grow(40).has_point(p)
	if not l.visible:return
	var line:String=m.title
	if not _cast.is_empty() and _cast.f==f and _cast.time<0:
		line+="\n"+str(NAMES[_cast.id])+"！"
	elif not caption.is_empty():line+="\n"+caption
	if line!=l.text:
		l.text=line
		l.reset_size()
	var rect:=Rect2(p-Vector2(l.size.x*.5,l.size.y+3),l.size)
	rect.position.x=clampf(rect.position.x,8.,g.ui.view.x-l.size.x-8.)
	for attempt in 3:
		var prev_y:=rect.position.y
		for area:Rect2 in used:
			if area.intersects(rect):rect.position.y=area.position.y-rect.size.y-3.
		if rect.position.y==prev_y:break
	# 避免緊鄰的名牌一路疊到畫面頂端。
	if rect.position.y<(181. if g.fervor.note_time>0 else 126.) or p.y-rect.end.y>100.:
		l.visible=false
		return
	used.append(rect)
	l.scale=Vector2.ONE/zoom
	l.position=head-f.position+(rect.position-p)/zoom

func tick(g:Node,dt:float) -> void:
	if dt<=0. or _groups.is_empty():return
	if g.hero.dead() or g.won or g.mode not in ["room","boss"]:
		_finish()
		return
	_gap=maxf(0.,_gap-dt)
	if not _cast.is_empty():
		var f:Variant=_cast.f
		if not _live(f) or f.spot.distance_squared_to(g.hero.spot)>144. or (_cast.time<0. and (f.stun>0. or f.state=="hurt")):
			_finish()
		else:
			_cast.time+=dt
			_step(g,_cast,dt)
			if not _cast.is_empty() and _cast.time>=SPAN[_cast.id]:_finish()
	var used:Array=[]
	var next_id:=-1
	var best:=INF
	for key in _groups.keys():
		var q:Dictionary=_groups[key]
		for i in range(q.list.size()-1,-1,-1):
			var m:Dictionary=q.list[i]
			if not _live(m.f):
				if is_instance_valid(m.node):m.node.queue_free()
				q.list.remove_at(i)
		if q.list.is_empty():
			_groups.erase(key)
			continue
		q.delay=maxf(.0,float(q.delay)-dt)
		q.caster=null
		for i in q.list.size():
			var m:Dictionary=q.list[(i+int(q.turn))%q.list.size()]
			var f:Node2D=m.f
			_labels(g,m,q.caption if i==0 else "",used)
			if _gap>0. or q.delay>0. or not _cast.is_empty() or q.caster!=null:continue
			if f.state not in ["idle","walk"] or f.stun>0. or not f.get_meta("awake",false):continue
			if g.clock<float(f.get_meta("wait",0.)) or not f.visible_to_player(g.ui.pad):continue
			var dist:float=f.spot.distance_squared_to(g.hero.spot)
			if dist>49. or not _clear(g,f.spot,g.hero.spot):continue
			q.caster=f
			var score:float=dist+(55. if int(key)==_last else 0.)
			if score<best:
				next_id=int(key)
				best=score
	if next_id>=0 and g.ui.page=="" and not g.hero.dead():
		var q:Dictionary=_groups[next_id]
		var id:=int(q.ids[int(q.next)%q.ids.size()])
		q.next+=1
		q.turn+=1
		q.delay=3.3
		_last=next_id
		_begin(g,q.caster,id,int(q.ids[0]))

static func _clear(g:Node,a:Vector2,b:Vector2) -> bool:
	if g.room.plane.parallel:return g.room.map.nav._hit(a,b-a,.09).x>=.999
	for i in range(1,ceili(a.distance_to(b)/.4)):
		if g.room.blocked(a.move_toward(b,i*.4),.09):return false
	return true

static func _free(g:Node,p:Vector2,d:Vector2,r:=.28) -> Vector2:
	if g.room.plane.parallel:return g.room.map.nav.slide(p,d,r)
	var result:Vector2=g.room.keep_inside(p+d,r)
	return result if _clear(g,p,result) else p

func _begin(g:Node,f:Node2D,id:int,first:int) -> void:
	var home:Vector2=f.spot
	var p:Vector2=g.hero.spot
	var dir:=home.direction_to(p)
	if dir.is_zero_approx():dir=Vector2.DOWN
	var side:=dir.orthogonal()
	var lead:=float(LEAD[id])*clampf(float(g.growth.val("foe.tell",1.)),1.,2.)
	f.rest=maxf(f.rest,lead+.44)
	f.equip_affix(ART[id])
	f.pulse_affix()
	var verbose:bool=g.run_n==1 or g.keep.get("r26",{}).get("hints",{}).get("mode","少")=="多"
	g.fervor.message(HINTS[id] if verbose else NAMES[id],lead+.32)
	var points:Array=[p]
	var c:={"id":id,"first":first,"f":f,"home":home,"p":p,"dir":dir,"time":-lead,
		"points":points,"props":[],"hits":0,"phase":0,"next":0.,"zone":1.28,"once":false,
		"power":clampf(float(f.data.get("power",8.))*.82,3.,float(g.hero.hp_max)*.12)}
	_cast=c
	match id:
		0:
			g.fx.ability_hit(p,"ice")
		1:
			c.zone=1.48
			g.fx.lick(p,.72)
		2:
			points[0]=_free(g,p,dir*1.72,f.radius)
			g.fx.reveal_pillar(points[0],TONES[id],.7,lead)
		3:
			var origin:=_free(g,p,side*1.10,f.radius)
			var copy:Node2D=f.look.get_script().new()
			g.room.stage.add_child(copy)
			copy.open(f.data.art,g.room,f.radius,f.look.framing)
			copy.book=f.look.book
			copy.size_k=f.look.size_k
			copy.modulate=Color(.66,.73,1.,.78)
			copy.play("tell",copy.length("tell")/lead)
			c.props.append(copy)
			c.origin=origin
			copy.place(origin,origin.direction_to(p),0.)
		4,9,13:
			points[0]=home
			if id==13:g.fx.mend(home)
			elif id==9:g.fx.lick(home,1.6)
			else:g.fx.ability_hit(home,"holy")
		5:
			c.zone=.93
			for sign_ in [-1,1]:
				var other:=_free(g,p,side*1.6*sign_)
				if other.distance_to(p)>.85:points.append(other)
			g.fx.arc(home,p,TONES[id])
		6:
			c.zone=.58
			for sign_ in [-1,1]:
				var other:=_free(g,p,side*.87*sign_)
				if other.distance_to(p)>.55:points.append(other)
			for at:Vector2 in points:g.fx.ability_hit(at,"ice",.42)
		7:
			g.fx.arc(home,p,TONES[id])
			g.fx.ability_hit(p,"blood")
		8:
			c.zone=1.1
			c.origin=_free(g,p,-dir*1.35)
			c.end=_free(g,p,dir*1.35)
			g.fx.ability_hit(c.origin,"poison")
			g.fx.ability_hit(c.end,"poison")
		10:
			points[0]=home
			c.zone=2.55
			g.fx.crack(home,c.zone,lead)
		11:
			g.fx.arc(home,p,TONES[id])
			g.fx.ability_hit(p,"shadow")
		12:
			g.fx.crack(p,c.zone,lead)
			g.fx.crack(p,c.zone*.83,lead+.6)
		14:
			c.zone=.72
			c.end=_free(g,home,dir*minf(6.5,home.distance_to(p)+.95),f.radius)
			points.clear()
			for i in range(1,6):points.append(home.lerp(c.end,.2*i))
			g.fx.puff(home,dir,3,1.)
		15:
			points.clear()
			c.zone=1.13
			for sign_ in [-1,1]:
				var other:=_free(g,p,side*1.68*sign_)
				if other.distance_to(p)>1.32:
					points.append(other)
					g.fx.lick(other,.84)
	for at:Vector2 in points:g.fx.pool(at,lead,TONES[id],c.zone)

## 僅命中且實際造成傷害才附帶緩速、吸血或擊退，翻滾與格擋沿用原邏輯。
func _hit(g:Node,c:Dictionary,at:Vector2,radius:float,mult:=1.) -> float:
	var h:Node2D=g.hero
	if h.dead() or h.safe() or h.spot.distance_to(at)>radius or not _clear(g,at,h.spot):return 0.
	var before:float=h.hp
	h.hurt(c.power*mult*g.growth.val("take.far",1.),at,null,str(c.f.data.name)+"・"+NAMES[c.id])
	return maxf(0.,before-h.hp)

func _step(g:Node,c:Dictionary,dt:float) -> void:
	var f:Node2D=c.f
	var t:float=c.time
	var p:Vector2=c.p
	var zone:float=c.zone
	var id:int=c.id
	if id==3:
		var echo:Node2D=c.props[0]
		if t>=-.12 and echo.clip=="tell":echo.play("strike")
		echo.fade=clampf((.66-t)*3.,0.,1.)
		echo.place(c.origin,c.origin.direction_to(p),dt)
	if t<0.:return
	if not c.once:
		c.once=true
		f.pulse_affix()
		match id:
			0:
				g.fx.ability_hit(p,"ice",1.2)
				if _hit(g,c,p,zone,.52)>0.:g.hero.chill(.46,1.45*g.growth.val("slow.time",1.))
			1:
				g.fx.pool(p,2.12,TONES[id],zone)
			2:
				var to:Vector2=c.points[0]
				if to.distance_to(g.hero.spot)>f.radius+g.hero.radius and _clear(g,f.spot,to):
					g.fx.ability_hit(f.spot,"shadow")
					f.spot=to
					f.rest=maxf(.67,f.rest)
					g.fx.ability_hit(to,"shadow")
			3:
				g.fx.wave_at(p)
				_hit(g,c,p,zone,.86)
			4,9:
				c.previous=f.data
				f.data=f.data.duplicate()
				if id==4:
					f.data.block=true
					f.data.back=maxf(1.25,float(f.data.get("back",1.)))
					g.fx.ability_hit(f.spot,"holy")
				else:
					f.data.speed*=1.38
					f.data.rest*=.75
					g.fx.lick(f.spot,1.6)
			6:
				for at:Vector2 in c.points:
					var shard:Node2D=f.r11_fx.get_script().new()
					g.room.stage.add_child(shard)
					shard.position=g.room.to_px(at)
					shard.configure("frost")
					c.props.append(shard)
			7:
				var taken:=_hit(g,c,p,zone,.78)
				if taken>0. and _live(f):
					f.hp=minf(f.hp_max,f.hp+taken*1.65)
					g.fx.arc(g.hero.spot,f.spot,TONES[id])
					g.fx.mend(f.spot)
			10:
				g.fx.ring(c.home,zone)
				if _hit(g,c,c.home,zone,.82)>0. and not g.hero.dead():
					g.hero.slide(c.home.direction_to(g.hero.spot)*1.15)
			11:
				if _hit(g,c,p,zone,.38)>0. and not g.hero.dead():
					g.fx.arc(g.hero.spot,c.home,TONES[id])
					var pull:Vector2=c.home-g.hero.spot
					g.hero.slide(pull.limit_length(clampf(pull.length()-1.,0.,1.6)))
			13:
				g.fx.ring(f.spot,3.6)
				var n:=0
				for ally in g.foes:
					if not _live(ally) or ally==g.boss or ally.spot.distance_to(f.spot)>3.6:continue
					ally.hp=minf(ally.hp_max,ally.hp+ally.hp_max*.12)
					ally.slow_t=0.
					ally.stun=0.
					g.fx.mend(ally.spot)
					n+=1
					if n>=5:break
			14:
				f.face=c.dir
				f._go("walk")
				f.rest=maxf(.8,f.rest)
			15:
				for at:Vector2 in c.points:
					g.fx.lick(at,1.65)
					g.fx.ability_hit(at,"fire")
					_hit(g,c,at,zone,.94)
	match id:
		1:
			if t>=c.next:
				c.next+=.62
				g.fx.lick(p,1.32)
				_hit(g,c,p,zone,.32)
		5:
			if t>=c.next and c.phase<c.points.size():
				var at:Vector2=c.points[c.phase]
				g.fx.arc(c.home if c.phase==0 else c.points[c.phase-1],at,TONES[id])
				g.fx.bolt(at)
				if c.hits==0 and _hit(g,c,at,zone)>0.:c.hits+=1
				c.next+=.31
				c.phase+=1
		6:
			for i in c.points.size():
				var at:Vector2=c.points[i]
				c.props[i].tick(dt,g.room.metre(at)*1.18,false,minf(1.,(2.3-t)*4.))
				var gap:Vector2=g.hero.spot-at
				if gap.length()<zone and not g.hero.safe():
					var away:Vector2=gap.normalized() if gap.length()>.01 else c.dir
					g.hero.slide(away*(zone-gap.length()))
		8:
			var at:Vector2=c.origin.lerp(c.end,minf(t/2.55,1.))
			if t>=c.next:
				g.fx.ability_hit(at,"poison")
				g.fx.pool(at,.62,TONES[id],zone)
				if _hit(g,c,at,zone,.24)>0.:g.hero.chill(.22,.65)
				c.next+=.56
		12:
			if t>=c.next and c.phase<2:
				g.fx.slam(p,zone)
				_hit(g,c,p,zone if c.phase==0 else zone*.83,.62)
				c.next+=.6
				c.phase+=1
		14:
			var to:Vector2=c.home.lerp(c.end,minf(1.,t/.34))
			var from:Vector2=f.spot
			f.spot=_free(g,from,to-from,f.radius)
			if t>=c.next:
				g.fx.puff(from,-c.dir,2,.74)
				c.next+=.09
			var nearest:=Geometry2D.get_closest_point_to_segment(g.hero.spot,from,f.spot)
			if c.hits==0 and _hit(g,c,nearest,zone,.9)>0.:
				c.hits=1
				if not g.hero.dead():g.hero.slide(c.dir*.8)
