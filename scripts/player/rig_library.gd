extends RefCounted
## Appearance data has no gameplay effects. A job supplies poses, a body supplies
## proportions and an IMG sheet. Any cosmetic can refer to named sockets.
const IMG:=preload("res://assets/art/r107/white_model.png")
const CATALOG:=preload("res://scripts/services/armory_catalog.gd")
const ART:=preload("res://scripts/services/armory_art.gd")
const LOOK:=preload("res://scripts/player/costume_pieces.gd")
const SWING:=preload("res://scripts/player/weapon_motion.gd")
const PARTS:=["head","torso","hips","arm","forearm","fist","palm","thigh","shin","foot"]
const CELLS:=[
	[Rect2(68,32,177,237),Rect2(333,21,204,255),Rect2(600,83,225,159),Rect2(927,21,108,252),Rect2(1197,31,104,238),
	 Rect2(62,337,169,193),Rect2(341,291,201,254),Rect2(630,285,131,264),Rect2(918,286,106,262),Rect2(1139,347,234,177)],
	[Rect2(69,589,170,234),Rect2(354,574,168,254),Rect2(612,643,199,148),Rect2(934,579,95,244),Rect2(1211,589,88,233),
	 Rect2(72,895,150,185),Rect2(351,850,182,249),Rect2(645,843,104,257),Rect2(929,846,87,254),Rect2(1147,908,214,170)]
]
const BODIES:={
	"broad":{"name":"寬肩","row":0,"chest":28.0,"hip":21.0,"limb":1.0,"reach":1.0,"head":1.0},
	"lean":{"name":"纖細","row":1,"chest":22.5,"hip":19.0,"limb":0.84,"reach":0.97,"head":0.96}
}
# Attack keys: forward lunge, hip drop, torso roll in degrees, main hand XY,
# off hand XY, weapon angle clockwise from UP, casting hand open (0/1).
const JOBS:={
	"captain":{"name":"先鋒隊長","rest":117.0,"impact":2,"fps":12.0,"ranged":false,"attack":[
		[-5,4,-14,-27,-38,14,-17,-52,0],[-8,6,-19,-14,-53,12,-14,-76,0],
		[9,7,19,32,-22,8,-4,98,0],[11,8,23,28,-6,6,1,135,0],
		[5,5,10,11,1,16,-8,151,0],[0,0,1,-11,0,18,-10,117,0]]},
	"necromancer":{"name":"死靈法師","rest":-26.0,"impact":2,"fps":10.0,"ranged":true,"attack":[
		[-2,2,-6,-20,-20,12,-16,-32,1],[-4,0,-12,-18,-47,13,-22,-48,1],
		[5,4,12,31,-32,5,-15,83,1],[5,4,10,29,-28,3,-17,99,1],
		[2,2,5,12,-18,13,-13,51,1],[0,0,0,-12,-7,19,-13,-26,0]]},
	"storm":{"name":"雷鳴術士","rest":-23.0,"impact":2,"fps":13.0,"ranged":true,"attack":[
		[-4,5,-13,-28,-29,12,-5,-45,1],[-4,2,-8,-12,-52,16,-16,-46,1],
		[6,5,14,18,-41,37,-27,48,1],[5,6,10,16,-33,37,-20,73,1],
		[0,3,6,-2,-19,25,-14,11,1],[0,0,0,-12,-7,19,-13,-23,0]]}
}
const ATTACHMENTS:={
	"mainhand":["grip"],"offhand":["support"],"helm":["crown"],"guard":["chest"],
	"gloves":["wrist_near","wrist_far"],"belt":["waist"],"boots":["ankle_near","ankle_far"],
	"amulet":["neck"],"ring1":["finger_near"],"ring2":["finger_far"],"core":["heart"],"cloak":["back"]
}
const EXTRA:=["tip","scabbard","ear_near","ear_far","shoulder_near","shoulder_far","back_high","aura","trail"]
var profiles:=BODIES.duplicate(true)
var jobs:=JOBS.duplicate(true)
var additions:Dictionary={}
var surfaces:Dictionary={}

static func region(sheet:Texture2D,area:Rect2) -> AtlasTexture:
	if not sheet or area.size.x<=0 or area.size.y<=0 or not Rect2(Vector2.ZERO,sheet.get_size()).encloses(area):return null
	var out:=AtlasTexture.new()
	out.atlas=sheet
	out.region=area
	out.filter_clip=true
	return out

func get_part(body:String,part:String) -> AtlasTexture:
	var k:=body+"/"+part
	if not surfaces.has(k):
		var profile:Dictionary=profiles[body]
		var sheet:Texture2D=profile.get("image",IMG)
		var rectangles:Array=profile.get("rects",CELLS[int(profile.row)])
		surfaces[k]=region(sheet,rectangles[PARTS.find(part)])
	return surfaces[k]

