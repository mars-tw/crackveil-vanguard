extends RefCounted
const FRONTIER:=preload("res://r21/frontier.gd")
const MARK := {"smash":Color("45f6c2"),"treasure":Color("ffcc43"),"locked":Color("adbac7"),"trap":Color("ff3842"),"cursed":Color("ff743e")}
const FX := "res://art/fx/"
const PROPS := "res://r13/art/"
const ROOMS := "res://art/rooms/"
const MARGINS := [[45,37,36],[35,44,39],[43,38,44],[15,37,55],[44,37,32],[51,34,43],[45,38,36],[37,32,42],[39,34,15],[43,38,35]]
const AXES := {"W":Vector2.LEFT,"E":Vector2.RIGHT,"N":Vector2(0,1),"S":Vector2(0,-1)}
const ROAD := {"W":Rect2(.0,.25,.25,.5),"E":Rect2(.75,.25,.25,.5),"N":Rect2(.25,.0,.5,.25),"S":Rect2(.25,.75,.5,.25)}
var world: Node2D
var live := {}
var cloud: Sprite2D
var vista: Sprite2D
var loaded := 0
var evicted := 0
var _last := Rect2()
var _dirty := true
var _regions := {}
var _lights := {}
var _front := {}
var _wet: Sprite2D
var _far := {}
var _skyline := {}
var _textures := preload("res://scripts/room/warmup.gd").new()
var peak_live := 0
var peak_warm := 0
var debris := preload("res://r21/breakables.gd").new()
var _paving:=ShaderMaterial.new()
var _court:=ShaderMaterial.new()
const FLOORS := [[1,6],[5,1],[2,6],[3,4],[4,3],[5,1],[1,4],[2,5],[4,2],[6,5]]
var _paving_path:=""
var _mark_material:=ShaderMaterial.new()
var _markers:={}
var _near_label:Label
var _refresh_left:=0.0
var _phase:=0.0

func strike(at:Vector2,dir:Vector2,reach:float,cone:float) -> int:
	var count:=debris.strike(at,dir,reach,cone)
	if count>0:
		_near_label.hide()
		_refresh_left=0.
	return count

func splash(at:Vector2,radius:float) -> int:
	return strike(at,Vector2.ZERO,radius,-2.0)

func advance(dt:float) -> void:
	debris.advance(dt)
	if dt<=0.:return
	_phase+=dt
	_refresh_left-=dt
	if _refresh_left<=0.:
		_refresh_left=.066
		_highlights()

func mark(id:int,pt:Vector2,mode:String,width:float) -> Sprite2D:
	var ring:=_put(id,"res://art/ui/ring_small.png",pt,world.ground,1)
	ring.material=_mark_material
	ring.scale=Vector2(width,width*.51)/ring.texture.get_size()
	ring.set_meta("interaction63",mode)
	ring.modulate=MARK[mode]
	ring.modulate.a=.84
	if mode!="smash":
		_markers[id]={"ring":ring,"at":pt,"mode":mode}
	_refresh_left=0.
	return ring

func _highlights() -> void:
	var pulse:=.94+.06*sin(_phase*5.3)
	for id:int in _markers:
		var info:Dictionary=_markers[id]
		var mode:String=info.mode
		var node:Dictionary=world.route.nodes[id]
		if node.kind=="chest" and id in [int(world.route.under)+5,int(world.route.under)+7] and not world.done.has(int(world.route.under)+4):
			mode="locked"
		var tint:Color=MARK[mode]
		var near:bool=world.player.distance_squared_to(info.at)<= (10.24 if mode=="trap" else 6.5025)
		tint.a=pulse if near else .85
		info.ring.modulate=tint
		info.ring.set_meta("interaction63",mode)
	var closest:=3.25*3.25
	var focused:={}
	var fighting:bool=world.below() and world.pending.has(int(world.route.under)+4)
	var trap_near:bool=world.below() and world.here==int(world.route.under)+4 and not world.done.has(world.here)
	for key:int in debris.active:
		var piece:Dictionary=debris.active[key]
		var d:Vector2=piece.at-world.player
		var dist:=d.length_squared()
		piece.ring.visible=dist<21.*21.
		if not piece.ring.visible:continue
		piece.ring.modulate.a=.28 if fighting else (.76 if dist<12.*12. else .49)
		if dist<closest and world.nav._hit(world.player,d,.05).x>=1.:
			closest=dist
			focused=piece
	_near_label.hide()
	if focused.is_empty() or fighting or trap_near:return
	focused.ring.modulate.a=pulse
	if not world.action_hint().is_empty():return
	var target:Vector2=world.to_px(focused.at)
	var here:Vector2=world.to_px(world.player)
	var side:float=55.*signf(target.x-here.x) if absf(target.x-here.x)<58. else 0.
	if side==0. and absf(target.x-here.x)<1.:side=55.
	_near_label.position=target+Vector2(side-48.,-float(focused.h)-36.)
	_near_label.set_meta("near63",focused.sprite.get_meta("scenery61"))
	_near_label.show()

