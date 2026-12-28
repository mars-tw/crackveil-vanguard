extends RefCounted
## 公尺座標。移動用連續碰撞，只有跨平台繞路才需要建尋路格。

const CELL := 1.0
const BIN_SIZE := 12.0
const MARGIN := 4.0
const EPS := 0.0001

class Bucket:
	var floors: Array[Rect2] = []
	var walls := PackedVector4Array() # 邊界座標、起點、終點、朝內方向 (±1 為 x，±2 為 y)
	var disks := PackedVector3Array() # 障礙與轉角端點

var _all := Bucket.new()
var _empty := Bucket.new()
var _bins := {}
var _rects := []
var _corners := {}
var _bounds := Rect2()
var _cache := AStarGrid2D.new()
var _cache_r := -1.0

## 每格多收 4 公尺內的幾何，角色剛好跨格也可直接沿用一格的候選清單。
func _cover(lo: Vector2, hi: Vector2) -> Array[Bucket]:
	var first := Vector2i(((lo - Vector2.ONE * MARGIN) / BIN_SIZE).floor())
	var last := Vector2i(((hi + Vector2.ONE * MARGIN) / BIN_SIZE).floor())
	var bins: Array[Bucket] = []
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var key := Vector2i(x, y)
			if not _bins.has(key):
				_bins[key] = Bucket.new()
			bins.append(_bins[key])
	return bins

func _near(p: Vector2, r: float) -> Bucket:
	if r > MARGIN:
		return _all
	return _bins.get(Vector2i((p / BIN_SIZE).floor()), _empty)

func _add_disk(at: Vector2, radius: float) -> void:
	var c := Vector3(at.x, at.y, radius)
	_all.disks.append(c)
	for bin in _cover(at - Vector2.ONE * radius, at + Vector2.ONE * radius):
		bin.disks.append(c)

func setup(route: Dictionary) -> void:
	_cache_r = -1.0
	if _rects != route.rects:
		_rects = route.rects.duplicate(true)
		_build_floors()
	# 鎖門和寶庫共用圓形阻擋，開門後重建障礙就好。
	_all.disks.clear()
	for bin: Bucket in _bins.values():
		bin.disks.clear()
	for pt: Vector2 in _corners:
		_add_disk(pt, 0.0)
	for b in route.blocks:
		_add_disk(Vector2(b[0], b[1]), b[2])

func _build_floors() -> void:
	_all = Bucket.new()
	_bins.clear()
	_corners.clear()
	for a in _rects:
		var box := Rect2(a[0], a[2], a[1] - a[0], a[3] - a[2])
		_bounds = box if _all.floors.is_empty() else _bounds.merge(box)
		_all.floors.append(box)
		for bin in _cover(box.position, box.end):
			bin.floors.append(box)
	for box in _all.floors:
		var nearby := {}
		for bin in _cover(box.position, box.end):
			for other in bin.floors:
				if box.intersects(other, true):
					nearby[other] = true
		for axis in range(2):
			_edge(box, axis, 1, nearby)
			_edge(box, axis, -1, nearby)

## 從每條邊剪掉通往鄰區的部分。角色半徑只套在剩下的外緣，橋頭不會有接縫。
func _edge(box: Rect2, axis: int, inward: int, nearby: Dictionary) -> void:
	var along := 1 - axis
	var at := box.position[axis] if inward > 0 else box.end[axis]
	var runs: Array[Vector2] = [Vector2(box.position[along], box.end[along])]
	for other: Rect2 in nearby:
		if other.position[axis] > at or other.end[axis] < at:
			continue
		if (inward > 0 and other.position[axis] == at) or (inward < 0 and other.end[axis] == at):
			continue
		var lo := other.position[along]
		var hi := other.end[along]
		for i in range(runs.size() - 1, -1, -1):
			var span := runs[i]
			if span.y <= lo or span.x >= hi:
				continue
			runs.remove_at(i)
			if span.x < lo:
				runs.append(Vector2(span.x, lo))
			if hi < span.y:
				runs.append(Vector2(hi, span.y))
	for span in runs:
		var wall := Vector4(at, span.x, span.y, inward * (axis + 1))
		var lo := Vector2(at, span.x) if axis == 0 else Vector2(span.x, at)
		var hi := Vector2(at, span.y) if axis == 0 else Vector2(span.y, at)
		_corners[lo] = true
		_corners[hi] = true
		_all.walls.append(wall)
		for bin in _cover(lo, hi):
			bin.walls.append(wall)

func contains(p: Vector2, r := 0.42) -> bool:
	var local := _near(p, r)
	var inside := false
	for box in local.floors:
		if box.has_point(p):
			inside = true
			break
	if not inside:
		return false
	for w in local.walls:
		var axis := int(absf(w.w)) - 1
		if absf(p[axis] - w.x) < r and p[1-axis] >= w.y and p[1-axis] <= w.z:
			return false
	for c in local.disks:
		if p.distance_squared_to(Vector2(c.x, c.y)) < (r + c.z) * (r + c.z):
			return false
	return true

