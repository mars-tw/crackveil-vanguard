extends RefCounted

## Finite biome commissions. Progress is the best result of one formal sortie,
## never a sum of repeated settlement snapshots or a wall-clock daily grind.
const STAGES := preload("res://scripts/services/stage_catalog.gd")
const MISSIONS: Array[Dictionary] = [
	{"id":"moon_field","stage_id":"moon","name":"空庭重連","description":"一場裡封好兩座封印石。","metric":"seals","target":2,"reward":200,"lore":"石碑重新接上巡防路線，失散的小隊有了集合點。"},
	{"id":"moon_mastery","stage_id":"moon","name":"不破的陣線","description":"三座封印石都封好，隊長一次都沒被守衛打中，並通關蒼月空庭。","metric":"clean_seals","target":1,"reward":400,"bonus_cores":1,"lore":"現在空庭的人都說，站到先鋒隊後面就不會有事。"},
	{"id":"garden_field","stage_id":"garden","name":"識破荊棘","description":"單次出擊避過至少兩次藤蔓纏繞，全隊無人被纏。","metric":"clean_vines","target":2,"reward":200,"lore":"斥候記下藤蔓多久收緊一次，抄了一份貼在出發口。"},
	{"id":"garden_mastery","stage_id":"garden","name":"花園通行線","description":"遭遇至少兩次藤蔓後無人被纏，完成花園通關。","metric":"garden_clear","target":1,"reward":400,"bonus_cores":1,"lore":"新步道繞開狼窩，採藥的人終於走得過去了。"},
	{"id":"ember_field","stage_id":"ember","name":"穿過火環","description":"單次出擊讓全隊完整避過兩道火環。","metric":"ember_clean","target":2,"reward":200,"lore":"熔庭哪條路不會被燒到，這次總算整條標出來了。"},
	{"id":"ember_mastery","stage_id":"ember","name":"熔庭救援線","description":"遭遇至少兩道火環且全隊未被火環命中，完成通關。","metric":"ember_clear","target":1,"reward":400,"bonus_cores":1,"lore":"受困工匠留下的工具，先鋒隊扛回來了。"},
	{"id":"storm_field","stage_id":"storm","name":"導走雷流","description":"一場裡躲過兩次雷柱落雷。","metric":"storm_grounded","target":2,"reward":200,"lore":"斷橋旁的避雷設施恢復運作。"},
	{"id":"storm_mastery","stage_id":"storm","name":"浮島復航","description":"一場裡躲過三次雷柱落雷，並通關雷霆浮島。","metric":"storm_clear","target":1,"reward":480,"bonus_cores":1,"lore":"浮島之間再次亮起航標。"},
	{"id":"frost_field","stage_id":"frost","name":"辨出冰隙","description":"單次出擊讓全隊完整避過兩道冰牆。","metric":"frost_clean","target":2,"reward":200,"lore":"冰上走得過去的路口，都插了暖色的旗子。"},
	{"id":"frost_mastery","stage_id":"frost","name":"聖域暖路","description":"遭遇至少兩道冰牆且無人被命中，完成聖域通關。","metric":"frost_clear","target":1,"reward":480,"bonus_cores":1,"lore":"困在冰原的人，跟著旗子一個一個走出來了。"},
	{"id":"veil_field","stage_id":"veil","name":"長槍底下走過來","description":"一場裡躲過兩次黑影長槍。","metric":"veil_blocked","target":2,"reward":200,"lore":"現在地上一發紫光，大家不用喊就自己散開了。"},
	{"id":"veil_mastery","stage_id":"veil","name":"王庭護送","description":"躲過至少兩次黑影長槍、沒有人被刺中，並通關帷幕王庭。","metric":"veil_clear","target":1,"reward":480,"bonus_cores":1,"lore":"王庭裡還活著的人，沿著先鋒隊站的線走了出來。"},
	{"id":"dunes_field","stage_id":"dunes","name":"讀懂砂紋","description":"一場裡躲過兩次王陵石印。","metric":"sand_solved","target":2,"reward":200,"lore":"王陵地上那些砂紋，總算有人看懂在寫什麼了。"},
	{"id":"dunes_mastery","stage_id":"dunes","name":"王陵測繪","description":"一場裡躲過三次王陵石印，並通關曜砂王陵。","metric":"dunes_clear","target":1,"reward":540,"bonus_cores":1,"lore":"地圖上多畫了一條路，走到底是日晷。"},
	{"id":"tide_field","stage_id":"tide","name":"避開大浪","description":"一場裡躲過兩次大浪。","metric":"tide_matched","target":2,"reward":200,"lore":"歌者把浪來的節拍編成口令，全隊都會喊了。"},
	{"id":"tide_mastery","stage_id":"tide","name":"遺都回聲","description":"一場裡躲過三次大浪，並通關珊潮遺都。","metric":"tide_clear","target":1,"reward":540,"bonus_cores":1,"lore":"沉在水裡的鐘樓又響了，這次聽得很清楚。"},
	{"id":"bloom_field","stage_id":"bloom","name":"先砍月花","description":"一場裡砍掉兩朵月花。","metric":"bloom_cut","target":2,"reward":200,"lore":"怪一直回血，原來就是這幾朵月花害的。"},
	{"id":"bloom_mastery","stage_id":"bloom","name":"靈森休養","description":"砍掉至少兩朵月花、一次都沒讓怪回血，並通關月華靈森。","metric":"bloom_clear","target":1,"reward":600,"bonus_cores":1,"lore":"這次的花開在空地上，旁邊沒有人受傷。"},
	{"id":"forge_field","stage_id":"forge","name":"工坊集結","description":"單次出擊讓至少五名隊員加入小隊。","metric":"squad_total","target":5,"reward":200,"lore":"會打的、會修的都到工坊碰頭了，準備修鐘。"},
	{"id":"forge_mastery","stage_id":"forge","name":"一起回來","description":"至少五名隊員入隊，通關時全員存活。","metric":"forge_clear","target":1,"reward":600,"bonus_cores":1,"lore":"這一次，集合點沒有空下的位置。"},
	# R48/R96: the forge's own rule (R47 gear cores) uses the modern reward scale;
	# the two older forge missions stay, so saves keep their claims.
	{"id":"forge_core_field","stage_id":"forge","name":"轉動齒輪","description":"一場裡撿到兩顆大齒輪。","metric":"forge_far","target":2,"reward":200,"lore":"停擺的工坊傳出第一聲齒輪轉動。"},
	{"id":"forge_core_mastery","stage_id":"forge","name":"時輪再轉","description":"一場裡撿到至少三顆大齒輪，並通關時輪工坊。","metric":"forge_core_clear","target":1,"reward":600,"bonus_cores":1,"lore":"時輪巨門又轉了，裂隙兩邊都聽得到工坊的鐘。"}
]

