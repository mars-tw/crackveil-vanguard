extends RefCounted
## 第四關支線。每間街景使用獨立的局部公尺座標，北方為正 Y。
## keep.r26 同時保存街道進度與配方。戰鬥物件和貼圖不寫入存檔。
const TITLE := "缺了一筆的街"
const REWARD := "灰燼門方"
const Combat := preload("res://r26/combat.gd")
const CELLS := [
	["拓碑攤", "老闆拿紙蓋住碑底。「你瞧，王字少了最底下那一橫，剩個干。」", "b"],
	["殘匾口", "匾額只剩一個「干」。小字寫著「街照王字蓋，缺的那筆，勞煩客人補上。」", "a"],
	["聽雨簷", "屋簷下晾著九張拓紙，每張紙左下角都有個墨疙瘩。", "c"],
	["青墨坊", "學徒指著南邊。「墨在井裡。腳一沾墨，半路可別回頭喔。」", "c"],
	["筆直巷", "老先生用枯枝在地上寫字。「寫橫嘛，從左往右，一口氣拉到底。」", "b"],
	["洗筆亭", "洗筆水順著石縫往南流，到了巷底，整灘水憑空不見了。", "a"],
	["墨井", "鞋底沾滿了墨。井沿刻著「街上沒紙，借你的腳當筆。」", "a"],
	["斷街", "街面磨得發亮。有人拿炭筆補過那一橫，畫到半路就斷了。", "c"],
	["留白巷", "一個空印匣擱在牆根。匣底有字「收筆處，掌簿人候教。」", "b"]
]
const LINKS := [
	{"東": 1, "南": 3}, {"西": 0, "南": 4, "東": 2}, {"西": 1, "南": 5},
	{"北": 0, "南": 6, "東": 4}, {"北": 1, "西": 3, "東": 5, "南": 7}, {"北": 2, "西": 4, "南": 8},
	{"北": 3, "東": 7}, {"西": 6, "北": 4, "東": 8}, {"北": 5, "西": 7}
]
const EXITS := {"北":[0, 6], "東":[9, 0], "南":[0, -6], "西":[-9, 0]}
var _state: Dictionary
var _run: Dictionary
var _issued := ""
var _bound: Node2D
var save: Callable

func _init(state: Dictionary) -> void:
	_state = state
	if not state.get("street") is Dictionary:
		state.street = {"serial": 0, "inside": false, "phase": "new"}
	_run = state.street

func _commit(before: Dictionary) -> bool:
	if not save.is_valid() or save.call() == true:
		return true
	_run.clear()
	_run.merge(before)
	return false

func enter(stage: int) -> bool:
	if stage != 4 or not _state.get("street_open", false):
		return false
	if _run.inside:
		return true
	var before := _run.duplicate(true)
	if _run.phase in ["new", "paid"]:
		_run.merge({"serial": int(_run.serial) + 1, "phase": "walk", "at": 1,
			"seen": [1], "ink": 0, "battle": 0, "spawn": [4.0, 0.0]}, true)
		_run.erase("hp")
	elif _run.phase == "fight":
		# 暫離後舊場景遲到的死亡事件不能結算新場景。
		_run.battle = int(_run.battle) + 1
	_run.inside = true
	return _commit(before)

func leave() -> bool:
	if not _run.inside:
		return false
	var before := _run.duplicate(true)
	_run.inside = false
	if not _commit(before):
		return false
	_issued = ""
	_bound = null
	return true

func view() -> Dictionary:
	if not _run.inside:
		return {}
	var cell := int(_run.at)
	var line := str(CELLS[cell][1])
	var doors := {}
	if _run.phase == "walk":
		for direction in LINKS[cell]:
			doors[direction] = EXITS[direction].duplicate()
		if int(_run.ink) == 2:
			line = "鞋底拖出半道橫墨，身後的石板終於接上了。"
	elif _run.phase == "fight":
		line = "印匣啪地合上。掌簿人瞪著你。「這一筆，我可沒記在帳上！」"
	else:
		line = "掌簿人嘆了口氣。「這筆算我的。」你拿到了灰燼門方一份。"
	var visited := []
	for index in _run.seen:
		var i := int(index)
		visited.append({"name": CELLS[i][0], "grid": [i % 3, floori(i / 3.0)]})
	return {"title": TITLE, "name": CELLS[cell][0], "text": line, "phase": _run.phase,
		"tile": "res://r21/paint/04%s.webp" % CELLS[cell][2], "exits": doors,
		"visited": visited, "home": "回水晶叢林"}

