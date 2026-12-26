extends RefCounted

# Local pixel coordinates relative to the centre of each pose cel. Order matches
# the three captain paths followed by the three oath forms. Each sample gives
# the two ankles and the midpoint between the shoulder plates. Walking cels
# reuse the same stride on the second half of the built-in loops.
const STILL := [
	[-14,44, 13,40, 4,-21], [-16,45, 9,42, 0,-24], [-7,41, -1,47, -2,-10],
	[-12,45, 19,41, 7,-21], [-12,40, 0,36, -1,-9], [-20,46, -1,38, -10,-1],
]
const STRIDE := [
	[[-22,41, 19,45, 4,-20],[-16,43, 26,44, 9,-17],[-21,40, 15,45, 4,-20],[-3,45, 20,31, 15,-20]],
	[[-18,42, 18,44, 2,-24],[-4,41, 23,42, 10,-26],[-17,45, 20,41, 2,-24],[-2,45, 14,17, 7,-26]],
	[[-11,38, 11,46, 0,-10],[-11,38, 11,46, 0,-10],[-6,40, 17,47, 3,-9],[-12,42, 6,44, 0,-9]],
	[[-12,41, 23,45, 7,-20],[-13,40, 22,44, 10,-19],[-19,40, 13,45, 5,-21],[-6,46, 14,31, 10,-21]],
	[[-13,42, 5,49, -2,-1],[-10,36, 13,42, 2,-4],[-10,36, 5,39, -3,-10],[-15,31, -2,34, -9,-13]],
	[[-14,28, 10,42, -4,-2],[-11,40, 6,46, -5,0],[-8,35, 6,46, -2,1],[-11,36, 7,46, -4,0]],
]
const STRIDE_MAP := [
	[0,1,2,3,0,1,2,3],[0,1,2,3,0,1,2,3],[0,0,2,2,0,0,3,3],
	[0,1,2,3,0,1,2,3],[0,0,1,1,3,3,2,2],[0,0,2,2,1,1,3,3],
]
const STRIKE := [
	[[-25,44, 35,45, 8,-7],[-25,44, 35,45, 8,-7],[-37,46, 12,31, 6,-10],[-37,46, 12,31, 6,-10],[-26,39, 35,45, 11,-12]],
	[[-34,45, 24,44, -5,-22],[-34,45, 24,44, -5,-22],[-36,45, 19,43, -17,-19],[-36,45, 19,43, -17,-19],[-18,45, 34,45, 1,-19]],
	[[-24,46, 3,42, -12,1],[-15,47, 21,40, -1,0],[-32,37, 33,36, -4,-17],[-22,39, 13,38, -2,-15],[-15,33, 2,37, 0,-20]],
	[[-24,44, 26,42, 7,-8],[-24,44, 26,42, 7,-8],[-37,46, 30,42, 3,-10],[-37,46, 30,42, 3,-10],[-10,43, 30,44, 9,-15]],
	[[-28,36, 19,41, -9,-3],[-18,41, 30,36, 10,-2],[-46,29, 10,27, -13,-4],[-37,39, 15,36, -13,0],[-21,27, -6,18, -16,-17]],
	[[-24,32, 24,42, 2,5],[-12,44, 2,37, -6,9],[-37,42, 18,26, -1,4],[-25,46, 21,26, -9,6],[-29,39, 12,31, -10,-1]],
]
const HIT := [
	[[-18,44, 11,39, -1,-11]], [[-13,45, 30,41, 10,-18]],
	[[-4,42, 17,39, -1,-4],[3,41, 10,45, 8,-5]],
	[[-19,45, 20,41, 8,-9]], [[-19,42, 10,39, -14,-7],[-10,32, 14,38, -4,-13]],
	[[-8,37, 21,38, -10,0],[-15,39, 2,32, -3,1]],
]
# R38 recovery cels do not return to the R35 standing pose. Their feet are
# higher in the atlas and their spine follows the end of the attack.
const RECOVERY := {
	2:[-5,22, 5,28, 2,-30],
	4:[-12,19, 7,26, -1,-21],
	5:[-24,39, 14,35, -7,-7],
}
const HURT_HEAD := [
	[Vector2(5,-27)], [Vector2(16,-36)],
	[Vector2(-10,-30),Vector2(5,-18)], [Vector2(12,-30)],
	[Vector2(-7,-16),Vector2(-7,-23)], [Vector2(-21,-16),Vector2(1,-20)],
]
const WALK_HEAD := {
	4:[Vector2(0,-19),Vector2(4,-23),Vector2(-5,-34),Vector2(0,-30)],
	5:[Vector2(-1,-26),Vector2(-3,-21),Vector2(-5,-20),Vector2(-5,-22)],
}
const COMBO := {
	"attack_combo_a":[[-24,45, 31,41, 3,-14],[-32,45, 26,41, 3,-14],[-42,45, 30,41, 0,-16],[-33,46, 21,42, 2,-14],[-22,44, 29,40, -8,-17]],
	"attack_combo_b":[[-23,44, 29,38, 12,-15],[-24,45, 26,40, 3,-12],[-32,45, 32,39, 0,-12],[-36,43, 5,42, -4,-22],[-28,45, 23,41, -4,-18]],
	"attack_combo_finisher":[[-36,44, 25,39, -8,-8],[-30,39, 21,45, -13,-10],[-35,42, 24,43, -15,-12],[-26,44, 33,40, 1,-12],[-28,44, 25,40, -1,-16]],
}