func aim(at:Vector2,stick:Vector2) -> Vector2:
	return debris.aim(at,stick)

func bind(owner: Node2D) -> void:
	for id in live.keys():invalidate(id)
	for s:Sprite2D in _skyline.values():s.free()
	_skyline.clear()
	_far.clear()
	_textures.queue.clear()
	_textures.held.clear()
	peak_live=0
	peak_warm=0
	for layer in [cloud,vista,_wet,_near_label]:
		if is_instance_valid(layer):layer.free()
	world=owner
	debris.bind(owner)
	_markers.clear()
	_refresh_left=0.
	_phase=0.
	_mark_material.shader=preload("res://r21/object_hint.gdshader")
	_near_label=Label.new()
	_near_label.text="可擊碎"
	_near_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_near_label.size=Vector2(96,33)
	_near_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_near_label.add_theme_font_override("font",world.font_face())
	_near_label.add_theme_font_size_override("font_size",22)
	_near_label.add_theme_color_override("font_color",Color("96ffdb"))
	_near_label.add_theme_color_override("font_outline_color",Color("10232c"))
	_near_label.add_theme_constant_override("outline_size",6)
	_near_label.hide()
	world.air.add_child(_near_label)
	_paving.shader=preload("res://r21/paving.gdshader")
	_court.shader=preload("res://r21/inset.gdshader")
	var level:=int(world.route.stage)
	_paving_path="res://r21/paint/%02d-ground.png"%(level if level%2==1 else level-1)
	if not world.tree_exiting.is_connected(_release):world.tree_exiting.connect(_release)
	_regions.clear()
	_lights.clear()
	_front.clear()
	_last=Rect2()
	_dirty=true
	for n: Dictionary in world.route.nodes:
		var extent:=Vector2(n.width*40,n.height*29)
		var box:=Rect2(world.to_px(world.center(n))-extent*.5,extent)
		_regions[int(n.id)]=box
		_far[int(n.id)]=box.grow_individual(extent.x*.42,extent.y*.48,extent.x*.42,extent.y*.48)
	for l: Dictionary in world.route.lights:
		if not _lights.has(int(l.id)):_lights[int(l.id)]=[]
		_lights[int(l.id)].append(l)
	for f: Dictionary in world.route.occlusion:_front[int(f.id)]=f
	for e: Dictionary in world.route.edges:
		if e.gate or int(e.b)==int(world.route.boss):
			_regions[-int(e.b)]=Rect2(world.to_px(world.center(e))-Vector2(420,420),Vector2(840,840))
	vista=_sprite(world.route.vista,world,-9)
	vista.position=world.size*.5
	vista.scale=(world.size+Vector2(3800,3200))/vista.texture.get_size()
	vista.modulate=Color(.80,.85,.95)
	cloud=_sprite(FX+"clouds.webp",world,-6)
	cloud.modulate=Color(.48,.6,.93,.12)
	_wet=_sprite(FX+"ab_shadow.png",world.ground,1)
	_wet.scale=Vector2(100,37)/_wet.texture.get_size()
	_wet.modulate=Color(.5,.84,1,.52)
	_wet.hide()
	loaded=0
	evicted=0

func _release() -> void:
	if not _textures.inflight.is_empty():
		ResourceLoader.load_threaded_get(_textures.inflight)
		_textures.inflight=""
	_textures.queue.clear()
	_textures.held.clear()

func _sprite(path: String,parent: Node,z: int) -> Sprite2D:
	var s:=Sprite2D.new()
	s.texture=_textures.held[path] if _textures.held.has(path) else world.tex(path)
	s.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.z_index=z
	parent.add_child(s)
	s.set_meta("asset",path)
	return s

