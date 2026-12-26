extends Node2D
## A single animated sprite owns combat time, collisions and frame signals.
## For the three original classes the layered rig consumes that clock. Oath
## skins keep their authored cels, UV exclusions and separate attachments.
const BOOK := preload("res://scripts/services/oath_book.gd")
const ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const SURFACE := preload("res://scripts/shaders/worn_texture.gdshader")
const SOCKETS := preload("res://scripts/player/gear_sockets.gd")
const RIG := preload("res://scripts/player/white_rig.gd")
const CATALOG := preload("res://scripts/services/armory_catalog.gd")
# Crown apex, hand and vector to weapon tip. Index by the actual atlas, not class.
# Samples: standing, stride, wind-up A/B, contact A/B, recovery, neutral.
const KEYS := [
	[[6,-50,-11,6,0.60],[14,-45,0,-2,0.1],[14,-31,-4,-30,2.70],[14,-31,-4,-30,2.70],[12,-32,22,9,0.84],[12,-32,22,9,0.84],[22,-32,24,-5,0.53],[6,-50,-11,6,0.6]],
	[[4,-50,21,-8,-1.33],[11,-49,24,-16,-1.1],[-2,-46,-30,-35,-1.18],[-2,-46,-30,-35,-1.18],[-15,-42,20,-21,-0.13],[-15,-42,20,-21,-0.13],[6,-42,20,-4,0.8],[4,-50,21,-8,-1.33]],
	[[-2,-33,13,-1,-1.28],[1,-33,14,-1,-1.36],[-3,-22,-15,2,-1.72],[6,-25,-12,1,-1.72],[-2,-38,-12,-13,-2.45],[-3,-33,6,-12,-0.76],[-4,-39,15,-7,-1.22],[4,-54,16,-13,-1.32]],
	[[10,-51,-12,5,0.74],[4,-47,-3,-5,-0.3],[12,-34,-5,-32,2.61],[12,-34,-5,-32,2.61],[10,-34,20,0,0.55],[10,-34,20,0,0.55],[11,-39,-13,6,0.89],[10,-51,-12,5,0.74]],
	[[0,-26,-9,-11,1.14],[0,-18,-3,5,0.92],[-3,-16,-8,1,0.6],[14,-12,9,-7,-2.57],[-12,-17,8,-6,0.1],[-14,-10,3,5,0.33],[-12,-33,-10,-15,0.82],[5,-43,6,-10,1.27]],
	[[-10,-22,-24,14,1.41],[-1,-26,6,1,0.92],[6,-14,-25,0,2.20],[-6,-18,5,1,0.85],[9,-17,17,7,0.2],[2,-15,0,8,-0.24],[-10,-23,1,5,0.65],[-10,-26,3,-1,0.91]]
]
const COMBO := {
	"attack_combo_a":[[11,-40,-14,-23,-0.63],[11,-40,-14,-23,-0.73],[6,-44,27,-16,0.27],[5,-42,19,6,0.76],[1,-45,-5,1,0.31],[10,-50,-11,6,0.6]],
	"attack_combo_b":[[17,-48,-2,5,2.86],[11,-45,-13,5,2.54],[-12,-41,20,-28,-0.52],[4,-42,-23,-40,-0.33],[-1,-47,21,0,0.68],[11,-49,5,0,0.44]],
	"attack_combo_finisher":[[0,-34,-7,-5,0.24],[-14,-37,-28,-16,2.57],[-12,-37,18,-5,0.45],[7,-35,18,6,2.69],[5,-43,-8,5,0.58],[11,-49,-10,6,0.6]]
}
var actor: AnimatedSprite2D
var occlusion:=preload("res://scripts/player/actor_occlusion.gd").new()
var suit: Dictionary
var gear: Dictionary
var wing: Sprite2D
var crown: Sprite2D
var tone := Color.WHITE
var pose := ""
var role := "captain"
var arm := Vector2.ZERO
var angle := 0.0
var contact := false
var brooch: Sprite2D
var shoulder_plates: Array[Sprite2D] = []
var footwear: Array[Sprite2D] = []
var weapon: Sprite2D
var tint := Color.WHITE
var leader_runtime := false
var loot := {}
var previous_frame := -1
var mounts: Array = []
var form := 0
var expedition := preload("res://scripts/player/expedition_layers.gd").new()
var character_rig:Node2D
var using_character:=false
var attack_variant:=-1
var _rig_style:Dictionary={}
var _hidden_helm:=false
var _previous_phase:=-1.0