static func at(index: int, animation: String, frame: int) -> Array:
	if animation == "walk":
		return STRIDE[index][STRIDE_MAP[index][frame % 8]]
	if animation == "hurt":
		return HIT[index][mini(frame,HIT[index].size()-1)]
	if animation == "attack" and frame < 5:
		return STRIKE[index][frame]
	if COMBO.has(animation) and frame < 5:
		return COMBO[animation][frame]
	if animation == "attack" and RECOVERY.has(index):
		return RECOVERY[index]
	return STILL[index]

# Per-cel leg bend in degrees, measured from ankle toward knee. A planted
# toe follows the floor independently from the shin during a lunge.
const LEG_IDLE := [[15,-6],[10,-4],[0,-5],[19,-14],[17,-5],[12,-12]]
const LEG_WALK := [
	[[21,-15],[23,-19],[20,-11],[13,31]],
	[[15,-14],[14,-9],[17,-13],[3,26]],
	[[4,-14],[4,-14],[4,-18],[10,-14]],
	[[17,-8],[21,-17],[19,-13],[6,33]],
	[[16,-8],[16,-15],[9,-18],[4,-12]],
	[[-16,-11],[-9,-15],[18,-17],[12,-15]],
]
const LEG_STRIKE := [
	[[32,-27],[32,-27],[46,-20],[46,-20],[38,-32]],
	[[15,-21],[15,-21],[13,-21],[13,-21],[10,-23]],
	[[11,-14],[15,-18],[29,-32],[24,-20],[20,-6]],
	[[34,-22],[34,-22],[44,-25],[44,-25],[20,-28]],
	[[21,-16],[28,-25],[52,-31],[47,-32],[15,-11]],
	[[29,-25],[31,-23],[37,-32],[43,-40],[26,-22]],
]

static func leg_angles(index:int, animation:String, frame:int) -> Array:
	if animation == "walk":
		return LEG_WALK[index][STRIDE_MAP[index][frame%8]]
	if animation == "attack" and frame < 5:
		return LEG_STRIKE[index][frame]
	if animation == "attack" and RECOVERY.has(index):
		return {2:[6,-8],4:[12,-22],5:[22,-27]}[index]
	if COMBO.has(animation) and frame<5:
		var cell:Array = COMBO[animation][frame]
		return [clampf(-cell[0]*1.1,12,44),clampf(-cell[2]*0.78,-35,0)]
	return LEG_IDLE[index]
