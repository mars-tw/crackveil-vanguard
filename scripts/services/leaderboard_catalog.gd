extends RefCounted

# R94.3B：總擊殺榜的對手原本只有 40～25,000，iPad 一局 8 分鐘就有一萬五千多擊殺，
# 第一天就能領完前 10／5／3 名的券。改成打得到但要累積的量級：前 10 名約要 6,000、前 5 名 90,000、
# 前 3 名 250,000、第 1 名 600,000。最佳單局與對決分數不變。
const RIVALS: Array[Dictionary] = [
	{"id": "rv_01", "name": "星輝先鋒", "total_kills": 600000, "best_kills": 1200, "pvp_rating": 2650},
	{"id": "rv_02", "name": "蒼月戰將", "total_kills": 400000, "best_kills": 950, "pvp_rating": 2380},
	{"id": "rv_03", "name": "虛空主宰", "total_kills": 250000, "best_kills": 780, "pvp_rating": 2120},
	{"id": "rv_04", "name": "熔核統領", "total_kills": 150000, "best_kills": 620, "pvp_rating": 1880},
	{"id": "rv_05", "name": "雷爪獵將", "total_kills": 90000, "best_kills": 480, "pvp_rating": 1680},
	{"id": "rv_06", "name": "銀鋒守望", "total_kills": 50000, "best_kills": 360, "pvp_rating": 1520},
	{"id": "rv_07", "name": "潮紋行者", "total_kills": 30000, "best_kills": 260, "pvp_rating": 1380},
	{"id": "rv_08", "name": "疾風斥候", "total_kills": 18000, "best_kills": 190, "pvp_rating": 1260},
	{"id": "rv_09", "name": "脈衝工兵", "total_kills": 10000, "best_kills": 140, "pvp_rating": 1160},
	{"id": "rv_10", "name": "星環護衛", "total_kills": 6000, "best_kills": 95, "pvp_rating": 1080},
	{"id": "rv_11", "name": "前哨牧者", "total_kills": 2500, "best_kills": 60, "pvp_rating": 1030},
	{"id": "rv_12", "name": "見習隊員", "total_kills": 800, "best_kills": 25, "pvp_rating": 980},
]

const RANK_REWARDS: Array[Dictionary] = [
	{"id": "rank_top10", "max_rank": 10, "name": "累計打倒 6000 隻怪", "shards": 400, "tickets": 10, "cores": 5},
	{"id": "rank_top5", "max_rank": 5, "name": "累計打倒 9 萬隻怪", "shards": 1000, "tickets": 20, "cores": 10},
	{"id": "rank_top3", "max_rank": 3, "name": "累計打倒 25 萬隻怪", "shards": 2200, "tickets": 35, "cores": 20},
	{"id": "rank_top1", "max_rank": 1, "name": "累計打倒 60 萬隻怪", "shards": 5000, "tickets": 60, "cores": 40},
]

## 畫面上只寫要打倒幾隻，不再列出假的對手名字。
static func kills_word(max_rank: int) -> String:
	var need := int(RIVALS[clampi(max_rank, 1, RIVALS.size()) - 1].total_kills)
	return "%d萬" % (need / 10000) if need >= 10000 else str(need)


static func build_board(board_id: String, player_name: String, total_kills: int, best_kills: int, pvp_rating: int) -> Dictionary:
	var key := "total_kills"
	if board_id == "best":
		key = "best_kills"
	elif board_id == "pvp":
		key = "pvp_rating"
	var entries: Array[Dictionary] = []
	for r in RIVALS:
		var item := r.duplicate(true)
		item["is_player"] = false
		item["score"] = int(r.get(key, 0))
		entries.append(item)
	var player_score := total_kills if key == "total_kills" else (best_kills if key == "best_kills" else pvp_rating)
	entries.append({
		"id": "player",
		"name": player_name if player_name != "" else "先鋒隊長",
		"is_player": true,
		"score": player_score,
	})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a.score)
		var sb := int(b.score)
		if sa != sb:
			return sa > sb
		return bool(a.is_player)
	)
	var player_rank := entries.size()
	for i in range(entries.size()):
		entries[i]["rank"] = i + 1
		if bool(entries[i].is_player):
			player_rank = i + 1
	return {"entries": entries, "player_rank": player_rank, "player_score": player_score}

static func reward_def(reward_id: String) -> Dictionary:
	for item in RANK_REWARDS:
		if str(item.id) == reward_id:
			return item.duplicate(true)
	return {}