## 回傳最早接觸時刻 t 及法線。長衝刺也掃過整段，不會跨過空隙。
func _hit(p: Vector2, d: Vector2, r: float) -> Vector3:
	var hit := Vector3(1, 0, 0)
	var length2 := d.length_squared()
	if length2 == 0.0:
		return hit
	if r >= MARGIN - 0.5:
		return _trace(_all, p, d, r, length2, hit)
	var n := maxi(1, ceili(maxf(absf(d.x), absf(d.y)) / (2.0 * (MARGIN - r))))
	var prev: Bucket
	for i in range(n):
		var local := _near(p + d * ((i + 0.5) / n), r)
		if local != prev:
			hit = _trace(local, p, d, r, length2, hit)
			prev = local
		if hit.x * n <= i + 1:
			break
	return hit

func _trace(local: Bucket, p: Vector2, d: Vector2, r: float, length2: float, hit: Vector3) -> Vector3:
	for w in local.walls:
		var axis := int(absf(w.w)) - 1
		var side := signf(w.w)
		if d[axis] * side >= 0.0:
			continue
		var t := (w.x + r * side - p[axis]) / d[axis]
		if t < 0.0 or t >= hit.x:
			continue
		var u := p[1-axis] + t * d[1-axis]
		if u >= w.y and u <= w.z:
			hit = Vector3(t, side, 0) if axis == 0 else Vector3(t, 0, side)
	for c in local.disks:
		var offset := p - Vector2(c.x, c.y)
		var toward := -offset.dot(d)
		if toward <= 0.0:
			continue
		var radius := r + c.z
		var cross := offset.cross(d)
		var disc := radius * radius * length2 - cross * cross
		if disc <= 0.0:
			continue
		var t := maxf(0.0, (toward - sqrt(disc)) / length2)
		if t < hit.x:
			var n := (offset + d * t).normalized()
			hit = Vector3(t, n.x, n.y)
	return hit

func slide(p: Vector2, delta: Vector2, r := 0.42) -> Vector2:
	var q := nearest(p, r)
	for _i in range(4):
		if delta.length_squared() < EPS * EPS:
			break
		var hit := _hit(q, delta, r)
		if hit.x >= 1.0:
			return q + delta
		q += delta * maxf(0.0, hit.x - EPS / delta.length())
		delta = (delta * (1.0 - hit.x)).slide(Vector2(hit.y, hit.z))
	return q

## 格中心在整數倍 CELL，端點為閉區間。
func _cells(lo: Vector2, hi: Vector2) -> Rect2i:
	var first := Vector2i((lo / CELL).ceil())
	return Rect2i(first, Vector2i((hi / CELL).floor()) - first + Vector2i.ONE)

func _grid(r: float, region:=Rect2i()) -> AStarGrid2D:
	# 引導只在眼前街區取樣。全圖格僅供遠距落點的安全回復使用。
	var local:=region.has_area()
	if not local:region=_cells(_bounds.position,_bounds.end)
	r = maxf(r, CELL * 0.5)
	if not local and is_equal_approx(_cache_r, r):
		return _cache
	var grid := AStarGrid2D.new() if local else _cache
	var src:=_all
	if local:
		src=Bucket.new()
		var floors:={}
		var walls:={}
		var disks:={}
		var start:=Vector2i((Vector2(region.position)*CELL/BIN_SIZE).floor())
		var end:=Vector2i((Vector2(region.end)*CELL/BIN_SIZE).floor())
		for row in range(start.y,end.y+1):
			for col in range(start.x,end.x+1):
				var cell:Bucket=_bins.get(Vector2i(col,row),_empty)
				for floor_box in cell.floors:floors[floor_box]=true
				for w in cell.walls:walls[w]=true
				for c in cell.disks:disks[c]=true
		src.floors.assign(floors.keys())
		src.walls=PackedVector4Array(walls.keys())
		src.disks=PackedVector3Array(disks.keys())
	if grid.region != region:
		grid.region = region
		grid.cell_size = Vector2.ONE * CELL
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.update()
	grid.fill_solid_region(grid.region)
	for box in src.floors:
		var zone:=_cells(box.position,box.end).intersection(region)
		if zone.has_area():grid.fill_solid_region(zone,false)
	for w in src.walls:
		var lo := Vector2(w.x - r, w.y)
		var hi := Vector2(w.x + r, w.z)
		if absf(w.w) == 2.0:
			lo = Vector2(lo.y, lo.x)
			hi = Vector2(hi.y, hi.x)
		var wall := _cells(lo, hi).intersection(grid.region)
		if wall.has_area():
			grid.fill_solid_region(wall)
	# 弦長最長為一格對角線，讓兩相鄰中心間的弦也在圓外。
	for c in src.disks:
		var rr := (r + c.z) * (r + c.z) + CELL * CELL * 0.5
		for row in range(ceili((c.y - sqrt(rr)) / CELL), floori((c.y + sqrt(rr)) / CELL) + 1):
			var y := row * CELL
			var dx := sqrt(maxf(0.0, rr - (y - c.y) * (y - c.y)))
			var strip := _cells(Vector2(c.x - dx, y), Vector2(c.x + dx, y))
			if strip.has_area() and strip.intersects(grid.region):
				grid.fill_solid_region(strip.intersection(grid.region))
	if not local:_cache_r = r
	return grid

