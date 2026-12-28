extends Node2D
## 一間房：算好光的底圖、會擋人的物件、火、門、封印石、可以打斷的東西。座標單位是底圖像素。
## 建築擺下去就不會動，只有打斷時換成另一張圖。
const ART:=preload("res://scripts/room/art.gd")
const PLANE:=preload("res://scripts/room/plane.gd")
const GLOW:=preload("res://art/fx/glow.png")
const FLAME:=preload("res://art/fx/flame.webp")
var id:=""
var plane:=PLANE.new()
var frame_height:=720.0        # 鏡頭涵蓋的底圖高度，非裝置像素
var standard_height:=720.0
var meta:Dictionary={}
var ground:=Node2D.new()
var stage:=Node2D.new()
var air:=Node2D.new()
var sky:=Sprite2D.new()
var key:=Color.WHITE            # 這間的主光偏什麼色，怪和隊長跟著染
var mists:Array=[]              # 島邊飄的霧，不蓋住打鬥的地方
var parts:Dictionary={}
var blocks:Array=[]
var levels:Array=[]
var fires:Array[Vector2]=[]
var flames:Array[Sprite2D]=[]
var halos:Array[Sprite2D]=[]
var tone_img:Image
var moon:Texture2D
var pano:Texture2D
var moon_rect:=Rect2(-11,-8,22,16)
var probes:Array=[]
var xs:Array=[]
var ys:Array=[]
var clock:=0.0
var shut:=true
var over:Dictionary={}           # 這一趟給這間的天色，蓋過房間原本的
var dark:=0.0                    # 熄月：1 是全黑，只剩燈和火盆
var dark_to:=0.0
var back:=false
var cold:Array=[]                # 還亮著的冷燈，記火盆的號碼
var unlit:=-1                    # 等人點亮的火盆
var lit:=ShaderMaterial.new()
var lamp_at:=Vector2(0,-99)      # 隊長的燈在哪（公尺），怪身上的暖光也看它
var add_mat:=CanvasItemMaterial.new()
var warmup:=preload("res://scripts/room/warmup.gd").new()
var arrivals:Dictionary={}
var perf:={"room":"","setup_us":0,"warm_count":0,"warm_us":0,"spawned":0,"spawn_us":0,"spawn_max_us":0,"spawn_at_entry":0}

func prefetch(plan:Dictionary,index:int,foes:Dictionary,expanded:=false) -> void:
	warmup.prepare(plan,index,foes,expanded)

func take_warmup(previous:Node2D,dest:String) -> void:
	warmup=previous.warmup
	if warmup.target==dest:
		arrivals=warmup.held
		perf.warm_count=arrivals.size()
		perf.warm_us=warmup.cost_us
	warmup.held={}
	warmup.queue.clear()
	warmup.target=""

func record_spawn(elapsed_us:int) -> void:
	perf.spawned+=1
	perf.spawn_us+=elapsed_us
	perf.spawn_max_us=maxi(perf.spawn_max_us,elapsed_us)
	if clock==0.0:perf.spawn_at_entry+=1

