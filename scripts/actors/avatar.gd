extends Node3D
## 隊長本體：一副骨頭、可拆換的零件、動作與銜接。支援雙材質表面（底模＋雕塑配件）、七階紋理分級與七種能力變色甲縫光脈。
const BASE:="res://art/hero/base.glb"
const SKIN:="res://art/hero/body/"
const GEAR:="res://art/hero/gear/"
const SOLID:=preload("res://shaders/hero_solid.gdshader")
const R17_SKIN:=preload("res://shaders/r17_skin.gdshader")
const CUT:=preload("res://shaders/hero_cut.gdshader")
const TAIL:=preload("res://scripts/actors/coat_tail.gd")
const LOOPS:=["stand","run","ready"]
const AB_COLORS:={
	"poison":  [Color(.76,.24,1.0), 0.0],
	"electric":[Color(1.0,.88,.20), 1.0],
	"fire":    [Color(1.0,.38,.08), 2.0],
	"ice":     [Color(.34,.88,1.0), 3.0],
	"blood":   [Color(.86,.10,.16), 4.0],
	"shadow":  [Color(.48,.16,.84), 5.0],
	"holy":    [Color(1.0,.95,.76), 6.0],
}
var skel:Skeleton3D
var player:AnimationPlayer
var body:Dictionary={}
var worn:Dictionary={}          # 槽位 -> {"id","node","info","mats"}
var mats:Array[ShaderMaterial]=[]
var shared:Dictionary={}
var bone:Dictionary={}
var base_path:=BASE
var clip:=""
var guard:=0.0
var guard_pose:Dictionary={}
var sway:=Vector2.ZERO
var lean:=0.0
var _cape:PackedInt32Array
var kept:Dictionary={}
var waiting:Array=[]
const BLADE:=1.02
const WICK:=Vector3(.31,.865,.075)
var home:=0.0
var tails:Dictionary={}
var ab_primary_name:=""
var ab_accent_name:=""
var ab_power:=0.0
var vfx_bright:=0.85

func build() -> void:
	var root:Node3D=load(base_path).instantiate()
	add_child(root)
	skel=root.find_children("*","Skeleton3D",true,false)[0]
	player=root.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for i in skel.get_bone_count():bone[skel.get_bone_name(i)]=i
	for n in player.get_animation_list():
		player.get_animation(n).loop_mode=Animation.LOOP_LINEAR if n in LOOPS else Animation.LOOP_NONE
	home=skel.position.y
	for m in root.find_children("*","MeshInstance3D",true,false):
		body[str(m.name)]=m
		for k in m.mesh.get_surface_count():m.set_surface_override_material(k,_skin(str(m.name) if str(m.name) in ["skin","hair","eye","brow","lash"] else "skin_body"))
		m.extra_cull_margin=2.0
	if body.has("collar"):body.collar.get_surface_override_material(0).set_shader_parameter("r17_collar",1.0)
	for k in ["hand","tips"]:_halve(k)
	_cape=PackedInt32Array()
	for i in range(1,6):_cape.append(bone["cape_%02d"%i])
	if player.has_animation("guard"):
		var a:=player.get_animation("guard")
		for t in a.get_track_count():
			var b:=str(a.track_get_path(t)).get_slice(":",1)
			if a.track_get_type(t)==Animation.TYPE_ROTATION_3D and (b.ends_with("_l") and (b.begins_with("clavicle") or b.begins_with("upperarm") or b.begins_with("lowerarm") or b.begins_with("hand") or b.get_slice("_",0) in ["index","middle","ring","pinky","thumb"])):guard_pose[bone[b]]=a.track_get_key_value(t,0)

func _halve(k:String) -> void:
	var m:MeshInstance3D=body[k]
	var src:Array=m.mesh.surface_get_arrays(0)
	var at:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	var all:PackedInt32Array=src[Mesh.ARRAY_INDEX]
	for side in ["l","r"]:
		var some:=PackedInt32Array()
		for i in range(0,all.size(),3):
			if (at[all[i]].x>0)==(side=="l"):some.append_array([all[i],all[i+1],all[i+2]])
		var out:Array=src.duplicate()
		out[Mesh.ARRAY_INDEX]=some
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
		var n:MeshInstance3D=m if side=="l" else m.duplicate()
		if side=="r":m.get_parent().add_child(n)
		n.mesh=mesh
		n.set_surface_override_material(0,_skin("skin_body"))
		body[k+"_"+side]=n
	body.erase(k)