## 路口點選與步行共用這個轉場。沾墨後一旦走岔，再回墨井便可重新落筆。
func move(direction: String) -> bool:
	if not _run.inside or _run.phase != "walk":
		return false
	var here := int(_run.at)
	if not LINKS[here].has(direction):
		return false
	var before := _run.duplicate(true)
	var dest := int(LINKS[here][direction])
	_run.at = dest
	if not _run.seen.has(dest):
		_run.seen.append(dest)
	if dest == 6:
		_run.ink = 1
	elif here == 6 and dest == 7 and int(_run.ink) == 1:
		_run.ink = 2
	elif here == 7 and dest == 8 and int(_run.ink) == 2:
		_run.phase = "fight"
		_run.battle = 1
	else:
		_run.ink = 0
	return _commit(before)

## 走到出口時切換街景，並將隊長移到對面入口內側，避免落地立即走回去。
func walk_to(local: Vector2) -> Dictionary:
	if not _run.inside or _run.phase != "walk":
		return {}
	for direction in LINKS[int(_run.at)]:
		var xy: Array = EXITS[direction]
		var door := Vector2(xy[0], xy[1])
		if local.distance_squared_to(door) <= 1.44 and move(direction):
			return {"room": view(), "arrival": -door + door.normalized() * 2.0}
	return {}

func _id() -> String:
	return "street/%d/%d" % [int(_run.serial), int(_run.battle)]

func _active(id: String) -> bool:
	return _run.inside and _run.phase == "fight" and id == _issued and id == _id()

func encounter() -> Dictionary:
	if not _run.inside or _run.phase != "fight":
		return {}
	_issued = _id()
	var spec := {"id": _issued, "name": "漏一筆", "role": "掌簿人", "kind": "r9_e01_mantis",
		"skill": 1, "hp_scale": 3.2, "at": _run.spawn.duplicate()}
	if _run.has("hp"):
		spec.health = float(_run.hp)
	return spec

func checkpoint(id: String, hp: float, at: Vector2) -> bool:
	if not _active(id) or not is_finite(hp) or hp <= 0.0 or not at.is_finite():
		return false
	var before := _run.duplicate(true)
	_run.hp = hp
	_run.spawn = [at.x, at.y]
	return _commit(before)


func spawn(game, origin := Vector2.ZERO) -> Node2D:
	var spec := encounter()
	if spec.is_empty():
		return null
	if is_instance_valid(_bound):
		return _bound
	var at: Vector2 = origin + Vector2(spec.at[0], spec.at[1])
	game._spawn([spec.kind, game.room.keep_inside(at, 1.28), "field", game.clock, -1])
	_bound = game.foes.back()
	_bound.set_meta("street26", spec.id)
	Combat.new().attach(game, _bound, spec)
	if spec.has("health"):
		_bound.hp = clampf(spec.health, 0.01, _bound.hp_max)
	return _bound

func on_death(foe: Node2D) -> bool:
	if not is_instance_valid(foe) or foe != _bound or foe.alive:
		return false
	return defeated(str(foe.get_meta("street26", "")))

## 僅從對應敵人的死亡回呼進入。結算與配方在同一份 keep 內一次儲存。
func defeated(id: String) -> bool:
	if not _active(id):
		return false
	if not _state.has("items"):
		_state.items = {}
	var before := _run.duplicate(true)
	var previous = _state.items.get(REWARD)
	_state.items[REWARD] = int(_state.items.get(REWARD, 0)) + 1
	_run.phase = "paid"
	_run.erase("hp")
	if not _commit(before):
		if previous == null:
			_state.items.erase(REWARD)
		else:
			_state.items[REWARD] = previous
		return false
	_issued = ""
	return true
