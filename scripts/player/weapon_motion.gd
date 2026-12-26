extends RefCounted
## Anatomical targets in hip space. Each style has its own ready, gather,
## windup, contact, follow-through and recovery. The clock stays with the job.
## x, drop, spine tilt, gripping hand xy, supporting hand xy, edge angle
## clockwise from up, free fingers, secondary edge / shield / tome angle.
const ITEMS:={
	"base01":["cut",52.0],"base37":["cut",49.0],"leg_01":["hook",54.0],"set_01_1":["hook",55.0],
	"gold_01":["sun",60.0],"red_01":["thrust",57.0],"uniq_01":["twin",37.0],
	"base02":["summon",43.0],"leg_02":["ritual",45.0],"base38":["ritual",52.0],
	"set_03_1":["summon",50.0],"gold_02":["summon",54.0],"leg_03":["spark",51.0],
	"base03":["spark",47.0],"base39":["spark",52.0],
	"_legacy1":["cut",54.0],"_legacy2":["spark",53.0],"_legacy3":["sun",55.0],"_legacy4":["hook",47.0]}
const BOOKS:=["base06","base41","leg_05","gold_04","set_03_2"]
const ORBS:=["base04","base42","leg_06"]
const CASTER:=["summon","ritual","spark"]
const POSES:={
	"cut":[[0,0,2,-9,1,24,-16,126,0,8],[-3,3,-8,-21,-5,22,-20,152,0,13],[-5,4,-12,-30,-8,24,-18,186,0,16],
		[6,5,15,29,-24,15,-12,85,0,-9],[8,5,19,27,-32,12,-10,57,0,-15],[3,3,7,10,-9,22,-15,91,0,1]],
	"hook":[[0,1,4,-16,-3,24,-16,151,0,10],[-2,4,-4,-23,-7,24,-19,169,0,15],[-4,6,-7,-28,-10,25,-17,197,0,17],
		[7,5,19,26,-29,14,-10,70,0,-7],[8,3,16,25,-40,13,-12,27,0,-12],[1,2,6,16,-17,22,-17,94,0,6]],
	"sun":[[0,1,3,-9,-2,25,-16,128,0,8],[-4,3,-7,-22,-6,25,-20,158,0,12],[-6,6,-14,-31,-8,23,-19,200,0,17],
		[7,6,18,30,-25,14,-11,89,0,-10],[9,7,23,28,-8,13,-8,123,0,-19],[4,5,12,8,-1,20,-13,148,0,1]],
	"thrust":[[0,1,3,-5,-10,22,-13,107,0,12],[-3,3,-4,-14,-13,25,-18,104,0,4],[-6,5,-10,-19,-17,26,-14,93,0,12],
		[8,6,21,32,-23,10,-7,90,0,-13],[9,6,21,32,-23,12,-8,93,0,-14],[1,3,7,4,-12,21,-10,105,0,1]],
	"twin":[[0,2,6,-18,-5,23,-15,213,0,50],[-3,5,0,-24,-9,29,-20,221,0,71],[-4,6,-10,-30,-11,30,-33,239,0,38],
		[7,6,21,31,-23,17,-8,89,0,132],[5,7,13,14,-3,37,-27,148,0,79],[1,4,8,-8,-3,31,-19,197,0,54]],
	"summon":[[0,0,-2,-21,-11,23,-10,-19,1,-9],[-1,3,-6,-25,-18,21,-11,-30,1,-13],[-3,5,-9,-31,-27,20,-12,-42,1,-18],
		[3,1,7,-22,-39,35,-18,-6,1,4],[4,2,10,-19,-36,35,-17,-3,1,7],[2,1,5,-20,-21,27,-12,-14,1,0]],
	"ritual":[[0,0,0,20,-8,17,-20,36,1,-10],[-2,3,-7,16,-15,18,-22,32,1,-15],[-4,1,-8,16,-33,18,-9,14,1,-22],
		[4,7,14,27,-8,18,-19,33,1,-2],[5,7,15,26,-6,18,-18,31,1,0],[2,2,6,20,-9,19,-16,37,1,-7]],
	"spark":[[0,0,2,16,-16,37,-10,22,1,-6],[-2,2,-6,11,-18,32,-9,30,1,-11],[-4,0,-9,12,-38,19,-7,11,1,-20],
		[6,5,16,29,-31,21,-3,73,1,10],[7,6,17,29,-20,27,-3,94,1,2],[2,2,7,18,-14,32,-10,49,1,0]]}