func _tex(m:ShaderMaterial,key:String,path:String) -> bool:
	if path.begins_with(GEAR+"r12_"):path=path.get_basename()+".webp"
	if not ResourceLoader.exists(path):return false
	m.set_shader_parameter(key,preload("res://scripts/room/art.gd").tex(path))
	return true

func _new(cut:bool,r17_region:=0) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=R17_SKIN if r17_region>0 else (CUT if cut else SOLID)
	if r17_region>0:m.set_shader_parameter("r17_region",float(r17_region))
	for k in shared:m.set_shader_parameter(k,shared[k])
	_tex(m,"patina_tex",GEAR+"detail_patina.jpg")
	_tex(m,"vein_tex",GEAR+"detail_vein.jpg")
	m.set_shader_parameter("vfx_bright",vfx_bright)
	mats.append(m)
	return m

func _skin(kind:String) -> ShaderMaterial:
	var r17_body:=kind=="skin_body"
	var m:=_new(kind in ["hair","brow","lash"],1 if r17_body else (2 if kind=="skin" else 0))
	_tex(m,"col_tex",SKIN+kind+".png")
	var r17_normal:=SKIN+("skin" if r17_body else kind)+"_nrm.png"
	m.set_shader_parameter("use_nrm",1.0 if _tex(m,"nrm_tex",r17_normal) else 0.0)
	m.set_shader_parameter("use_orm",0.0)
	m.set_shader_parameter("rough_mul",{"skin":1.066667,"skin_body":1.15,"hair":.72,"eye":.20}.get(kind,1.0))
	m.set_shader_parameter("tier_level",1.0)
	if kind.begins_with("skin"):m.set_shader_parameter("wrap",.34)
	return m

func light(values:Dictionary) -> void:
	shared.merge(values,true)
	for m in mats:
		for k in values:m.set_shader_parameter(k,values[k])

func warm(ids:Array) -> void:
	for id in ids:
		if str(id).begins_with("r12_"):continue
		for f in [".glb","_col.jpg","_nrm.png","_orm.jpg","_emi.jpg"]:
			if ResourceLoader.exists(GEAR+id+f) and not kept.has(id+f):
				ResourceLoader.load_threaded_request(GEAR+id+f)
				waiting.append(id+f)

func settle() -> void:
	for f in waiting.duplicate():
		if ResourceLoader.load_threaded_get_status(GEAR+f)==ResourceLoader.THREAD_LOAD_LOADED:
			kept[f]=ResourceLoader.load_threaded_get(GEAR+f)
			waiting.erase(f)
			return

# 頸部遮光在原始骨架座標量一次，沿同一組頂點權重移動。
static var _jaw_source:Mesh
static var _jaw_shaded:ArrayMesh

func _jaw_bind_shape(src:Mesh) -> Mesh:
	if src==_jaw_source and _jaw_shaded!=null:return _jaw_shaded
	if src.get_surface_count()!=1 or src.get_blend_shape_count()!=0:return src
	var arrays:Array=src.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_TEX_UV2]!=null:return src
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var shade:=PackedVector2Array()
	shade.resize(points.size())
	for i in points.size():
		# 下顎與臉頰保持原色，只有衣領深處的皮膚需要遮光。
		shade[i]=Vector2(1.0-smoothstep(1.505,1.575,points[i].y),0.0)
	var target:=ArrayMesh.new()
	arrays[Mesh.ARRAY_TEX_UV2]=shade
	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_jaw_source=src
	_jaw_shaded=target
	return target