func setup(name_:String,from_back:=false) -> void:
	var start:=Time.get_ticks_usec()
	id=name_
	back=from_back
	var dir:="res://art/rooms/%s/"%id
	plane.load_room(dir+"room.json")
	meta=plane.meta.duplicate()
	meta.merge(over,true)
	if back:      # 從另一邊進：原本的門變入口，原本的入口變出口
		var in_:Array=meta.enter
		meta.enter=[meta.doors.exit.at[0],meta.doors.exit.at[1]]
		meta.doors={"exit":{"at":in_}}
	levels=meta.get("levels",[])
	add_mat.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	moon=load(dir+"moon.png")
	pano=load(dir+"pano.png")
	var m:Array=meta.moon_rect
	moon_rect=Rect2(m[0],m[1],m[2],m[3])
	tone_img=(load(dir+"light.png") as Texture2D).get_image()
	if tone_img.is_compressed():tone_img.decompress()
	var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dir+"probes.json"))
	xs=d.xs
	ys=d.ys
	for p in d.probes:
		var c:Array[Vector3]=[]
		for v in p.cube:c.append(Vector3(v[0],v[1],v[2]))
		probes.append([c[0],c[1],c[4],c[5],c[3],c[2]])
	sky.texture=ART.tex("res://art/fx/clouds.webp")
	sky.scale=Vector2.ONE*plane.size.x*1.6/sky.texture.get_width()
	var sk:Array=meta.get("sky",[1,1,1])
	sky.modulate=Color(sk[0],sk[1],sk[2])
	var kc:Array=meta.get("key",[1,1,1])
	key=Color(kc[0],kc[1],kc[2])
	add_child(sky)
	lit.shader=preload("res://shaders/room.gdshader")
	var wa:Array=meta.get("wash",[1,1,1])
	lit.set_shader_parameter("wash",Vector3(wa[0],wa[1],wa[2]))
	var floor_:=_pic(dir+"base.webp",Vector2.ZERO)
	# 村口已有烘焙光影。不支援 ASTC 的 iOS 裝置直接使用通用底圖，保留火光圖層。
	if id!="village" or not OS.has_feature("ios") or not ART.plain():
		floor_.material=lit
		# 僅地板邊緣漸隱，前景物件仍用原本的 alpha。
		lit.set_shader_parameter("shore",Vector2(72,58) if id!="village" else Vector2(44,26))
	add_child(floor_)
	add_child(ground)
	stage.y_sort_enabled=true
	stage.z_index=4
	air.z_index=6
	add_child(stage)
	add_child(air)
	for n in meta.occ:
		var o:Dictionary=meta.occ[n]
		if not ResourceLoader.exists(dir+n+".webp"):continue
		var foot:=Vector2(o.foot[0],o.foot[1])
		var s:=_pic(dir+n+".webp",Vector2.ZERO)
		s.position=to_px(foot)
		s.offset=Vector2(o.pos[0],o.pos[1])-s.position
		s.material=lit
		stage.add_child(s)
		parts[n]=s
		if str(n).ends_with("_open") or str(n).ends_with("_down") or str(n).ends_with("_on"):s.visible=false
		elif float(o.r)>0:blocks.append(Vector4(foot.x,foot.y,float(o.r),0))
	if meta.has("mist"):
		var mc:Array=meta.mist
		for q in [[.18,.30,.9],[.82,.27,.8],[.30,.98,1.0],[.78,1.0,.9]]:
			var f:=Sprite2D.new()
			f.texture=GLOW
			f.modulate=Color(mc[0],mc[1],mc[2],mc[3])
			f.position=Vector2(plane.size.x*q[0],plane.size.y*q[1])
			f.scale=Vector2(plane.size.x*.62,plane.size.y*.20)*q[2]/GLOW.get_width()
			f.set_meta("x",f.position.x)
			air.add_child(f)
			mists.append(f)
	for b in meta.blocks:blocks.append(Vector4(b[0],b[1],b[2],0))
	for f in meta.fires:_fire(Vector2(f[0],f[1]),float(f[3]) if f.size()>3 else 1.42)
	perf.room=id
	perf.setup_us=Time.get_ticks_usec()-start
	if OS.is_debug_build():print("R18_ROOM ",JSON.stringify(perf))

func street_tile(path:String) -> void:
	# 用第四關三幅原畫辨認街口，保留水晶巷的遮擋、地形碰撞及光源。
	var base:Sprite2D=ground.get_parent().get_child(ground.get_index()-1)
	var old_size:=base.texture.get_size()
	base.texture=ART.tex(path)
	base.scale=old_size/base.texture.get_size()

func _pic(path:String,at:Vector2) -> Sprite2D:
	var s:=Sprite2D.new()
	# 村口底圖已是一般紋理，無須再從繪圖裝置讀回。
	s.texture=load(path) if path=="res://art/rooms/village/base.webp" else ART.tex(path)
	s.centered=false
	s.position=at
	s.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return s

func _fire(at:Vector2,high:=1.42) -> void:
	fires.append(at)
	var m:float=metre(at)
	var hold:=Node2D.new()
	hold.position=to_px(at)+Vector2(0,1)
	stage.add_child(hold)
	var f:=Sprite2D.new()
	f.texture=FLAME
	f.hframes=8
	f.vframes=6
	f.material=add_mat
	f.scale=Vector2.ONE*m*1.75/232.0
	f.position=Vector2(0,-high*PLANE.TILT*m-.62*m)
	f.set_meta("seed",int(absf(at.x)*7)%48)
	hold.add_child(f)
	flames.append(f)
	f.set_meta("halo",halos.size())
	for spec in [[Vector2(0,-(high+.4)*PLANE.TILT*m),3.4,Color(1,.50,.20,.42),hold],[to_px(at),7.5,Color(1,.42,.14,.16),ground]]:
		var h:=Sprite2D.new()
		h.texture=GLOW
		h.material=add_mat
		h.position=spec[0]
		h.scale=Vector2(1,.72 if spec[3]==ground else 1.0)*spec[1]*m/GLOW.get_width()
		h.modulate=spec[2]
		h.set_meta("a",spec[2].a)
		spec[3].add_child(h)
		halos.append(h)

