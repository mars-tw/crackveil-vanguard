extends RefCounted
## Source rectangles in the original transparent IMG. No generated textures.
const SHEET:=preload("res://assets/art/r109/heroes.png")
# Three pieces touch their neighbours in the sheet. These are the same pixels,
# lifted out whole so neither the braid, ponytail nor crown loses its tip.
const LOOSE:=preload("res://assets/art/r109/loose.png")
const WHOLE:={"necromancer":Rect2(2,2,198,186),"storm":Rect2(204,2,209,203),"leg_09":Rect2(2,210,160,128)}
# Size and registration of the hair behind the head, in rig units.
const HAIR:={"necromancer":[Vector2(29,46.77),Vector2(.81,.2186)],"storm":[Vector2(31.57,45.23),Vector2(.8255,.1426)]}
const INDEX:=["head","torso","hips","arm","forearm","shoulder","fist","palm","thigh","shin","foot","flow"]
const CUTS:={
	"captain":[Rect2(9,9,171,174),Rect2(192,12,156,175),Rect2(366,17,169,170),Rect2(558,11,109,174),Rect2(717,12,95,174),Rect2(839,11,174,170),
		Rect2(9,200,156,147),Rect2(181,219,188,121),Rect2(391,192,104,167),Rect2(553,188,85,169),Rect2(676,231,139,107),Rect2(826,184,191,172)],
	"necromancer":[Rect2(8,362,177,181),Rect2(198,360,145,189),Rect2(354,364,169,189),Rect2(554,366,100,178),Rect2(714,365,83,173),Rect2(831,372,183,178),
		Rect2(11,560,155,140),Rect2(180,587,190,114),Rect2(390,551,105,162),Rect2(552,546,86,169),Rect2(666,596,145,98),Rect2(821,551,198,171)],
	"storm":[Rect2(3,705,186,192),Rect2(199,715,145,190),Rect2(354,721,175,181),Rect2(563,721,96,172),Rect2(704,721,104,164),Rect2(811,723,209,158),
		Rect2(11,920,157,136),Rect2(181,931,185,124),Rect2(385,897,107,161),Rect2(554,895,88,165),Rect2(661,939,144,116),Rect2(829,879,192,193)]}
const CLOTH:={"captain":Rect2(826,184,191,172),"necromancer":Rect2(513,1371,159,158),"storm":Rect2(679,1368,165,159)}
const GRIMOIRE:=Rect2(845,1390,179,126)
# Different temples, eye lines and openings. Registration point is at the
# centre of the opening, just above the pupil line. Lined hoods go behind hair.
const HELMS:={
	"base07":[Rect2(14,1061,139,143),Vector2(.68,.51),Vector2(27,26)],
	"base08":[Rect2(181,1065,145,146),Vector2(.64,.48),Vector2(29,29)],
	"base09":[Rect2(348,1061,146,144),Vector2(.72,.53),Vector2(29,26)],
	"leg_07":[Rect2(516,1059,154,146),Vector2(.73,.53),Vector2(31,28)],
	"leg_08":[Rect2(690,1070,143,130),Vector2(.62,.53),Vector2(26,23)],
	"leg_09":[Rect2(854,1072,160,128),Vector2(.67,.5259),Vector2(26,19.9)],
	"uniq_03":[Rect2(3,1206,177,145),Vector2(.62,.56),Vector2(32,25)],
	"set_01_2":[Rect2(182,1210,153,140),Vector2(.69,.57),Vector2(31,27)],
	"set_04_1":[Rect2(348,1208,159,141),Vector2(.71,.642),Vector2(29,25)],
	"base43":[Rect2(526,1212,139,139),Vector2(.64,.52),Vector2(27,26)],
	"base44":[Rect2(678,1210,157,144),Vector2(.66,.49),Vector2(31,29)],
	"base45":[Rect2(846,1203,165,148),Vector2(.68,.57),Vector2(32,27)],
	"gold_05":[Rect2(6,1350,160,169),Vector2(.644,.596),Vector2(30,30)],
	"gold_06":[Rect2(175,1357,163,164),Vector2(.69,.651),Vector2(32,29)],
	"red_03":[Rect2(345,1357,165,167),Vector2(.607,.595),Vector2(32,30)]}
const HOODS:=["base08","base44"]
# The interior lining is opaque on the two hoods. The outer fabric sits
# ahead of the temples. Coordinates refer to the SAME original
# IMG and share the lining's transform, even during a head turn.
const BRIMS:={
	"base08":[[1095,326],[1094,300],[1097,286],[1103,275],[1108,269],[1113,263],[1118,258],[1123,254],[1128,250],[1135,247],[1142,244],[1157,242],[1165,246],[1174,250],[1187,261],[1209,278]],
	"base44":[[1253,835],[1247,816],[1253,799],[1257,788],[1261,781],[1266,773],[1271,767],[1276,762],[1281,758],[1286,755],[1292,752],[1305,750],[1320,753],[1348,760]]}
# Pupil midpoints and the cant of the original portrait in the atlas.
const EYES:={"captain":Vector2(.651,.57),"necromancer":Vector2(.64,.432),"storm":Vector2(.69,.568)}
const CANT:={"captain":-.025,"necromancer":-.105,"storm":-.25}
static var _cache:={}

static func cut(rect:Rect2) -> AtlasTexture:
	if not _cache.has(rect):
		var part:=AtlasTexture.new()
		part.atlas=SHEET
		part.region=rect
		part.filter_clip=true
		_cache[rect]=part
	return _cache[rect]

static func loose(id:String) -> AtlasTexture:
	if not _cache.has(id):
		var part:=AtlasTexture.new()
		part.atlas=LOOSE
		part.region=WHOLE[id]
		part.filter_clip=true
		_cache[id]=part
	return _cache[id]

static func helm(id:String) -> AtlasTexture:
	return loose(id) if WHOLE.has(id) else cut(HELMS[id][0])

static func part(job:String,kind:String) -> AtlasTexture:
	if kind=="flow" and WHOLE.has(job):return loose(job)
	if kind=="cape":return cut(CLOTH[job])
	return cut(CUTS[job][INDEX.find(kind)])