func _make_gear_mat(tex_id:String,info:Dictionary,is_acc:bool) -> ShaderMaterial:
	var r17_face:=tex_id=="lamp_face" and str(info.get("slot",""))=="face"
	var q:=_new(false,3 if r17_face else 0)
	_tex(q,"col_tex",GEAR+tex_id+"_col.jpg")
	_tex(q,"nrm_tex",GEAR+tex_id+"_nrm.png")
	_tex(q,"orm_tex",GEAR+tex_id+"_orm.jpg")
	var tnum:=int(info.get("tier",3))
	var g:Dictionary=info.get("grade",{})
	var has_emi:bool=tnum>=4 and _tex(q,"emi_tex",GEAR+tex_id+"_emi.jpg")
	var raw_emi:=float(g.get("emi",1.1 if info.get("glow",false) else 0.0))
	var base_emi:=minf(raw_emi*0.48,0.85 if info.get("slot","") in ["weapon","offhand"] else 0.52)
	if tnum<=2:
		has_emi=false
		base_emi=0.0
	q.set_shader_parameter("emi_power",base_emi if has_emi else 0.0)
	q.set_shader_parameter("tier_level",float(tnum))
	q.set_shader_parameter("is_weapon",1.0 if info.get("slot","") in ["weapon","offhand"] else 0.0)
	q.set_shader_parameter("lay",1.0 if info.has("tail") else 0.0)
	if not is_acc and not g.is_empty():
		var tn:Array=g.get("tint",[1,1,1])
		var pc:Array=g.get("patina_col",[0.4,0.25,0.15])
		q.set_shader_parameter("grade_tint",Vector3(tn[0],tn[1],tn[2]))
		q.set_shader_parameter("grade_sat",float(g.get("sat",1.0)))
		q.set_shader_parameter("metal_mul",float(g.get("metal",1.0)))
		q.set_shader_parameter("rough_mul",float(g.get("rough",1.0)))
		q.set_shader_parameter("patina_amt",float(g.get("patina",0.0)))
		q.set_shader_parameter("patina_col",Vector3(pc[0],pc[1],pc[2]))
	elif is_acc:
		q.set_shader_parameter("grade_tint",Vector3.ONE)
		q.set_shader_parameter("grade_sat",1.0)
		q.set_shader_parameter("patina_amt",0.0)
	return q

static var _r17_pairs:Dictionary={}
var _r17_exact_pants:=""

func r17_prefer_pants(id:String) -> void:
	_r17_exact_pants=id

func _r17_match(source:String) -> String:
	if source=="":return ""
	if _r17_pairs.is_empty():
		_r17_pairs=JSON.parse_string(FileAccess.get_file_as_string("res://data/r17_looks.json"))
	var id:String=_r17_pairs.get(source,"")
	if id=="" or not FileAccess.file_exists(GEAR+id+".json"):return ""
	for ext in [".glb","_col.jpg","_nrm.png","_orm.jpg","_emi.jpg"]:
		if not ResourceLoader.exists(GEAR+id+ext):return ""
	return id

func _r17_pair(slot:String,source:String) -> void:
	if slot=="bottom" and _r17_exact_pants!="":return
	var current:String=worn.get(slot,{}).get("id","")
	var next_id:=_r17_match(source)
	if current==next_id:return
	if next_id!="":
		_r17_fit(next_id)
	elif current.begins_with("r17_"):
		if slot=="bottom":_r17_fit("lamp_pants")
		else:_r17_detach(slot)

func equip(id:String) -> void:
	# 圖鑑試穿和套裝腰帶共用此入口。玩家指定原套裝褲甲時保留原模型。
	if id!=_r17_exact_pants and id.begins_with("set_") and id.ends_with("_bottom"):
		var pair:=_r17_match(id)
		if pair!="":
			_r17_fit(pair)
			return
	_r17_fit(id)

func _r17_fit(id:String) -> void:
	if not FileAccess.file_exists(GEAR+id+".json") or not ResourceLoader.exists(GEAR+id+".glb"):return
	var info:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(GEAR+id+".json"))
	var key:String=info.slot if not info.has("part") else "suit_"+info.part
	# 換上一般裝備／套裝部位時，清掉會蓋住該槽位的時裝外觀，避免殘留紅袍等覆蓋層
	if key in ["head","top","gloves","shoes","back"]:
		var ov:String={"head":"head_look","back":"back_look","top":"suit_top","gloves":"suit_gloves","shoes":"suit_shoes"}.get(key,"")
		if ov!="" and worn.has(ov):strip(ov)
	_r17_detach(key)
	var scene:Node=load(GEAR+id+".glb").instantiate()
	var m:MeshInstance3D=scene.find_children("*","MeshInstance3D",true,false)[0]
	m.get_parent().remove_child(m)
	m.owner=null
	if info.has("tail"):
		var tail:RefCounted=TAIL.new()
		tail.setup(skel,info.tail,scene.find_children("*","Skeleton3D",true,false)[0])
		tail.over=float(info.get("over",0.0))
		tails[key]=tail
	scene.free()
	skel.add_child(m)
	m.skeleton=NodePath("..")
	m.extra_cull_margin=2.0
	var tex_base:String=str(info.get("tex_base",id))
	var tex_acc:String=str(info.get("tex_acc",tex_base))
	var use_pack_all:bool=bool(info.get("use_pack_for_all",false))
	if tex_base=="lamp_face" and key=="face":m.mesh=_jaw_bind_shape(m.mesh)
	var surf_n:int=m.mesh.get_surface_count()
	var part_mats:Array[ShaderMaterial]=[]
	for si in surf_n:
		var is_acc:bool=(si>0) or use_pack_all
		var tid:String=tex_acc if is_acc else tex_base
		var q:=_make_gear_mat(tid,info,is_acc)
		m.set_surface_override_material(si,q)
		part_mats.append(q)
	m.name=id
	worn[key]={"id":id,"node":m,"info":info,"mat":part_mats[0],"mats":part_mats}
	_dye(key)
	_apply_ab_to_slot(key)
	_cover()
	if key=="top":_r17_pair("brassard",id)
	elif key=="belt":_r17_pair("bottom",id)

