extends RefCounted
## 連續手繪底圖、方向接片、霧後遠景、腳點遮擋和事件層各自串流。
const FX := "res://art/fx/"
const PROPS := "res://r13/art/"
const ROOMS := "res://art/rooms/"
const MARGINS := [[21,27,44],[22,26,47],[11,12,36],[37,54,59],[18,39,55],[40,48,57],[32,46,53],[41,45,51],[25,55,56],[31,33,38]]
# 地面座標以正 Y 指北，投影到螢幕時才反向。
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

func bind(owner: Node2D) -> void:
	for id in live.keys():invalidate(id)
	for s:Sprite2D in _skyline.values():s.free()
	_skyline.clear()
	_far.clear()
	_textures.queue.clear()
	_textures.held.clear()
	peak_live=0
	peak_warm=0
	for layer in [cloud,vista,_wet]:
		if is_instance_valid(layer):layer.free()
	world=owner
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
		# 遠景共用同一張紋理，不必因為看到一角樹冠就載入整個街區。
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
	# 即使正好在預載途中回村，也要收回背景請求，避免紋理留在 ResourceLoader。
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
	var shade:=_put(id,FX+"glow.png",at,world.ground,0,h*.74)
	shade.scale.y*=.49
	shade.modulate=Color(.04,.06,.13,.88)
	return _put(id,path,at,world.stage,0,h,true)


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
	# 沿實際碰撞帶外側擺放窄巷路標，避開地標、王門與營火。
	var id:=int(n.id)
	if n.get("below",false) or n.exits=="" or n.kind not in ["pack","event","key","chest"]:return
	if not (n.template in ["b","d"] or n.kind in ["key","chest"]):return
	var p:Vector2=world.center(n)
	var d:Vector2=AXES[n.exits[id%n.exits.length()]]
	var length:float=n.width if d.x!=0 else n.height
	var offset:=d*length*.30
	if n.kind in ["chest","key"] and n.exits.length()==1:offset=-d*3.25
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
		_relic(id,PROPS+"p%02d.webp"%piece,q,86 if piece>=21 and piece<=30 else 114)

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
	for l: Dictionary in _lights.get(id,[]):
		var lamp:=_put(id,FX+"glow.png",world.point(l),world.ground,0,l.size)
		lamp.scale.y*=.64
		lamp.modulate=Color(Color.from_string(l.tone,Color.WHITE),.52 if n.kind=="camp" else .23)
	if _front.has(id):
		var f: Dictionary=_front[id]
		_relic(id,f.asset,world.point(f),f.height)
	_verge(n)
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
			extent=58 if n.kind=="chest" else 88
		"key":
			if not used:
				ref=PROPS+"s07.webp"
				_relic(id,"res://art/ui/ic_lock.png",at+Vector2(0,3.2),36)
		"elite","mini":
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
	# 只留一圈緩衝帶，走遠或傳送就釋放。已顯示的圖由 Sprite2D 持有即可。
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
	_dirty=false
