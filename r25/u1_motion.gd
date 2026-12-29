extends RefCounted
const KEYS := {
	"vanguard_lampblade": [Vector4(-4,-16,19,3),Vector4(7,14,-2,5),Vector4(5,22,-7,0)],
	"vanguard_sundering": [Vector4(-12,-7,24,2),Vector4(12,6,-8,12),Vector4(9,12,2,8)],
	"vanguard_twins": [Vector4(1,20,4,16),Vector4(2,-19,18,0),Vector4(5,10,2,19)],
	"vanguard_unchained": [Vector4(-6,22,5,18),Vector4(6,-12,17,3),Vector4(11,-7,3,22)],
	"vanguard_draw": [Vector4(13,-20,-5,13),Vector4(-1,19,14,-7),Vector4(-4,27,18,5)],
	"vanguard_greatcut": [Vector4(-8,-24,16,6),Vector4(10,18,-6,14),Vector4(7,29,-2,8)],
	"vanguard_bulwark": [Vector4(-5,15,4,2),Vector4(8,-15,6,23),Vector4(3,-6,11,10)],
	"vanguard_boss": [Vector4(-8,7,14,9),Vector4(13,-21,1,7),Vector4(4,-2,16,17)],
	"vanguard_spike": [Vector4(10,12,3,7),Vector4(-6,-17,22,21),Vector4(5,-5,8,9)],
	"vanguard_recoil": [Vector4(7,-12,-5,17),Vector4(-11,21,17,3),Vector4(5,14,11,12)],
	"vanguard_shelter": [Vector4(6,14,2,15),Vector4(-10,-8,17,25),Vector4(-7,5,18,11)],
	"vanguard_gate": [Vector4(-9,-5,24,4),Vector4(9,-8,3,21),Vector4(13,9,18,3)],
	"vanguard_ambush": [Vector4(10,-20,16,-4),Vector4(14,9,9,7),Vector4(2,17,2,15)],
	"vanguard_hook": [Vector4(-4,16,5,0),Vector4(12,-18,0,18),Vector4(-11,10,18,-4)],
	"vanguard_ram": [Vector4(14,12,4,-4),Vector4(8,-10,5,18),Vector4(5,-14,12,9)],
	"vanguard_fault": [Vector4(-14,-9,19,21),Vector4(17,0,-9,-5),Vector4(11,5,-6,5)],
	"vanguard_backstep": [Vector4(4,-10,12,9),Vector4(-7,10,14,1),Vector4(9,-6,5,14)],
	"vanguard_breach": [Vector4(12,-13,17,9),Vector4(6,22,-5,17),Vector4(15,0,10,3)],
	"vanguard_torch": [Vector4(6,10,5,-5),Vector4(-8,-14,4,30),Vector4(-1,-19,8,9)],
	"vanguard_horn": [Vector4(5,-7,8,17),Vector4(-12,13,20,12),Vector4(-2,9,25,18)],
	"vanguard_banner": [Vector4(3,-16,21,4),Vector4(-9,9,25,8),Vector4(11,-8,9,14)],
	"vanguard_brand": [Vector4(-7,-15,12,17),Vector4(12,6,4,-2),Vector4(5,13,8,11)],
	"vanguard_drum": [Vector4(-9,10,21,8),Vector4(11,-6,-2,18),Vector4(7,9,15,-3)],
	"vanguard_sunrise": [Vector4(12,-17,-8,-3),Vector4(-13,5,27,18),Vector4(2,24,6,14)],
	"necromancer_soldier": [Vector4(12,-6,-6,-7),Vector4(-9,3,18,16),Vector4(-1,13,20,1)],
	"necromancer_sentry": [Vector4(0,9,16,-8),Vector4(6,-16,3,22),Vector4(2,-12,12,18)],
	"necromancer_hound": [Vector4(10,-16,11,3),Vector4(13,13,2,14),Vector4(3,21,8,1)],
	"necromancer_ravens": [Vector4(5,12,6,7),Vector4(-7,-17,27,21),Vector4(-2,-10,3,18)],
	"necromancer_general": [Vector4(-5,14,11,3),Vector4(9,-8,5,19),Vector4(-9,13,28,4)],
	"necromancer_sovereign": [Vector4(9,-11,3,14),Vector4(-11,8,23,22),Vector4(-3,-18,7,18)],
	"necromancer_spear": [Vector4(-6,-19,10,15),Vector4(11,13,2,-4),Vector4(7,19,-4,3)],
	"necromancer_rib": [Vector4(7,5,-6,7),Vector4(4,22,26,1),Vector4(-3,11,6,17)],
	"necromancer_lash": [Vector4(-3,24,19,-2),Vector4(6,-23,8,14),Vector4(6,9,14,-2)],
	"necromancer_skull": [Vector4(-4,-8,22,19),Vector4(13,13,-7,-4),Vector4(4,19,2,12)],
	"necromancer_fangs": [Vector4(7,0,3,1),Vector4(4,12,18,20),Vector4(-2,20,12,25)],
	"necromancer_spire": [Vector4(13,5,-5,3),Vector4(-14,-3,29,9),Vector4(-3,9,15,17)],
	"necromancer_corrosion": [Vector4(-6,9,6,24),Vector4(9,-19,8,2),Vector4(3,-23,3,-4)],
	"necromancer_toxin": [Vector4(-8,18,21,-7),Vector4(12,-4,6,8),Vector4(4,-14,-6,11)],
	"necromancer_moth": [Vector4(1,19,16,6),Vector4(-4,0,19,18),Vector4(3,-13,-2,17)],
	"necromancer_briar": [Vector4(-6,-17,17,9),Vector4(8,5,-4,12),Vector4(0,17,18,21)],
	"necromancer_swamp": [Vector4(0,17,3,19),Vector4(12,1,0,0),Vector4(8,-15,16,9)],
	"necromancer_knell": [Vector4(-6,8,24,3),Vector4(7,-12,-3,19),Vector4(-9,17,12,16)],
	"necromancer_drain": [Vector4(11,-11,6,16),Vector4(-8,13,18,3),Vector4(-12,3,8,-3)],
	"necromancer_candle": [Vector4(3,18,12,-2),Vector4(-6,9,7,28),Vector4(-4,-9,15,14)],
	"necromancer_mirror": [Vector4(8,-3,2,17),Vector4(-2,19,15,2),Vector4(6,-2,7,20)],
	"necromancer_scythe": [Vector4(5,25,14,1),Vector4(2,-23,21,-4),Vector4(11,-8,-4,18)],
	"necromancer_cage": [Vector4(-7,6,23,-4),Vector4(11,-5,1,24),Vector4(1,-12,13,3)],
	"necromancer_hourglass": [Vector4(-8,-14,21,-4),Vector4(6,11,8,23),Vector4(-5,18,17,8)],
	"storm_chain": [Vector4(-3,-17,19,-6),Vector4(8,18,6,14),Vector4(4,-9,14,2)],
	"storm_conductor": [Vector4(3,-7,12,4),Vector4(-11,1,28,3),Vector4(4,7,5,19)],
	"storm_arc": [Vector4(8,22,4,17),Vector4(7,-16,21,3),Vector4(3,-23,4,11)],
	"storm_web": [Vector4(3,9,6,12),Vector4(-4,-3,24,24),Vector4(7,-11,1,5)],
	"storm_bipolar": [Vector4(5,22,5,18),Vector4(-7,-21,13,1),Vector4(-2,12,18,24)],
	"storm_current": [Vector4(-6,-11,19,11),Vector4(12,9,3,-5),Vector4(7,18,15,9)],
	"storm_bolt": [Vector4(-12,2,9,16),Vector4(12,11,-6,2),Vector4(6,17,1,-4)],
	"storm_anvil": [Vector4(-10,8,4,22),Vector4(15,-14,2,-7),Vector4(4,-4,12,6)],
	"storm_hammer": [Vector4(-12,-16,22,8),Vector4(13,12,-7,20),Vector4(8,17,9,1)],
	"storm_pillar": [Vector4(9,13,4,7),Vector4(-13,-4,24,14),Vector4(6,-14,5,18)],
	"storm_eye": [Vector4(3,18,16,8),Vector4(-9,3,5,22),Vector4(1,-15,17,7)],
	"storm_judgement": [Vector4(-8,-6,20,23),Vector4(15,1,0,-3),Vector4(-1,-13,14,9)],
	"storm_orb": [Vector4(6,-9,5,-4),Vector4(-6,6,16,21),Vector4(1,15,21,10)],
	"storm_orbit": [Vector4(-4,16,19,1),Vector4(0,-21,2,24),Vector4(3,-9,13,10)],
	"storm_cage": [Vector4(-6,7,24,14),Vector4(7,-12,2,4),Vector4(4,17,16,1)],
	"storm_prism": [Vector4(5,14,9,14),Vector4(-10,-17,19,3),Vector4(4,-10,6,21)],
	"storm_aurora": [Vector4(9,-17,4,7),Vector4(-4,18,19,14),Vector4(-6,3,11,22)],
	"storm_starsea": [Vector4(-2,-13,6,22),Vector4(-11,11,23,16),Vector4(8,0,2,4)],
	"storm_blink": [Vector4(12,8,0,-6),Vector4(-4,-13,23,10),Vector4(8,-4,3,20)],
	"storm_wings": [Vector4(7,-4,-5,3),Vector4(-9,13,24,28),Vector4(7,6,8,6)],
	"storm_gate": [Vector4(9,9,11,-3),Vector4(-2,-9,19,22),Vector4(6,-18,-3,10)],
	"storm_shadow": [Vector4(14,-8,3,5),Vector4(5,21,7,16),Vector4(-7,-4,16,1)],
	"storm_fracture": [Vector4(-11,16,21,4),Vector4(12,-15,1,15),Vector4(-4,5,14,7)],
	"storm_swift": [Vector4(4,-21,10,0),Vector4(9,13,18,5),Vector4(4,-8,5,17)]
}

