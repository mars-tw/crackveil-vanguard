extends RefCounted
## 以原畫像素標記腳底和路面，和鏡頭、裝置 DPI 無關。對角不得切過建物。
const SIZE := Vector2(1672,941)
const FEET := {
	"elder":Vector2(874,741),"officer":Vector2(688,614), "smith":Vector2(365,274),
	"appraiser":Vector2(403,482), "innkeeper":Vector2(1354,313),
	"keeper":Vector2(1183,454), "jeweler":Vector2(1196,735),
	"merchant":Vector2(420,739), "seer":Vector2(624,334),
	"collector":Vector2(735,266), "traveler":Vector2(1010,259),
	"portal":Vector2(836,205), "spring":Vector2(836,496),
	"board":Vector2(594,671), "gate":Vector2(831,848)
}
const NAMES := {"elder":"長老蒲伯","officer":"任務官","smith":"鐵匠鋪","innkeeper":"酒館","appraiser":"鑑定小屋",
	"keeper":"寵物欄","jeweler":"寶石攤","merchant":"藥水攤","seer":"占卜師","collector":"收藏家",
	"traveler":"神秘旅人","portal":"傳送門","spring":"中央噴泉","board":"任務告示牌","gate":"村外草地","home":"回村"}
const ROAD := [Vector2(742,888),Vector2(764,758),Vector2(702,679),Vector2(644,694),
	Vector2(640,651),Vector2(584,614),Vector2(521,648),Vector2(533,718),Vector2(457,785),
	Vector2(348,801),Vector2(288,779),Vector2(395,737),Vector2(471,715),Vector2(498,650),
	Vector2(429,568),Vector2(289,526),Vector2(400,493),Vector2(480,446),Vector2(428,349),
	Vector2(408,319),Vector2(255,303),Vector2(203,278),Vector2(348,274),Vector2(421,269),
	Vector2(476,285),Vector2(520,269),Vector2(536,240),Vector2(520,215),Vector2(553,214),
	Vector2(605,214),Vector2(682,207),Vector2(757,214),Vector2(828,192),Vector2(920,212),
	Vector2(991,200),Vector2(1042,223),Vector2(1119,219),Vector2(1107,268),Vector2(1172,294),
	Vector2(1300,306),Vector2(1462,282),Vector2(1409,311),Vector2(1247,335),Vector2(1190,366),
	Vector2(1210,479),Vector2(1265,519),Vector2(1158,580),Vector2(1090,644),Vector2(1104,682),
	Vector2(1174,681),Vector2(1172,712),Vector2(1384,753),Vector2(1324,788),Vector2(1163,747),
	Vector2(1074,698),Vector2(1000,708),Vector2(927,738),Vector2(929,797),Vector2(965,889)]
const PATHS := [
	Rect2(340,276,246,31),Rect2(434,294,152,45),Rect2(462,566,81,155),Rect2(473,620,35,115),
	Rect2(737,691,192,128),Rect2(624,596,139,50),Rect2(488,265,63,78)
]
const CELL := 7.0
var net := AStarGrid2D.new()
var field := false

func open(meadow:bool) -> void:
	field=meadow
	net.region=Rect2i(0,0,240,135)
	net.cell_size=Vector2.ONE*CELL
	net.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	net.update()
	var road:=PackedVector2Array(ROAD)
	for x in 240:
		for y in 135:
			var id:=Vector2i(x,y)
			var pos:=Vector2(id)*CELL
			var ok:=Geometry2D.is_point_in_polygon(pos,road) if not meadow else field_walk(pos)
			if not meadow:
				for patch:Rect2 in PATHS:
					if patch.has_point(pos):ok=true
				for area in [Vector4(836,428,163,74),Vector4(596,259,44,38),Vector4(698,234,32,20)]:
					if ((pos-Vector2(area.x,area.y))/Vector2(area.z,area.w)).length_squared()<1.0:ok=false
			net.set_point_solid(id,not ok)

func field_walk(p:Vector2) -> bool:
	return ((p-Vector2(825,502))/Vector2(665,311)).length_squared()<1.0 or Rect2(775,154,120,180).has_point(p)

func walkable(pos:Vector2) -> bool:
	var id:=Vector2i((pos/CELL).round())
	return net.is_in_boundsv(id) and not net.is_point_solid(id)

func snap(pos:Vector2) -> Vector2i:
	var id:=Vector2i((pos/CELL).round())
	if walkable(pos):return id
	var best:=INF
	var found:=Vector2i.ZERO
	for r in range(1,241):
		for a in range(-r,r+1):
			for v in [Vector2i(a,r),Vector2i(a,-r),Vector2i(-r,a),Vector2i(r,a)]:
				var point:Vector2i=id+v
				if net.is_in_boundsv(point) and not net.is_point_solid(point):
					var distance:=pos.distance_squared_to(Vector2(point)*CELL)
					if distance<best:
						best=distance
						found=point
		if best<pow(r*CELL,2):break
	return found

func path(from:Vector2,to:Vector2) -> PackedVector2Array:
	var result:=net.get_point_path(snap(from),snap(to))
	if result.size()>1:result.remove_at(0)
	return result

func slide(from:Vector2,d:Vector2) -> Vector2:
	if walkable(from+d):return from+d
	if walkable(from+Vector2(d.x,0)):return from+Vector2(d.x,0)
	if walkable(from+Vector2(0,d.y)):return from+Vector2(0,d.y)
	return from
