extends RefCounted

## R111：戰場機關的手繪圖（星燈、冰牆、海浪、雷柱、月花、荊棘、火焰、王陵石印、影槍、封印石陣、狀態圖示）。
## 全部放在同一張圖集，畫面上 1 個世界單位＝圖上 2 像素。判定範圍仍由各機關自己的程式決定，這裡只管畫。
const SHEET_PATH := "res://assets/art/r111/field.webp"
const SHADOW := preload("res://assets/art/ellipse_shadow.png")
const GLOW := preload("res://assets/art/radial_glow.png")
## 地面圖案壓在單位影子下面；站著的機關在單位後面、在影子上面。
const Z_SEAL := -12
const Z_GROUND := -8
const Z_PROP := -2
const PX := 2.0
const PARTS := {
	"lantern_0": Rect2(458, 388, 179, 290),
	"lantern_1": Rect2(4, 388, 178, 317),
	"lantern_2": Rect2(641, 388, 180, 290),
	"lantern_3": Rect2(825, 388, 180, 290),
	"ice_0": Rect2(4, 709, 237, 256),
	"ice_1": Rect2(245, 709, 241, 256),
	"ice_2": Rect2(490, 709, 272, 256),
	"ice_3": Rect2(766, 709, 291, 256),
	"gate_0": Rect2(186, 388, 132, 300),
	"gate_1": Rect2(322, 388, 132, 300),
	"wave_0": Rect2(4, 1801, 359, 144),
	"wave_1": Rect2(710, 1226, 357, 206),
	"wave_2": Rect2(1222, 388, 361, 270),
	"wave_3": Rect2(1587, 388, 360, 257),
	"wave_4": Rect2(1315, 709, 361, 254),
	"wave_5": Rect2(488, 1632, 365, 157),
	"pylon_0": Rect2(315, 4, 152, 350),
	"pylon_1": Rect2(471, 4, 151, 350),
	"pylon_2": Rect2(159, 4, 152, 351),
	"pylon_3": Rect2(4, 4, 151, 380),
	"bloom_0": Rect2(1707, 969, 136, 240),
	"bloom_1": Rect2(1548, 969, 155, 242),
	"bloom_2": Rect2(1009, 388, 209, 281),
	"bloom_3": Rect2(532, 1226, 174, 214),
	"blossom": Rect2(367, 1801, 115, 120),
	"petals": Rect2(1438, 1632, 260, 145),
	"vine_0": Rect2(1728, 1801, 158, 90),
	"vine_1": Rect2(1524, 1451, 167, 170),
	"vine_2": Rect2(1071, 1226, 185, 202),
	"vine_3": Rect2(1345, 969, 199, 248),
	"vine_4": Rect2(1020, 969, 151, 250),
	"vine_5": Rect2(1175, 969, 166, 249),
	"vine_6": Rect2(1210, 1632, 224, 151),
	"vine_7": Rect2(1423, 1226, 186, 196),
	"flame_0": Rect2(1050, 1801, 110, 108),
	"flame_1": Rect2(1613, 1226, 155, 186),
	"flame_2": Rect2(308, 1632, 176, 163),
	"flame_3": Rect2(1260, 1226, 159, 200),
	"flame_4": Rect2(857, 1632, 147, 156),
	"flame_5": Rect2(1772, 1226, 145, 181),
	"flame_6": Rect2(1008, 1632, 198, 156),
	"flame_7": Rect2(1695, 1451, 151, 169),
	"decal_0": Rect2(4, 1632, 300, 165),
	"decal_1": Rect2(612, 1451, 300, 173),
	"decal_2": Rect2(916, 1451, 300, 173),
	"decal_3": Rect2(4, 1451, 300, 177),
	"decal_4": Rect2(1220, 1451, 300, 173),
	"decal_5": Rect2(308, 1451, 300, 175),
	"sand_0": Rect2(258, 969, 250, 252),
	"sand_1": Rect2(512, 969, 250, 252),
	"sand_2": Rect2(766, 969, 250, 252),
	"sand_3": Rect2(1680, 709, 250, 254),
	"sand_4": Rect2(4, 969, 250, 253),
	"sand_5": Rect2(1061, 709, 250, 255),
	"seal_0": Rect2(970, 4, 340, 345),
	"seal_1": Rect2(626, 4, 340, 346),
	"seal_2": Rect2(1658, 4, 340, 344),
	"seal_3": Rect2(1314, 4, 340, 345),
	"st_vine": Rect2(1132, 1949, 83, 84),
	"st_fire": Rect2(1219, 1949, 83, 84),
	"st_bolt": Rect2(1306, 1949, 83, 84),
	"st_ice": Rect2(1393, 1949, 84, 84),
	"st_lock": Rect2(1481, 1949, 83, 84),
	"bolt_0": Rect2(1164, 1801, 560, 97),
	"bolt_1": Rect2(568, 1949, 560, 87),
	"bolt_2": Rect2(4, 1949, 560, 88),
	"bolt_3": Rect2(4, 2041, 560, 79),
	"lance": Rect2(486, 1801, 560, 109),
	"guard": Rect2(4, 1226, 240, 221),
	"burst": Rect2(248, 1226, 280, 220)
}
static var _sheet: Texture2D


