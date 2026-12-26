extends RefCounted
## Visibility metadata for the original painted prop in each source pose.
## Each entry is a cel-local UV exclusion, never an equipment texture.
## A negative end margin discards only free-standing pixels outside the body.
const SHADER := preload("res://scripts/shaders/actor_occlusion.gdshader")
const COMBO := {
	"attack_combo_a":[[69,48,123,16,3,1.6],[68,53,118,15,3.6,-2.8],[111,68,144,80,2.8,1.4],[112,96,139,122,2.8,1.4],[70,84,129,107,4,1.5],[81,99,131,131,3,1.5]],
	"attack_combo_b":[[75,87,27,103,3.7,1.4],[72,90,34,120,3,1.4],[101,45,132,23,3,1.5],[64,38,106,19,3.2,1.4],[111,88,139,113,2.5,1.3],[81,78,119,94,3,1.3]],
	"attack_combo_finisher":[[74,76,127,93,3.5,1.6],[50,60,29,81,2,1.4],[112,80,133,92,2.4,1.5],[103,91,43,116,3,1.5],[78,89,134,127,4,3],[75,94,126,129,4,2.7]]
}
# Standing, walking, striking, hit reaction. Repeated cels share coordinates.
const MAIN := [
	[
		[[58,74,110,109,4.4,1.6],[58,74,110,109,4.4,1.6],[58,76,106,114,4.4,1.6],[58,76,106,114,4.4,1.6]],
		[[56,76,111,116,5,3],[],[55,75,111,115,5,3],[]],
		[[54,33,16,53,3,1.7],[54,33,16,53,3,1.7],[87,79,119,111,3.2,1.5],[87,79,119,111,3.2,1.5],[],[58,74,110,109,4.4,1.6]],
		[[56,79,109,114,4.4,3]]
	],
	[
		[[87,51,92,40,3,-8],[87,51,92,40,3,-8],[83,51,91,45,2,-8],[83,51,91,45,2,-8]],
		[[86,52,94,45,2.5,-9],[89,48,96,39,2,-6],[88,55,97,45,3,-9],[90,48,95,40,4,-8]],
		[[34,25,39,16,3,-9],[34,25,39,16,3,-9],[88,43,110,39,3,-11],[88,43,110,39,3,-11],[91,75,105,87,3,-10],[87,51,92,40,3,-8]],
		[[89,62,92,56,3,-6]]
	],
	[
		[[80,55,84,39,4,-11],[80,55,84,39,4,-11],[82,50,88,32,2,-9],[82,50,88,32,2,-9]],
		[[85,60,91,44,2,-9],[85,60,91,44,2,-9],[86,62,94,44,5,-12],[86,62,94,44,5,-12],[85,64,91,45,3,-10],[85,64,91,45,3,-10],[79,60,87,47,3,-10],[79,60,87,47,3,-10]],
		[[44,60,42,39,2,-9],[54,56,49,37,2,-8],[49,48,24,32,3,-11],[76,44,91,34,2,-8],[90,45,92,30,2,-9],[87,35,92,18,2,-9]],
		[[54,58,53,41,3,-10],[53,69,36,46,2.5,-11]]
	],
	[
		[[55,76,95,110,4,1.6],[55,76,95,110,4,1.6],[53,74,91,112,4,1.6],[53,74,91,112,4,1.6]],
		[[57,76,98,113,4.6,3],[],[57,74,105,105,5,3],[]],
		[[53,29,21,53,4.5,3],[53,29,21,53,4.5,3],[90,69,118,90,4,2.6],[90,69,118,90,4,2.6],[53,80,78,116,3.5,1.5],[55,76,95,110,4,1.6]],
		[]
	],
	[
		[[55,74,72,110,2.4,2.7],[55,74,72,110,2.4,2.7],[67,69,94,109,2,1.7],[67,69,94,109,2,1.7]],
		[[60,78,91,116,2,2],[60,78,91,116,2,2],[63,74,100,113,3,4],[63,74,100,113,3,4],[54,56,89,101,3,4],[54,56,89,101,3,4],[58,68,94,105,3,3],[58,68,94,105,3,3]],
		[[65,70,106,102,2,1.7],[71,53,37,31,1.7,2],[70,59,116,59,3,3.4],[56,64,106,82,2,1.7],[51,60,91,90,2,1.8],[62,49,79,101,2,2]],
		[[46,76,61,99,2,1.7],[57,68,75,107,2,1.7]]
	],
	[
		[[42,84,52,119,2.4,2.4,-.22,1],[42,84,52,119,2.4,2.4,-.22,1],[42,85,62,117,2,2],[42,85,62,117,2,2]],
		[[57,84,74,115,2,2],[57,84,74,115,2,2],[53,86,66,115,2,2],[53,86,66,115,2,2],[42,81,60,115,2,2],[42,81,60,115,2,2],[54,80,67,114,2,2,.22,1],[54,80,67,114,2,2,.22,1]],
		[[37,68,23,92,2,2.5],[72,90,101,97,2,2],[83,68,120,77,2,3],[63,79,28,88,2,2],[42,88,56,107,2,2],[38,83,39,110,2,2]],
		[[39,88,58,116,2,2],[48,80,33,105,2,2]]
	]
]
const FAR := [
	[],
	[[[64,79,70,82,3,5],[64,79,70,82,3,5],[63,75,70,74,3.7,5],[63,75,70,74,3.7,5]],[],[[91,50,94,45,2,-5],[91,50,94,45,2,-5],[],[],[88,49,86,45,2,-5],[65,79,70,82,2,4]],[]],
	[],
	[[[97,39,99,90,10,-10]],[[98,41,101,86,11,-10],[94,41,97,80,10,-9],[95,38,98,83,10,-10],[95,38,98,83,10,-10]],[[96,44,99,88,10,-12],[96,44,99,88,10,-12],[92,43,95,79,9,-9],[92,43,95,79,9,-9],[96,43,102,89,12,-11],[97,39,99,90,10,-10]],[[97,53,100,90,10,-11]]],
	[],
	[[[72,84,90,104,3,3], [72,84,90,104,3,3],[],[]],[[79,77,97,97,2,2],[79,77,97,97,2,2],[80,75,99,103,4,-4],[80,75,99,103,4,-4],[75,80,93,103,2,2],[75,80,93,103,2,2],[71,74,90,98,3,3],[71,74,90,98,3,3]],[[81,76,104,88,2,2],[],[52,65,11,50,5,-6],[66,79,91,67,3,4], [72,70,97,93,2,2],[78,78,99,106,2,2]],[[76,77,96,96,2,2],[79,83,98,105,2,2]]]
]
const LANCER_TIP := [
	[[61,88,65,97,4,4.4],[61,88,65,97,4,4.4],[83,93,84,93,7,-7],[83,93,84,93,7,-7]],
	[[81,102,82,102,7,-7],[81,102,82,102,7,-7],[89,97,91,99,8,-8],[89,97,91,99,8,-8],[77,86,80,87,7,-8],[77,86,80,87,7,-8],[80,88,83,92,7,-8],[80,88,83,92,7,-8]],
	[[90,91,91,91,7,-7],[54,42,55,42,7,-7],[96,60,97,60,7,-7],[86,76,87,76,7,-7],[76,75,77,75,7,-7],[68,79,69,79,7,7]],[]
]

