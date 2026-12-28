extends RefCounted
## 超級地獄級限定。光跟披風骨架走，火星離開衣襬後留在世界座標，不改裝備或一般角色的材質。
const SPARKS:=5
var _cloth:Node2D
var _light:OmniLight3D
var _halo:Sprite2D
var _edges:Array[Sprite2D]=[]
var _embers:Array[Sprite2D]=[]
var _start:=PackedVector3Array()
var _drift:=PackedVector3Array()
var _age:=PackedFloat32Array()
var _room_id:=0
var _time:=0.0
var _next:=0.0
var _sequence:=0

func _clear() -> void:
	if is_instance_valid(_cloth):
		_cloth.hide()
		_cloth.queue_free()
	if is_instance_valid(_light):
		_light.hide()
		_light.queue_free()
	_cloth=null
	_light=null
	_edges.clear()
	_embers.clear()
	_next=0.0
	_sequence=0

func _sprite(texture:Texture2D,blend:CanvasItemMaterial,cols:=1,rows:=1) -> Sprite2D:
	var pic:=Sprite2D.new()
	pic.texture=texture
	pic.material=blend
	pic.hframes=cols
	pic.vframes=rows
	pic.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_cloth.add_child(pic)
	return pic

func _mount(look:Node2D,room:Node2D) -> void:
	_clear()
	_room_id=room.get_instance_id()
	_cloth=Node2D.new()
	_cloth.name="IronCloak"
	look.add_child(_cloth)
	# 與角色同一個腳點排序。畫在身體後面，不會蓋住臉、武器或前方敵人。
	look.move_child(_cloth,look.body.get_index())
	_halo=_sprite(room.GLOW,room.add_mat)
	for i in 3:_edges.append(_sprite(room.FLAME,room.add_mat,8,6))
	var sparks:Texture2D=load("res://art/fx/hit.webp")
	_start.resize(SPARKS)
	_drift.resize(SPARKS)
	_age.resize(SPARKS)
	_age.fill(1.0)
	for i in SPARKS:_embers.append(_sprite(sparks,room.add_mat,4,2))
	_light=OmniLight3D.new()
	_light.light_color=Color(1,.24,.045)
	_light.omni_range=1.65
	_light.omni_attenuation=1.5
	_light.shadow_enabled=false
	look.view.add_child(_light)

func _pixel(hero:Node2D,p:Vector3) -> Vector2:
	# 骨架座標已含地面高度，直接投影可以避免台階上重複加高。
	return hero.room.plane.to_px(Vector2(p.x,-p.z),p.y)-hero.position

func draw(g:Node2D,dt:float) -> void:
	if not g.iron.active or not is_instance_valid(g.hero) or g.hero.dead() or not is_instance_valid(g.hero.look):
		if _room_id!=0:
			_clear()
			_room_id=0
		return
	var hero:Node2D=g.hero
	var look:Node2D=hero.look
	var room:Node2D=hero.room
	if not is_instance_valid(room) or not look.is_inside_tree():return
	if not is_instance_valid(_cloth) or _cloth.get_parent()!=look or room.get_instance_id()!=_room_id:
		_mount(look,room)
	_time+=dt
	var rig:=Basis(Vector3.UP,look.yaw)
	var back:Vector3=-rig.z
	var speed:=clampf(hero.speed/hero.SPEED,0,1)
	var top:Vector3
	var hem:Vector3
	if look.avatar.has_method("at_bone"):
		top=look.avatar.at_bone("cape_01")
		hem=look.avatar.at_bone("cape_05")
	else:
		# 死靈、雷鳴的各階身甲共用脊椎與骨盆，沒有隊長的五節披風骨。
		top=look._bone("spine_03")+back*.19
		hem=look._bone("pelvis")+back*.38-Vector3.UP*.46
	hem+=back*(.08+speed*.17)
	var m:float=room.metre(hero.spot)
	var power:float=clampf(g.fx.vfx_bright,.30,1.25)
	var pulse:=.90+.07*sin(_time*7.2)+.03*sin(_time*17.0)
	_light.position=top.lerp(hem,.48)+back*.42
	_light.light_energy=(1.45+speed*.42)*pulse*power
	_halo.position=_pixel(hero,top.lerp(hem,.6))
	_halo.scale=Vector2(2.7,2.2)*m/_halo.texture.get_width()
	_halo.modulate=Color(1,.16,.025,.63*pulse*power)
	for i in 3:
		var flame:=_edges[i]
		var side:=float(i-1)
		var edge:Vector3=top.lerp(hem,.85 if i==1 else .6)+rig.x*side*.49
		flame.position=_pixel(hero,edge)-Vector2(0,.33*m)
		flame.frame=(int(_time*24.0)+i*17)%48
		flame.scale=Vector2.ONE*m*(1.38 if i==1 else 1.08)/232.0
		flame.modulate=Color(1.23,.79,.36,.9*power) if i==1 else Color(1.36,.34,.095,.92*power)
	# 五個固定槽輪流播放八格碎焰。刻意不使用戰鬥亂數。
	_next-=dt
	if _next<=0:
		var slot:=_sequence%SPARKS
		var sign_:=-1.0 if _sequence%2==0 else 1.0
		_start[slot]=hem+rig.x*sign_*.39
		_drift[slot]=rig.x*sign_*(.7+.22*sin(_sequence*2.0))+back*.45+Vector3.UP*(1.5+.22*(_sequence%4))
		_age[slot]=0.0
		_next=lerpf(.23,.14,speed)
		_sequence+=1
	for i in SPARKS:
		var spark:=_embers[i]
		var age:=_age[i]
		spark.visible=age<.60
		if not spark.visible:continue
		spark.position=_pixel(hero,_start[i]+_drift[i]*age-Vector3.UP*(age*age*.48))
		spark.frame=mini(7,int(age*8.0/.60))
		spark.scale=Vector2.ONE*m*.53/256.0
		spark.modulate=Color(1.24,.73,.26,power*(1.0-age/.60))
		_age[i]+=dt
