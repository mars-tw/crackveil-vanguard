extends RefCounted
## 只修改呼叫端傳入的 keep 和 wardrobe.purse，兩者由主遊戲一次存檔。
const Catalog := preload("res://r8/catalog.gd")
var _d: Dictionary
var _purse: Dictionary
var _calendar: Callable
var _match: Dictionary = {}

func _init(keep: Dictionary, purse: Dictionary, calendar := Callable()) -> void:
	_purse = purse
	_calendar = calendar
	if not keep.has("r8"):
		keep.r8 = {}
	_d = keep.r8
	_d.merge({
		"version": 1, "serial": 0, "day": -1, "week": -1,
		"board": [], "previous": [], "run": 0, "floor": 1, "ms": 0,
		"best": 0, "damage": 0, "claimed": 0, "bank": {"gold": 0, "sand": 0, "count": 0},
		"peak": 0, "jobs": [], "coop": 0, "title": "", "legacy": {}
	})
	_roll()

# 以手機本地年月日建日序，避免夏令時間、跨年週數與時區影響排序。
func _roll() -> void:
	if not _match.is_empty():
		return
	var date: String = _calendar.call() if _calendar.is_valid() else Time.get_date_string_from_system(false)
	var day := floori(Time.get_unix_time_from_datetime_string(date + "T00:00:00") / 86400.0)
	if day <= int(_d.day):
		return
	var monday := day - posmod(day + 3, 7) # 1970-01-01 週四
	if monday != int(_d.week):
		_d.previous = _d.board if monday == int(_d.week) + 7 else []
		_d.board = []
		_d.week = monday
		_restart()
	_bank_rewards()
	_d.damage = 0
	_d.claimed = 0
	_d.day = day

func _restart() -> void:
	_d.floor = 1
	_d.run = 0
	_d.ms = 0

func _pay(gold: int, sand: int) -> void:
	_purse.gold = int(_purse.get("gold", 0)) + gold
	_purse.sand = int(_purse.get("sand", 0)) + sand

func _begin(kind: String, job: String, info: Dictionary) -> Dictionary:
	if not job in Catalog.JOBS or not _match.is_empty():
		return {"ok": false, "token": 0}
	_d.serial = int(_d.serial) + 1
	_match = {"kind": kind, "job": job, "token": _d.serial}
	info.token = _d.serial
	info.ok = true
	return info

func _valid(kind: String, token: int) -> bool:
	return _match.get("kind") == kind and token == int(_match.token)

func floor_info() -> Dictionary:
	_roll()
	return Catalog.depth(int(_d.floor))

func start_floor(job: String) -> Dictionary:
	return _begin("floor", job, floor_info())

func finish_floor(token: int, won: bool, elapsed_ms: int) -> Dictionary:
	if not _valid("floor", token):
		return {"ok": false, "floor": 0, "gold": 0, "sand": 0}
	var result := floor_info()
	result.ok = true
	result.won = won
	if won:
		if int(_d.run) == 0:
			_d.run = token
		_d.ms = int(_d.ms) + maxi(1, elapsed_ms)
		_d.best = maxi(int(_d.best), int(result.floor))
		_rank({"run": _d.run, "floor": result.floor, "job": _match.job, "ms": _d.ms})
		_pay(result.gold, result.sand)
		_d.floor = int(result.floor) + 1
	else:
		result.gold = 0
		result.sand = 0
		_restart()
	_match.clear()
	_roll()
	return result

# 每趟保留最深一層；再挑戰會另起一筆。排名時間是整趟通關毫秒數。
func _rank(row: Dictionary) -> void:
	var rows: Array = _d.board
	for i in rows.size():
		if int(rows[i].run) == int(row.run):
			rows.remove_at(i)
			break
	rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.floor) != int(b.floor):
			return int(a.floor) > int(b.floor)
		if int(a.ms) != int(b.ms):
			return int(a.ms) < int(b.ms)
		return int(a.run) < int(b.run))
	if rows.size() > Catalog.RANK_LIMIT:
		rows.pop_back()

func board(previous := false) -> Array:
	_roll()
	return (_d.previous if previous else _d.board).duplicate(true)