func _put(id: int,path: String,p: Vector2,layer: Node,z: int,span:=0.0,foot:=false) -> Sprite2D:
	var s:=_sprite(path,layer,z)
	s.position=world.to_px(p)
	if span>0:s.scale=Vector2.ONE*span/s.texture.get_height()
	if foot:s.set_meta("foot23",true)
	if foot:s.offset=Vector2(0,-s.texture.get_height()*.44)
	live[id].append(s)
	return s

func _relic(id: int,path: String,at: Vector2,h: float) -> Sprite2D:
	var body:=_put(id,path,at,world.stage,0,h,true)
	var shade:=_put(id,FX+"glow.png",at,world.ground,0,h)
	var width:=body.texture.get_width()*body.scale.x
	shade.scale=Vector2(width*1.76,minf(width*.62,h*.49))/shade.texture.get_size()
	shade.position.y-=h*.027
	shade.modulate=Color(.055,.056,.11,.76)
	return body

func _edge_strip(id:int,path:String,corner:int,foot:Vector2,h:float) -> Sprite2D:
	var wall:=_put(id,path,foot,world.stage,0,0.,true)
	var area:=wall.texture.get_size()*.5
	var crop:=Rect2(area*Vector2(corner,1),area)
	var cut:=AtlasTexture.new()
	cut.atlas=wall.texture
	cut.region=crop
	cut.filter_clip=true
	wall.texture=cut
	wall.scale=Vector2.ONE*h/area.y
	wall.offset=Vector2(0,-area.y*.37)
	wall.set_meta("crop",[int(crop.position.x),int(crop.position.y),int(area.x),int(area.y)])
	return wall

func _distant(n: Dictionary) -> void:
	var id:=int(n.id)
	var span:=Vector2(n.width*40,n.height*29)
	var ward:=_sprite(world.route.back,world,-7)
	_skyline[id]=ward
	ward.position=world.to_px(world.center(n))+Vector2(sin(id*2.3),cos(id*1.9))*span*.104
	ward.scale=span*Vector2(1.62,1.73)/ward.texture.get_size()
	ward.flip_h=n.mirror
	ward.modulate=Color(.31,.37,.53,.98) if n.get("below",false) else Color(.69,.74,.87,.93)

func _verge(n:Dictionary) -> void:
	var id:=int(n.id)
	if n.get("below",false) or n.exits.length()<=1 or n.kind not in ["pack","event","key","chest"]:return
	if not (n.template in ["b","d"] or n.kind in ["key","chest"]):return
	var p:Vector2=world.center(n)
	var d:Vector2=AXES[n.exits[id%n.exits.length()]]
	var length:float=n.width if d.x!=0 else n.height
	var offset:=d*length*.37
	var items:Array=MARGINS[int(world.route.stage)-1]
	for side in [-1,1]:
		var normal:=d.orthogonal()*float(side)
		var q:=p+offset+normal*2.5
		for i in 8:
			if not world.nav.contains(q,0.0):break
			q+=normal*.56
		q+=normal*.81
		if world.nav.contains(q,0.0):continue
		var piece:int=items[posmod(id+int(n.patch)+side,items.size())]
		_relic(id,PROPS+"p%02d.webp"%piece,q,76.)
		break

func _inlay(n:Dictionary,at:Vector2,index:int,width:float,alpha:float) -> void:
	var s:=_put(int(n.id),_paving_path,at,world,-3)
	var frame:=posmod(index,6)+6*((int(world.route.stage)-1)%2)
	var cell:=s.texture.get_size()/Vector2(3,4)
	var pos:=Vector2(frame%3,floori(frame/3.0))*cell
	s.region_enabled=true
	s.region_filter_clip_enabled=true
	s.region_rect=Rect2(pos,cell)
	s.scale=Vector2.ONE*width*40./cell.x
	s.offset.y=-[36.,8.,19.,-12.][floori(frame/3.)]
	s.modulate=Color(.56,.65,.82,alpha*.76) if n.get("below",false) else Color(.92,.95,1.,alpha)
	s.material=_paving
	s.set_meta("crop",[int(pos.x),int(pos.y),int(cell.x),int(cell.y)])
	s.set_meta("inlay61",frame%6)
	s.flip_h=posmod(index+int(n.patch)+int(n.id),3)==0
	s.rotation=.038*(posmod(index*29+int(n.id)*13+world.seed_value,9)-4)

