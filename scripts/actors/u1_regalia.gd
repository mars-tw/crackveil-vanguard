extends RefCounted
const MARKS:={
	"stone":["a5dcff","f5eecc",2.4,  9,-4, 10, 15, -6],
	"vine":["8bcc40","b742d9",3.9,-17, 5, 30,  9,  6],
	"coal":["ff5925","ffc056",5.3, 18, 7, -7, 23,-16],
	"feather":["fff264","65c9ff",6.1,-11,-7, 23,  8, -9],
	"ice":["69def6","d6e6ff",1.8, -5,-5,  3, 25,-14],
	"wolf":["ef355b","ff9551",4.9, 16,12,  5,  8, 15],
	"wall":["ffc876","d89d5a",2.1, 21, 4,  0, 30,-11],
	"sun":["fff1bb","f98425",3.2,  0,-8, 23, 21, 10],
	"dusk":["9765fd","527aff",3.6,-22,10, 13, -6, 16],
	"cinder":["fe451e","dd2444",4.2, -8, 8, 32, 18,  6],
	"tide":["32cfc4","12a7df",2.0,  7, 1, 16, 28,  7],
	"chrono":["ecbb57","8f4aff",3.0, 13,-6, -3,  7,-24],
	"ferry":["4995e8","82efed",2.7,-14, 6,  3, 16,-13],
	"thorn":["a6d75a","4397d3",2.6, 15,-3, 21, -8, -5],
	"forge":["fb8537","ebd576",5.8, 10,10,  7, 31, -7],
	"kite":["87bfff","faf17e",5.4, -4,-6, 28, 24, 12],
	"glass":["c1a4ff","53e1ff",3.3,-18,-3,  1, 14,-20],
	"undertow":["51e8df","d64783",1.9, 20, 7, 14, 14, 13],
	"ash":["ff793e","a4d17b",3.8,  7, 6, 29, 12,-10],
	"talon":["783adc","e73361",5.1,-11,13, 16,  2, 22],
	"judge":["ffe88b","9766ab",2.2,  1,-6, -5, 21,-30],
	"meteor":["ffc128","ff592c",6.3, 16,-4, 27,  5,-14],
	"fox":["f94d83","54c6f9",4.8,-16,10, -4, 11, 14],
	"sundial":["ffdc7f","9be168",2.5, -7,-8, 20, 30,-23],
}
var profile:Array=[]
var intensity:=0.0
var old:Dictionary={}
var rig_id:=0

func select_mark(key:String,bright:float,look:Node) -> void:
	profile=MARKS.get(key,[])
	intensity=clampf(bright,.3,1.25)
	if profile.is_empty():return
	var hot:=Color(str(profile[0]))
	var cold:=Color(str(profile[1]))
	for m in look.mats:
		m.set_shader_parameter("ab_primary",Vector3(hot.r,hot.g,hot.b))
		m.set_shader_parameter("ab_accent",Vector3(cold.r,cold.g,cold.b))

func restore(skel:Skeleton3D) -> void:
	if old.is_empty():return
	if is_instance_valid(skel) and rig_id==skel.get_instance_id():
		for i in old:skel.set_bone_pose_rotation(i,old[i])
	old.clear()

func _turn(skel:Skeleton3D,id:String,axis:Vector3,degrees:float) -> void:
	var i:=skel.find_bone(id)
	if i<0:return
	var parent:=skel.get_bone_parent(i)
	var rot:=skel.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	old[i]=skel.get_bone_pose_rotation(i)
	skel.set_bone_pose_rotation(i,(rot.inverse()*Quaternion(axis,deg_to_rad(degrees))*rot*old[i]).normalized())

func animate(skel:Skeleton3D,idle:bool,light:OmniLight3D,clock:float) -> void:
	if profile.is_empty() or skel==null:return
	var breath:=sin(clock*float(profile[2]))
	light.visible=true
	light.light_color=Color(str(profile[0])).lerp(Color(str(profile[1])),.32+.27*breath)
	light.light_energy=(1.04+.25*breath)*intensity
	if not idle:return
	rig_id=skel.get_instance_id()
	var roll:=float(profile[3])
	var tilt:=float(profile[4])
	_turn(skel,"spine_03",Vector3.UP,roll)
	_turn(skel,"spine_02",Vector3.RIGHT,tilt+breath*.85)
	_turn(skel,"head",Vector3.UP,-roll*.64)
	_turn(skel,"upperarm_r",Vector3.FORWARD,float(profile[5])+breath*1.6)
	_turn(skel,"upperarm_l",Vector3.BACK,float(profile[6])-breath*1.3)
	_turn(skel,"lowerarm_r",Vector3.RIGHT,float(profile[7]))