## 火盆三種樣子：暖火、冷燈（藍火，照著的怪砍不痛）、還沒點
func set_fire(i:int,how:String) -> void:
	cold.erase(i)
	if unlit==i:unlit=-1
	if how=="cold":cold.append(i)
	if how=="out":unlit=i
	flames[i].visible=how!="out"
	flames[i].modulate=Color(.30,.75,2.2) if how=="cold" else Color.WHITE
	var h:int=flames[i].get_meta("halo")
	for k in 2:
		var warm:=Color(1,.50,.20) if k==0 else Color(1,.42,.14)
		var c:=Color(.25,.55,1.0) if how=="cold" else warm
		halos[h+k].modulate=Color(c.r,c.g,c.b,halos[h+k].modulate.a)
		halos[h+k].set_meta("a",0.0 if how=="out" else ([.60,.34] if how=="cold" else [.42,.16])[k])
	var at:=PackedVector2Array()
	for n in 2:at.append(to_px(fires[n]) if n<fires.size() and (n in cold or n==unlit) else Vector2(-9999,-9999))
	lit.set_shader_parameter("cold",at)
	lit.set_shader_parameter("cold_far",metre(fires[i])*5.2)
	lit.set_shader_parameter("cold_out",1.0 if unlit>=0 else 0.0)

func cold_at(p:Vector2) -> bool:
	for i in cold:
		if fires[i].distance_to(p)<4.6:return true
	return false

## 每格由主流程叫：燈的位置、強弱
func carry(at:Vector2,far:float,power:float) -> void:
	lamp_at=at
	lit.set_shader_parameter("lamp",to_px(at,.35))
	lit.set_shader_parameter("reach",metre(at)*2.2*far)
	lit.set_shader_parameter("lamp_power",power*(1.0+.05*sin(clock*9.1)+.03*sin(clock*23.7)))

func floor_h(p:Vector2) -> float:
	for l in levels:
		if p.y<=float(l[1]):return lerpf(l[2],l[3],clampf((p.y-float(l[0]))/(float(l[1])-float(l[0])),0,1))
	return float(levels[-1][3]) if levels.size() else 0.0

func to_px(p:Vector2,up:=0.0) -> Vector2:
	return plane.to_px(p,up+floor_h(p))

func metre(p:Vector2) -> float:
	return plane.metre(p)

func light_at(px:Vector2) -> Color:
	var u:=(px/plane.size*Vector2(tone_img.get_size())).clamp(Vector2.ONE,Vector2(tone_img.get_size())-Vector2(2,2))
	return tone_img.get_pixel(int(u.x),int(u.y))

func _span(a:Array,v:float) -> Vector2:
	for i in a.size()-1:
		if v<a[i+1] or i==a.size()-2:return Vector2(i,clampf((v-a[i])/(a[i+1]-a[i]),0,1))
	return Vector2.ZERO

func ambient_at(p:Vector2) -> PackedVector3Array:
	var i:=_span(xs,p.x)
	var j:=_span(ys,p.y)
	var w:=xs.size()
	var out:=PackedVector3Array()
	for k in 6:
		var a:Vector3=probes[int(j.x)*w+int(i.x)][k].lerp(probes[int(j.x)*w+int(i.x)+1][k],i.y)
		var b:Vector3=probes[(int(j.x)+1)*w+int(i.x)][k].lerp(probes[(int(j.x)+1)*w+int(i.x)+1][k],i.y)
		out.append(a.lerp(b,j.y))
	return out