static func sheet() -> Texture2D:
	if _sheet == null:
		_sheet = load(SHEET_PATH) as Texture2D
	return _sheet


static func size_of(part: String, zoom := 1.0) -> Vector2:
	return (PARTS[part] as Rect2).size / PX * zoom


## 站著的東西：foot 是腳底踩的點，圖在上面。flip 左右翻面。
static func stand(canvas: CanvasItem, part: String, foot: Vector2, zoom := 1.0, tint := Color.WHITE, flip := false) -> void:
	var region: Rect2 = PARTS[part]
	var size := region.size / PX * zoom
	var rect := Rect2(foot - Vector2(size.x * 0.5, size.y), size)
	if flip:
		rect = Rect2(rect.position + Vector2(size.x, 0), Vector2(-size.x, size.y))
	canvas.draw_texture_rect_region(sheet(), rect, region, tint)


## 躺在地上或浮在空中的東西：center 是中心，width 是畫出來的寬度。
static func lay(canvas: CanvasItem, part: String, center: Vector2, width: float, tint := Color.WHITE, turn := 0.0, squash := 1.0) -> void:
	var region: Rect2 = PARTS[part]
	var size := Vector2(width, width * region.size.y / region.size.x * squash)
	if turn == 0.0:
		canvas.draw_texture_rect_region(sheet(), Rect2(center - size * 0.5, size), region, tint)
		return
	canvas.draw_set_transform(center, turn)
	canvas.draw_texture_rect_region(sheet(), Rect2(-size * 0.5, size), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)


## 從一點拉到另一點的東西（電弧、影槍）。
static func span(canvas: CanvasItem, part: String, from: Vector2, to: Vector2, thickness: float, tint := Color.WHITE) -> void:
	var region: Rect2 = PARTS[part]
	var length := from.distance_to(to)
	if length < 1.0:
		return
	canvas.draw_set_transform(from, (to - from).angle())
	canvas.draw_texture_rect_region(sheet(), Rect2(0, -thickness * 0.5, length, thickness), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)


## 腳下的柔邊影子，width 是影子本身的寬度（原圖是 128 的方圖，橢圓佔中間 100×43）。
static func shadow(canvas: CanvasItem, foot: Vector2, width: float, alpha := 0.5) -> void:
	var side := width * 1.28
	canvas.draw_texture_rect(SHADOW, Rect2(foot - Vector2(side * 0.5, side * 0.58), Vector2(side, side)), false, Color(1, 1, 1, alpha))


## 另開一層來畫：地面圖案、站立機關、角色頭上的標記各在不同高度。
static func layer(host: Node2D, z: int, painter: Callable) -> Node2D:
	var sheet_layer := Node2D.new()
	sheet_layer.z_as_relative = false
	sheet_layer.z_index = z
	sheet_layer.draw.connect(painter)
	host.add_child(sheet_layer)
	return sheet_layer


## 會受傷的地方：地面裂開、燒紅，時間到整片竄出火、冰、雷或暗影。全遊戲只用這一種說法，
## 不畫圈、不畫線、不寫字。heat 0→1 是離爆開還有多近，fade 是淡出。
const DANGER := {
	"fire": ["decal_0", "decal_1", Color("ff7a2e"), Color.WHITE],
	"stone": ["decal_4", "decal_1", Color("ff6a3c"), Color.WHITE],
	"ice": ["decal_2", "decal_2", Color("7fd4ff"), Color.WHITE],
	"storm": ["decal_5", "decal_5", Color("8fd0ff"), Color.WHITE],
	"void": ["decal_5", "decal_5", Color("b06bff"), Color(1.7, 0.55, 1.25)],
	"water": ["decal_3", "decal_3", Color("5fd0ea"), Color.WHITE],
	"sand": ["decal_4", "decal_0", Color("f0b44c"), Color(1.25, 1.1, 0.8)],
}
const SQUASH := 1.62


