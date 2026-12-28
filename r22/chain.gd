extends RefCounted
## 每關三張單，接、交都由本人辦。沿用正式戰鬥的事件，不要求為交下一張重打一關。
## setup 傳入每個角色自己的子字典。claim 只回傳金額，呼叫端連同錢包一起存檔。
const SOURCE := "res://r22/quests.json"
const STAGES := 10
const PER_STAGE := 3
var _state: Dictionary
var _rows: Array = []
var _events: Dictionary = {}

func setup(state: Dictionary, cleared: int) -> void:
	_state = state
	if _rows.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
		if not data is Array or data.size() != STAGES * PER_STAGE:
			push_error("R22 主線任務資料不完整")
			return
		_rows = data
		for index in _rows.size():
			var item: Dictionary = _rows[index]
			item.index = index
			item.stage = int(item.stage)
			item.need = int(item.need)
			item.reward = int(item.reward)
			if not _events.has(item.stage):
				_events[item.stage] = {}
			_events[item.stage][item.metric] = item
	_state.paid = clampi(_number(state.get("paid")), 0, _rows.size())
	_state.cleared = clampi(maxi(cleared, _number(state.get("cleared"))), 0, STAGES)
	if _state.paid == _rows.size() or state.get("taken") != _rows[_state.paid].id:
		_state.taken = ""
	var old: Variant = state.get("scores")
	_state.scores = {}
	if old is Dictionary:
		for index in range(_state.paid, _rows.size()):
			var q: Dictionary = _rows[index]
			var count := clampi(_number(old.get(q.id)), 0, q.need)
			if count > 0:
				_state.scores[q.id] = count

func _number(value: Variant) -> int:
	return int(value) if value is int or value is float else 0

func row() -> Dictionary:
	if _rows.is_empty() or _state.paid >= _rows.size():
		return {}
	var q: Dictionary = _rows[_state.paid].duplicate()
	q.progress = int(_state.scores.get(q.id, 0))
	# 已過關的角色可拿通關紀錄作證。不把未用過的技能補成已施放。
	q.via_clear = q.stage <= _state.cleared and q.progress < q.need
	if q.via_clear:
		q.metric = "clear"
		q.goal = "出示第 %d 關通關紀錄" % q.stage
		q.need = 1
		q.progress = 1
	elif q.metric == "kills":
		q.goal = "打倒 %d 隻魔物或通關" % q.need
	elif q.need > 1:
		q.goal = "%s %d 次或通關" % [q.goal, q.need]
	if q.stage > _state.cleared + 1:
		q.status = "locked"
	elif _state.taken != q.id:
		q.status = "available"
	else:
		q.status = "ready" if q.progress >= q.need else "active"
	return q

func accept(npc: String) -> bool:
	var q := row()
	if q.is_empty() or q.npc != npc or q.status != "available":
		return false
	_state.taken = q.id
	return true

func claim(npc: String) -> int:
	var q := row()
	if q.is_empty() or q.npc != npc or q.status != "ready":
		return 0
	_state.scores.erase(q.id)
	_state.taken = ""
	_state.paid += 1
	return int(q.reward)

func record(metric: String, stage: int, amount := 1) -> bool:

	if _rows.is_empty() or amount <= 0 or stage != _state.cleared + 1 or stage > STAGES:
		return false
	var q: Dictionary = _events[stage].get(metric, {})
	if q.is_empty() or q.index < _state.paid:
		return false
	var n := int(_state.scores.get(q.id, 0))
	if n >= q.need:
		return false
	_state.scores[q.id] = n + mini(amount, q.need - n)
	if metric == "clear":
		_state.cleared = stage
	return true

func tracker() -> String:
	var q := row()
	if q.is_empty():
		return "全村到齊了，回酒館喝碗湯吧"
	match q.status:
		"locked":
			return "先通過第 %d 關" % (q.stage - 1)
		"available":
			return "找%s接任務「%s」" % [q.name, q.title]
		"ready":
			return "找%s交任務，領 %d 金幣" % [q.name, q.reward]
	var action: String = _rows[_state.paid].goal
	return "第 %d 關　%s %d/%d" % [q.stage, action, q.progress, q.need]