# Center the usable field, not the body bounding box. At this scale a
# raised weapon reaches y=-96 and a forward thrust reaches x=90; feet
# stay at y=58. Leave room on both sides for cloaks and backswing.
static func preview_transform(view:Vector2) -> Transform2D:
	var zoom:=maxf(.001,minf(view.x/172.0,view.y/164.0))
	var center:=view*.5+Vector2(-9,18)*zoom
	return Transform2D(0.0,Vector2.ONE*zoom,0.0,center)


func _part(label: String) -> Sprite2D:
	var layer := Sprite2D.new()
	layer.name = label
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	layer.material = material
	add_child(layer)
	return layer

func bind(target: AnimatedSprite2D, selected_role: String, style: Dictionary, info: Dictionary, in_battle := false) -> void:
	actor=target
	leader_runtime=in_battle
	target.add_child(self)
	wing=Sprite2D.new()
	wing.z_index=-1
	wing.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(wing)
	for side in ["Left","Right"]:
		shoulder_plates.append(_part(side + "Shoulder"))
		footwear.append(_part(side + "Boot"))
	shoulder_plates[1].flip_h = true
	brooch = _part("Core")
	weapon = _part("Weapon")
	crown=Sprite2D.new()
	crown.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(crown)
	configure(selected_role,style,info)
	target.frame_changed.connect(sync_pose)
	target.animation_changed.connect(sync_pose)


func configure(selected_role: String, style: Dictionary, info: Dictionary) -> void:
	role=selected_role
	suit=style.duplicate(true)
	gear=info.duplicate(true)
	form = BOOK.ROLES.find(role) if suit.hero < 0 else int(suit.hero) + 3
	var items:Dictionary=info.get("expedition",{})
	var skins:Dictionary=info.get("appearances",{})
	var hide_helm:bool=info.get("hide_helm",false)
	if not info.has("expedition") and is_instance_valid(MetaProgress):
		items=MetaProgress.armory.equipped(role)
		skins=MetaProgress.armory.state.cosmetics.get(role,{})
		hide_helm=MetaProgress.research.get("hide_helm",false)
	if leader_runtime and is_instance_valid(GameManager.loot_director):
		var director := GameManager.loot_director
		loot = director.slots
		if not director.equipment_changed.is_connected(_on_equipment_changed):
			director.equipment_changed.connect(_on_equipment_changed)
	_hidden_helm=hide_helm
	tone=BOOK.DYES[suit.dye]
	pose=""
	if suit.hero<0 and CATALOG.ROLES.has(role):
		# Clear a previous oath skin, including the paired-hand/foot nodes.
		# Keep just the resolved IDs; never stack both render paths.
		if not using_character:
			expedition.configure(self,{},{},true)
			for n in get_children():
				if n is Sprite2D:n.visible=false
		expedition.ids=_resolved_ids(items,skins)
		if _apply_character():
			sync_pose()
			return
	# The alternate oath actors remain compatible with the original art.
	using_character=false
	_rig_style.clear()
	if is_instance_valid(character_rig):character_rig.hide()
	expedition.configure(self,items,skins,hide_helm)
	crown.visible=suit.crown>=0 and not expedition.ids.has("helm") and not hide_helm
	wing.visible=suit.wings>=0
	if crown.visible:
		crown.texture=BOOK.piece(suit.crown,false)
		crown.scale=Vector2.ONE*(0.047 if suit.hero>=1 else 0.057)
	if wing.visible:
		wing.texture=BOOK.piece(suit.wings,true)
		wing.modulate=Color(1,1,1,0.91)
	actor.self_modulate=tint*tone
	if suit.weapon > 0:
		weapon.texture = ICONS.part(11+suit.weapon)
		# The painted weapons point upwards. Set the pivot at the grip.
		weapon.offset = Vector2(0,-weapon.texture.get_height()*[0.0,0.32,0.25,0.25,0.32][suit.weapon])
	_refresh_layers()
	sync_pose()

