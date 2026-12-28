extends "res://scripts/actors/actor_view.gd"
## 逐格圖集角色：小怪、石鬼、守門的、村民都用這支。美術給一個資料夾：sheet.json 加一到多張圖。
## sheet.json：{"tall":身高公尺,"ppm":一公尺幾像素,"dirs":[角度…],"flip":是否允許左右翻,"pages":["a.webp"],
##   "clips":{"walk":{"fps":10,"loop":true,"n":8}}（或用 "at":[每格從第幾秒開始] 代替 fps，打中那格才對得準）,"cells":{"walk":[[方向0的格…],[方向1…]]},"points":{"head":{"walk":[[[x,y]…]]}}}
## 每格 [頁,x,y,w,h,腳x,腳y]。每個動作格數可以不同，方向可以 1、2、4、5、8 個；角度 0 是右、90 是往深處。
const LOOK:="res://shaders/foe.gdshader"
const CAST:="res://shaders/foe_cast.gdshader"
const GLOW:=preload("res://art/fx/glow.png")
const ART:=preload("res://scripts/room/art.gd")
const SHADOW_DIR:=Vector2(.80,.44)      # 跟場景同一個月光
static var books:Dictionary={}
enum Framing { ORIGINAL, MOB, BOSS }
var framing:=Framing.ORIGINAL
var idle_px:=0.0
var peak_px:=0.0
var book:Dictionary
var pages:Array=[]
var body:=Sprite2D.new()
var shade:=Sprite2D.new()
var contact:=Sprite2D.new()
var cast2:=Sprite2D.new()       # 提燈照出來的影子：背對燈往外拉，離燈三公尺外不畫
var glow:=Sprite2D.new()
var look:=ShaderMaterial.new()
var drop:=ShaderMaterial.new()
var drop2:=ShaderMaterial.new()
var clip:="idle"
var t:=0.0
var rate:=1.0
var dir:=0
var frame_i:=0
var size_k:=1.0
var foot_r:=.4
var hot:=0.0
var flash_v:=0.0
var fade:=1.0
var snuff:=Vector2.ONE      # 左右兩盞燈（畫面上的左右）
var lift:=0.0              # 離地幾公尺（會飛的）
var squash:=0.0
var alive:=1.0
var shown:=0.0             # 倒下後身體還亮著
var gild:=0.0              # 寶物的金光照在身上，0 到 1
var tone:=1.0               # 這間房給怪的明暗調整：站在白岩上壓暗、焦土上提亮
var cell:Array=[]
var sent:Dictionary={}
var beat:=randi()%3
var sun:=1.0
var side:=1.0

func open(folder:String,owner_room:Node2D,radius:float,role:=Framing.ORIGINAL) -> void:
	room=owner_room
	foot_r=radius
	if not books.has(folder):books[folder]=JSON.parse_string(FileAccess.get_file_as_string(folder+"/sheet.json"))
	book=books[folder]
	framing=role
	# 同圖集只量一次。用站姿高度定標，首領另計舉拳等最高格，避免每換一格就忽大忽小。
	if framing!=Framing.ORIGINAL:
		if not book.has("_idle_px"):
			var total:=0.0
			var count:=0
			for facing in book.cells.idle:
				for frame in facing:
					total+=float(frame[4])
					count+=1
			book._idle_px=total/maxi(count,1)
		idle_px=maxf(1.0,float(book._idle_px))
	if framing==Framing.BOSS:
		if not book.has("_peak_px"):
			var highest:=1.0
			for action in book.cells.values():
				for facing in action:
					for frame in facing:highest=maxf(highest,float(frame[4]))
			book._peak_px=highest
		peak_px=float(book._peak_px)
	for p in book.pages:pages.append(ART.tex(folder+"/"+p))
	tone=float(room.meta.get("monster_tone",1.0))
	contact.texture=GLOW
	contact.modulate=Color(.01,.012,.05,.80)
	contact.z_index=-2
	drop.shader=load(CAST)
	drop2.shader=drop.shader
	look.shader=load(LOOK)
	for q:ShaderMaterial in [look,drop,drop2]:q.set_shader_parameter("tall_px",float(book.tall)*float(book.ppm)*.72)
	shade.material=drop
	cast2.material=drop2
	cast2.z_index=-2
	cast2.visible=false
	shade.z_index=-2
	body.material=look
	for n:Sprite2D in [contact,shade,cast2,body]:
		n.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(n)
	for s:Sprite2D in [body,shade,cast2]:
		s.region_enabled=true
		s.centered=false
	glow.texture=GLOW
	glow.material=room.add_mat
	glow.visible=book.has("lamp")
	add_child(glow)

func play(name_:String,speed:=1.0,_blend:=0.0) -> void:
	rate=speed
	if not book.clips.has(name_):name_="idle"
	if clip==name_ and book.clips[name_].get("loop",false):return
	clip=name_
	t=0

func length(name_:String) -> float:
	var c:Dictionary=book.clips.get(name_,book.clips.idle)
	return float(c.len) if c.has("at") else float(c.n)/float(c.fps)

func _face(f:Vector2) -> bool:
	var best:=INF
	var turn:=false
	var a:=rad_to_deg(f.angle())
	for i in book.dirs.size():
		for m in ([false,true] if book.get("flip",false) else [false]):
			var d:=float(book.dirs[i])
			# 正面與背面的鏡射方向相同，不能因為滯後角度的加權而把非對稱裝備翻面。
			if m and is_zero_approx(fposmod(d,180.0)-90.0):continue
			if m:d=180.0-d
			var gap:=absf(wrapf(a-d,-180,180))-(6.0 if i==dir else 0.0)      # 稍微黏住，才不會在兩個方向之間抖
			if gap<best:
				best=gap
				dir=i
				turn=m
	return turn

