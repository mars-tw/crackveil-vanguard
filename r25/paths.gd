extends RefCounted

const JOBS := {
	"vanguard": {
		"title":"先鋒", "paths":["燈刃", "鋼城", "遠征"],
		"order":[[0,1,2,3,4,21,5,23], [6,7,8,9,10,18,11,22], [12,13,14,15,16,19,17,20]],
		"modes":"area control burst control dash burst control dash area burst summon channel dash control dash area dash burst channel area summon burst channel area"
	},
	"necromancer": {
		"title":"死靈法師", "paths":["骨衛", "荒疫", "引魂"],
		"order":[[0,1,2,3,4,5,11,22], [12,13,14,15,16,17,10,9], [6,18,7,8,19,20,21,23]],
		"modes":"summon control dash area summon burst burst dash control burst area summon channel area summon control area control channel summon control dash control burst"
	},
	"storm": {
		"title":"雷鳴術士", "paths":["引雷", "雲陣", "疾行"],
		"order":[[0,1,2,3,4,5,6,11], [12,13,14,15,16,17,7,10], [18,19,20,21,22,23,8,9]],
		"modes":"area summon dash control control channel burst area burst channel control burst summon area control summon channel area dash dash control summon burst dash"
	}
}
const MODES := {
	"dash":["位移",14,"往前衝，最多 3 公尺。"],
	"area":["範圍",18,"再掃周圍 3 公尺，最多 6 人各受 30% 傷害。"],
	"summon":["召喚",24,"靈體每 0.8 秒打 5 公尺內 1 人，打 4 次，每次 45%。"],
	"control":["控場",16,"命中的小怪再暈 1 秒。"],
	"channel":["引導",22,"按住每 0.4 秒追打，最多 4 次，每次半傷。放開就停。"],
	"burst":["爆發",26,"第一擊傷害乘以 1.6。"]
}
const PASSIVES := [["磨鋒","手動技傷害"], ["湧泉","每秒回能"], ["流砂","手動技冷卻"]]
const KEYS := [
	["複刃","手動技命中時，再補一次半傷。"],
	["青銅誓","手動技命中時，獲得 12 點護盾，維持 3 秒。"],
	["逐影","手動技命中時，額外召喚一隻靈體。每 0.8 秒打一次，共 4 次。"]
]
# 每路兩股，相鄰的上排分流，底排合流。中間左側為被動。
const LINKS := [[],[0],[0],[1],[2],[3],[4],[5],[6],[7,8]]
const ACTIVE := [0,1,2,3,5,6,7,8]
const TABLE := "res://r15/talents.json"
var _source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
var nodes := {}
var lanes := []
var title := ""
var names := []

func build(job: String) -> void:
	nodes.clear()
	lanes.clear()
	var def: Dictionary = JOBS[job]
	names = def.paths
	title = def.title
	var modes: PackedStringArray = def.modes.split(" ")
	for b in 3:
		var lane := []
		for r in 10:
			var n: Dictionary
			if r == 4 or r == 9:
				var kind := "passive" if r == 4 else "key"
				var desc: Array = PASSIVES[b] if r == 4 else KEYS[b]
				n = {"name":desc[0], "desc":desc[1], "id":job+"_"+kind+str(b), "kind":kind,
					"index":b if r == 4 else 3+b, "mode":kind}
			else:
				var i: int = def.order[b][ACTIVE.find(r)]
				n = _source[job][i].duplicate(true)
				n.kind = "skill"
				n.index = i
				n.mode = modes[i]
				n.cost = MODES[n.mode][1]
				n.old_level = n.level
			n.job = job
			n.level = r + 1
			n.lane = b
			n.row = r
			n.parents = []
			n.next = []
			for parent in LINKS[r]:
				n.parents.append(lane[parent])
				nodes[lane[parent]].next.append(n.id)
			nodes[n.id] = n
			lane.append(n.id)
		lanes.append(lane)

func explain(n: Dictionary, rank: int) -> String:
	if n.kind == "key":
		return "終點只能選一個。"+str(n.desc)
	if n.kind == "passive":
		var scale: int = [2,3,1][n.lane]
		var sign_ := "減少" if n.lane == 2 else "增加"
		return "%s%s %d%%。每點加 %d%%，最高 42 級。" % [n.desc,sign_,maxi(1,rank)*scale,scale]
	return MODES[n.mode][2]