## 從最近的格向外找安全落腳點。合法起終點還要看得到該格，避免隔牆吸附。
func _anchor(grid: AStarGrid2D, p: Vector2, r: float, visible: bool) -> Vector2i:
	var center := Vector2i((p.clamp(_bounds.position, _bounds.end) / CELL).round())
	var best := grid.region.end
	var best_d := INF
	if grid.region.has_point(center) and not grid.is_point_solid(center):
		if not visible or _hit(p, Vector2(center) * CELL - p, r).x >= 1.0:
			return center
	for ring in range(1, maxi(grid.region.size.x, grid.region.size.y) + 1):
		for i in range(-ring, ring + 1):
			for off in [Vector2i(i, -ring), Vector2i(i, ring), Vector2i(-ring, i), Vector2i(ring, i)]:
				var id: Vector2i = center + off
				if not grid.region.has_point(id) or grid.is_point_solid(id):
					continue
				var d := Vector2(id) * CELL - p
				if d.length_squared() < best_d and (not visible or _hit(p, d, r).x >= 1.0):
					best = id
					best_d = d.length_squared()
		if best != grid.region.end or (visible and ring >= 4):
			break
	return best

func nearest(p: Vector2, r := 0.42) -> Vector2:
	if contains(p, r):
		return p
	# 常見的貼邊出生與落在障礙內可直接投影，保留切線方向的位置。
	var best := p
	var best_d := INF
	var local := _near(p, r)
	var inset := Vector2.ONE * (r + EPS)
	for box in local.floors:
		if box.size.x <= 2.0 * inset.x or box.size.y <= 2.0 * inset.y:
			continue
		var q := p.clamp(box.position + inset, box.end - inset)
		if p.distance_squared_to(q) < best_d and contains(q, r):
			best = q
			best_d = p.distance_squared_to(q)
	for w in local.walls:
		var axis := int(absf(w.w)) - 1
		if p[1-axis] < w.y or p[1-axis] > w.z:
			continue
		var q := p
		q[axis] = w.x + (r + EPS) * signf(w.w)
		if p.distance_squared_to(q) < best_d and contains(q, r):
			best = q
			best_d = p.distance_squared_to(q)
	for c in local.disks:
		var center := Vector2(c.x, c.y)
		if p.distance_squared_to(center) >= (r + c.z) * (r + c.z):
			continue
		var direction := center.direction_to(p) if p != center else Vector2.RIGHT
		var q := center + direction * (r + c.z + EPS)
		if p.distance_squared_to(q) < best_d and contains(q, r):
			best = q
			best_d = p.distance_squared_to(q)
	if best_d <= MARGIN * MARGIN:
		return best
	var grid := _grid(r)
	var id := _anchor(grid, p, r, false)
	if id == grid.region.end:
		return best
	var start := Vector2(id) * CELL
	var d := p - start
	var hit := _hit(start, d, r)
	var snapped := start + d * maxf(0.0, hit.x - EPS / maxf(EPS, d.length()))
	return best if best_d < p.distance_squared_to(snapped) else snapped

func path_to(a: Vector2, b: Vector2, r := 0.42, close_only:=false) -> PackedVector2Array:
	a = nearest(a, r)
	b = nearest(b, r)
	if _hit(a, b - a, r).x >= 1.0:
		return PackedVector2Array([a, b])
	var box:=Rect2(a,b-a).abs().grow(17.)
	var grid := _grid(r,_cells(box.position,box.end) if close_only else Rect2i())
	var src := _anchor(grid, a, r, true)
	var dst := _anchor(grid, b, r, true)
	if src == grid.region.end or dst == grid.region.end:
		return PackedVector2Array()
	var points := grid.get_point_path(src, dst)
	if points.is_empty():
		return points
	points.append(b)
	var path := PackedVector2Array([a])
	# 保留轉折處才重算視線，遇到擋路的轉角則接回最近的安全格。
	var last := a
	for i in range(points.size()):
		if i > 0 and i + 1 < points.size() and points[i] - points[i-1] == points[i+1] - points[i]:
			continue
		if _hit(path[-1], points[i] - path[-1], r).x < 1.0:
			path.append(last)
			if _hit(last, points[i] - last, r).x < 1.0:
				return PackedVector2Array()
		last = points[i]
	path.append(b)
	return path
