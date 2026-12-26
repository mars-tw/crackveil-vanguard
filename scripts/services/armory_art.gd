extends RefCounted
## One IMG atlas. These are read-only regions of the original raster, with no
## recolouring or procedural artwork. Each slot has its own row of nine pieces.
const CATALOG := preload("res://scripts/services/armory_catalog.gd")
const SHEET := preload("res://assets/art/r106/armory.png")
const SPOILS := preload("res://assets/art/r108/spoils.png")
const RECTS := [
	Rect2(37,2,61,153),Rect2(175,2,32,153),Rect2(283,2,52,153),Rect2(393,2,65,148),Rect2(510,1,70,155),Rect2(627,5,68,150),Rect2(740,4,87,146),Rect2(867,2,70,148),Rect2(989,0,76,155),
	Rect2(15,171,95,106),Rect2(127,167,111,112),Rect2(251,171,99,107),Rect2(366,158,115,129),Rect2(496,165,94,111),Rect2(606,164,114,115),Rect2(729,158,112,127),Rect2(860,159,91,125),Rect2(976,167,95,109),
	Rect2(16,302,88,104),Rect2(132,300,93,104),Rect2(248,300,100,108),Rect2(373,291,95,117),Rect2(495,289,94,120),Rect2(607,289,107,120),Rect2(735,289,95,120),Rect2(852,294,102,114),Rect2(975,289,96,118),
	Rect2(2,423,118,129),Rect2(126,424,112,128),Rect2(244,424,116,127),Rect2(364,419,118,137),Rect2(487,419,114,135),Rect2(606,422,117,132),Rect2(728,417,115,137),Rect2(849,420,115,134),Rect2(970,420,114,134),
	Rect2(10,565,93,134),Rect2(132,566,94,131),Rect2(253,565,92,133),Rect2(373,564,92,135),Rect2(491,564,95,133),Rect2(608,564,107,135),Rect2(732,565,102,133),Rect2(858,564,95,135),Rect2(978,564,92,133),
	Rect2(8,720,104,53),Rect2(129,719,104,52),Rect2(248,719,108,57),Rect2(370,718,106,60),Rect2(489,710,108,72),Rect2(610,708,107,74),Rect2(731,710,106,73),Rect2(851,713,107,66),Rect2(972,713,108,66),
	Rect2(21,788,86,124),Rect2(143,788,89,122),Rect2(266,788,88,122),Rect2(386,786,87,125),Rect2(508,786,86,125),Rect2(626,785,88,126),Rect2(746,786,89,125),Rect2(872,787,85,125),Rect2(990,787,85,125),
	Rect2(14,927,96,97),Rect2(141,924,82,105),Rect2(258,922,88,115),Rect2(376,921,93,116),Rect2(495,922,91,115),Rect2(616,923,94,114),Rect2(736,922,90,115),Rect2(859,921,92,116),Rect2(978,922,92,115),
	Rect2(14,1043,96,74),Rect2(136,1041,95,75),Rect2(255,1035,96,82),Rect2(374,1035,98,82),Rect2(495,1035,98,82),Rect2(616,1035,97,82),Rect2(737,1035,96,83),Rect2(856,1035,97,81),Rect2(976,1035,97,82),
	Rect2(17,1130,89,79),Rect2(136,1130,94,73),Rect2(259,1129,89,80),Rect2(378,1127,93,77),Rect2(499,1127,92,82),Rect2(619,1126,93,83),Rect2(738,1126,94,83),Rect2(860,1128,91,74),Rect2(978,1128,93,81),
	Rect2(14,1207,94,93),Rect2(135,1212,94,81),Rect2(255,1207,94,93),Rect2(374,1211,102,89),Rect2(490,1207,109,94),Rect2(611,1207,108,94),Rect2(732,1207,109,94),Rect2(854,1209,105,92),Rect2(972,1207,107,94),
	Rect2(5,1306,112,133),Rect2(125,1306,113,138),Rect2(246,1306,111,137),Rect2(364,1306,113,138),Rect2(485,1305,116,139),Rect2(609,1306,109,138),Rect2(728,1309,112,133),Rect2(848,1307,114,137),Rect2(969,1306,110,139),
]
static var _cache := {}

# The inventory shows the pair. On the actor each grip has its own pivot.
static func dagger(second:bool) -> AtlasTexture:
	var k:=-2 if second else -1
	if not _cache.has(k):
		var part:=AtlasTexture.new()
		part.atlas=SHEET
		part.region=Rect2(784,4,43,146) if second else Rect2(740,4,43,146)
		part.filter_clip=true
		_cache[k]=part
	return _cache[k]

static func icon(id: String) -> AtlasTexture:
	var entry := CATALOG.item(id)
	if entry.is_empty():
		return null
	var cell: int = entry.art
	if not _cache.has(cell):
		var sprite := AtlasTexture.new()
		if entry.has("rect"):
			var r:Array=entry.rect
			sprite.atlas=SPOILS
			sprite.region=Rect2(r[0],r[1],r[2],r[3])
		else:
			sprite.atlas = SHEET
			sprite.region = RECTS[cell]
		sprite.filter_clip = true
		_cache[cell] = sprite
	return _cache[cell]

static func grip_point(id:String) -> Vector2:
	var def:=CATALOG.item(id)
	if def.has("grip"):return Vector2(def.grip[0],def.grip[1])
	return {"leg_01":Vector2(.34,.83),"uniq_01":Vector2(.55,.76),"set_01_1":Vector2(.30,.83)}.get(id,Vector2(.5,.83))

static func blade_rotation(id:String) -> float:
	return PI if CATALOG.item(id).get("inverted",false) else 0.0
