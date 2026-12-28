extends RefCounted
## 建立於 Ears._ready 內 AudioDirector.load_set 之後。只在主執行緒呼叫。
const BANK := "res://audio/sfx/r17/bank.json"
var _director
var _catalog: Dictionary
var _index: Dictionary
var _owned: Dictionary = {}

func _init(director) -> void:
	_director = director
	var data: Dictionary = (load(BANK) as JSON).data
	_catalog = data["sfx"]
	_index = data["routes"]

func resolve(group: String, id: String, action: String = "") -> String:
	var routes: Dictionary = _index.get(group, {})
	var row: Dictionary = routes.get(id, {})
	return str(row.get(action, ""))

func warm(group: String, id: String) -> int:
	var routes: Dictionary = _index.get(group, {})
	var row: Dictionary = routes.get(id, {})
	var count := 0
	for key: String in row.values():
		if _mount(key):
			count += 1
	return count

func _mount(key: String) -> bool:
	if key.is_empty() or not _catalog.has(key):
		return false
	if _director._streams.has(key):
		return true
	var spec: Dictionary = _catalog[key]
	var streams: Array[AudioStream] = []
	for filename: String in spec["files"]:
		var clip := load("res://audio/sfx/" + filename) as AudioStream
		if clip == null:
			return false
		streams.append(clip)
	if streams.is_empty():
		return false
	_director._set.sfx[key] = spec
	_director._streams[key] = streams
	_owned[key] = true
	return true

func play(group: String, id: String, action: String = "", db: float = 0.0) -> bool:
	var key := resolve(group, id, action)
	if not _mount(key):
		return false
	_director.play(key, db)
	return true

func release_room() -> void:
	# 播放中的播放器保有 AudioStream，不切斷殘響，也不修改舊音效和配樂。
	for key: String in _owned:
		_director._streams.erase(key)
		_director._set.sfx.erase(key)
		_director._when.erase(key)
		_director._last.erase(key)
	_owned.clear()
