extends RefCounted

## R94C：金幣強化（局外用金幣強化隊伍）。金幣原本只在局內商亭花（8～28、召喚 80／120），
## 每局卻賺幾千到兩萬，幾萬金幣花不掉。這裡給三條小幅度的永久強化，價格每級 ×1.25。
## 加成和天賦一樣併進 MetaProgress.get_relic_bonuses() 的總表（相加，不另外相乘），
## 再由既有的生命倍率、傷害倍率、拾取加成套到隊伍，總上限照舊（生命 ×4.0、傷害 ×5.5、拾取 +260）。

const MAX_LEVEL := 20
const PRICE_GROWTH := 1.25

const TRACKS: Array[Dictionary] = [
	{
		"id": "gold_hp",
		"name": "隊伍生命",
		"stat": "max_hp",
		"per_level": 0.015,
		"base_cost": 300,
		"icon": "res://assets/art/r111/icons/up_hp.webp",
		"desc": "全隊最大生命",
	},
	{
		"id": "gold_attack",
		"name": "隊伍攻擊",
		"stat": "damage",
		"per_level": 0.01,
		"base_cost": 400,
		"icon": "res://assets/art/r111/icons/up_damage.webp",
		"desc": "全隊傷害",
	},
	{
		"id": "gold_pickup",
		"name": "拾取範圍",
		"stat": "pickup",
		"per_level": 3.0,
		"base_cost": 200,
		"icon": "res://assets/art/r111/icons/up_pickup.webp",
		"desc": "撿經驗和寶物的距離",
	},
]


static func all_tracks() -> Array[Dictionary]:
	return TRACKS.duplicate(true)


static func track(track_id: String) -> Dictionary:
	for t in TRACKS:
		if str(t.id) == track_id:
			return t.duplicate(true)
	return {}


## 從 current_level 升到下一級要付的金幣（四捨五入到 10）。已滿級回傳 0。
static func cost(track_id: String, current_level: int) -> int:
	var t := track(track_id)
	if t.is_empty() or current_level >= MAX_LEVEL:
		return 0
	var raw := float(t.base_cost) * pow(PRICE_GROWTH, float(maxi(0, current_level)))
	return int(round(raw / 10.0)) * 10


## 某一條在 level 級時的加成數值（生命、攻擊是比例，拾取是距離）。
static func effect(track_id: String, level: int) -> float:
	var t := track(track_id)
	if t.is_empty():
		return 0.0
	return float(t.per_level) * float(clampi(level, 0, MAX_LEVEL))


static func cap(track_id: String) -> float:
	return effect(track_id, MAX_LEVEL)


## 給玩家看的加成文字：「+4.5%」「+9」。
static func effect_text(track_id: String, level: int) -> String:
	var t := track(track_id)
	if t.is_empty():
		return ""
	var value := effect(track_id, level)
	if str(t.stat) == "pickup":
		return "+%d" % int(round(value))
	var pct := value * 100.0
	if absf(pct - round(pct)) < 0.001:
		return "+%d%%" % int(round(pct))
	return "+%.1f%%" % pct


static func total_cost(track_id: String) -> int:
	var sum := 0
	for lv in range(MAX_LEVEL):
		sum += cost(track_id, lv)
	return sum


## 和天賦樹 aggregate_bonuses 同一種格式，讓 get_relic_bonuses() 直接加進總表。
static func aggregate_bonuses(levels: Dictionary) -> Dictionary:
	var out := {"max_hp": 0.0, "damage": 0.0, "pickup": 0.0}
	for t in TRACKS:
		var lv := clampi(int(levels.get(str(t.id), 0)), 0, MAX_LEVEL)
		if lv <= 0:
			continue
		out[str(t.stat)] = float(out[str(t.stat)]) + float(t.per_level) * float(lv)
	return out


## 金幣數字加千分位：29131 → 「29,131」。
static func format_gold(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if amount < 0 else "") + out
