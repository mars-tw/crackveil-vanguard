extends RefCounted

const MODES := ["多", "少", "關"]
const WAIT_SECONDS := 20 * 60
const PRICE := 10
var _s: Dictionary

func _init(state: Dictionary) -> void:
	if not state.get("hints") is Dictionary:
		state.hints = {}
	_s = state.hints
	if _s.get("mode") not in MODES:
		_s.mode = "少"
	for key in ["inside", "seconds", "bought", "solved"]:
		if not _s.get(key) is Dictionary:
			_s[key] = {}

func mode() -> String:
	return _s.mode

func set_mode(value: String) -> bool:
	if value not in MODES:
		return false
	if value != mode():
		_s.mode = value
		_s.inside.clear()
	return true


func objective(stage: int, door: Dictionary) -> String:
	var guided := stage == 1 or mode() == "多"
	if door.ready:
		return "鑰匙齊了，走到王門前挑戰首領。" if guided else "進王門，挑戰首領。"
	if int(door.awake) > int(door.have):
		var zone := str(door.get("zone", ""))
		if zone != "" and (guided or (stage == 2 and mode() != "關")):
			return "去%s打倒守鑰者，拿鑰匙。" % zone
		return "打倒守鑰者，還缺 %d 塊鑰匙。" % (int(door.need) - int(door.have))
	if stage == 1 and int(door.energy) == 0:
		return "靠近怪物就會自動打，集能量引出守鑰者。"
	if guided or stage == 2:
		return "打怪集能量，引出帶鑰匙的守鑰者。"
	return "打怪集能量，引出守鑰者。"

func status(door: Dictionary) -> String:
	if door.ready:
		return "王門已開"
	return "能量 %d%%　鑰匙 %d／%d" % [int(door.energy), int(door.have), int(door.need)]

## 探索中取代 field.guide 的舊箭頭、王冠和滿能量演出，戰鬥中的招式預警仍由主程式顯示。
func guide(energy: RefCounted, stage: int, door: Dictionary) -> void:
	energy.target = Vector2.INF
	energy.boss_at = Vector2.INF
	energy.flash = 0.0
	energy.hint = objective(stage, door)

## 只收 world.visited，不把 world.seen 或尚未到過的王房帶進縮圖。
## 傳聞是供側欄輪讀的短句，和地圖節點分開，拒收帶位置的物件。
func atlas(visited: Dictionary, rumours: Array = []) -> Dictionary:
	var known := {}
	for key in visited:
		if visited[key] and str(key).is_valid_int() and int(key) >= 0:
			known[int(key)] = true
	var lines: Array[String] = []
	var cap := 0 if mode() == "關" else (3 if mode() == "多" else 1)
	for entry in rumours:
		if lines.size() >= cap:
			break
		if entry is String:
			var line := str(entry).strip_edges()
			if not line.is_empty() and line not in lines:
				lines.append(line)
	return {"visited": known, "rumours": lines}

## id 每處各自固定。跨過外緣一公尺才重新待命，避免在邊界走動時一直閃或重播。
func near(id: String, metres: float, trace: String) -> Dictionary:
	if id.is_empty() or mode() == "關" or _s.solved.has(id):
		return {}
	var radius := 4.0 if mode() == "多" else 2.25
	if metres >= radius + 1.0:
		_s.inside.erase(id)
	if metres < 0 or not is_finite(metres) or metres > radius or _s.inside.has(id):
		return {}
	_s.inside[id] = true
	return {"sound": "bell_small", "light": 0.48, "trace": trace}

func play_near(game: Node2D, id: String, at: Vector2, trace: String) -> Dictionary:
	var cue := near(id, game.hero.spot.distance_to(at), trace)
	if not cue.is_empty():
		var audio := game.get_node_or_null("/root/AudioDirector")
		if audio != null:
			audio.play(cue.sound, -12.0)
		game.fx.pool(at, cue.light, Color(0.94, 0.77, 0.48, 0.46), 0.65)
		if not trace.is_empty():
			game.fervor.message(trace, 1.8)
	return cue

## 初見線索時登記。之後只傳實際遊玩秒數，暫停、離線、過場與村內待機不計。
func focus(id: String, active_seconds: float = 0.0) -> void:
	if id.is_empty() or _s.solved.has(id) or _s.bought.has(id):
		return
	if active_seconds < 0 or not is_finite(active_seconds):
		return
	_s.seconds[id] = minf(WAIT_SECONDS, float(_s.seconds.get(id, 0)) + active_seconds)

func solve(id: String) -> void:
	if id.is_empty():
		return
	_s.solved[id] = true
	_s.seconds.erase(id)
	_s.inside.erase(id)

func offer(id: String) -> Dictionary:
	var left := ceili(maxf(0, WAIT_SECONDS - float(_s.seconds.get(id, 0))))
	var owned: bool = _s.bought.has(id)
	var available: bool = _s.seconds.has(id) and left == 0 and not _s.solved.has(id) and not owned
	var text := ""
	if owned:
		text = _s.bought[id]
	elif available:
		text = "聽旅人說一句線索，花 %d 金幣，買過可以免費再聽。" % PRICE
	return {"available": available, "price": 0 if owned else PRICE, "owned": owned,
		"remaining": 0 if owned else left, "text": text}

## 顯示 offer 後由玩家確認才呼叫。扣款與線索同一次修改，呼叫端將角色與錢包一起存檔。
func buy(id: String, purse: Dictionary, in_village: bool, clue: String) -> Dictionary:
	var out := offer(id)
	out.paid = 0
	if not in_village:
		out.text = "旅人在村裡。"
	elif out.owned or not out.available:
		return out
	elif clue.strip_edges().is_empty():
		out.text = "這件事，我還沒打聽到。"
	elif int(purse.get("gold", 0)) < PRICE:
		out.text = "少了 %d 金幣，先留著吧。" % (PRICE - int(purse.get("gold", 0)))
	else:
		purse.gold -= PRICE
		_s.bought[id] = clue.strip_edges()
		_s.seconds.erase(id)
		out = offer(id)
		out.paid = PRICE
	return out
