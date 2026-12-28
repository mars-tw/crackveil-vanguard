extends RefCounted
## 每個事件物件各持有一份狀態。只有 act 和 tick 可以改變狀態與餘額。
const RULES := "res://r13/events.json"
const MONEY := ["gold", "sand"]
static var _catalog: Dictionary = {}

var _id: String
var _title: String
var _states: Dictionary
var _phase := "ready"
var _node: Dictionary = {}
var _remaining := 0
var _hits := 0
var _time := 0.0
var _held := 0.0
var _roll := 0
var _rng := RandomNumberGenerator.new()


static func ids() -> Array:
	if _catalog.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(RULES))
		if data is Dictionary:
			_catalog = data
	return _catalog.keys()


func _init(event_id: String, run_seed: int = 0) -> void:
	_id = event_id
	if not ids().has(event_id):
		_phase = "missing"
		_node = {"status":"failed", "text":"這裡已經沒人了。"}
		return
	var entry: Dictionary = _catalog[event_id]
	_title = entry.name
	_states = entry.states
	_node = _states.ready
	_rng.seed = run_seed ^ event_id.hash()


func _status() -> String:
	return _node.get("status", "ready" if _phase == "ready" else "active")


func view() -> Dictionary:
	var options := []
	var choices: Dictionary = _node.get("choices", {})
	for key in choices:
		options.append({"id":key, "label":choices[key][0]})
	var msg: String = _node.text.replace("{roll}", str(_roll))
	var guard := float(_node.get("guard", 0.0))
	var sec := _time
	if _remaining > 0 and _node.has("clear"):
		msg += "　還有 %d 隻" % _remaining
	if _node.has("hits"):
		msg += "　挨打 %d／%d" % [_hits, int(_node.hits)]
	if guard > 0:
		msg += "　%.1f／%d 秒" % [snappedf(_held, 0.1), int(guard)]
		if not _node.has("limit"):
			sec = guard - _held
	var progress := clampf(_held / guard, 0.0, 1.0) if guard > 0 else 0.0
	if _status() == "won":
		progress = 1.0
	return preload("res://r26/story.gd").present({
		"id":_id, "name":_title, "status":_status(), "phase":_phase,
		"text":msg, "options":options, "seconds":maxf(0.0, sec),
		"progress":progress, "remaining":_remaining, "hits":_hits,
	})


func _result() -> Dictionary:
	var out := view()
	out.merge({"delta":{"gold":0, "sand":0}, "spawn":{}, "effect":{}})
	return out


func _enter(next: String, wallet: Dictionary) -> Dictionary:
	var target: Dictionary = _states[next]
	var change := {}
	for key in MONEY:
		change[key] = int(target.get(key, 0))
		if change[key] < 0 and int(wallet.get(key, 0)) + change[key] < 0:
			var refused := _result()
			refused.text = "金幣不夠，這次沒換。" if key == "gold" else "鍛砂不夠，這次沒換。"
			return refused
	# 全部負項都能支付才一次入帳。負項只出現在商人的終局。
	for key in MONEY:
		if change[key] != 0:
			wallet[key] = int(wallet.get(key, 0)) + change[key]
	_phase = next
	_node = target
	_time = float(_node.get("limit", 0.0))
	_hits = 0
	_held = 0.0
	_remaining = 0
	var wave := {}
	for kind in _node.get("spawn", {}):
		wave[kind] = int(_node.spawn[kind])
		_remaining += int(wave[kind])
	var out := _result()
	out.delta = change
	out.spawn = wave
	return out



func act(action: String, wallet: Dictionary) -> Dictionary:
	if _status() not in ["ready", "active"]:
		return _result()
	match action:
		"skip":
			_phase = "skipped"
			_node = {"status":"skipped", "text":"你離開了。"}
			_time = 0.0
			_remaining = 0
			return _result()
		"kill":
			if _remaining > 0:
				_remaining -= 1
				if _remaining == 0 and _node.has("clear"):
					return _enter(_node["clear"], wallet)
			return _result()
		"hurt":
			if _node.get("reset_hit", false):
				_held = 0.0
			if _node.has("hits"):
				_hits += 1
				if _hits >= int(_node.hits):
					return _enter(_node.hurt, wallet)
			return _result()
	var choices: Dictionary = _node.get("choices", {})
	if not choices.has(action):
		return _result()
	var next: String = choices[action][1]
	if _node.get("die", false):
		_roll = _rng.randi_range(1, 6)
		var side := "odd" if _roll % 2 == 1 else "even"
		next = "right" if side == next else "wrong"
	return _enter(next, wallet)


## 只傳未暫停的遊戲時間。跨階段要算入剩餘時間，例如爐火轉橘時不能吞掉多出的秒數。
func tick(delta: float, wallet: Dictionary, nearby: bool) -> Dictionary:
	if not is_finite(delta) or delta <= 0.0 or _status() != "active":
		return _result()
	if not nearby and _node.has("leave"):
		return _enter(_node.leave, wallet)
	var out: Dictionary
	while delta > 0.0:
		var timed := _node.has("limit")
		var span := minf(delta, _time) if timed else delta
		if nearby and _node.has("guard"):
			_held += span
			if _held + 0.000001 >= float(_node.guard):
				return _enter(_node.arrive, wallet)
		if not timed:
			return _result()
		_time -= span
		if _time > 0.000001:
			return _result()
		var next: String = _node.get("near_timeout", _node.timeout) if nearby else _node.timeout
		out = _enter(next, wallet)
		if out.status != "active" or not out.spawn.is_empty():
			return out
		delta -= span
	return out
