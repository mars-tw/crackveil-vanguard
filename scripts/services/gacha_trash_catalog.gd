extends RefCounted

const N_PREFIX: Array[String] = [
	"生鏽", "過期", "裂開", "殘破", "鬆脫", "歪斜", "沒電", "空心", "焦黑", "單隻",
	"破洞", "卡住", "模糊", "碎裂", "折斷", "起球", "退色", "微溫", "沾灰", "壓扁",
]
const N_NOUN: Array[String] = [
	"螺絲", "護目鏡", "戰靴", "手套", "齒輪", "指南針", "晶石", "胸針", "吊墜", "藥瓶",
	"電池", "天線", "地圖", "徽章", "哨子", "透鏡", "護符", "指環", "羽飾", "海螺",
	"鐵盾", "星盤", "能源盒", "腰包", "護腕", "護膝", "頭盔", "折刀", "鐵絲", "石板",
]

const R_PREFIX: Array[String] = [
	"二手", "修補", "拼裝", "舊式", "備用", "改造", "試作", "倉庫",
]
const R_NOUN: Array[String] = [
	"戰術腰包", "脈衝電池", "雷射透鏡", "星圖殘頁", "金屬護胸", "冷卻核心",
	"訓練木劍", "訊號天線", "磁力護扣", "夜視護鏡", "增壓護腕", "備用戰靴",
	"工兵扳手", "斥候羅盤", "補給鐵盒", "裂隙樣本", "防震護膝", "半成符石",
	"見習偵察兵", "實習補給兵", "加班工兵", "迷路斥候", "見習牧者", "後勤學徒",
]

static var _cache: Array[Dictionary] = []

static func all_items() -> Array[Dictionary]:
	if not _cache.is_empty():
		return _cache.duplicate(true)
	var stats: Array[String] = ["damage", "max_hp", "move_speed", "pickup"]
	for i in range(60):
		var st: String = stats[i % stats.size()]
		var nm: String = "%s的%s" % [N_PREFIX[i % N_PREFIX.size()], N_NOUN[i % N_NOUN.size()]]
		var item: Dictionary = {
			"id": "trash_n_%02d" % (i + 1),
			"category": "trash",
			"name": nm,
			"rarity": "N",
			"desc": "裂隙撿到的趣味小廢物（圖鑑收藏＋微幅數值）",
		}
		if st == "pickup":
			item["pickup"] = 4.0
		else:
			item[st] = 0.01
		_cache.append(item)
	for i in range(24):
		var st: String = stats[i % stats.size()]
		var nm: String = "%s%s" % [R_PREFIX[i % R_PREFIX.size()], R_NOUN[i]]
		var item: Dictionary = {
			"id": "trash_r_%02d" % (i + 1),
			"category": "trash",
			"name": nm,
			"rarity": "R",
			"desc": "前哨倉庫翻出的二手雜物（圖鑑收藏＋些微加成）",
		}
		if st == "pickup":
			item["pickup"] = 8.0
		else:
			item[st] = 0.02
		_cache.append(item)
	return _cache.duplicate(true)
