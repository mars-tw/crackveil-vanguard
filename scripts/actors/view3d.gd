extends "res://scripts/actors/actor_view.gd"
## 把一個即時 3D 角色貼回 2D 場景：同一顆鏡頭裁到角色身邊那一塊，月光、火光、環境光都用這間房的。
## 怪和頭目走圖集（sheet_view.gd），不用這支。
const CARD:=preload("res://shaders/hero_card.gdshader")
const SHADE:=preload("res://shaders/hero_shadow.gdshader")
const GLOW:=preload("res://art/fx/glow.png")
const MOON_DIR:=Vector3(.5894,-.6608,.4643)
const NEAR:=18.0
var reach:=4.4             # 小視窗涵蓋幾公尺
var lift:=.74              # 視窗中心比腳底高多少（畫面公尺）
var cast_m:=4.3
var cast_px:=224
var tall:=1.08             # 影子剪影中心高度
var foot_r:=.42
var view:=SubViewport.new()
var lens:=Camera3D.new()
var cast_view:=SubViewport.new()
var cast_lens:=Camera3D.new()
var moonlight:=DirectionalLight3D.new()
var lamps:Array[OmniLight3D]=[]
var key:=OmniLight3D.new()
var back:=OmniLight3D.new()
var body:=Sprite2D.new()
var shade:=Sprite2D.new()
var contact:=Sprite2D.new()
var card:=ShaderMaterial.new()
var cast_mat:=ShaderMaterial.new()
var shared:Dictionary={}
var mats:Array[ShaderMaterial]=[]
var quality:=1.0
var low_vram:=OS.has_feature("ios") and not RenderingServer.has_os_feature("astc")
var clock:=0.0
var spot:=Vector2.ZERO
var warm:=1.0

func build(owner_room:Node2D) -> void:
	for v:SubViewport in [view,cast_view]:
		v.transparent_bg=true
		v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		v.gui_disable_input=true
		v.positional_shadow_atlas_size=0
	view.size=Vector2i(384,384)
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_DISABLED if low_vram else Viewport.MSAA_4X
	view.mesh_lod_threshold=0
	cast_view.size=Vector2i(cast_px,cast_px)
	cast_view.debug_draw=Viewport.DEBUG_DRAW_UNSHADED
	contact.texture=GLOW
	contact.modulate=Color(.01,.012,.05,.72)
	contact.z_index=-2
	shade.z_index=-2
	for n:Sprite2D in [contact,shade,body]:
		n.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(n)
	add_child(view)
	var e:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_CLEAR_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.BLACK
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.46
	e.environment=env
	view.add_child(e)
	view.add_child(moonlight)
	moonlight.look_at_from_position(Vector3.ZERO,MOON_DIR,Vector3.UP)
	moonlight.light_color=Color(.58,.74,1.0)
	moonlight.light_energy=6.4/PI
	moonlight.shadow_enabled=not low_vram
	moonlight.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	moonlight.directional_shadow_max_distance=60
	moonlight.shadow_bias=.03
	moonlight.shadow_normal_bias=.6
	for k in 5:
		var o:=OmniLight3D.new()
		o.omni_attenuation=2.0
		view.add_child(o)
		lamps.append(o)
	key.light_color=Color(.80,.86,1.0)
	key.light_energy=.95
	key.omni_range=60
	key.omni_attenuation=0.0
	view.add_child(key)
	# 分出人物靠打光：從背後右上打一盞暖光，照在肩膀和頭上，不描邊
	back.light_color=Color(1.0,.66,.36)
	back.light_energy=2.3
	back.omni_range=60
	back.omni_attenuation=0.0
	view.add_child(back)
	lens.projection=Camera3D.PROJECTION_FRUSTUM
	lens.keep_aspect=Camera3D.KEEP_HEIGHT
	view.add_child(lens)
	lens.make_current()
	add_child(cast_view)
	cast_view.world_3d=view.find_world_3d()
	cast_lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	cast_lens.near=.5
	cast_lens.far=30
	cast_view.add_child(cast_lens)
	cast_lens.make_current()
	card.shader=CARD
	body.material=card
	body.texture=view.get_texture()
	cast_mat.shader=SHADE
	shade.material=cast_mat
	shade.texture=cast_view.get_texture()
	enter(owner_room)

## 換到另一間房：鏡頭、月光遮罩、環境光、燈全部換。
func enter(r:Node2D) -> void:
	room=r
	lens.position=v3(Vector2(room.plane.eye.x,room.plane.eye.y),room.plane.eye.z)
	lens.rotation=Vector3(-float(room.meta.cam.pitch),0,0)
	var b:Rect2=room.moon_rect
	var rect:=Vector4(b.position.x,b.position.y,b.size.x,b.size.y)
	shared={"amb_power":2.1,"env_power":2.2,"moon_tex":room.moon,"pano_tex":room.pano,"moon_dir":MOON_DIR,"floor_rect":rect,"amb":room.ambient_at(spot),"floor_y":0.0}
	paint(shared)
	cast_mat.set_shader_parameter("moon_tex",room.moon)
	cast_mat.set_shader_parameter("floor_rect",rect)