func _fits(slot:String,id:String) -> bool:
	var def:=CATALOG.item(id)
	if def.is_empty():return false
	return def.slot==slot or (slot in ["ring1","ring2"] and def.slot in ["ring1","ring2"])

func _resolved_ids(items:Dictionary,skins:Dictionary) -> Dictionary:
	var ids:={}
	for slot in CATALOG.SLOTS:
		if (slot=="helm" and _hidden_helm) or (slot=="cloak" and suit.wings>=0):continue
		var instance:Variant=items.get(slot)
		if not instance is Dictionary or instance.get("prototype",false):continue
		var original:=str(instance.get("definition_id",""))
		if not _fits(slot,original):continue
		var skin:=str(skins.get(slot,""))
		ids[slot]=skin if _fits(slot,skin) else original
	return ids

func _apply_character() -> bool:
	var ids:Dictionary=expedition.ids
	var legacy_code:int=suit.weapon if not ids.has("mainhand") else 0
	var wing_id:int=suit.wings
	var crown_id:int=suit.crown if not ids.has("helm") and not _hidden_helm else -1
	var signature:={"job":role,"gear":ids,"dye":suit.dye,"tint":tint,"hidden":_hidden_helm,
		"wing":wing_id,"crown":crown_id,"weapon":legacy_code}
	for slot in ["guard","boots","core"]:
		if ids.has(slot):continue
		signature[slot]=int(loot[slot].rarity) if loot.has(slot) else str(gear.get(slot+"_id",""))
	if not is_instance_valid(character_rig):
		character_rig=RIG.new()
		character_rig.name="EquippedCharacter"
		# Keep all character layers, including the negative cape and rear
		# limbs, above the preview panel and the world background.
		character_rig.z_index=20
		add_child(character_rig)
		character_rig.set_process(false)
	if signature!=_rig_style:
		var legacy:={}
		for slot in ["guard","boots","core"]:
			var item:=_texture(slot)
			if item:legacy[slot]=item
		if legacy_code>0:legacy.mainhand=ICONS.part(11+legacy_code)
		var skin:={"tint":tint,"dye":int(suit.dye),"hidden_helm":_hidden_helm,
			"wing":BOOK.piece(wing_id,true) if wing_id>=0 else null,
			"crown":BOOK.piece(crown_id,false) if crown_id>=0 else null,
			"legacy":legacy,"legacy_weapon":legacy_code}
		if not character_rig.call("configure_character",role,ids.duplicate(),skin):
			push_error("Could not equip class rig: "+role)
			return false
		_rig_style=signature
	using_character=true
	scale=Vector2.ONE
	visible=true
	character_rig.show()
	actor.material=null
	# self_modulate suppresses just the old painted body. Hiding the actor
	# itself would hide this rig and disrupt the authoritative frame clock.
	actor.self_modulate=Color.TRANSPARENT
	return true

func _follow_character(state:String,f:int,phase:float) -> void:
	var attack:=state.begins_with("attack")
	var clip:="attack" if attack else state
	var variant:=attack_variant if attack and attack_variant>=0 else 0
	if attack and attack_variant<0:
		if state=="attack_combo_b":variant=1
		elif state=="attack_combo_finisher":variant=2
	var signature:="%s:%d:%s"%[state,variant,actor.flip_h]
	if pose==signature and previous_frame==f and is_equal_approx(phase,_previous_phase):return
	pose=signature
	previous_frame=f
	_previous_phase=phase
	contact=attack and f==2
	character_rig.call("sync_character",clip,f,phase,actor.sprite_frames.get_frame_count(actor.animation),actor.flip_h,variant)
	var grip:Marker2D=character_rig.sockets.grip
	arm=grip.position
	angle=grip.rotation-PI/2.0