func _court_path(n:Dictionary) -> String:
	var below:bool=n.get("below",false)
	if not below and n.kind in ["pack","spawn"] and not n.has("slots") and int(n.patch)%3!=2:
		return ""
	var choices:Array=FLOORS[int(world.route.stage)-1]
	var which:int=choices[1 if below or int(n.patch)%3==0 else 0]
	return PROPS+"room%02d.webp"%which

func _courtyard(n:Dictionary,center:Vector2,rng:RandomNumberGenerator) -> bool:
	var path:=_court_path(n)
	if path=="":return false
	var court:=_put(int(n.id),path,center,world,-3)
	var full:=court.texture.get_size()
	var crop:=Rect2((full*Vector2(.19,.28)).floor(),(full*Vector2(.62,.62)).floor())
	court.region_enabled=true
	court.region_filter_clip_enabled=true
	court.region_rect=crop
	var span:=minf(n.width*.49,27.) if n.kind=="boss" or n.has("slots") else minf(n.width*.34,rng.randf_range(14.,21.))
	if n.get("below",false):span=minf(span,11.)
	court.scale=Vector2.ONE*span*40./crop.size.x
	court.flip_h=n.mirror
	court.material=_court
	court.set_meta("crop",[int(crop.position.x),int(crop.position.y),int(crop.size.x),int(crop.size.y)])
	court.set_meta("court63",true)
	var low:bool=n.get("below",false)
	court.modulate=Color(.63,.76,.95,.86) if low else Color(1.,.94,.91,.85)
	return true

func _pave(n:Dictionary) -> void:
	var p:Vector2=world.center(n)
	var rng:=RandomNumberGenerator.new()
	rng.seed=world.seed_value ^ (int(n.id)*6719+22601)
	var chips:=[0,1,2,3,4,5]
	for k in range(5,0,-1):
		var swap:=rng.randi_range(0,k)
		var old:int=chips[swap]
		chips[swap]=chips[k]
		chips[k]=old
	var inset:=_courtyard(n,p,rng)
	var east:=Vector2.RIGHT.rotated(rng.randf_range(-.49,.49))
	var delta:=east*rng.randf_range(3.7,5.5) if inset else Vector2(rng.randf_range(-2.4,2.4),rng.randf_range(-1.4,1.4))
	var seed_at:=p+delta
	if not world.nav.contains(seed_at,.75):seed_at=p
	_inlay(n,seed_at,chips[0],rng.randf_range(5.4,7.5) if inset else rng.randf_range(8.3,11.9),.69 if inset else .86)
	for k in 2:
		var q:=p
		for attempt in 4:
			var angle:=rng.randf_range(0.,TAU)
			q=p+Vector2.from_angle(angle)*Vector2(rng.randf_range(6.,10.8),rng.randf_range(3.65,5.5))
			if world.nav.contains(q,.8) and q.distance_to(seed_at)>5.:
				_inlay(n,q,chips[k+1],rng.randf_range(4.5,7.2),.74)
				break
	var j:=0
	for d in str(n.exits):
		var axis:Vector2=AXES[d]
		var span:float=n.width if axis.x!=0. else n.height
		for k in 2:
			var offset:=rng.randf_range(-1.05,1.05)
			var dist:=rng.randf_range(.196,.28) if k==0 else rng.randf_range(.345,.435)
			var q:=p+axis*span*dist+axis.orthogonal()*offset
			if world.nav.contains(q,.81):
				_inlay(n,q,chips[(j+3+2*k)%6],rng.randf_range(4.55,7.45),rng.randf_range(.67,.86))
		j+=1