func add_body(id:String,base:String,overrides:Dictionary,sheet:Texture2D=null,rectangles:Array=[]) -> bool:
	if id.is_empty() or profiles.has(id) or not profiles.has(base):return false
	var profile:Dictionary=profiles[base].duplicate(true)
	for key in overrides:
		if key not in ["name","chest","hip","limb","reach","head"]:return false
		if key=="name" and not overrides[key] is String:return false
		if key!="name" and (typeof(overrides[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(overrides[key]))):return false
		profile[key]=overrides[key]
	if profile.chest<17 or profile.chest>35 or profile.hip<14 or profile.hip>27:return false
	if profile.reach<.80 or profile.reach>1.15 or profile.head<.8 or profile.head>1.25 or profile.limb<.65 or profile.limb>1.35:return false
	if sheet or not rectangles.is_empty():
		if not sheet or rectangles.size()!=PARTS.size():return false
		for i in rectangles.size():
			var area:Variant=rectangles[i]
			if not area is Rect2 or region(sheet,area)==null:return false
			for j in i:
				if area.intersects(rectangles[j]):return false
		profile.image=sheet
		profile.rects=rectangles.duplicate()
	profiles[id]=profile
	return true

func add_job(id:String,profile:Dictionary) -> bool:
	if id.is_empty() or jobs.has(id) or not profile.has_all(["name","rest","impact","fps","ranged","attack"]):return false
	if not profile.name is String or not profile.ranged is bool or not profile.attack is Array or profile.attack.size()<4:return false
	if not profile.impact is int or profile.impact<1 or profile.impact>=profile.attack.size()-1:return false
	for value in [profile.rest,profile.fps]:
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)):return false
	if profile.fps<4 or profile.fps>30:return false
	for key in profile.attack:
		if not key is Array or key.size()!=9:return false
		for v in key:
			if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(v)):return false
		if key[8] not in [0,1]:return false
	jobs[id]=profile.duplicate(true)
	return true

# Register an IMG crop, pivot and local dimensions without allocating a game
# item or changing the save. The same hook supports earrings and back ornaments.
func add_piece(id:String,channel:String,sheet:Texture2D,rect:Rect2,pivot:Vector2,dimensions:Vector2,offset:=Vector2.ZERO,rotation:=0.0) -> bool:
	if id.is_empty() or additions.has(id) or not CATALOG.item(id).is_empty():return false
	if not ATTACHMENTS.has(channel) and not EXTRA.has(channel):return false
	if not pivot.is_finite() or pivot.x<0 or pivot.x>1 or pivot.y<0 or pivot.y>1:return false
	if not dimensions.is_finite() or dimensions.x<=0 or dimensions.y<=0 or not offset.is_finite() or not is_finite(rotation):return false
	var texture:=region(sheet,rect)
	if not texture:return false
	additions[id]={"slot":channel,"texture":texture,"pivot":pivot,"size":dimensions,"offset":offset,"rotation":rotation}
	return true

func accepts(slot:String,id:String) -> bool:
	if id.is_empty():return false
	if additions.has(id):return additions[id].slot==slot
	var item:=CATALOG.item(id)
	if item.is_empty():return false
	return item.slot==slot or (item.slot in ["ring1","ring2"] and slot in ["ring1","ring2"])

func art(id:String) -> Texture2D:
	if additions.has(id):return additions[id].texture
	if LOOK.HELMS.has(id):return LOOK.helm(id)
	return ART.dagger(false) if id=="uniq_01" else ART.icon(id)

func glove_cuff(id:String) -> Texture2D:
	var original:=art(id) as AtlasTexture
	var area:=original.region
	area.size.y=floorf(area.size.y*.56)
	return region(original.atlas,area)

func preset(slot:String,id:String,body:Dictionary) -> Dictionary:
	if additions.has(id):return additions[id]
	var sz:=Vector2.ONE
	var pivot:=Vector2(.5,.5)
	var offset:=Vector2.ZERO
	match slot:
		"mainhand":
			var h:float=SWING.ITEMS[id][1] if id in SWING.ITEMS else 50.0
			var bitmap:=art(id)
			sz=Vector2(h*bitmap.get_width()/bitmap.get_height(),h)
			pivot=ART.grip_point(id)
			return {"size":sz,"pivot":pivot,"offset":offset,"rotation":ART.blade_rotation(id)}
		"offhand":
			sz=Vector2(25,31)
			if id in SWING.BOOKS:
				sz=Vector2(17,15)
				pivot=Vector2(.50,.85)
			elif id in SWING.ORBS:
				sz=Vector2(15,16)
				pivot=Vector2(.5,.94)
			elif id in ["base05","base40"]:sz=Vector2(26,27)
		"helm":
			if not LOOK.HELMS.has(id):return {}
			var fitting:Array=LOOK.HELMS[id]
			sz=fitting[2]*float(body.head)
			pivot=fitting[1]
		"guard":sz=Vector2(float(body.chest)*1.38,33.5);offset=Vector2(0,1.6)
		"gloves":sz=Vector2(11.2,10.2)*float(body.limb);pivot=Vector2(.48,.94)
		"belt":sz=Vector2(float(body.hip)*1.16,8)
		"boots":sz=Vector2(18,24)*Vector2(maxf(.92,float(body.limb)),1);pivot=Vector2(.32,.74)
		"amulet":sz=Vector2(9,10);pivot=Vector2(.5,.10)
		"ring1","ring2":sz=Vector2(3.5,3)
		"core":sz=Vector2(7,7)
		"cloak":sz=Vector2(46,76);pivot=Vector2(.45,.07)
	return {"size":sz,"pivot":pivot,"offset":offset,"rotation":0.0}