func _process(_delta: float) -> void:
	sync_pose()

func _texture(slot: String) -> Texture2D:
	if expedition.ids.has(slot):
		return null
	if loot.has(slot):
		return ICONS.get_slot_icon(slot, int(loot[slot].rarity))
	var id := str(gear.get(slot+"_id",""))
	return null if id.is_empty() else ICONS.worn(slot,id)

func _refresh_layers() -> void:
	# Only texture references change on swaps. Mirrored plates share a cell.
	var unit: float = [1.0,0.83,0.70,0.94,0.62,0.78][form]
	brooch.texture = _texture("core")
	brooch.visible = brooch.texture != null
	if brooch.visible:
		brooch.scale = Vector2.ONE * (10.0 * unit / brooch.texture.get_height())
	var plate := _texture("guard")
	var boot := _texture("boots")
	for i in 2:
		shoulder_plates[i].texture = plate
		shoulder_plates[i].visible = plate != null
		footwear[i].texture = boot
		footwear[i].visible = boot != null
		if plate:
			shoulder_plates[i].scale = Vector2.ONE * (14.0 * unit / plate.get_width())
		if boot:
			footwear[i].scale = Vector2.ONE * (19.0 * unit / boot.get_height())

func _on_equipment_changed(_stats: Dictionary) -> void:
	# A manual swap can happen with the sprite paused on the very same cel.
	if is_instance_valid(GameManager.loot_director):
		loot = GameManager.loot_director.slots
		if using_character:_apply_character()
		else:_refresh_layers()
		pose=""
		sync_pose()

func _fit_to_cel(layer: Sprite2D, cel: AtlasTexture, wrap: float, level: float) -> void:
	if not layer.visible or not is_instance_valid(cel):
		return
	var mat := layer.material as ShaderMaterial
	var sheet_size := cel.atlas.get_size()
	var local := layer.transform
	mat.set_shader_parameter("body_sheet",cel.atlas)
	occlusion.bind_layer(mat,cel)
	mat.set_shader_parameter("base_uv",(cel.region.get_center()+local.origin)/sheet_size)
	mat.set_shader_parameter("axis_x",local.x/sheet_size)
	mat.set_shader_parameter("axis_y",local.y/sheet_size)
	mat.set_shader_parameter("wrap_strength",wrap)
	mat.set_shader_parameter("detail_level",level)