static func style_for(id:String) -> String:
	return ITEMS[id][0] if id in ITEMS else ""

static func support_for(id:String,style:String) -> String:
	if id in BOOKS:return "book"
	if id in ORBS:return "orb"
	if not id.is_empty():return "shield"
	return "blade" if style=="twin" else "free"

static func ready(style:String,job:String,off:String,swing:float,walking:bool,bob:float) -> Array:
	var a:Array=POSES[style][0].duplicate()
	var cast:=style in CASTER
	# Rear arm swings counter to the ipsilateral leg. Never bring the staff
	# head in front of the eyes during the crossing step.
	if walking:
		a[1]+=absf(swing)*2.0
		a[2]+=4.5+swing*1.5
		a[3]+=2.0-swing*(4 if cast else 9)
		a[4]-=absf(swing)*(2 if cast else 4)
		a[5]+=swing*5
		a[6]-=swing*2
		a[7]+=swing*(5 if cast else 9)
		a[9]+=swing*6
		# Keep two silhouettes when both hands carry a focus.
		if style=="spark" and off=="orb":
			a[3]=17-swing*2
			a[5]=37+swing*2
			a[7]=22+swing*2
		if style=="ritual" and off=="book":
			a[5]=18+swing*1.5
			a[6]=-20+swing*2
	else:
		a[1]+=bob*.68
		a[2]+=bob*1.2
		a[4]-=1.1*bob
		a[6]-=bob*1.4
		a[7]+=bob*2.4
		a[9]-=bob*3
	if job=="storm":a[2]+=2
	if job=="necromancer":a[2]-=1.5
	if off=="shield" and cast:
		a[5]=27+swing*3
		a[6]=-12
		a[9]=9
	return a

static func attack(style:String,job:String,off:String,n:int,variant:int) -> Array:
	if n==5:return ready(style,job,off,0,false,0)
	var a:Array=POSES[style][n+1].duplicate()
	var cast:=style in CASTER
	# B reverses the arc. Finishers use a deeper planted stance. A tap
	# shortens the draw and a held strike drives through the recovery.
	var strength:float=[1.0,.95,1.28,.66,1.15][variant]
	if n<2:
		a[0]*=strength
		a[1]*=strength
		if variant==3:
			for k in [2,3,4,5,6,7,9]:a[k]=lerpf(POSES[style][0][k],a[k],.68)
	if n==2 or n==3:
		a[0]*=strength
		a[1]*=strength
		a[2]*=minf(strength,1.15)
		if variant==1:
			if cast:
				a[4]+=9
				a[6]-=4
				a[7]+=(-15 if style=="summon" else 18)
			else:
				a[4]=-31 if n==2 else -11
				a[7]=72 if n==2 else 132
				if style=="twin":a[9]=57 if n==2 else 104
		if variant==2:
			a[4]+=5 if n==3 else -3
			a[7]+=(-11 if style=="summon" else 12 if n==3 else -6)
		if variant==3:a[7]+=7
		if variant==4:
			a[3]+=3
			a[6]+=2
			a[7]-=8
		if job=="necromancer":a[2]-=4
		if job=="storm":a[4]-=2
	if off=="shield" and (cast or style=="twin"):
		a[5]=24 if n<2 or n==4 else 16
		a[6]=-16 if n<2 else -9
		a[9]=12 if n<2 else -8
	elif off in ["book","orb"] and not cast:
		a[5]=24 if n<2 or n==4 else 11
		a[6]=-13 if n<2 else -5
		a[9]=-9
	return a
