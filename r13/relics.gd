extends RefCounted
## 每房建立一份。效果只屬於這一房，拾取與怪物生死由外部遊戲處理。
const RULES := "res://r13/relics.json"
const EPS := 0.00000001
const DEFAULTS := {
	"attack_speed":1.0, "gold":1.0, "move_speed":1.0, "enemy_speed":1.0,
	"pickup":1.0, "invincible":false, "thorns":0.0
}
static var _rules: Dictionary = {}
var _room_seed: int
var _used: Dictionary = {}
var _elapsed: Dictionary = {}
var _guards := 0
var _cursed := ""


func _init(seed_value: int = 0) -> void:
	_room_seed = seed_value
	if _rules.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(RULES))
		if data is Dictionary:
			_rules = data


func _amount(pair: Array) -> String:
	var low := int(pair[0])
	var high := int(pair[1])
	return str(low) if low == high else "%d～%d" % [low, high]


func _count(spawn: Dictionary) -> int:
	var total := 0
	for amount in spawn.values():
		total += int(amount)
	return total


func info(id: String) -> Dictionary:
	if not _rules.has(id):
		return {"name":"", "text":"這裡沒有東西。"}
	var rule: Dictionary = _rules[id]
	var text: String
	if rule.has("duration"):
		text = "%s，持續 %d 秒。" % [rule.text, int(rule.duration)]
	else:
		text = _amount(rule.gold) + " 金幣"
		if int(rule.sand[1]) > 0:
			text += "、" + _amount(rule.sand) + " 鍛砂"
		if rule.has("spawn"):
			text = "危險！開箱會湧出 %d 隻怪，清完才掉寶。" % _count(rule.spawn) + text
	return {"name":rule.name, "text":text}


func _result(ok: bool, text: String, spawn: Dictionary = {}, loot: Dictionary = {}) -> Dictionary:
	return {"ok":ok, "text":text, "spawn":spawn, "loot":loot}


func _reward(id: String) -> Dictionary:
	# 開箱次序不影響同一顆種子的掉落。
	var rng := RandomNumberGenerator.new()
	rng.seed = _room_seed ^ id.hash()
	var out := {}
	for key in ["gold","sand"]:
		var pair: Array = _rules[id][key]
		out[key] = rng.randi_range(int(pair[0]), int(pair[1]))
	return out


func use(id: String) -> Dictionary:
	var summary := info(id)
	if not _rules.has(id):
		return _result(false, summary.text)
	var rule: Dictionary = _rules[id]
	if _used.has(id):
		if _cursed == id:
			return _result(false, "守箱的怪還有 %d 隻。" % _guards)
		return _result(false, "這座神龕已經用過了。" if rule.has("duration") else "箱子已經開過了。")
	_used[id] = true
	if rule.has("duration"):
		_elapsed[id] = 0.0
		return _result(true, summary.text)
	if rule.has("spawn"):
		_cursed = id
		var wave := {}
		for foe in rule.spawn:
			wave[foe] = int(rule.spawn[foe])
		_guards = _count(wave)
		return _result(true, "詛咒解開了！打倒 %d 隻守箱的怪。" % _guards, wave)
	return _result(true, summary.name + "開了。", {}, _reward(id))


## 只在這個箱子生成的怪第一次死亡時呼叫，每隻一次。
func curse_kill() -> Dictionary:
	if _guards <= 0:
		return _result(false, "")
	_guards -= 1
	if _guards > 0:
		return _result(true, "守箱的怪還有 %d 隻。" % _guards)
	var loot := _reward(_cursed)
	_cursed = ""
	return _result(true, "守箱的怪都倒了，快去撿寶。", {}, loot)


## 只算本次跨過的完整週期。長幀可補齊，效果結束時不再多算一擊。
func tick(delta: float) -> Dictionary:
	var out := {"lightning":0, "heal":0, "fire":0}
	if not is_finite(delta) or delta <= 0.0:
		return out
	for id in _elapsed.keys():
		var rule: Dictionary = _rules[id]
		var duration := float(rule.duration)
		var before := float(_elapsed[id])
		var after := minf(before + delta, duration)
		if rule.has("pulse"):
			var p: Dictionary = rule.pulse
			var gap := float(p.interval)
			var n := floori((after + EPS) / gap) - floori((before + EPS) / gap)
			out[p.type] += n * int(p.value)
		if after + EPS >= duration:
			_elapsed.erase(id)
		else:
			_elapsed[id] = after
	return out


func stats() -> Dictionary:
	var out := DEFAULTS.duplicate()
	var seconds := {}
	for id in _elapsed:
		var rule: Dictionary = _rules[id]
		seconds[id] = float(rule.duration) - float(_elapsed[id])
		out.merge(rule.get("stats", {}), true)
	out["seconds"] = seconds
	return out
