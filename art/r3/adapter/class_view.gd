extends "res://scripts/actors/view3d.gd"
const SOLID := preload("res://shaders/hero_solid.gdshader")
const ALIASES := {
	"stand":"idle", "ready":"idle", "stop":"idle",
	"atk1":"attack_1", "atk2":"attack_2", "atk3":"attack_3",
	"skill":"skill_1", "fall":"death", "rise":"death"
}
const ELEMENTS := {
	"poison":Color(.76,.24,1.0), "electric":Color(1.0,.88,.20),
	"fire":Color(1.0,.38,.08), "ice":Color(.34,.88,1.0),
	"blood":Color(.86,.10,.16), "shadow":Color(.48,.16,.84), "holy":Color(1.0,.95,.76)
}
var avatar := Node3D.new()
var regalia:=preload("res://scripts/actors/u1_regalia.gd").new()
var fittings:=preload("res://art/r3/adapter/u1_fittings.gd").new()
var requests:Dictionary={}
var skel:Skeleton3D
var player:AnimationPlayer
var clips:Dictionary = {}
var core_tone := Color.BLACK
var _names:Dictionary = {}
var _clip := ""
var _front := 0.0
var _scale := 1.16
var _aura := OmniLight3D.new()
var _outfit := 0
var _equipped_top := ""
static var _top_tiers:Dictionary = {}

static func outfit_path(data:Dictionary,tier:int) -> String:
	if tier == 0:
		return str(data.body)
	return "res://art/r3/models/%s_%d.glb" % [data.id,tier]

static func visual_tier(tier:int) -> int:
	if tier < 3:return 0
	if tier < 5:return 3
	return mini(tier,7)

static func top_tier(look:String) -> int:
	if look.begins_with("r12_a"):
		var no:=look.trim_prefix("r12_a").to_int()
		if no>=7 and no<=12:return 6 if no%2==1 else 7
	if _top_tiers.is_empty():
		var p := "res://data/gear_looks_manifest.json"
		if not FileAccess.file_exists(p):return 0
		var manifest:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
		var tops:Dictionary = manifest.get("tiers",{}).get("top",{})
		for k in tops:
			for id in tops[k]:_top_tiers[id] = int(k)
		for item in manifest.get("sets",{}).values():
			var top := str(item.get("looks",{}).get("top",""))
			if top != "":_top_tiers[top] = int(item.tier)
		var aliases:Dictionary=manifest.get("r6_aliases",{})
		for old in aliases:
			if _top_tiers.has(aliases[old]):_top_tiers[old]=_top_tiers[aliases[old]]
	return int(_top_tiers.get(look,0))

var _r12_look:=""
var _r12_part:MeshInstance3D
var _r12_stock:MeshInstance3D
var _r12_mat:ShaderMaterial

