extends RefCounted
## The inventory, preview and live character share the exact same texture
## regions. All transforms are in the unmirrored coordinate space of the cel.
const ART := preload("res://scripts/services/armory_art.gd")
const CAT := preload("res://scripts/services/armory_catalog.gd")
const REST_HAND := [Vector2(18,0),Vector2(-8,7),Vector2(-15,12),Vector2(20,-2),Vector2(10,8),Vector2(6,12)]
const STRIDE_HEAD := [
	[[6,-49],[14,-43],[7,-46],[18,-46]],
	[[6,-49],[14,-49],[8,-49],[12,-49]],
	[[-1,-32],[-1,-32],[4,-32],[4,-32],[-4,-31],[-4,-31],[4,-30],[4,-30]],
	[[9,-46],[12,-45],[8,-45],[11,-44]]
]
const STRIDE_GRIP := [
	[[-16,5,.62],[8,-2,.14],[-16,5,.64],[7,-3,.15]],
	[[22,-8,-1.04],[27,-15,-1.12],[22,-6,-1.00],[28,-15,-1.15]],
	[[17,2,-1.27],[17,2,-1.27],[22,3,-1.17],[22,3,-1.17],[13,-1,-1.28],[13,-1,-1.28],[21,3,-1.13],[21,3,-1.13]],
	[[-14,5,.73],[8,-6,-.17],[-18,4,.57],[7,-7,-.27]]
]
const CAST_HANDS := [
	[[19,13],[19,13],[18,0],[18,0],[33,-6],[18,0]],
	[[26,-11],[26,-11],[-23,5],[-23,5],[5,2],[-8,7]],
	[[-25,6],[4,0],[31,-22],[5,1],[20,-6],[-14,-7]],
	[[21,-2],[21,-2],[21,-2],[21,-2],[17,-2],[16,-1]],
	[[4,8],[20,-3],[-9,0],[5,5],[-1,4],[14,-3]],
	[[-22,3],[-20,-4],[-14,10],[9,15],[6,1],[-1,3]]
]
const COMBO_HANDS := {
	"attack_combo_a":[[-6,-24],[-4,-22],[11,-9],[13,-6],[-2,2],[16,0]],
	"attack_combo_b":[[7,4],[-7,3],[6,-16],[2,-26],[11,-6],[16,0]],
	"attack_combo_finisher":[[5,-4],[9,-23],[7,-9],[8,4],[11,-3],[16,0]]
}

var layers := {}
var ids := {}
var left_glove: Sprite2D
var left_boot: Sprite2D
var dagger: Sprite2D

func _make(doll: Node2D,slot: String) -> Sprite2D:
	var sprite: Sprite2D = doll._part("Expedition_" + slot)
	sprite.visible = false
	return sprite

func configure(doll: Node2D, items: Dictionary, appearances: Dictionary, hide_helm: bool) -> void:
	ids.clear()
	for node in layers.values():
		node.visible=false
	if is_instance_valid(left_boot):left_boot.visible=false
	if is_instance_valid(left_glove):left_glove.visible=false
	if is_instance_valid(dagger):dagger.visible=false
	for slot in CAT.SLOTS:
		var item:Dictionary=items.get(slot,{})
		if item.is_empty() or item.get("prototype",false) or (slot=="helm" and hide_helm):
			continue
		var id := str(appearances.get(slot,item.get("definition_id","")))
		var texture := ART.icon(id)
		if not texture:continue
		ids[slot]=id
		if not layers.has(slot):
			layers[slot]=_make(doll,slot)
		var node:Sprite2D=layers[slot]
		node.texture=texture
		if id=="uniq_01":
			node.texture=ART.dagger(false)
			if not is_instance_valid(dagger):dagger=_make(doll,"paired_dagger")
			dagger.visible=true
			dagger.texture=ART.dagger(true)
			dagger.z_index=1
		node.visible=true
		node.z_index=int({"cloak":-1,"offhand":1,"gloves":3,"ring1":4,"ring2":4,"mainhand":2,"amulet":1,"core":2,"belt":1,"helm":1}.get(slot,0))
		if slot=="boots":
			if not is_instance_valid(left_boot):left_boot=_make(doll,"far_boot")
			left_boot.texture=texture
			left_boot.visible=true
		if slot=="gloves":
			if not is_instance_valid(left_glove):left_glove=_make(doll,"far_glove")
			left_glove.texture=texture
			left_glove.flip_h=true
			left_glove.visible=true
			left_glove.z_index=3

func _place(doll:Node2D, node:Sprite2D, cel:AtlasTexture, point:Vector2, extent:Vector2, rot:float, wrap:float, pivot:=Vector2(0.5,0.5)) -> void:
	var dims:=node.texture.get_size()
	node.offset=(Vector2(0.5,0.5)-pivot)*dims
	node.transform=Transform2D(rot,extent/dims,0,point)
	var lod := clampf(log(dims.y/extent.y)/log(2.0)-0.9,0.45,3.0)
	doll._fit_to_cel(node,cel,wrap,lod)

