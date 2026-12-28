extends RefCounted
## 數值與玩家看見的字放在一起。戰鬥及預告共用同一份資料。
const JOBS := ["vanguard", "necromancer", "storm"]
const RANK_LIMIT := 10

const FEATS := [
	{"id": "first", "name": "燈火未熄", "title": "探路者", "desc": "通過無盡裂隙第 1 層", "key": "best", "goal": 1},
	{"id": "deep", "name": "越走越深", "title": "深淵行者", "desc": "通過無盡裂隙第 5 層", "key": "best", "goal": 5},
	{"id": "strike", "name": "第一道裂痕", "title": "破甲手", "desc": "單日對世界王造成 100 點傷害", "key": "peak", "goal": 100},
	{"id": "siege", "name": "撼動王座", "title": "碎冠者", "desc": "單日對世界王造成 1600 點傷害", "key": "peak", "goal": 1600},
	{"id": "trio", "name": "三職齊上", "title": "百戰隊長", "desc": "用三個職業各打傷世界王一次", "key": "jobs", "goal": 3},
	{"id": "pair", "name": "並肩作戰", "title": "守望者", "desc": "與隊友完成一次協力戰鬥", "key": "coop", "goal": 1},
]

# 名稱取自 1.x title_catalog.gd，戰力已在 old_save.gd 算入底子。
const VETERAN := {
	"title_vanguard_rookie": "裂隙先鋒",
	"title_elemental_walker": "元素行者",
	"title_boss_slayer": "斬王先鋒",
	"title_rift_godslayer": "裂隙屠神",
	"title_endless_sovereign": "無盡主宰",
	"title_mythic_collector": "神話收藏家",
}

const BOSSES := [
	{"id": "moon_oni", "name": "月鬼"},
	{"id": "lamp_warden", "name": "守燈人"},
	{"id": "bell_bearer", "name": "喪鐘使"},
]
const TIERS := [
	{"goal": 100, "gold": 80, "sand": 3},
	{"goal": 350, "gold": 140, "sand": 5},
	{"goal": 800, "gold": 220, "sand": 8},
	{"goal": 1600, "gold": 360, "sand": 12},
]

static func depth(n: int) -> Dictionary:
	var i := n - 1
	return {
		"floor": n, "hp": 120 + 26 * i + 2 * i * i,
		"attack": 8 + 2 * i, "gold": 60 + 15 * i, "sand": 2 + i
	}