func _r12_weapon(look:String) -> void:
	if _r12_look==look and is_instance_valid(_r12_part):return
	if is_instance_valid(_r12_stock):_r12_stock.visible=true
	if is_instance_valid(_r12_part):
		_r12_part.hide()
		_r12_part.queue_free()
	if _r12_mat:mats.erase(_r12_mat)
	_r12_mat=null
	_r12_part=null
	_r12_stock=null
	_r12_look=""
	if not look.begins_with("r12_w") or not skel:return
	var number:=look.trim_prefix("r12_w").to_int()
	if job.id=="necromancer" and (number<13 or number>24):return
	if job.id=="storm" and (number<25 or number>36):return
	if job.id not in ["necromancer","storm"] or skel.find_bone("prop_r")<0:return
	var stock:=avatar.find_child(str(job.id)+"_weapon",true,false) as MeshInstance3D
	if not stock:return
	var stem:="res://art/hero/gear/"+look
	if not ResourceLoader.exists(stem+".glb") or not FileAccess.file_exists(stem+".json"):return
	var info:Variant=JSON.parse_string(FileAccess.get_file_as_string(stem+".json"))
	if not info is Dictionary:return
	var q:=ShaderMaterial.new()
	q.shader=SOLID
	for key in shared:q.set_shader_parameter(key,shared[key])
	for kind in ["col","nrm","orm","emi"]:
		var file:String=stem+"_"+str(kind)+".webp"
		if not ResourceLoader.exists(file):return
		q.set_shader_parameter(str(kind)+"_tex",preload("res://scripts/room/art.gd").tex(file))
	var grade:Dictionary=info.get("grade",{})
	q.set_shader_parameter("tier_level",float(info.get("tier",6)))
	q.set_shader_parameter("emi_power",minf(.85,float(grade.get("emi",1.1))*.48))
	q.set_shader_parameter("is_weapon",1.0)
	q.set_shader_parameter("metal_mul",float(grade.get("metal",1.0)))
	q.set_shader_parameter("rough_mul",float(grade.get("rough",1.0)))
	var scene:=load(stem+".glb") as PackedScene
	if not scene:return
	var root:=scene.instantiate()
	var pieces:=root.find_children("*","MeshInstance3D",true,false)
	if pieces.size()!=1:
		root.free()
		return
	var mesh_part:=pieces[0] as MeshInstance3D
	if not mesh_part.mesh or not mesh_part.skin:
		root.free()
		return
	mesh_part.get_parent().remove_child(mesh_part)
	mesh_part.owner=null
	root.free()
	skel.add_child(mesh_part)
	mesh_part.skeleton=NodePath("..")
	mesh_part.extra_cull_margin=2.0
	for surface in mesh_part.mesh.get_surface_count():
		mesh_part.set_surface_override_material(surface,q)
	mats.append(q)
	_r12_part=mesh_part
	_r12_mat=q
	_r12_stock=stock
	_r12_look=look
	stock.visible=false

func wear(slot:String,look:String) -> void:
	if job.get("id","") not in ["necromancer","storm"]:return
	if look.is_empty():requests.erase(slot)
	else:requests[slot]=look
	if slot=="top":
		if not wear_tier(top_tier(look)):return
		_equipped_top=look
	_fit(slot,look)

func _fit(slot:String,look:String) -> void:
	if slot=="weapon":
		if look.begins_with("r12_w"):
			fittings.remove(self,slot)
			_r12_weapon(look)
			return
		_r12_weapon("")
	fittings.equip(self,slot,look)

func wear_tier(tier:int) -> bool:
	if not player or job.id not in ["necromancer","storm"]:return false
	var next := visual_tier(tier)
	if _outfit == next:return true
	var path := outfit_path(job,next)
	if not ResourceLoader.exists(path):return false
	var clip := _clip
	var at := player.current_animation_position
	var rate := player.speed_scale
	var reverse := player.get_playing_speed() < 0.0
	var state := shared.duplicate()
	var tone := _aura.light_color
	var energy := _aura.light_energy
	var lit := _aura.visible
	if not _load_body(job,path):return false
	_outfit = next
	for slot in requests:_fit(slot,requests[slot])
	paint(state)
	_aura.light_color = tone
	_aura.light_energy = energy
	_aura.visible = lit
	if _names.has(clip):
		_clip = clip
		player.speed_scale = rate
		player.play(_names[clip],0.0,-1.0 if reverse else 1.0,reverse)
		player.seek(at,true)
	return true

static func switch_view(hero:Node2D) -> void:
	var old:Node2D = hero.look
	var view_script := load(hero.job.view) as GDScript
	if old and old.get_script() == view_script:
		old.apply_job(hero.job)
		if old.has_method("sync_combo"):
			old.sync_combo(hero.moves)
		return
	var next:Node2D = view_script.new()
	next.job = hero.job
	hero.add_child(next)
	next.setup(hero.room,hero)
	if old:
		next.pixel_scale = old.pixel_scale
		next.yaw = old.yaw
		old.hide()
		old.queue_free()
	hero.look = next

func setup(owner_room:Node2D,hero:Node2D) -> void:
	build(owner_room)
	view.add_child(avatar)
	view.add_child(_aura)
	_aura.omni_range = 2.1
	_aura.omni_attenuation = 1.4
	apply_job(job)
	if job.get("id","") in ["necromancer","storm"] and hero and hero.get("moves") is Dictionary:
		sync_combo(hero.moves)