static func definitions() -> Array[Dictionary]:
	return MISSIONS.duplicate(true)

static func value_for(mission: Dictionary, summary: Dictionary) -> int:
	if str(summary.get("stage_id", "")) != str(mission.get("stage_id", "")):
		return 0
	var seal_value: Variant = summary.get("seal_state", {})
	var seal: Dictionary = seal_value if seal_value is Dictionary else {}
	var clear := _flag(summary, "campaign_clear") and str(summary.get("settlement_reason", "")) == "victory"
	var metric := str(mission.get("metric", ""))
	var amount := 0
	match metric:
		"seals": amount = _count(seal, "step")
		"clean_seals": amount = int(clear and _flag(seal, "completed") and _zero(seal, "wrong"))
		"clean_vines": amount = _count(seal, "vine_clean") if _zero(seal, "vine_hits") else 0
		"squad_total": amount = _count(summary, "squad_total")
		"garden_clear": amount = int(clear and _count(seal, "vine_clean") >= 2 and _zero(seal, "vine_hits"))
		"ember_clear": amount = int(clear and _count(seal, "ember_clean") >= 2 and _zero(seal, "ember_hits"))
		"storm_clear": amount = int(clear and _count(seal, "storm_grounded") >= 3)
		"frost_clear": amount = int(clear and _count(seal, "frost_clean") >= 2 and _zero(seal, "frost_hits"))
		"veil_clear": amount = int(clear and _count(seal, "veil_blocked") >= 2 and _zero(seal, "veil_hits"))
		"dunes_clear": amount = int(clear and _count(seal, "sand_solved") >= 3)
		"tide_clear": amount = int(clear and _count(seal, "tide_matched") >= 3)
		"bloom_clear": amount = int(clear and _count(seal, "bloom_cut") >= 2 and _zero(seal, "bloom_heals"))
		"forge_clear": amount = int(clear and _count(summary, "squad_total") >= 5 and _count(summary, "squad_alive") == _count(summary, "squad_total"))
		"forge_core_clear": amount = int(clear and _count(seal, "forge_far") >= 3)
		_: amount = _count(seal, metric)
	return clampi(amount, 0, int(mission.get("target", 1)))

static func _count(source: Dictionary, key: String) -> int:
	var value: Variant = source.get(key)
	if not value is int and not value is float:
		return -1
	var numeric := float(value)
	if not is_finite(numeric) or numeric < 0.0 or numeric > 2147483647.0 or floor(numeric) != numeric:
		return -1
	return int(value)

static func _zero(source: Dictionary, key: String) -> bool:
	return _count(source, key) == 0

static func _flag(source: Dictionary, key: String) -> bool:
	var value: Variant = source.get(key, false)
	return value is bool and value