const SHAFT := [
	[[55,65,39,36,2,4.5],[55,65,39,36,2,4.5],[65,65,39,35,2,4],[65,65,39,35,2,4]],
	[[60,75,37,43,2,3],[60,75,37,43,2,3],[66,75,43,38,2,5],[66,75,43,38,2,5],[56,55,34,29,3,4],[56,55,34,29,3,4],[64,70,40,36,3,4],[64,70,40,36,3,4]],
	[[54,63,30,49,2,2],[78,55,100,67,2,2],[70,61,52,59,2,2],[60,64,28,50,2,2],[44,47,27,26,2,3],[60,45,46,19,2,3]],
	[[44,69,31,48,2,2],[49,60,36,40,2,2]]
]

# The mask contains coordinates, never colours. Each source texel is either
# passed through, hidden, or redirected to two unobstructed sides of a seam.
# Both character lighting and the body use this exact same lookup.
const LOOKUP := preload("res://scripts/player/pose_uv.gd")
const REST_MAIN := [
	[[60,99,116,118,5,3],[62,113,118,111,4,-4]],
	[[91,69,104,52,3,-6],[54,115,111,110,3,-6]],
	[[33,102,96,88,2,5],[23,108,98,106,2,-5]],
	[[65,106,114,115,4,3],[41,110,114,117,3,-3]],
	[[51,77,80,100,3,3],[33,95,104,103,3,-4]],
	[[45,88,72,117,4,-4],[37,94,64,112,3,-3]]
]
const REST_OTHER := [
	[[],[]],[[],[]],[[],[]],[[90,61,95,97,10,-9],[74,106,110,106,5,-6]],
	[[],[]],[[81,89,105,106,3,-4],[86,106,104,111,4,-4]]
]
const LANCER_FALL := [
	[[54,80,37,48,2,5],[64,89,74,96,6,5]],[[84,101,89,101,5,-6]]
]
# The orb has a dangling cord below the shaft. A cut on its head alone leaves
# an isolated thread in the air, especially on the mirrored casting cels.
const ORACLE_CORD := [
	[[84,43,83,64,4,-2.4],[84,43,83,64,4,-2.4],[89,34,86,56,4,-3],[89,34,86,56,4,-3]],
	[[90,47,87,66,3,-2],[90,47,87,66,3,-2],[94,48,92,63,3,-2],[94,48,92,63,3,-2],[94,45,87,66,5,-3],[94,45,87,66,5,-3],[87,49,82,66,4,-3],[87,49,82,66,4,-3]],
	[[42,41,42,62,3,2],[48,36,48,58,3,2],[25,37,28,68,3,-4],[30,72,72,47,2,2],[92,31,88,55,3,-2],[92,22,89,40,3,-2]],
	[[52,46,51,62,2,2],[39,47,43,80,3,-3]]
]