## 能力變色同步套用到所有高階裝備（低階嚴格不發光）
func set_ability_visual(primary_name:String,accent_name:String,power:float,bright:=0.85) -> void:
	ab_primary_name=primary_name
	ab_accent_name=accent_name
	ab_power=power
	vfx_bright=clampf(bright,0.25,1.35)
	for s in worn:_apply_ab_to_slot(s)

func _apply_ab_to_slot(s:String) -> void:
	if not worn.has(s):return
	var info:Dictionary=worn[s].info
	var tnum:=int(info.get("tier",3))
	var pc:=Color.BLACK
	var pat:=0.0
	if AB_COLORS.has(ab_primary_name):
		pc=AB_COLORS[ab_primary_name][0]
		pat=float(AB_COLORS[ab_primary_name][1])
	var ac:=Color.BLACK
	if AB_COLORS.has(ab_accent_name):ac=AB_COLORS[ab_accent_name][0]
	var slot_pow:float=0.0 if tnum<=2 else ab_power*(1.25 if s in ["weapon","offhand"] else 1.0)
	for q in worn[s].mats:
		q.set_shader_parameter("ab_primary",Vector3(pc.r,pc.g,pc.b))
		q.set_shader_parameter("ab_accent",Vector3(ac.r,ac.g,ac.b))
		q.set_shader_parameter("ab_power",slot_pow)
		q.set_shader_parameter("ab_pattern",pat)
		q.set_shader_parameter("vfx_bright",vfx_bright)

var tint:=Color(1,1,1,0)
func dye(c:Color) -> void:
	tint=Color(c.r,c.g,c.b,0.0 if c.is_equal_approx(Color.WHITE) else .85)
	for s in worn:_dye(s)

func _dye(s:String) -> void:
	if s in ["top","back","belt","under"]:
		for q in worn[s].mats:q.set_shader_parameter("dye",tint)

func strip(slot:String) -> void:
	if slot=="top":_r17_pair("brassard","")
	elif slot=="belt":_r17_pair("bottom","")
	_r17_detach(slot)

func _r17_detach(slot:String) -> void:
	if not worn.has(slot):return
	for q in worn[slot].mats:mats.erase(q)
	tails.erase(slot)
	worn[slot].node.queue_free()
	worn.erase(slot)
	_cover()

var _exposed:Dictionary={}

## 只露出草鞋和破褲之間那段原本的小腿，鞋底不能透出腳趾。
func _show_shin(part:String,show_gap:bool) -> void:
	if not body.has(part):return
	if show_gap and not _exposed.has(part):
		var base:MeshInstance3D=body[part]
		var arrays:=base.mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indexes:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var selected:=PackedInt32Array()
		for i in range(0,indexes.size(),3):
			var a:=vertices[indexes[i]].y
			var b:=vertices[indexes[i+1]].y
			var c:=vertices[indexes[i+2]].y
			if maxf(a,maxf(b,c))>.122 and minf(a,minf(b,c))<.41:
				selected.append_array([indexes[i],indexes[i+1],indexes[i+2]])
		if selected.is_empty():return
		arrays[Mesh.ARRAY_INDEX]=selected
		var cropped:=ArrayMesh.new()
		cropped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var skin:MeshInstance3D=base.duplicate()
		skin.mesh=cropped
		skin.set_surface_override_material(0,base.get_surface_override_material(0))
		base.get_parent().add_child(skin)
		_exposed[part]=skin
	if _exposed.has(part):_exposed[part].visible=show_gap