func pose(doll:Node2D,cel:AtlasTexture,shoulder:Vector2,unit:float,lean:float,state:String,f:int,stride:float,legs:Array) -> void:
	if ids.is_empty():return
	var body:int=doll.form
	var swing:=state.begins_with("attack")
	var hand:Vector2=doll.arm
	var yaw:float=doll.angle
	var helmet:Vector2=doll.crown.position
	if body==4 and state=="walk" and f<4:helmet+=Vector2(-1,2)
	if body<4 and state=="walk":
		var apex:Array=STRIDE_HEAD[body][f%STRIDE_HEAD[body].size()]
		helmet=Vector2(apex[0],apex[1])
	if body==2 and state=="idle":
		helmet=Vector2(0,-31) if f<2 else Vector2(-1,-39)
	if body==2 and state=="attack" and f==2:helmet=Vector2(0,-36)
	if body==1 and state=="attack" and f in [2,3]:helmet=Vector2(-14,-40)
	if body==5 and state=="idle":helmet=Vector2(-8,-22)
	if body==5 and state=="attack" and f==2:helmet=Vector2(6,-14)
	var other:Vector2=REST_HAND[body]+Vector2(stride*3,absf(stride)*2)
	if COMBO_HANDS.has(state) or state=="attack":
		var points:Array=COMBO_HANDS.get(state,CAST_HANDS[body])
		other=Vector2(points[mini(f,5)][0],points[mini(f,5)][1])
	elif state=="hurt":
		hand=shoulder+Vector2(-8,13)*unit
		other=shoulder+Vector2(11,10)*unit
	elif state=="walk":
		other+=shoulder-Vector2(doll.SOCKETS.STILL[body][4],doll.SOCKETS.STILL[body][5])
		if body==4 and f in [0,1]:other=Vector2(13,13)
	var chest:=shoulder+Vector2(1.2,8.5)*unit
	var waist:=shoulder+Vector2(-lean*10,19.0)*unit
	var neck:=shoulder+Vector2(2,-1)*unit
	if ids.has("cloak"):
		var mantle:Sprite2D=layers.cloak
		mantle.visible=not doll.wing.visible
		_place(doll,mantle,cel,neck+Vector2(-4,0)*unit,Vector2(52,69)*unit,0.22+lean*0.48+stride*0.11,0.0,Vector2(0.58,0.05))
	if ids.has("guard"):
		_place(doll,layers.guard,cel,chest,Vector2(34,28)*unit,lean*0.52,0.91)
	if ids.has("belt"):
		_place(doll,layers.belt,cel,waist,Vector2(22,7)*unit,lean*0.46+stride*0.045,0.94)
	if ids.has("core"):
		_place(doll,layers.core,cel,chest+Vector2(1,2)*unit,Vector2(9,9)*unit,lean*0.38,0.94)
	if ids.has("amulet"):
		_place(doll,layers.amulet,cel,neck+Vector2(0,3.0)*unit,Vector2(13,10)*unit,lean*0.34,0.95)
	if ids.has("helm"):
		_place(doll,layers.helm,cel,helmet+Vector2(0,5.5)*unit,Vector2(20,19)*unit,lean*0.25,0.38)
	if ids.has("offhand"):
		var width:=18.0 if doll.role!="captain" else 23.0
		if body==3:
			width=28.0
			other.x+=4.0
		_place(doll,layers.offhand,cel,other,Vector2(width,width*1.15)*unit,-0.1+stride*0.08+lean*0.4,0.15)
	if ids.has("mainhand"):
		var blade:Sprite2D=layers.mainhand
		var length:float=(76 if body in [0,3] else 62 if body==4 else 46)*unit
		if swing:length*=0.88
		var grip:=ART.grip_point(ids.mainhand)
		if ids.mainhand=="uniq_01":
			length=43*unit
			var sheathed:=ids.has("offhand")
			var position:=waist+Vector2(-8,2)*unit if sheathed else other
			if sheathed and body==0 and state=="attack_combo_b" and f==3:
				position=waist+Vector2(0,1)
			var size:=Vector2(9,31)*unit if sheathed else Vector2(12,42)*unit
			_place(doll,dagger,cel,position,size,-2.58+lean*.4 if sheathed else yaw+PI/2-.42,.42 if sheathed else .12,Vector2(.44,.75))
		var angle:float=yaw
		if body==0 and state=="idle":
			angle=0.601
		_place(doll,blade,cel,hand,Vector2(length*blade.texture.get_width()/blade.texture.get_height(),length),angle+PI/2+ART.blade_rotation(ids.mainhand),0.14,grip)
		blade.material.set_shader_parameter("hand_radius",3.0*unit)
	if ids.has("gloves"):
		_place(doll,layers.gloves,cel,hand,Vector2(7,10)*unit,yaw-0.28,0.56)
		_place(doll,left_glove,cel,other,Vector2(7,10)*unit,lean*0.5,0.58)
	for i in 2:
		var ring: String="ring1" if i==0 else "ring2"
		if ids.has(ring):
			_place(doll,layers[ring],cel,hand if i==0 else other,Vector2(5.8,4.8)*unit,lean*0.45,0.42)
		if not ids.has("boots"):continue
		var boot:Sprite2D=left_boot if i==0 else layers.boots
		var ankle:=Vector2(doll.mounts[i*2],doll.mounts[i*2+1])
		var size:=boot.texture.get_size()
		var side:float=-1.0 if i==0 and (swing or body in [1,5]) else 1.0
		var toe:float=(0.32 if i==0 else -0.19) if ankle.y<34 else 0.0
		var across:=Vector2.RIGHT.rotated(toe)*unit*(13.0 if i==0 else 16.0)/size.x
		var along:=Vector2.DOWN.rotated(deg_to_rad(legs[i]))*unit*23.0/size.y
		boot.flip_h=side<0
		boot.transform=Transform2D(across,along,ankle+across*size.x*side*0.14-along*size.y*0.15)
		doll._fit_to_cel(boot,cel,1.0,1.8)