# Isolated antialias samples in the original R35 / R38 art. Values are
# integer texels relative to the unflipped cel, indexed by form and frame.
# Use one-texel exclusions here rather than eroding a whole glove or sleeve.
const FRINGE:={
	"walk":{1:{1:[[90,50]],5:[[90,50]]},4:{0:[[44,46]],1:[[44,46]]},5:{0:[[52,45]],1:[[52,45]],4:[[95,101]],5:[[95,101]]}},
	"attack":{0:{0:[[70,85]],1:[[70,85]],2:[[109,105]],3:[[109,105]]},2:{3:[[98,28]],5:[[93,36],[92,38]]},
		4:{0:[[95,84]],3:[[30,54]],4:[[69,79],[83,80],[72,82]]},5:{2:[[84,71]]}},
	"hurt":{4:{1:[[44,47]],2:[[44,47]]},5:{0:[[58,111]]}},
	"death":{0:{0:[[48,77]],1:[[48,77]],2:[[48,77]]},4:{0:[[76,102]],1:[[76,102]],2:[[76,102]]}},
	"attack_combo_a":{0:{0:[[77,47],[61,89]],1:[[59,89]],4:[[119,106],[122,107]]}},
	"attack_combo_b":{0:{3:[[70,39],[68,40]]}},
	"attack_combo_finisher":{0:{0:[[92,87],[98,87]]}}
}

var mat:ShaderMaterial
var lookup:Texture2D
var current:Dictionary={}
static var cache:Dictionary={}

static func _entry(group:Array,idx:int,frame:int) -> Array:
	if idx<0 or group.is_empty() or group[idx].is_empty():return []
	var options:Array=group[idx]
	return options[frame%options.size() if idx==1 else mini(frame,options.size()-1)]