func sync_pose(phase_override:float=-1.0) -> void:
	if not is_instance_valid(actor) or suit.is_empty() or not actor.sprite_frames or not actor.sprite_frames.has_animation(actor.animation):
		return
	var f := actor.frame
	if f<0 or f>=actor.sprite_frames.get_frame_count(actor.animation):
		return
	var state := str(actor.animation)
	if using_character:
		var phase:=actor.frame_progress if phase_override<0 else clampf(phase_override,0.0,1.0)
		_follow_character(state,f,phase)
		return
	var signature := state+("L" if actor.flip_h else "R")
	if previous_frame==f and pose==signature:
		return
	previous_frame=f
	pose=signature
	var cel := actor.sprite_frames.get_frame_texture(actor.animation,f) as AtlasTexture
	var primary:bool=expedition.ids.has("mainhand") or suit.weapon>0
	var secondary:bool=expedition.ids.has("offhand") or expedition.ids.get("mainhand","")=="uniq_01"
	occlusion.update(actor,cel,form,state,f,primary,secondary)
	visible=state!="death"
	if not visible:
		return
	var attack := state.begins_with("attack")
	var walk := state=="walk"
	var stride := sin(f*PI/4) if walk else 0.0
	var n := mini(f,5)
	mounts = SOCKETS.at(form,state,f)
	var sample: Array=COMBO[state][n] if COMBO.has(state) else KEYS[form][n+2 if attack else 1 if walk else 0]
	var hx:=float(sample[0])
	var hy:=float(sample[1])+absf(stride)*2.0
	if state=="hurt":
		var recoil:Vector2=SOCKETS.HURT_HEAD[form][mini(f,SOCKETS.HURT_HEAD[form].size()-1)]
		hx=recoil.x
		hy=recoil.y
	elif walk and SOCKETS.WALK_HEAD.has(form):
		var step_head:Vector2=SOCKETS.WALK_HEAD[form][f/2]
		hx=step_head.x
		hy=step_head.y
	scale.x=-1.0 if actor.flip_h else 1.0
	crown.position=Vector2(hx,hy+1)
	crown.rotation=-0.17 if f<2 and attack else 0.08
	wing.position=Vector2(hx-8,hy+17)
	wing.scale=Vector2(0.259 + (0.025 if attack and f==2 else 0.0),0.212+0.016*stride)
	arm=Vector2(sample[2],sample[3])+Vector2(stride*2,0)
	angle=sample[4]
	if walk and form<4 and primary:
		var stride_keys:Array=expedition.STRIDE_GRIP[form]
		var key:Array=stride_keys[f%stride_keys.size()]
		arm=Vector2(key[0],key[1])
		angle=key[2]
	elif walk and form==1 and f%4==2:
		arm=Vector2(22,-7)
		angle=-0.93
	contact=attack and f==2
	var unit: float = [1.0,0.83,0.70,0.94,0.62,0.78][form]
	var shoulder := Vector2(mounts[4],mounts[5])
	var legs := SOCKETS.leg_angles(form,state,f)
	var lean := clampf((hx-shoulder.x)/20.0,-0.6,0.6)
	if form in [0,3] and state=="idle":
		shoulder += Vector2(0,-4)
	brooch.position = shoulder + Vector2(2.5,6)*unit
	brooch.rotation = lean*0.45
	_fit_to_cel(brooch,cel,0.97,3.7)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var plate := shoulder_plates[i]
		plate.position = shoulder + Vector2(side*(12.0 if i==0 else 10.0),side*lean*4.0+0.5)*unit
		plate.rotation = lean*0.45+side*0.09
		if plate.visible:
			var near_side := 1.0 if i==0 else 0.77
			plate.scale = Vector2(near_side,0.96)*16.5*unit/plate.texture.get_width()
			plate.modulate = Color.WHITE if i==0 else Color(0.84,0.84,0.89,0.90)
			_fit_to_cel(plate,cel,0.85,3.65)
		var ankle := Vector2(mounts[i*2],mounts[i*2+1])
		var boot := footwear[i]
		if boot.visible:
			var bend := deg_to_rad(legs[i])
			var raised := float(mounts[i*2+1]) < 34.0
			var toe := (0.32 if i==0 else -0.19) if raised else 0.0
			var boot_size := boot.texture.get_size()
			var across := Vector2.RIGHT.rotated(toe)*unit*(13.0 if i==0 else 17.0)/boot_size.x
			var along := Vector2.DOWN.rotated(bend)*unit*22.0/boot_size.y
			# Place the ankle (not the image centre) on the leg. The collar
			# follows the knee, while a planted sole remains parallel to ground.
			boot.flip_h = i==0 and (attack or form==1 or form==5)
			var heel := -0.12 if boot.flip_h else (0.11 if i==0 else 0.19)
			boot.transform = Transform2D(across,along,ankle+across*boot_size.x*heel-along*boot_size.y*0.10)
			_fit_to_cel(boot,cel,1.0,3.65)
	weapon.visible = suit.weapon>0 and state!="hurt" and not expedition.ids.has("mainhand")
	if weapon.visible:
		weapon.position=arm
		weapon.rotation=angle+PI/2
		var reach := 48.0 if form<4 else 38.0
		if form in [0,3] and state=="idle":
			reach = 84.0 if form==0 else 69.0
			weapon.rotation = PI/2 + (0.601 if form==0 else 0.735)
		weapon.scale = Vector2.ONE * reach / weapon.texture.get_height()
		_fit_to_cel(weapon,cel,0.12,2.5)
		weapon.material.set_shader_parameter("hand_radius",3.0*unit)
	expedition.pose(self,cel,shoulder,unit,lean,state,f,stride,legs)