func paint(d:Dictionary) -> void:
	shared.merge(d,true)
	for m in mats:
		for k in d:m.set_shader_parameter(k,d[k])

static func v3(p:Vector2,h:=0.0) -> Vector3:
	return Vector3(p.x,h,-p.y)

func frame(at:Vector2,dt:float) -> void:
	spot=at
	clock+=dt
	var h:float=room.floor_h(at)
	var plane=room.plane
	var px:Vector2=room.to_px(at)
	var m:float=plane.metre(at)
	position=px
	var s:=m*reach
	var c:=px-Vector2(0,m*lift)
	var unit:float=NEAR/(plane.lens*plane.size.x)
	if plane.parallel:
		var pitch:=float(room.meta.cam.pitch)
		lens.position=v3(at,h)+Vector3(0,sin(pitch)*24,cos(pitch)*24)
		lens.set_orthogonal(reach,NEAR,80.)
		lens.v_offset=lift
		key.light_color=room.key
		back.light_color=Color(.77,.93,1.).lerp(room.weather,.52)
	else:
		lens.v_offset=0
		key.light_color=Color(.8,.86,1)
		back.light_color=Color(1,.66,.36)
		lens.set_frustum(s*unit,Vector2(c.x-plane.size.x*.5,plane.size.y*.5-c.y)*unit,NEAR,80.0)
	var want:=clampi(int(ceil(s*pixel_scale*quality/32.0))*32,160,512 if low_vram else 1024)
	if absi(view.size.x-want)>=32:view.size=Vector2i(want,want)
	body.position=c-px
	body.scale=Vector2.ONE*s/view.size.x
	contact.scale=Vector2(foot_r*3.0,foot_r*2.1)*m/GLOW.get_size()
	key.position=v3(at,h)+Vector3(-4.5,7.0,9.0)
	back.position=v3(at,h)+Vector3(5.0,6.0,-7.0)
	back.light_energy=3.4 if plane.parallel else 2.3*warm
	# 最近的五盞燈
	var near:Array=room.meta.lamps.duplicate()
	near.sort_custom(func(a,b):return Vector2(a.at[0],a.at[1]).distance_squared_to(at)<Vector2(b.at[0],b.at[1]).distance_squared_to(at))
	for i in lamps.size():
		lamps[i].visible=i<near.size()
		if i>=near.size():continue
		var l:Dictionary=near[i]
		lamps[i].position=Vector3(l.at[0],l.at[2],-l.at[1])
		lamps[i].light_color=Color(l.color[0],l.color[1],l.color[2])
		lamps[i].omni_range=l.range
		lamps[i].light_energy=l.energy*((.92+.10*sin(clock*9.1+i*2.1)+.06*sin(clock*17.3+i)) if l.get("flicker",false) else 1.0)
	paint({"amb":room.ambient_at(at),"floor_y":h})
	_cast(at,h)

func _cast(at:Vector2,h:float) -> void:
	cast_lens.size=cast_m
	var p0:=v3(at,h+tall)
	var d:=MOON_DIR
	cast_lens.look_at_from_position(p0-d*14.0,p0,Vector3.UP)
	var r:=cast_lens.global_basis.x
	var u:=cast_lens.global_basis.y
	var g:=func(a:float,b:float) -> Vector2:
		var q:=p0+r*a+u*b
		q-=d*((q.y-h)/d.y)
		return Vector2(q.x,-q.z)
	var g0:Vector2=g.call(-cast_m/2,cast_m/2)
	var gu:Vector2=g.call(cast_m/2,cast_m/2)-g0
	var gv:Vector2=g.call(-cast_m/2,-cast_m/2)-g0
	var plane=room.plane
	var jx:Vector2=plane.to_px(at+Vector2(.5,0),h)-plane.to_px(at-Vector2(.5,0),h)
	var jy:Vector2=plane.to_px(at+Vector2(0,.5),h)-plane.to_px(at-Vector2(0,.5),h)
	var mid:=g0+gu*.5+gv*.5-at
	var w:=float(cast_view.size.x)
	shade.transform=Transform2D((jx*gu.x+jy*gu.y)/w,(jx*gv.x+jy*gv.y)/w,jx*mid.x+jy*mid.y)
	for k in [["g0",g0],["gu",gu],["gv",gv],["foot",at]]:cast_mat.set_shader_parameter(k[0],k[1])