static func zones(body:int,pose:String,f:int,main:bool,other:bool) -> Array:
	var ret: Array=[]
	if pose=="death":
		var phase:=int(f>=3)
		if main:
			ret.append(REST_MAIN[body][phase])
			if body==4:
				ret.append_array(LANCER_FALL[phase])
				ret.append([78,99,82,105,2,-3] if phase==0 else [84,108,96,109,3,-3])
			if body==1 and phase==0:ret.append([93,69,102,65,2,-4])
			if body==2 and phase==0:ret.append([23,104,33,99,2,-3])
			if body==3 and phase==1:ret.append([27,107,50,113,2,-4])
			if body==5 and phase==1:ret.append([40,94,72,117,2,-3])
			if body==5 and phase==1:ret.append([25,89,44,99,3,-3])
			if body==2:ret.append([92,95,98,96,2,-3] if phase==0 else [20,103,34,103,2,-2])
			if body==3 and phase==1:ret.append([36,113,43,115,2,-2])
			if body==2:
				if phase==0:
					ret.append([87,91,96,87,3,-10])
				else:
					ret.append([69,103,99,100,3,-8])
		if other:
			ret.append(REST_OTHER[body][phase])
			if body==5 and phase==1:ret.append([82,109,95,114,3,-4])
		return ret.filter(func(v):return not v.is_empty())
	var idx:=["idle","walk","attack","hurt"].find(pose)
	if main:
		ret.append(COMBO[pose][f] if COMBO.has(pose) else _entry(MAIN[body],idx,f))
		if pose=="attack_combo_a" and f==5:ret.append([111,121,127,132,3,-3])
		if pose=="attack_combo_b" and f==4:ret.append([54,79,58,81,2,-2])
		if pose=="attack_combo_finisher" and f==0:ret.append([56,86,58,87,1,-2])
		if idx==2 and f<=1 and body in [0,3]:
			ret.append([55,28,74,28,2,-4] if body==0 else [55,24,68,19,3,-4])
		if idx==0 and body==3 and f>=2:ret.append([88,95,93,102,2,-3])
		if body==2 and idx==1 and f<2:ret.append([90,55,91,66,2,-3])
		if body==2 and idx==2 and f==0:ret.append([39,52,39,57,2,-2])
		if body==4:
			if idx==3 and f==0:ret.append([30,52,42,67,2,-3])
			if idx==2 and f>0:
				ret.append({1:[69,49,77,50,2,-3],2:[64,57,68,56,2,-2],3:[63,70,67,71,2,-2],4:[25,30,29,34,3,-3],5:[45,24,47,31,2,-2]}[f])
		if body in [0,3] and (idx==0 or idx==1 or idx==3 or (idx==2 and f>=4)) and not ret[0].is_empty():
			var axis:Array=[0,1] if idx!=1 else [0.30,1]
			ret[0]=ret[0]+axis
		if body==4:
			ret.append(_entry(SHAFT,idx,f))
			ret.append(_entry(LANCER_TIP,idx,f))
			if idx==3 and f>0:ret.append([63,84,78,111,3,3])
			if idx==2 and f==5:ret.append([54,49,70,95,2,2])
			if idx==2 and f==1:ret.append([69,52,78,58,2,-3])
			if idx==2 and f==4:ret.append([24,24,33,31,2,-3])
			if idx==2 and f==5:ret.append([45,20,51,25,3,-3])
		elif body==2:
			ret.append(_entry(ORACLE_CORD,idx,f))
			if pose=="attack" and f==4:ret.append([85,43,89,58,4,-2])
			if pose=="attack" and f==5:ret.append([80,38,88,34,3,-5])
		elif body==0 and idx==0:
			ret.append([47,67,60,75,2.5,3])
		elif body in [0,3] and idx==2 and f<=1:
			ret.append([65,27,79 if body==0 else 75,20,3,-4])
		elif body==1 and idx==1 and f%4==3:
			ret.append([91,47,96,39,2,-7])
		if body==1 and idx==0 and f>1:ret.append([85,52,93,53,1.5,-3])
		if body==1 and idx==1 and f%4==2:ret.append([91,54,103,53,1,-4])
		if body==2 and idx==1 and f in [2,3]:ret.append([85,64,94,67,1,-3])
		if body==2 and idx==2 and f>=4:ret.append([95,42,102,36,3,-6])
		if body in [0,3] and idx==2 and f<=1:ret.append([59,30,74,21,2.5,-5])
		if body==3 and idx==0 and f>=2:ret.append([84,99,98,117,3,-3])
		if body==0 and idx==3:
			ret.append([86,99,111,114,3,-3])
		if body==5 and idx==1 and f>=6:
			ret.append([81,111,86,119,2,-3])
		if body==4 and idx==1 and f in [4,5]:
			ret.append([78,87,92,104,4,-3])
		if body==4 and idx==1 and f>=6:
			ret.append([72,82,95,106,3,-4])
	if other:
		ret.append(_entry(FAR[body],idx,f))
		if body==1 and idx==2 and f<2:ret.append([88,45,91,51,2,-2])
		if body==5 and idx==2 and f==5:ret.append([87,86,99,97,3,-4])
		if body==5 and idx==3 and f>0:ret.append([85,96,91,102,3,-4])
		if body==5 and idx==1 and f>=6:ret.append([85,92,98,106,3,-4])
		if body==1 and idx==2 and f<2:ret.append([86,54,98,49,1.5,-5])
		if body==1 and idx==2 and f<2:ret.append([89,54,96,48,1,-5])
		if body==5 and idx==2 and f==2:ret.append([55,57,32,43,4,-5])
	return ret.filter(func(v):return not v.is_empty())

func bind_layer(material:ShaderMaterial,cel:AtlasTexture) -> void:
	material.set_shader_parameter("masked",lookup!=null)
	material.set_shader_parameter("pose_uv",lookup)
	material.set_shader_parameter("cell_min",cel.region.position)
	material.set_shader_parameter("cell_max",cel.region.end)

func update(actor:AnimatedSprite2D,cel:AtlasTexture,body:int,pose:String,f:int,main:bool,other:bool) -> void:
	lookup=null
	current={}
	if (main or other) and cel and body>=0 and body<6:
		var key:=Vector4i(body,["idle","walk","attack","hurt","death","attack_combo_a","attack_combo_b","attack_combo_finisher"].find(pose),f,int(main)+2*int(other))
		if not cache.has(key):
			var cuts:=zones(body,pose,f,main,other)
			if main:
				for point in FRINGE.get(pose,{}).get(body,{}).get(f,[]):
					cuts.append([point[0]+.5,point[1]+.5,point[0]+.5,point[1]+.5,.01,-.01])
			cache[key]=LOOKUP.compile_pose(int(cel.region.size.x),cuts) if not cuts.is_empty() else {}
		current=cache[key]
		lookup=current.get("texture")
	if lookup==null:
		if mat!=null and actor.material==mat:actor.material=null
		return
	if mat==null:
		mat=ShaderMaterial.new()
		mat.shader=SHADER
	actor.material=mat
	mat.set_shader_parameter("body_sheet",cel.atlas)
	bind_layer(mat,cel)