func _bank_rewards() -> void:
	# 跨日與手動領取共用同一個檔位指標。昨天解鎖未領的獎勵保留到下次領。
	var bank: Dictionary = _d.bank
	for i in range(int(_d.claimed), Catalog.TIERS.size()):
		var tier: Dictionary = Catalog.TIERS[i]
		if int(tier.goal) > int(_d.damage):
			break
		bank.gold = int(bank.gold) + int(tier.gold)
		bank.sand = int(bank.sand) + int(tier.sand)
		bank.count = int(bank.count) + 1
		_d.claimed = i + 1

func boss_info() -> Dictionary:
	_roll()
	var boss: Dictionary = Catalog.BOSSES[posmod(int(_d.day), Catalog.BOSSES.size())].duplicate()
	boss.damage = int(_d.damage)
	boss.carried = int(_d.bank.count)
	boss.ready = boss.carried
	boss.tiers = Catalog.TIERS.duplicate(true)
	for i in boss.tiers.size():
		var tier: Dictionary = boss.tiers[i]
		tier.claimed = i < int(_d.claimed)
		if not tier.claimed and int(tier.goal) <= int(boss.damage):
			boss.ready += 1
	return boss

func start_boss(job: String) -> Dictionary:
	return _begin("boss", job, boss_info())

func finish_boss(token: int, damage: int) -> Dictionary:
	if not _valid("boss", token):
		return {"ok": false, "damage": 0}
	if damage > 0:
		_d.damage = int(_d.damage) + damage
		_d.peak = maxi(int(_d.peak), int(_d.damage))
		if not _match.job in _d.jobs:
			_d.jobs.append(_match.job)
	var result := {"ok": true, "damage": int(_d.damage), "dealt": maxi(0, damage)}
	_match.clear()
	_roll()
	return result

func claim_boss() -> Dictionary:
	_roll()
	_bank_rewards()
	var bank: Dictionary = _d.bank
	var gold := int(bank.gold)
	var sand := int(bank.sand)
	var count := int(bank.count)
	if count > 0:
		_pay(gold, sand)
		_d.bank = {"gold": 0, "sand": 0, "count": 0}
	return {"ok": count > 0, "gold": gold, "sand": sand, "count": count}

# 僅由協力結算成功事件呼叫；重複封包不改變結果。
func confirm_coop() -> void:
	_d.coop = 1

# o 為主程式 old_save.gd 的實例，沿用它已讀取的合法備份與欄位型別檢查。
func import_legacy(o: RefCounted) -> bool:
	if o == null or not _d.legacy.is_empty() or o.m == null:
		return false
	var worn: String = o.get_("r76.equipped_title_id", "title_vanguard_rookie")
	var ids: Array = o.get_("r76.unlocked_titles", []).duplicate()
	if not "title_vanguard_rookie" in ids:
		ids.append("title_vanguard_rookie")
	_d.legacy = {
		"titles": ids, "worn": worn, "dungeon": o.num("r56.dungeon_best_floor"),
		"spire": o.num("r58.spire_best_floor"), "boss": o.num("r57.world_boss_clears"),
		"scores": o.get_("r57.world_boss_best_score", {}).duplicate(true),
	}
	if _d.title == "" and worn in ids and Catalog.VETERAN.has(worn):
		_d.title = worn
	return true

func legacy_info() -> Dictionary:
	return _d.legacy.duplicate(true)

func achievements() -> Array:
	var rows: Array = Catalog.FEATS.duplicate(true)
	for feat in rows:
		var n: int = _d.jobs.size() if feat.key == "jobs" else int(_d[feat.key])
		feat.count = mini(n, int(feat.goal))
		feat.unlocked = n >= int(feat.goal)
		feat.equipped = feat.unlocked and feat.id == _d.title
	for id in Catalog.VETERAN:
		if id in _d.legacy.get("titles", []):
			rows.append({
				"id": id, "name": "老隊長的勳章", "title": Catalog.VETERAN[id],
				"desc": "從舊版帶回的稱號", "count": 1, "goal": 1,
				"unlocked": true, "equipped": id == _d.title
			})
	return rows

func equip(id: String) -> bool:
	if id == "":
		_d.title = ""
		return true
	for feat in achievements():
		if feat.id == id and feat.unlocked:
			_d.title = id
			return true
	return false

func title() -> String:
	for feat in achievements():
		if feat.equipped:
			return feat.title
	return ""
