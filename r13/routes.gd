extends RefCounted

const RULES := "res://r13/routes.json"
const GRID := 0.6
var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULES))
var _last: Dictionary = {}
var _seeds := RandomNumberGenerator.new()

func _init() -> void:
	_seeds.randomize()

func _stage(run: Dictionary) -> String:
	return str(run.get("id", run.get("code", run.get("name", ""))))

## 每次真正出發才呼叫。保留每關上一份精簡紀錄，換房和復活不重抽。
func next_run(run: Dictionary) -> Dictionary:
	var key := _stage(run)
	var result := build(run, _seeds.randi(), _last.get(key, {}))
	if result.has("memory"):
		_last[key] = result.memory.duplicate(true)
	return result

## 無副作用。重現一趟用 build(原始關卡, 結果.seed, 結果.previous)。
func build(run: Dictionary, seed_value: int, previous: Dictionary = {}) -> Dictionary:
	var level := run.duplicate(true)
	var src: Array = run.get("rooms", [])
	var key := _stage(run)
	var old: Dictionary = previous.get("memory", previous)
	if str(old.get("stage", "")) != key or not old.has("by_source"):
		old = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var order := range(src.size())
	_shuffle(order, rng)
	if order.size() > 1 and order[0] == old.get("first", -1):
		order.push_back(order.pop_front())
	var memory := {"stage":key, "first":order.front() if not order.is_empty() else -1, "by_source":{}, "events":[], "lanes":[]}
	var picked: Array = []
	var props := _ids("p", int(rules.counts.props), rng)
	var shrines := _ids("s", int(rules.counts.shrines), rng)
	var doors := _ids("d", int(rules.counts.doors), rng)
	var plans: Array = []
	for i in order.size():
		var index: int = order[i]
		var last: Dictionary = old.get("by_source", {}).get(str(index), {})
		var room: Dictionary = src[index].duplicate(true)
		# 房間整間換位，鐘、火盆、封印石、地形危險一併搬動。給裝、選卡仍在同一進度。
		for field in ["loot", "cards"]:
			room.erase(field)
			if src[i].has(field):
				room[field] = src[i][field]
		var waves := _encounter(room.get("waves", []), last.get("waves", []), rng)
		room.waves = waves
		plans.append(room)
		var blocked_paths := [last.get("route", "")]
		if i < old.get("lanes", []).size():
			blocked_paths.append(old.lanes[i])
		if i > 0:
			blocked_paths.append(picked[-1].route)
		var choices: Array = rules.paths.filter(func(p): return p.id not in blocked_paths)
		var lane: Dictionary = choices[rng.randi_range(0, choices.size() - 1)]
		var blocked: Array = rules.avoid.get(room.get("open", ""), [])
		var pool: Array = rules.events.filter(func(e): return e not in memory.events and e not in old.get("events", []) and e not in blocked)
		if pool.is_empty():
			pool = rules.events.filter(func(e): return e not in memory.events and e not in blocked)
		var event: String = pool[rng.randi_range(0, pool.size() - 1)]
		var count := rng.randi_range(int(rules.counts.min_props), int(rules.counts.max_props))
		var pieces: Array = []
		for j in count:
			pieces.append(props.pop_back())
		picked.append({
			"room":room.room, "source_index":index, "back":room.get("back", false), "waves":waves.duplicate(true),
			"route":lane.id, "route_name":lane.name, "path":lane.order.duplicate(), "side":lane.side.duplicate(),
			"event":event, "shrine":shrines.pop_back(), "chest":_chest(rng), "door":doors.pop_back(), "props":pieces
		})
		memory.events.append(event)
		memory.lanes.append(lane.id)
		memory.by_source[str(index)] = {"route":lane.id, "waves":waves.duplicate(true)}
	level.rooms = plans
	return {"run":level, "rooms":picked, "seed":seed_value, "previous":old.duplicate(true), "memory":memory}

func _ids(prefix: String, count: int, rng: RandomNumberGenerator) -> Array:
	var ids := []
	for i in count:
		ids.append(prefix + "%02d" % (i + 1))
	_shuffle(ids, rng)
	return ids

func _shuffle(values: Array, rng: RandomNumberGenerator) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temp = values[j]
		values[j] = values[i]
		values[i] = temp

func _chest(rng: RandomNumberGenerator) -> String:
	var roll := rng.randi_range(1, 100)
	for k in rules.chests:
		roll -= int(rules.chests[k])
		if roll <= 0:
			return k
	return "c01"

