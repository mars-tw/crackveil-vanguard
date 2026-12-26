extends RefCounted

# Each path owns its own allocation. Only first clears expand the shared budget.
const STAGES := preload("res://scripts/services/stage_catalog.gd")
const ART := preload("res://assets/art/r101/paths.png")
const ROLES := ["captain", "necromancer", "storm"]
const TREE := {
	"captain": [
		["破陣", ["鋒刃", "迎擊追加劍氣"], ["追斬", "劍氣可再命中兩人"], ["斷界", "劍氣對菁英與首領造成雙倍傷害"]],
		["守誓", ["鐵壁", "攻擊時每六秒獲得護盾"], ["回春", "取得護盾時回復 3% 生命"], ["反震", "取得護盾時震擊身邊敵人"]]],
	"necromancer": [
		["亡靈軍團", ["雙生", "多召喚一名守靈"], ["急襲", "守靈攻擊間隔縮短 25%"], ["冥將", "再召喚一名持刃守靈，攻擊可波及周圍"]],
		["幽火契約", ["攝魂", "守靈每四次命中回復 2% 生命"], ["魂爆", "攝魂時引爆目標周圍的敵人"], ["夜行", "魂爆門檻降到三次，並替隊長加盾"]]],
	"storm": [
		["天雷", ["分流", "閃電多跳一次"], ["電弧", "連鎖距離增加 60"], ["雷暴", "最後一擊在落點引爆雷電"]],
		["疾電", ["蓄電", "連鎖閃電冷卻縮短至 1.6 秒"], ["閃擊", "首擊傷害增加 40%"], ["過載", "閃電每跳保留 90% 傷害"]]]
}
const SETS := [
	["冥月", "守靈與職業技能傷害提高 15%", "每四次職業命中釋放月刃"],
	["燼雷", "主印冷卻縮短 20%", "主印發動時追加焰爆"],
	["潮生", "每六秒攻擊可獲得潮盾", "獲得潮盾時回復 5% 生命"]
]
const DROPS := {
	"moon":[0,"月牙骨冠"],"garden":[0,"荊棘魂戒"],"ember":[0,"緋焰祭袍"],
	"storm":[1,"雷翼劍環"],"frost":[1,"霜晶護腕"],"veil":[1,"帷幕戰靴"],
	"dunes":[2,"曜砂之心"],"tide":[2,"歌后珊瑚"],"bloom":[2,"月華披風"],
	"forge":[3,"時輪聖印"]
}

static func portrait(role: String) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = ART
	texture.region = Rect2(maxi(0, ROLES.find(role)) * 512 + 2, 36, 508, 508)
	return texture

static func points(owned: Dictionary) -> int:
	var count := owned.size()
	return int(count >= 1) + int(count >= 2) + int(count >= 3) + int(count >= 5) + int(count >= 8)

static func budget(data: Dictionary) -> int:
	return maxi(points(data.pieces), clampi(int(data.get("legacy",0)),0,5))

static func count_set(owned: Dictionary, group: int) -> int:
	var n := 0
	for key in owned:
		if DROPS.has(key) and DROPS[key][0] == group:
			n += 1
	return n

static func clean(value: Variant) -> Dictionary:
	var data := {"ranks": {}, "pieces": {}, "set_id": 0, "legacy": 0}
	if not value is Dictionary:
		return data
	if value.get("pieces") is Dictionary:
		for key in DROPS:
			var rank := clampi(str(value.pieces.get(key, 0)).to_int(), 0, 3)
			if rank > 0:
				data.pieces[key] = rank
	data.set_id = clampi(str(value.get("set_id", 0)).to_int(), 0, 2)
	# Preserve previously allocated points even when an old player refunds.
	if value.has("legacy"):
		data.legacy = clampi(str(value.legacy).to_int(),0,5)
	elif value.get("ranks") is Dictionary:
		var n: int = data.pieces.size()
		var old_limit := 2 + int(n>=1) + int(n>=3) + int(n>=6)
		for role in ROLES:
			var pair: Variant = value.ranks.get(role)
			if pair is Array and pair.size()==2:
				var spent := clampi(str(pair[0]).to_int(),0,3) + clampi(str(pair[1]).to_int(),0,3)
				data.legacy = maxi(data.legacy, mini(spent,old_limit))
	if value.get("ranks") is Dictionary:
		for role in ROLES:
			var ranks: Variant = value.ranks.get(role)
			if ranks is Array and ranks.size() == 2:
				var a := clampi(str(ranks[0]).to_int(), 0, mini(3,budget(data)))
				data.ranks[role] = [a, clampi(str(ranks[1]).to_int(), 0, mini(3, budget(data) - a))]
	return data

static func loadout(data: Dictionary, role: String) -> Dictionary:
	var group := int(data.set_id)
	var level := 0
	for key in data.pieces:
		if DROPS[key][0] == group or key == "forge":
			level += int(data.pieces[key])
	return {"ranks": data.ranks.get(role, [0, 0]).duplicate(), "group": group,
		"pieces": count_set(data.pieces, group), "power": 1.0 + 0.02 * level}
