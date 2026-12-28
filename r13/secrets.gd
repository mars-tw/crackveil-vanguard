extends RefCounted
## 同一局的同一扇門共用此實例。外部按 act 的 loot 發一次獎，view 不會發獎。
const RULES := "res://r13/secrets.json"
static var _catalog: Dictionary = {}
var _id: String
var _rule: Dictionary
var _status := "hidden"
var _lock := "veil"
var _notch := 0
var _heat := 0
var _used: Array = []
var _done := false
var _hint := ""


static func ids() -> Array:
	if _catalog.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(RULES))
		if data is Dictionary:
			_catalog = data
	return _catalog.keys()


func _init(door_id: String) -> void:
	_id = door_id
	if ids().has(door_id):
		_rule = _catalog[door_id]
	else:
		_rule = {"name":"石壁", "room_name":"", "props":[]}
		_status = "cleared"


func _objective() -> String:
	if _done:
		return _rule.won
	var text: String = _rule.text
	if _rule.goal in ["collect","sequence","thaw"]:
		text += "　%d／3" % _used.size()
	elif _rule.goal == "water" and not _used.is_empty():
		text = "罐子裝滿了。再點中間的晶簇澆水。"
	elif _rule.goal == "heat":
		text += "　目前 %d 格" % _heat
	if not _hint.is_empty():
		return _hint + " " + text
	return text


func view() -> Dictionary:
	var options := []
	var text := ""
	match _status:
		"hidden":
			var gate: Dictionary = _rule.locks[_lock]
			text = gate.text
			if _rule.has("gear"):
				text += "　目前第 %d 格" % (_notch if _notch else int(_rule.gear.slots))
			if not _hint.is_empty():
				text = _hint + " " + text
			for key in gate.choices:
				options.append({"id":key, "label":gate.choices[key][0]})
		"open":
			text = "通往%s的暗門開了。" % _rule.room_name
			options.append({"id":"enter","label":"進入" + _rule.room_name})
		"inside":
			text = _objective()
			options.append({"id":"exit","label":"回原房間"})
		"cleared":
			text = "密室已經探索完了。" if _done else "石壁封住了。"
	return {
		"id":_id, "name":_rule.name, "room_name":_rule.room_name, "status":_status,
		"text":text, "options":options, "props":_rule.props.duplicate(),
		"used":_used.duplicate(), "done":_done,
	}


func _unlock(action: String) -> void:
	if _rule.get("shortcut", "") == action and not action.is_empty():
		_status = "open"
		return
	var choices: Dictionary = _rule.locks[_lock].choices
	if not choices.has(action):
		return
	_hint = ""
	var dest = choices[action][1]
	if _rule.has("gear"):
		_notch = (_notch + int(dest)) % int(_rule.gear.slots)
		if _notch == int(_rule.gear.target):
			_status = "open"
	elif dest == "open":
		_status = "open"
	else:
		_lock = dest
		if _lock == "veil":
			_hint = "再試一次。"


# 密室裡的道具只走這裡，不套用一般房破物掉落。
func _touch(slot: int, action: String) -> void:
	_hint = ""
	match _rule.goal:
		"collect":
			_used.append(action)
			_done = _used.size() == _rule.props.size()
		"sequence":
			if slot != int(_rule.order[_used.size()]):
				_used.clear()
				_hint = "順序錯了。"
				return
			_used.append(action)
			_done = _used.size() == _rule.order.size()
		"water":
			if slot == 1 and _used.is_empty():
				_hint = "得先取水。"
			elif slot == 1:
				_used.append(action)
				_done = true
			elif _used.is_empty():
				_used.append(action)
		"thaw":
			if slot == 1 and _used.size() < 2:
				_hint = "冰芯還凍著。"
			else:
				_used.append(action)
				_done = slot == 1
		"heat":
			_heat += int(_rule.power[slot])
			if _heat > int(_rule.target):
				_heat = 0
				_used.clear()
				_hint = "爐火太旺，已經熄火了。"
			else:
				_used.append(action)
				_done = _heat == int(_rule.target)
		"choose":
			_used.append(action)
			_done = true


func act(action: String) -> Dictionary:
	var loot := {"gold":0, "sand":0}
	match _status:
		"hidden":
			_unlock(action)
		"open":
			if action == "enter":
				_status = "inside"
				_hint = ""
		"inside":
			if action == "exit":
				_status = "cleared" if _done else "open"
			elif not _done and not _used.has(action):
				var slot: int = _rule.props.find(action)
				if slot >= 0:
					_touch(slot, action)
					if _done:
						var prize: Array = _rule.prizes[slot] if _rule.has("prizes") else _rule.loot
						loot = {"gold":int(prize[0]), "sand":int(prize[1])}
	var out := view()
	out.loot = loot
	return out