func sync_combo(moves:Dictionary) -> void:
	for n in range(1,4):
		var key := "atk%d" % n
		if not moves.has(key):
			continue
		var data:Dictionary = clips.get("attack_%d" % n,{})
		var contact_frame := int(data.get("hit_frame",-1))
		if contact_frame < 0:
			continue
		var move:Dictionary = moves[key]
		var strike_at := contact_frame/30.0
		move.speed = 1.0
		move.hit = [strike_at]
		move.free = maxf(float(move.free),strike_at)
		move.chain = maxf(float(move.chain),strike_at)

func apply_job(new_job:Dictionary) -> void:
	requests.clear()
	_r12_weapon("")
	if _load_body(new_job,str(new_job.body)):
		_outfit = 0
		_equipped_top = ""

func _load_body(new_job:Dictionary,path:String) -> bool:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("無法讀取職業模型 %s" % path)
		return false
	var model := scene.instantiate() as Node3D
	var rigs := model.find_children("*","Skeleton3D",true,false)
	var players := model.find_children("*","AnimationPlayer",true,false)
	if rigs.is_empty() or players.is_empty():
		push_error("R3 角色缺少骨架或動畫播放器 %s" % new_job.body)
		model.free()
		return false
	fittings.clear(self)
	_r12_weapon("")
	for child in avatar.get_children():
		avatar.remove_child(child)
		child.free()
	job = new_job
	avatar.add_child(model)
	_scale = float(job.get("model_scale",1.16))
	_front = deg_to_rad(float(job.get("front_degrees",0.0)))
	avatar.scale = Vector3.ONE*_scale
	skel = rigs[0]
	player = players[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_names.clear()
	for anim_name in player.get_animation_list():
		var canonical := str(anim_name).get_file().rsplit("|",true,1)[-1].to_lower()
		_names[canonical] = anim_name
		player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR if canonical in ["idle","run"] else Animation.LOOP_NONE
	var info:Variant = JSON.parse_string(FileAccess.get_file_as_string(job.anims))
	clips = info.get("clips",info) if info is Dictionary else {}
	var run:Variant = clips.get("run",{})
	var velocity := float(run.get("ground_speed",0.0)) if run is Dictionary else 0.0
	run_clip = velocity*_scale if velocity > 0.0 else float(job.get("speed",5.5))
	var rgb:Array = job.get("lamp_col",[.52,1.0,.78])
	core_tone = Color(rgb[0],rgb[1],rgb[2])
	mats.clear()
	for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.extra_cull_margin = 2.0
		for i in part.mesh.get_surface_count():
			_bind_surface(part,i)
	paint(shared)
	set_ability_visual("","",0.0)
	_clip = ""
	play("idle",1.0,0.0)
	return true

func _bind_surface(part:MeshInstance3D,i:int) -> void:
	var source := part.get_active_material(i) as BaseMaterial3D
	if not source or not source.albedo_texture or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return
	var m := ShaderMaterial.new()
	m.shader = SOLID
	m.set_shader_parameter("col_tex",source.albedo_texture)
	m.set_shader_parameter("grade_tint",Vector3(source.albedo_color.r,source.albedo_color.g,source.albedo_color.b))
	var normal_map:Texture2D = source.normal_texture if source.normal_enabled else null
	m.set_shader_parameter("use_nrm",1.0 if normal_map else 0.0)
	if normal_map:
		m.set_shader_parameter("nrm_tex",normal_map)
	var orm:Texture2D
	if source is ORMMaterial3D:
		orm = source.orm_texture
	elif source is StandardMaterial3D and source.metallic_texture == source.roughness_texture:
		orm = source.metallic_texture
	m.set_shader_parameter("use_orm",1.0 if orm else 0.0)
	if orm:
		m.set_shader_parameter("orm_tex",orm)
	if source.emission_enabled and source.emission_texture:
		m.set_shader_parameter("emi_tex",source.emission_texture)
		m.set_shader_parameter("emi_power",source.emission_energy_multiplier)
	part.set_surface_override_material(i,m)
	mats.append(m)

func _resolve(clip:String) -> String:
	return str(ALIASES.get(clip,clip))

func play(clip:String,speed:=1.0,blend:=.12) -> void:
	var id := _resolve(clip)
	if not _names.has(id):
		push_error("R3 %s 缺動畫 %s" % [job.id,id])
		return
	player.speed_scale = absf(speed)
	if id == _clip and id in ["idle","run"]:
		return
	_clip = id
	var reverse := clip == "rise"
	player.play(_names[id],blend,-1.0 if reverse else 1.0,reverse)
	player.seek(player.current_animation_length if reverse else 0.0,true)

func length(clip:String) -> float:
	if clip == "stop":
		return .22
	var id := _resolve(clip)
	if not _names.has(id):
		return 0.0
	return player.get_animation(_names[id]).length

func place(at:Vector2,facing:Vector2,dt:float,quick:=false,_speed:=0.0,_low:=false) -> void:
	if not player:
		return
	var goal := atan2(facing.x,-facing.y)
	yaw = lerp_angle(yaw,goal,1.0-exp(-dt*(20.0 if quick else 15.0)))
	avatar.rotation.y = yaw+_front
	avatar.position = v3(at,room.floor_h(at))
	regalia.restore(skel)
	player.advance(dt)
	moonlight.light_color = Color(.58,.74,1.0) if room.key == Color.WHITE else Color(1.0,.66,.42)
	moonlight.light_energy = 6.4/PI*(1.0-.75*room.dark)
	_aura.position = _bone("spine_03")+Vector3(0,.12,.36).rotated(Vector3.UP,yaw)
	regalia.animate(skel,_clip=="idle",_aura,clock)
	frame(at,dt)

func _bone(id:String) -> Vector3:
	if skel:
		var i := skel.find_bone(id)
		if i >= 0:
			return skel.global_transform * skel.get_bone_global_pose(i).origin
	return avatar.position + Vector3.UP*_scale

func worn(slot:String) -> String:
	if fittings.parts.has(slot):return fittings.parts[slot].id
	if slot=="weapon" and is_instance_valid(_r12_part):return _r12_look
	if slot == "top":return _equipped_top
	if slot == "weapon" and skel and skel.find_bone("prop_r") >= 0 and skel.find_bone("tip_r") >= 0:
		return {"necromancer":"w_base02","storm":"w_base03","skeleton":"w_base01"}.get(job.id,"")
	if slot == "offhand":
		return {"necromancer":"s_base06","storm":"s_base04"}.get(job.id,"")
	return ""

func point(name_:String) -> Vector2:
	var bone := "spine_03"
	match name_:
		"head","hand_r","hand_l","pelvis":bone = name_
		"weapon_tip","tip_r":bone = "tip_r" if skel and skel.find_bone("tip_r") >= 0 else "hand_r"
		"weapon_root","prop_r":bone = "prop_r" if skel and skel.find_bone("prop_r") >= 0 else "hand_r"
		"offhand":bone = "hand_l"
	var p := _bone(bone)
	return room.plane.to_px(Vector2(p.x,-p.z),p.y)

func lamp_at() -> Vector2:
	var p := _bone("spine_03")
	return Vector2(p.x,-p.z)

func guard_glow(v:float) -> void:
	card.set_shader_parameter("shell",v)

func halo(c:Color) -> void:
	card.set_shader_parameter("halo",Vector3(c.r,c.g,c.b))

func flash(v:float) -> void:
	card.set_shader_parameter("flash",v)

func set_ability_visual(primary_name:String,accent_name:String,power:float,bright:=.85) -> void:
	var tone:Color = ELEMENTS.get(primary_name,core_tone)
	var energy := clampf(power*bright,0.0,1.5) if ELEMENTS.has(primary_name) else 0.0
	_aura.light_color = tone
	_aura.light_energy = energy*1.4
	_aura.visible = energy > .05
	var accent:Color=ELEMENTS.get(accent_name,Color.BLACK)
	paint({"ab_primary":Vector3(tone.r,tone.g,tone.b),"ab_accent":Vector3(accent.r,accent.g,accent.b),
		"ab_pattern":float(maxi(0,ELEMENTS.keys().find(primary_name))),"ab_power":energy,"vfx_bright":bright})

func stats() -> Dictionary:
	return {"view":view.size.x,"body":outfit_path(job,_outfit),"outfit":_outfit,"clip":_clip,"clips":_names.keys()}
