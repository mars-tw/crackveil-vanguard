extends RefCounted

# R77 (#5 Slay the Spire): 10-Floor Branching Expedition Board (Left vs Right Node Strategy)

const MAX_FLOOR := 10

const NODE_DEFS: Dictionary = {
	"battle": {"label": "普通戰鬥節點", "shards": 140, "tickets": 0, "cores": 0, "buff": 0.02},
	"elite": {"label": "菁英強敵節點", "shards": 240, "tickets": 1, "cores": 1, "buff": 0.04},
	"campfire": {"label": "營火鍛鍊節點", "shards": 80, "tickets": 0, "cores": 1, "buff": 0.06},
	"mystery": {"label": "神秘奇遇節點", "shards": 200, "tickets": 1, "cores": 0, "buff": 0.03},
	"boss": {"label": "終極棋盤首領", "shards": 800, "tickets": 5, "cores": 5, "buff": 0.0},
}

static func floor_choices(floor_num: int) -> Array[Dictionary]:
	var f := clampi(floor_num, 1, MAX_FLOOR)
	if f == MAX_FLOOR:
		var b: Dictionary = NODE_DEFS["boss"].duplicate(true)
		b["kind"] = "boss"
		b["branch"] = "boss"
		return [b]
	var pairs := [
		["battle", "mystery"],
		["elite", "campfire"],
		["mystery", "battle"],
		["campfire", "elite"],
	]
	var p: Array = pairs[(f - 1) % pairs.size()]
	var left: Dictionary = NODE_DEFS[str(p[0])].duplicate(true)
	left["kind"] = str(p[0])
	left["branch"] = "left"
	var right: Dictionary = NODE_DEFS[str(p[1])].duplicate(true)
	right["kind"] = str(p[1])
	right["branch"] = "right"
	return [left, right]