var _rig: Skeleton3D
var _original := {}
var _bones := {}

func reset() -> void:
	if _original.is_empty():return
	if is_instance_valid(_rig):
		for i in _original:_rig.set_bone_pose_rotation(i,_original[i])
	_original.clear()

func _bend(bone:String,xyz:Vector3) -> void:
	var i:int=_bones[bone]
	if i<0:return
	var prev:=_rig.get_bone_pose_rotation(i)
	_original[i]=prev
	var parent:=_rig.get_bone_parent(i)
	var space:=_rig.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	var turn:=Quaternion.from_euler(xyz*(PI/180.0))
	_rig.set_bone_pose_rotation(i,(space.inverse()*turn*space*prev).normalized())

func pose(look:Node2D,move:Dictionary,t:float) -> void:
	var track:Array=KEYS.get(move.get("signature",""),[])
	if track.is_empty():return
	var rig:Skeleton3D=look.skel if "skel" in look else look.avatar.skel
	if not is_instance_valid(rig):return
	if not is_instance_valid(_rig) or _rig!=rig:
		_rig=rig
		_bones.clear()
		for part in ["spine_02","spine_03","head","upperarm_r","upperarm_l","lowerarm_r"]:
			_bones[part]=rig.find_bone(part)
	var hit:float=move.land
	var release:float=move.free
	var style: String = move.get("mode","")
	var wind := hit * (.62 if style=="burst" else .32 if style=="dash" else .47)
	var follow := lerpf(hit,release,.45 if style=="burst" else .29)
	var key := _sample(track, t, wind, hit, follow, release)
	var wrist := _sample(track, t, wind*1.13, hit, lerpf(follow,release,.21), release)
	var twist := (key.y-wrist.y)*.20
	_bend("spine_02",Vector3(.62*key.x,.44*key.y,0))
	_bend("spine_03",Vector3(.38*key.x,.56*key.y,.14*(key.w-key.z)))
	_bend("head",Vector3(-.52*key.x,-.62*key.y,0))
	_bend("upperarm_r",Vector3(-.45*wrist.z,.33*key.y+twist,-.72*wrist.z))
	_bend("upperarm_l",Vector3(-.42*key.w,-.21*key.y,.79*key.w))
	_bend("lowerarm_r",Vector3(-.31*wrist.z,.15*wrist.y,-twist))

func _sample(track: Array, t: float, wind: float, hit: float, follow: float, end: float) -> Vector4:
	if t < wind:
		return Vector4.ZERO.lerp(track[0],smoothstep(0.0,wind,t))
	if t < hit:
		var p := (t-wind)/(hit-wind)
		return track[0].lerp(track[1],p*p*(1.75-.75*p))
	if t < follow:
		var p := (t-hit)/(follow-hit)
		return track[1].lerp(track[2],p*(2.-p))
	return track[2].lerp(Vector4.ZERO,smoothstep(follow,end,t))