## 每波改一組等量級的小怪。保留 at、波數和未知欄位，首領不在抽選範圍。
func _encounter(waves: Array, before: Array, rng: RandomNumberGenerator) -> Array:
	var changed := []
	for i in waves.size():
		var wave: Dictionary = waves[i]
		var prior: Dictionary = before[i] if i < before.size() else {}
		var candidates: Array = []
		for pair in rules.exchanges:
			for side in 2:
				var take: Dictionary = pair[side]
				var give: Dictionary = pair[1 - side]
				if not take.keys().all(func(m): return int(wave.get(m, 0)) >= int(take[m])):
					continue
				var alt := wave.duplicate(true)
				for m in take:
					alt[m] = int(alt[m]) - int(take[m])
					if alt[m] == 0:
						alt.erase(m)
				for m in give:
					alt[m] = int(alt.get(m, 0)) + int(give[m])
				var count := 0
				for m in rules.monsters:
					count += int(alt.get(m, 0))
				if alt != prior and count <= int(rules.max_wave):
					candidates.append(alt)
		# 單一怪種只有一種可換法時，在原波與變體間輪替。
		if wave != prior and not prior.is_empty():
			candidates.append(wave)
		changed.append(wave.duplicate(true) if candidates.is_empty() else candidates[rng.randi_range(0, candidates.size() - 1)].duplicate(true))
	return changed


## 「入口可達」採 0.6 m 四鄰網格，保留隊長半徑與容差。找不到位置即略過該配件。
func layout(card: Dictionary, meta: Dictionary) -> Dictionary:
	var result := {"spots":{}, "path":[], "skipped":[]}
	if not meta.has("walk") or not meta.has("enter") or not meta.get("doors", {}).has("exit"):
		result.skipped = card.path + card.props
		return result
	var start := _v(meta.enter)
	var finish := _v(meta.doors.exit.at)
	var blocks := []
	for b in meta.get("blocks", []):
		blocks.append(Vector3(b[0], b[1], b[2]))
	for name in meta.get("occ", {}):
		var body: Dictionary = meta.occ[name]
		if body.get("r", 0) > 0 and not str(name).ends_with("_down") and not str(name).ends_with("_open") and not str(name).ends_with("_on"):
			blocks.append(Vector3(body.foot[0], body.foot[1], body.r))
	var cells := _reachable(meta, blocks, start)
	var reserved: Array = [start, finish]
	for anchor in ["seal", "bell"]:
		if meta.has(anchor):
			reserved.append(_v(meta[anchor]))
	for fire in meta.get("fires", []):
		reserved.append(_v(fire))
	# 避讓首波生怪區，只把互動放在入口可抵達的地面。
	for spawn in meta.get("spawns", {}).get("home", []):
		reserved.append(_v(spawn))
	var dir := start.direction_to(finish)
	var right := Vector2(dir.y, -dir.x)
	var span: Array = meta.walk
	var half_w := minf(float(span[1]) - float(span[0]), float(span[3]) - float(span[2])) * 0.5
	var keys: Array = card.path + card.props
	var placed := []
	for n in keys.size():
		var prime: bool = n < card.path.size()
		var t := 0.17 + 0.22 * n if prime else float(n - card.path.size() + 1) / float(card.props.size() + 1)
		var side := float(card.side[n]) if prime else (0.68 if n % 2 == 0 else -0.68)
		var target := start.lerp(finish, t) + right * half_w * side
		var best_dist := INF
		var best := Vector2.ZERO
		for p: Vector2 in cells:
			var distance := target.distance_squared_to(p)
			if distance >= best_dist or _near(p, reserved, 1.55) or _near(p, placed, 1.95 if prime else 1.42):
				continue
			best_dist = distance
			best = p
		if is_inf(best_dist):
			result.skipped.append(keys[n])
			continue
		placed.append(best)
		result.spots[keys[n]] = [best.x, best.y]
		if prime:
			result.path.append(keys[n])
	return result

func _v(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

func _near(p: Vector2, others: Array, distance: float) -> bool:
	for other: Vector2 in others:
		if p.distance_squared_to(other) < distance * distance:
			return true
	return false

func _reachable(meta: Dictionary, blocks: Array, start: Vector2) -> Array:
	var w: Array = meta.walk
	var ell: Array = meta.get("ell", [])
	var free := {}
	var origin := Vector2i.ZERO
	var nearest := INF
	for x in range(ceili((w[0] + 0.55) / GRID), floori((w[1] - 0.55) / GRID) + 1):
		for y in range(ceili((w[2] + 0.55) / GRID), floori((w[3] - 0.55) / GRID) + 1):
			var p := Vector2(x, y) * GRID
			if not ell.is_empty() and ((p - _v(ell)) / Vector2(ell[2], ell[3])).length() < 1.15:
				continue
			if _blocked(p, blocks):
				continue
			var cell := Vector2i(x, y)
			free[cell] = p
			if p.distance_squared_to(start) < nearest:
				nearest = p.distance_squared_to(start)
				origin = cell
	var cells := []
	if free.is_empty():
		return cells
	var queue := [origin]
	cells.append(free[origin])
	free.erase(origin)
	var head := 0
	while head < queue.size():
		var here: Vector2i = queue[head]
		head += 1
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := here + d
			if free.has(next):
				queue.append(next)
				cells.append(free[next])
				free.erase(next)
	return cells

func _blocked(p: Vector2, blocks: Array) -> bool:
	for b: Vector3 in blocks:
		if p.distance_squared_to(Vector2(b.x, b.y)) < (b.z + 0.55) * (b.z + 0.55):
			return true
	return false
