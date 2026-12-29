extends RefCounted
const MATERIALS:=preload("res://scripts/actors/avatar.gd")
const GEAR:="res://art/hero/gear/"
var parts:Dictionary={}

func clear(view:Node) -> void:
	for slot in parts.keys():remove(view,slot)

func remove(view:Node,slot:String) -> void:
	if not parts.has(slot):return
	var old:Dictionary=parts[slot]
	for mat in old.materials:view.mats.erase(mat)
	if is_instance_valid(old.mesh):
		old.mesh.hide()
		old.mesh.queue_free()
	if is_instance_valid(old.stock):old.stock.show()
	parts.erase(slot)

static func redirect(slot:String,label:String,skel:Skeleton3D) -> String:
	if skel.find_bone(label)>=0:return label
	if slot=="back" or label.begins_with("clavicle"):return "spine_03"
	if slot=="head":return "head"
	if slot in ["gloves","ring1","ring2"] and label.ends_with("_r"):return "hand_r"
	if slot in ["gloves","ring1","ring2"] and label.ends_with("_l"):return "hand_l"
	if label.begins_with("ball"):return "foot_"+label.right(1)
	return "pelvis"

static func rest(skel:Skeleton3D,id:String) -> Transform3D:
	return skel.get_bone_global_rest(skel.find_bone(id))

static func fit(slot:String,src:Skeleton3D,dst:Skeleton3D,bone:String,storm:bool) -> Transform3D:
	var h:=.89 if storm else 1.0
	var center:=Vector3(0,0,.07 if storm else 0.0)
	var scale_3:=Vector3(h,h,h)
	var yaw:=Basis.IDENTITY
	var anchor:=Vector3.ZERO
	if slot=="weapon":
		var grip:=rest(src,"prop_r")
		return Transform3D(Basis(Quaternion(grip.basis.y.normalized(),Vector3.UP)).scaled(Vector3.ONE*h),rest(dst,"prop_r").origin).translated_local(-grip.origin)
	if slot in ["offhand","ring1","ring2"]:
		var prop:="prop_r" if slot=="ring1" else "prop_l"
		if slot=="offhand" and bone=="lowerarm_l":
			anchor=Vector3(.412,1.16,.11)
			center=rest(dst,"lowerarm_l").origin.lerp(rest(dst,"hand_l").origin,.63)+Vector3(.08,0,.06)
		else:
			anchor=rest(src,prop).origin
			center=rest(dst,prop).origin
			if slot=="offhand":center+=Vector3(.045,.08,.075)
			else:scale_3*=1.6
	elif slot=="head":
		anchor=Vector3(0,1.7,.035)
		center=rest(dst,"head").origin+Vector3(0,.01,.023)
		scale_3=Vector3(1.12,1.12,1.13) if storm else Vector3(1.19,1.12,1.27)
	elif slot=="gloves" or (slot=="top" and ("arm_" in bone or "hand_" in bone)):
		var side:=bone.right(1)
		if side in ["l","r"]:
			var arm:="upperarm_"+side if bone.begins_with("upper") else "lowerarm_"+side
			var tip:="lowerarm_"+side if arm.begins_with("upper") else "hand_"+side
			anchor=rest(src,tip).origin
			center=rest(dst,tip).origin
			var from:Vector3=anchor-rest(src,arm).origin
			var to:Vector3=center-rest(dst,arm).origin
			yaw=Basis(Quaternion(from.normalized(),to.normalized()))
			scale_3=Vector3.ONE*(h*1.09)
	elif slot=="shoes":
		if bone.ends_with("_r") or bone.ends_with("_l"):
			var foot:="foot_"+bone.right(1)
			anchor=rest(src,foot).origin
			center=rest(dst,foot).origin
			center.y=anchor.y*h
			scale_3=Vector3(1.12,h,1.16)
	elif slot=="back":
		scale_3=Vector3(1.15 if storm else 1.2,h,1.17)
		center.z-=.075
	elif slot in ["bottom","belt","lamp"]:
		scale_3=Vector3(1.04 if storm else 1.14,h,1.39)
	elif slot=="top":
		scale_3=Vector3(.96 if storm else 1.13,h,1.23)
	elif slot in ["neck","core","relic"]:
		anchor=Vector3(0,1.27,.20)
		center+=Vector3(0,1.27*h,.29)
		scale_3=Vector3.ONE*1.13
	return Transform3D(yaw.scaled(scale_3),center).translated_local(-anchor)

func equip(view:Node,slot:String,id:String) -> void:
	if parts.get(slot,{}).get("id","")==id:return
	remove(view,slot)
	if id.is_empty() or not view.skel:return
	var file:=GEAR+id
	if not FileAccess.file_exists(file+".json") or not ResourceLoader.exists(file+".glb"):return
	var info:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(file+".json"))
	if info.slot!=slot:return
	var root:Node=load(file+".glb").instantiate()
	var meshes:=root.find_children("*","MeshInstance3D",true,false)
	var rigs:=root.find_children("*","Skeleton3D",true,false)
	if meshes.is_empty() or rigs.is_empty():
		root.free()
		return
	var mesh:MeshInstance3D=meshes[0]
	var source:Skeleton3D=rigs[0]
	var target:Skeleton3D=view.skel
	if mesh.skin==null or source.find_bone("spine_03")<0:
		root.free()
		return
	var skin:=Skin.new()
	skin.set_bind_count(mesh.skin.get_bind_count())
	var offsets:Dictionary={}
	for i in skin.get_bind_count():
		var label:=str(mesh.skin.get_bind_name(i))
		if label.is_empty() and mesh.skin.get_bind_bone(i)>=0:
			label=source.get_bone_name(mesh.skin.get_bind_bone(i))
		var dst:=redirect(slot,label,target)
		if not offsets.has(dst):
			offsets[dst]=rest(target,dst).affine_inverse()*fit(slot,source,target,dst,view.job.id=="storm")
		skin.set_bind_name(i,dst)
		skin.set_bind_pose(i,offsets[dst])
	mesh.get_parent().remove_child(mesh)
	mesh.owner=null
	mesh.skin=skin
	root.free()
	target.add_child(mesh)
	mesh.skeleton=NodePath("..")
	mesh.extra_cull_margin=2.0
	var atelier:=MATERIALS.new()
	atelier.shared=view.shared
	var base:String=info.get("tex_base",id)
	for i in mesh.mesh.get_surface_count():
		var detail:bool=i>0 or info.get("use_pack_for_all",false)
		var material:=atelier._make_gear_mat(str(info.get("tex_acc",base)) if detail else base,info,detail)
		mesh.set_surface_override_material(i,material)
		view.mats.append(material)
	var stock:MeshInstance3D
	if slot in ["weapon","offhand"]:
		stock=view.avatar.find_child(str(view.job.id)+("_weapon" if slot=="weapon" else "_focus"),true,false)
		if stock:stock.hide()
	parts[slot]={"id":id,"mesh":mesh,"materials":atelier.mats.duplicate(),"stock":stock}
	atelier.free()