func _cover() -> void:
	var hide:={}
	for s in worn:
		var over:String={"brassard":"suit_top","head":"head_look","back":"back_look","top":"suit_top","gloves":"suit_gloves","shoes":"suit_shoes"}.get(s,"")
		var under:bool=over!="" and worn.has(over) or s=="belt" and worn.has("suit_top") and str(worn.belt.id).begins_with("lamp_")
		worn[s].node.visible=not under
		if under:continue
		for h in worn[s].info.hides:hide[h]=true
	# 破褲和草鞋有露膚缺口，小腿不該隨鞋面隱藏。
	var short_pants:bool=worn.has("bottom") and str(worn.bottom.id).begins_with("p_t1_")
	var sandals:bool=worn.has("shoes") and str(worn.shoes.id).begins_with("b_t1_")
	_show_shin("feet",not worn.has("suit_shoes") and hide.has("feet") and sandals)
	_show_shin("legs",not worn.has("suit_shoes") and hide.has("legs") and short_pants)
	for k in body:body[k].visible=not hide.has(k) and not hide.has(k.trim_suffix("_l").trim_suffix("_r"))
	if worn.has("under"):worn.under.node.visible=worn.has("top") and worn.top.id=="lamp_coat"
	if worn.has("face"):worn.face.node.visible=not (worn.has("head") and not worn.has("head_look") and worn.head.info.hides.has("face"))
	if worn.has("hair"):worn.hair.node.visible=not (worn.has("head") and not worn.has("head_look") and worn.head.info.hides.has("hair"))

func play(name:String,blend:=.12,speed:=1.0,from:=0.0) -> void:
	if clip==name and name in LOOPS:
		player.speed_scale=speed
		return
	clip=name
	player.speed_scale=speed
	player.play(name,blend)
	if from>0 or not name in LOOPS:player.seek(from,false)

func tick(dt:float) -> void:
	if waiting.size():settle()
	player.advance(dt)
	if guard>.001:
		for b in guard_pose:skel.set_bone_pose_rotation(b,skel.get_bone_pose_rotation(b).slerp(guard_pose[b],guard))
	if sway.length()>.001:
		for i in _cape.size():
			var w:float=[.30,.55,.75,.85,.90][i]
			var q:=Quaternion(Vector3(1,0,0),sway.y*w)*Quaternion(Vector3(0,0,1),sway.x*w)
			var rest:=skel.get_bone_global_rest(_cape[i]).basis.get_rotation_quaternion()
			skel.set_bone_pose_rotation(_cape[i],skel.get_bone_pose_rotation(_cape[i])*(rest.inverse()*q*rest))
	if absf(lean)>.001:
		var b:int=bone.pelvis
		var rest:=skel.get_bone_global_rest(b).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(b,skel.get_bone_pose_rotation(b)*(rest.inverse()*Quaternion(Vector3(0,0,1),lean)*rest))
	_stay_up()
	for k in tails:
		tails[k].ground=global_position.y
		tails[k].lantern=wick() if worn.has("lamp") else Vector3.INF
		tails[k].tick(dt)

const FAT:={"ball_l":.022,"ball_r":.022,"foot_l":.07,"foot_r":.07,"calf_l":.075,"calf_r":.075,"pelvis":.15,"spine_01":.14,"spine_03":.15,"head":.10,"hand_l":.05,"hand_r":.05,"lowerarm_l":.055,"lowerarm_r":.06,"thigh_l":.11,"thigh_r":.11}
var lift:=0.0
func _stay_up() -> void:
	var low:=0.0
	for b in FAT:low=minf(low,skel.get_bone_global_pose(bone[b]).origin.y-FAT[b])
	lift=-low
	skel.position.y=home+lift
	if not worn.has("weapon"):return
	var i:int=bone.prop_r
	var g:=skel.get_bone_global_pose(i)
	var d:=g.basis.y.normalized()
	var info:Dictionary=worn.weapon.info if worn.weapon is Dictionary else {}
	var need:=(.03+float(info.get("wide",0.0))-g.origin.y-lift)/float(info.get("blade",BLADE))
	if d.y<need:
		var flat:=Vector3(d.x,0,d.z)
		flat=flat.normalized() if flat.length()>.05 else Vector3(0,0,1)
		var up:=clampf(need,-1,.6)
		var want:=flat*sqrt(1-up*up)+Vector3.UP*up
		var turn:=Quaternion(d,want)
		var parent:=skel.get_bone_global_pose(skel.get_bone_parent(i)).basis
		skel.set_bone_pose_rotation(i,(parent.inverse()*Basis(turn)*g.basis).get_rotation_quaternion())

func flame() -> Color:
	var c:Array=worn.lamp.info.get("light",[1.0,.56,.22])
	return Color(c[0],c[1],c[2])

func wick() -> Vector3:
	var i:int=bone.hip_l_mount
	return skel.global_transform*(skel.get_bone_global_pose(i)*(skel.get_bone_global_rest(i).affine_inverse()*WICK))

func at_bone(name:String,off:=Vector3.ZERO) -> Vector3:
	return skel.global_transform*(skel.get_bone_global_pose(bone[name])*off)