func _district(n: Dictionary) -> void:
	var id:=int(n.id)
	var p: Vector2=world.center(n)
	var at: Vector2=world.point(n)
	if n.kind=="vault" and not world.unlocked:return
	var below:bool=n.get("below",false)
	var ground:=_put(id,n.tile,p,world,-5)
	var span:=Vector2(n.width*40,n.height*29)
	ground.scale=span/ground.texture.get_size()
	ground.flip_h=n.mirror
	ground.modulate=Color(.55,.64,.79) if below else Color.WHITE.lerp(Color.from_string(n.tint,Color.WHITE),.13)
	if n.overlay!="":
		var detail:=_put(id,n.overlay,p,world,-5)
		detail.scale=span/detail.texture.get_size()
		detail.flip_h=n.mirror
		detail.modulate=Color(.41,.49,.68) if below else ground.modulate
	for d in str(n.exits):
		var src:String=({"W":"E","E":"W"}.get(d,d) if n.mirror else d)
		var r:Rect2=ROAD[src]
		var s:=_put(id,n.tile.get_basename()+"-roads.webp",p,world,-4)
		var c:=Rect2(r.position*s.texture.get_size(),r.size*s.texture.get_size())
		s.region_enabled=true
		s.region_rect=c
		s.region_filter_clip_enabled=true
		s.flip_h=n.mirror
		s.modulate=ground.modulate
		s.position+=(ROAD[d].get_center()-Vector2(.5,.5))*span
		s.scale=ground.scale
		s.set_meta("crop",[int(c.position.x),int(c.position.y),int(c.size.x),int(c.size.y)])
	_pave(n)
	FRONTIER.mount(self,n)
	for l: Dictionary in _lights.get(id,[]):
		var lamp:=_put(id,FX+"glow.png",world.point(l),world.ground,0,l.size)
		lamp.scale.y*=.64
		lamp.modulate=Color(Color.from_string(l.tone,Color.WHITE),.52 if n.kind=="camp" else .23)
	if _front.has(id):
		var f: Dictionary=_front[id]
		var replacement:String=f.asset
		if replacement.ends_with("/tower.webp") or replacement.ends_with("/pillar_bl.webp") or replacement.ends_with("/frame1.webp") or replacement.ends_with("/gong.webp"):
			var emblems:=[37,41,45,51]
			replacement=PROPS+"p%02d.webp"%emblems[posmod(id+int(n.patch),emblems.size())]
		_relic(id,replacement,world.point(f),minf(f.height,121.))
	_verge(n)
	debris.place(self,n)
	if n.kind=="boss":
		for c: Dictionary in n.columns:
			var fallen: bool=world.broken.has(c.name)
			var col:=_relic(id,ROOMS+n.room+"/"+c.name+("_down" if fallen else "")+".webp",world.point(c),89 if fallen else 225)
			if not fallen:world.get_parent().parts[c.name]=col
		if world.boss_ready and not world.done.has(id):
			var lit:=_put(id,FX+"glow.png",at,world.ground,0,465)
			lit.modulate=Color(1,.54,.15,.88)
			var beam:=_put(id,FX+"glow.png",at,world.air,0,700,true)
			beam.scale.x*=.14
			beam.modulate=Color(1,.87,.5,.65)
			_relic(id,"res://art/hero/icons/ad_relic_crown_eternity.png",at+Vector2(0,5),69)
		return
	var used: bool=world.done.has(id)
	var ref: String=""
	var extent:=83.0
	match n.kind:
		"stairs","ascent","exit":
			ref=ROOMS+"court/seal_on.webp" if n.kind=="exit" else PROPS+"d03_open.webp"
			extent=166 if n.kind=="exit" else 138
			var pool:=_put(id,FX+"glow.png",at,world.ground,0,245)
			pool.scale.y*=.65
			pool.modulate=Color(.13,.69,1,.84)
			var glint:=_put(id,FX+"glow.png",at+Vector2(0,2.2),world.air,0,156)
			glint.modulate=Color(.22,.79,1,.37)
		"event":
			if not used:ref=PROPS+n.event+".webp"
		"chest","vault":
			ref=PROPS+n.loot+("_open" if used else "")+".webp"
			extent=72 if n.kind=="chest" else 93
			if not used:
				mark(id,at,"cursed" if n.loot=="c04" else "treasure",extent*1.94)
				if n.get("below",false) and id==int(world.route.under)+6:
					var light:=_put(id,FX+"glow.png",at+Vector2(0,3.7),world.air,0,124)
					light.modulate=Color(.2,.98,1.,.73)
					_relic(id,"res://art/ui/ic_lantern.png",at+Vector2(0,3.25),55)
		"key":
			if not used:
				ref=PROPS+"s07.webp"
				_relic(id,"res://art/ui/ic_lock.png",at+Vector2(0,3.2),36)
		"elite":
			if not used and not world.pending.has(id):
				ref=PROPS+"nest.webp"
				extent=103
				mark(id,at,"trap",195.)
		"mini":
			if not used:
				ref=PROPS+"nest.webp"
				at=p+Vector2(-4.75,2.35)
				extent=101
		"portal":
			ref=ROOMS+"court/seal_"+("on" if used else "off")+".webp"
			extent=134
			var halo:=_put(id,FX+"glow.png",at,world.ground,0,218)
			halo.modulate=Color(.26,.9,1,.77 if used else .28)
		"camp":
			ref=PROPS+"beacon.webp"
			extent=65
		"spawn":
			ref=PROPS+"s10.webp"
			at=p+Vector2(-4.6,3.2)
			extent=116
	if not ref.is_empty():_relic(id,ref,at,extent)


