extends RefCounted

## 每張單只存一個數字。沒有鍵代表未接，接單從 0 開始，-1 代表領過。

const SIDE := "res://r14/data/side.json"
const DAILY := "res://r14/data/daily.json"
const PAID := -1
var state: Dictionary = {}
var _side: Dictionary = {}
var _daily: Dictionary = {}
var _today: Array[String] = []
var _cleared := 0
var _auto_day := true

func setup(saved: Variant, cleared: int, day: int = -1) -> void:
	_side = _catalog(SIDE)
	_daily = _catalog(DAILY)
	_today.clear()
	state = saved.duplicate(true) if saved is Dictionary else {}
	if not state.get("story") is Dictionary:
		state.story = {}
	state.side = _restore(state.get("side"), _side)
	state.daily = _restore(state.get("daily"), _daily)
	state.day = maxi(0, _integer(state.get("day"), 0))
	refresh(cleared, day)

func refresh(cleared: int, day: int = -1) -> void:
	_cleared = clampi(cleared, 0, 10)
	_auto_day = day < 0
	_roll(day)

func list_side(npc: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in _side:
		if npc.is_empty() or _side[id].npc == npc:
			result.append(_view(_side[id], state.side))
	return result

func list_daily() -> Array[Dictionary]:
	_sync_day()
	var result: Array[Dictionary] = []
	for id in _today:
		result.append(_view(_daily[id], state.daily))
	return result

func get_task(id: String) -> Dictionary:
	if _side.has(id):
		return _view(_side[id], state.side)
	_sync_day()
	if id in _today:
		return _view(_daily[id], state.daily)
	return {}

func accept(id: String) -> bool:
	if get_task(id).get("status") != "available":
		return false
	var entries: Dictionary = state.side if _side.has(id) else state.daily
	entries[id] = 0
	return true

func claim(id: String) -> int:
	var row := get_task(id)
	if row.get("status") != "ready":
		return 0
	var entries: Dictionary = state.side if _side.has(id) else state.daily
	entries[id] = PAID
	return int(row.reward)

func record(metric: String, stage: int, amount: int = 1) -> bool:
	if metric == "visit" or amount <= 0 or stage < 0 or stage > 10:
		return false
	_sync_day()
	var changed := _advance(_side, state.side, metric, stage, amount)
	var daily_changed := _advance(_daily, state.daily, metric, stage, amount)
	return changed or daily_changed

func visit(npc: String) -> Array[String]:
	_sync_day()
	var replies: Array[String] = []
	if not npc.is_empty():
		_advance(_side, state.side, "visit", 0, 1, npc, replies)
		_advance(_daily, state.daily, "visit", 0, 1, npc, replies)
	return replies

func _advance(catalog: Dictionary, entries: Dictionary, metric: String, stage: int,
		amount: int, npc: String = "", replies: Array[String] = []) -> bool:
	var changed := false
	for id in entries:
		var row: Dictionary = catalog[id]
		var current := int(entries[id])
		var goal := int(row.count)
		if current == PAID or current >= goal or row.metric != metric:
			continue
		if metric == "visit":
			if row.target != npc:
				continue
			replies.append(str(row.reply))
		elif int(row.stage) != 0 and int(row.stage) != stage:
			continue
		entries[id] = current + mini(amount, goal - current)
		changed = true
	return changed

func _view(row: Dictionary, entries: Dictionary) -> Dictionary:
	var copy := row.duplicate()
	var progress := int(entries.get(row.id, 0))
	var requires := str(row.requires)
	copy.progress = int(row.count) if progress == PAID else progress
	if progress == PAID:
		copy.status = "done"
	elif entries.has(row.id):
		copy.status = "ready" if progress >= int(row.count) else "active"
	elif _cleared < int(row.after) or (not requires.is_empty() and state.side.get(requires) != PAID):
		copy.status = "locked"
	else:
		copy.status = "available"
	return copy

func _sync_day() -> void:
	if _auto_day:
		_roll(-1)

func _roll(day: int) -> void:
	if day < 0:
		var date := Time.get_date_dict_from_system(false)
		day = int(date.year) * 10000 + int(date.month) * 100 + int(date.day)
	# 日戳只前進。倒調系統時間或飛往較早的時區都不重發昨天的單。
	if day > int(state.day):
		state.day = day
		state.daily.clear()
		_today.clear()
	if not _today.is_empty() or _daily.is_empty():
		return
	var ids := _daily.keys()
	ids.sort()

	var stride := 7 if ids.size() == 20 else 1
	var seen_npcs := {}
	var seen_actions := {}
	var groups := {"seal": "rooms", "boss": "clear"}
	for i in ids.size():
		var id: String = ids[(int(state.day) + i * stride) % ids.size()]
		var row: Dictionary = _daily[id]
		var action: String = groups.get(row.metric, row.metric)
		if seen_npcs.has(row.npc) or seen_actions.has(action):
			continue
		_today.append(id)
		seen_npcs[row.npc] = true
		seen_actions[action] = true
		if _today.size() == 3:
			break
	# 內容裁切版可能湊不到三種操作，仍要保證編號互異。
	for id in ids:
		if _today.size() == 3:
			break
		if id not in _today:
			_today.append(id)
	for id in state.daily.keys():
		if id not in _today:
			state.daily.erase(id)

static func _integer(value: Variant, fallback: int) -> int:
	if value is int:
		return value
	if value is float and is_finite(value) and floorf(value) == value:
		return int(value)
	return fallback

static func _restore(raw: Variant, catalog: Dictionary) -> Dictionary:
	var clean := {}
	if raw is Dictionary:
		for id in raw:
			if catalog.has(id):
				var value := _integer(raw[id], -2)
				if value >= PAID:
					clean[id] = mini(value, int(catalog[id].count))
	return clean

static func _catalog(path: String) -> Dictionary:
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var result := {}
	if not rows is Array:
		push_error("無法讀取委託檔 %s" % path)
		return result
	for row in rows:
		if not row is Dictionary or not row.has_all(["id", "npc", "metric", "count",
				"stage", "target", "reply", "after", "requires", "reward"]):
			push_error("委託欄位不完整 %s" % path)
			continue
		if result.has(row.id) or _integer(row.count, 0) < 1 or _integer(row.reward, 0) < 1:
			push_error("委託編號重複或數量有誤 %s" % row.id)
			continue
		result[row.id] = row
	return result