static func crack(canvas: CanvasItem, kind: String, center: Vector2, radius: float, heat: float, fade := 1.0, turn := 0.0) -> void:
	var look: Array = DANGER[kind]
	var tone: Color = look[2]
	var tint: Color = look[3]
	var spread := radius * 2.12 * (0.74 + 0.26 * clampf(heat * 4.0, 0.0, 1.0))
	lay(canvas, look[0], center, spread, Color(tint, fade * clampf(0.35 + heat * 2.0, 0.0, 1.0)), turn, SQUASH)
	if heat > 0.3 and look[1] != look[0]:
		lay(canvas, look[1], center, spread, Color(tint, fade * smoothstep(0.3, 0.85, heat)), turn, SQUASH)
	var light := radius * 2.7
	canvas.draw_texture_rect(GLOW, Rect2(center - Vector2.ONE * light * 0.5, Vector2.ONE * light), false, Color(tone, fade * (0.10 + 0.50 * heat * heat)))


## 一長條的裂地。from、to 是兩端的中心線，half_width 是一半寬。
static func crack_lane(canvas: CanvasItem, kind: String, from: Vector2, to: Vector2, half_width: float, heat: float, fade := 1.0) -> void:
	var spots := lane_spots(from, to, half_width)
	for i in range(spots.size()):
		crack(canvas, kind, spots[i], half_width * 1.12, heat, fade, (0.45 if i % 2 == 0 else -0.5))


static func lane_spots(from: Vector2, to: Vector2, half_width: float) -> Array[Vector2]:
	var length := from.distance_to(to)
	var count := maxi(1, roundi(length / (half_width * 1.45)))
	var out: Array[Vector2] = []
	for i in range(count):
		out.append(from.lerp(to, (float(i) + 0.5) / float(count)))
	return out


static func disc_spots(center: Vector2, radius: float) -> Array[Vector2]:
	var out: Array[Vector2] = [center]
	var around := clampi(int(radius / 15.0), 4, 9)
	for i in range(around):
		out.append(center + Vector2.from_angle(TAU * float(i) / float(around) + radius) * radius * (0.62 if i % 2 == 0 else 0.82))
	return out


static func ring_spots(center: Vector2, middle: float, gap: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var around := maxi(5, roundi(TAU * middle / gap))
	for i in range(around):
		out.append(center + Vector2.from_angle(TAU * float(i) / float(around) + 0.3) * middle)
	return out


## 爆開的樣子。since 是爆開後過了幾秒，fade 是淡出，spots 是一叢一叢的腳底位置。
static func erupt(canvas: CanvasItem, kind: String, spots: Array[Vector2], since: float, fade: float, zoom := 1.0) -> void:
	var rows := spots.duplicate()
	rows.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	var rise := clampf(since / 0.10, 0.25, 1.0)
	for i in range(rows.size()):
		var at: Vector2 = rows[i]
		var size := zoom * (0.86 + 0.22 * absf(sin(at.x * 0.7 + at.y)))
		match kind:
			"ice":
				stand(canvas, "ice_%d" % (i % 4), at + Vector2(0, 20), size * 0.72 * rise, Color(1, 1, 1, fade), i % 2 == 0)
			"storm":
				var top := at + Vector2(sin(at.x) * 40.0, -420.0)
				span(canvas, "bolt_%d" % ((int(since / 0.06) + i) % 4), top, at, 62.0 * size, Color(1, 1, 1, fade))
				canvas.draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * 55.0, Vector2.ONE * 110.0), false, Color(DANGER.storm[2], fade * 0.8))
			"void":
				lay(canvas, "burst", at + Vector2(0, -12), 104.0 * size * rise, Color(1, 1, 1, fade), sin(at.x) * 0.6)
			"water":
				stand(canvas, "wave_%d" % ((int(since * 9.0) + i) % 6), at + Vector2(0, 24), size * 0.62 * rise, Color(1, 1, 1, fade), i % 2 == 0)
			_:
				stand(canvas, "flame_%d" % ((int(since * 14.0) + i * 3) % 8), at + Vector2(0, 14), size * 0.95 * rise, Color(1, 1, 1, fade))


## 快爆開前先冒的小火苗，提醒那塊地不能站。
static func simmer(canvas: CanvasItem, kind: String, spots: Array[Vector2], age: float, heat: float) -> void:
	if heat < 0.45 or kind in ["ice", "storm", "water", "void"]:
		return
	var rows := spots.duplicate()
	rows.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for i in range(rows.size()):
		stand(canvas, "flame_%d" % ((int(age * 12.0) + i * 3) % 8), rows[i] + Vector2(0, 8), 0.22 + 0.26 * heat, Color(1, 1, 1, smoothstep(0.45, 0.7, heat)))