func _gate(e: Dictionary) -> void:
	var id:=-int(e.b)
	var p: Vector2=world.center(e)
	if e.gate:
		if not world.unlocked:
			_relic(id,PROPS+"d02.webp",p,216)
			_relic(id,"res://art/ui/ic_lock.png",p+Vector2(0,3.75),60)
		else:
			_relic(id,PROPS+"d02_open.webp",p+Vector2(2.15,2.1),92)
	else:
		for hand in [-1,1]:
			_relic(id,ROOMS+"court/brazier_"+("l" if hand<0 else "r")+".webp",p+Vector2(hand*3.8,0),121)

func invalidate(id: int) -> void:
	if live.has(id):
		debris.forget(id)
		_markers.erase(id)
		if is_instance_valid(_near_label) and int(_near_label.get_meta("near63",-3))/3==id:_near_label.hide()
		if id==int(world.route.boss):world.get_parent().parts.clear()
		for s in live[id]:s.free()
		live.erase(id)
		evicted+=1
	_dirty=true


func _background(view: Rect2) -> void:
	var center:=view.get_center()
	cloud.position=center
	cloud.scale=view.size*1.08/cloud.texture.get_size()
	if world.here>=0:
		var n:Dictionary=world.route.nodes[world.here]
		var hue:=Color.from_string(n.tint,Color.WHITE)
		hue.a=.24 if n.get("below",false) else [.13,.22,.08,.19,.10,.16][int(n.patch)]
		cloud.modulate=cloud.modulate.lerp(hue,.04)
	_wet.visible=world.wading
	if world.wading:_wet.position=world.to_px(world.player)

func _prefetch(view:Rect2) -> void:
	var fringe:=view.grow(1080)
	var next:={}
	var used:={}
	for id:int in _regions:
		if id<0 or not _regions[id].intersects(fringe):continue
		var n:Dictionary=world.route.nodes[id]
		if n.kind=="vault" and not world.unlocked:continue
		var target:Dictionary=used if live.has(id) else next
		target[n.tile]=true
		target[n.tile.get_basename()+"-roads.webp"]=true
		if n.overlay!="":target[n.overlay]=true
		for strip:String in FRONTIER.panels(n,int(world.route.stage)):target[strip]=true
		var court:=_court_path(n)
		if court!="":target[court]=true
	for path:String in used:next.erase(path)
	for path:String in _textures.held.keys():
		if not next.has(path):_textures.held.erase(path)
	_textures.queue.clear()
	for path:String in next:
		if not _textures.held.has(path):_textures._add(path)

func stream(view: Rect2) -> void:
	_background(view)
	_textures.pump()
	peak_warm=maxi(peak_warm,_textures.held.size())
	if not _dirty and _last.size.is_equal_approx(view.size) and _last.position.distance_squared_to(view.position)<4096:return
	_last=view
	var visible:=view.grow(180)
	var keep:=view.grow(410)
	for id:int in _skyline.keys():
		if not _far[id].intersects(keep):
			_skyline[id].free()
			_skyline.erase(id)
	for id:int in _far:
		if not _skyline.has(id) and _far[id].intersects(visible):_distant(world.route.nodes[id])
	for id in live.keys():
		if not _regions[id].intersects(keep):invalidate(id)
	for id: int in _regions:
		if live.has(id) or not _regions[id].intersects(visible):continue
		live[id]=[]
		if id>=0:_district(world.route.nodes[id])
		else:_gate(world.route.edges[-id-1])
		loaded+=1
	peak_live=maxi(peak_live,live.size())
	_prefetch(view)
	if _refresh_left<=0.:_highlights()
	_dirty=false