func place(at:Vector2,facing:Vector2,dt:float,_quick:=false,_speed:=0.0,_low:=false) -> void:
	t+=dt*rate
	var turn:=_face(facing)
	var c:Dictionary=book.clips[clip]
	if c.has("at"):
		var now:=fmod(t,float(c.len)) if c.get("loop",false) else t
		frame_i=0
		while frame_i<int(c.n)-1 and now>=float(c.at[frame_i+1]):frame_i+=1
	else:
		frame_i=int(t*float(c.fps))
		frame_i=frame_i%int(c.n) if c.get("loop",false) else mini(frame_i,int(c.n)-1)
	var fresh:Array=book.cells[clip][dir][frame_i]
	if fresh!=cell:      # 換格才重設圖和範圍
		cell=fresh
		var area:=Rect2(cell[1],cell[2],cell[3],cell[4])
		for s:Sprite2D in [body,shade,cast2]:
			s.texture=pages[int(cell[0])]
			s.region_rect=area
			s.offset=-Vector2(cell[5],cell[6])
		for q:ShaderMaterial in [look,drop,drop2]:
			q.set_shader_parameter("box",Vector4(area.position.x,area.position.y,area.size.x,area.size.y))
			q.set_shader_parameter("foot_y",float(cell[6]))
	position=room.to_px(at)
	var m:float=room.metre(at)
	var s:float=m/float(book.ppm)*size_k
	if framing==Framing.MOB:
		s=clampf(s,.112*room.standard_height/idle_px,.150*room.standard_height/idle_px)
	elif framing==Framing.BOSS:
		s=minf(s,.29*minf(room.standard_height,room.frame_height)/peak_px)
	var f:=-1.0 if turn else 1.0
	body.scale=Vector2(s*f*(1.0+squash),s*(1.0-squash))
	contact.scale=Vector2(foot_r*2.9,foot_r*2.0)*m/GLOW.get_size()
	shade.transform=Transform2D(Vector2(s*f,0),Vector2(-SHADOW_DIR.x*s,-SHADOW_DIR.y*s),Vector2.ZERO)
	var away:Vector2=at-room.lamp_at
	var close:=clampf(1.0-away.length()/3.0,0,1)
	cast2.visible=close>.03 and fade>.1
	if cast2.visible:
		var d:=away.normalized()
		var long_:=.75+.75*(1.0-close)      # 越遠拉越長、越淡
		cast2.transform=Transform2D(Vector2(s*f,0),Vector2(-d.x*s,d.y*.72*s)*long_,Vector2.ZERO)
		drop2.set_shader_parameter("power",snappedf(.85*close*fade,.02))
	beat+=1
	if beat%3==0 or beat<4:_light(at)      # 受光三格算一次，每隻錯開
	_put("warm_side",side*f)
	_put("flash",flash_v)
	_put("hot",hot)
	var on:=Vector2(1 if snuff.x>0 else 0,1 if snuff.y>0 else 0)
	_put("snuff",Vector2(on.y,on.x) if turn else on)
	body.position.y=-lift*m
	_put("sat",lerpf(float(book.get("sat",.72)),1.0,hot))
	_put("fade",fade)
	_put("alive",alive)
	_put("shown",shown)
	_put_drop(snappedf((.26+.52*sun)*fade,.02))
	if glow.visible:
		glow.position=_mark("lamp",f)-position
		glow.scale=Vector2.ONE*m*float(book.lamp)/GLOW.get_width()
		glow.modulate=Color(.55,.72,1.0,.50*fade*alive).lerp(Color(1,.22,.10,.75*fade),hot)

func _light(at:Vector2) -> void:
	var lum:float=room.light_at(position).get_luminance()
	sun=clampf((lum-.10)/.22,0,1)
	var warm:=0.0
	for fire:Vector2 in room.fires:
		var near:=1.0-at.distance_to(fire)/4.6
		if near>warm:
			warm=near
			side=1.0 if fire.x>at.x else -1.0
	var near_lamp:float=(1.0-at.distance_to(room.lamp_at)/3.0)*.8      # 隊長的燈
	if near_lamp>warm:
		warm=near_lamp
		side=1.0 if room.lamp_at.x>at.x else -1.0
	var base:=Color(.52,.57,.74).lerp(Color(.96,.96,1.0),clampf(lum/.40,0,1)).lerp(Color(1.10,.92,.76),warm*.55)*tone
	base*=Color(room.key.r,room.key.g,room.key.b)*lerpf(1.0,.42+.5*warm,room.dark)
	if gild>0:base=base.lerp(Color(1.42,1.20,.86),gild)
	base.a=1
	_put("tint",base)
	_put("warm_power",warm*1.25+gild*1.1)
	_put("rim_power",.22+.26*sun)

## 跟上次一樣就不送，三十隻怪省下大半材質更新
func _put(k:String,v:Variant) -> void:
	if sent.get(k)==v:return
	sent[k]=v
	look.set_shader_parameter(k,v)

func _put_drop(v:float) -> void:
	if sent.get("power")==v:return
	sent.power=v
	drop.set_shader_parameter("power",v)

func _mark(n:String,f:float) -> Vector2:
	var p:Array=book.points.get(n,{}).get(clip,[])
	if p.is_empty():return position+Vector2(0,-float(book.tall)*.55*room.metre(Vector2.ZERO))
	var q:Array=p[dir][frame_i]
	return position+Vector2((float(q[0])-float(cell[5]))*f,float(q[1])-float(cell[6]))*absf(body.scale.y)

func point(n:String) -> Vector2:
	return _mark(n,signf(body.scale.x))

func flash(v:float) -> void:
	flash_v=v