func keep_inside(p:Vector2,r:float) -> Vector2:
	for b:Vector4 in blocks:
		var d:=p-Vector2(b.x,b.y)
		if d.length()<b.z+r:p=Vector2(b.x,b.y)+(d.normalized() if d.length()>.001 else Vector2.DOWN)*(b.z+r)
	if meta.has("ell"):      # 月輪庭門前半圓的台階
		var e:Array=meta.ell
		var g:=Vector2((p.x-e[0])/e[2],(p.y-e[1])/e[3])
		if g.length()<1.0+r*.2:
			g=g.normalized()*(1.0+r*.2)
			p=Vector2(e[0]+g.x*e[2],e[1]+g.y*e[3])
	var w:Array=meta.walk
	return p.clamp(Vector2(w[0]+r,w[2]+r),Vector2(w[1]-r,w[3]-r))

func swap(from:String,to:String) -> void:
	if parts.has(from):parts[from].visible=false
	if parts.has(to):parts[to].visible=true

## 柱子打斷：換成斷掉的那張，原地只剩矮樁。
func snap_pillar(n:String) -> void:
	swap(n,n+"_down")
	for i in blocks.size():
		var o:Dictionary=meta.occ[n]
		if absf(blocks[i].x-o.foot[0])<.01 and absf(blocks[i].y-o.foot[1])<.01:blocks[i].z=.75

func door_at() -> Vector2:
	var d:Dictionary=meta.doors.get("exit",{})
	return Vector2(d.at[0],d.at[1]) if d.has("at") else Vector2(0,99)

## 門前人走得到的那一點。門在高臺或牆裡時，用這個判定進門。
func door_step() -> Vector2:
	return keep_inside(door_at(),.36)

func open_door() -> void:
	shut=false
	if not back:swap("exit_shut","exit_open")
	var h:=Sprite2D.new()      # 門後的光照進來鋪在地上，不畫箭頭
	h.texture=GLOW
	h.material=add_mat
	var at:=door_at()
	h.position=to_px(at-Vector2(0,.9))
	h.scale=Vector2(1.0,.80)*7.0*metre(at)/GLOW.get_width()
	h.modulate=Color(.40,.62,1,0)
	h.set_meta("a",.55)
	ground.add_child(h)
	halos.append(h)

func light_seal(on:bool) -> void:
	if on:swap("seal_off","seal_on")
	else:swap("seal_on","seal_off")

## 這一點（公尺）從鏡頭看過去，有沒有被前面的柱子擋住
func blocked(p:Vector2,grow:=0.0) -> bool:
	for n in parts:
		if _over(n,p,grow):return true
	return false

func _over(n:String,p:Vector2,grow:float) -> bool:
	var o:Dictionary=meta.occ[n]
	if not parts[n].visible or float(o.foot[1])>=p.y-.1:return false
	return Rect2(o.pos[0],o.pos[1],o.size[0],o.size[1]).grow(grow*metre(p)).has_point(to_px(p,.9))

func tick(dt:float,eye:Vector2,who:Vector2) -> void:
	clock+=dt
	if clock>.85 and not arrivals.is_empty():arrivals.clear()
	warmup.pump()
	# 只讓建物蓋過身體的區域淡出。用實際 Y 排序腳點，包含地面高低差。
	var foot:=to_px(who)
	lit.set_shader_parameter("hero_focus",Vector3(foot.x,foot.y,metre(who)))
	sky.position=plane.size*.5+(eye-plane.size*.5)*.55
	# 超寬螢幕、遠鏡及房間邊角仍由同張遠景覆蓋，保留少量運鏡餘量。
	var frame:=get_viewport_rect().size
	var extent:=frame*frame_height/maxf(1,frame.y)+(sky.position-eye).abs()*2+Vector2(48,48)
	var fill:=extent/sky.texture.get_size()
	sky.scale=Vector2.ONE*maxf(plane.size.x*1.6/sky.texture.get_width(),maxf(fill.x,fill.y))
	if dark!=dark_to:
		dark=move_toward(dark,dark_to,dt*1.6)
		lit.set_shader_parameter("night",lerpf(.86,.20,dark))
		var c:Array=meta.get("sky",[1,1,1])
		sky.modulate=Color(c[0],c[1],c[2]).darkened(dark*.75)
	for i in mists.size():mists[i].position.x=mists[i].get_meta("x")+sin(clock*.11+i*2.1)*plane.size.x*.05
	for f in flames:f.frame=(int(clock*24)+int(f.get_meta("seed")))%48
	for k in halos.size():halos[k].modulate.a=lerpf(halos[k].modulate.a,halos[k].get_meta("a")*(.88+.10*sin(clock*9.1+k*2.1)+.07*sin(clock*17.3+k)),1-exp(-dt*6))
