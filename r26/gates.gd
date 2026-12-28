extends RefCounted

const HINTS := preload("res://r26/hints.gd")
const V1 := ["moon","garden","ember","storm","frost","veil","dunes","tide","bloom","forge"]
const ENERGY := [[72], [42, 86], [28, 58, 92]]
const COUNTS := [1,2,3,2,2,3,2,3,3,3]
const BODIES := ["r9_e02_rhino", "r9_e01_mantis", "r9_e03_monk"]
const NAMES := [
	["欠租的老龐"], ["缺牙門房","風縫裁衣匠"], ["送行人","松下聽骨客","報喪小九"],
	["吞晶婆婆","苔衣鼓手"], ["摸魚祭司","沉鐘守夜人"], ["煤渣大廚","借火客","燙手掌櫃"],
	["落帆老七","雷公的債主"], ["失眠星官","倒著走的影子","看錯日子的人"],
	["鑿冰郎","雪底撈月客","欠一口氣"], ["銀匙總管","斷誓近臣","末席債主"]
]
var state: Dictionary
var hints: RefCounted
var gate: Dictionary
var level := 0

static func preferences(keep: Dictionary) -> RefCounted:
	if not keep.get("r26") is Dictionary:
		keep.r26 = {}
	return HINTS.new(keep.r26)

func _init(keep: Dictionary, old_lamps := 0) -> void:
	hints = preferences(keep)
	state = keep.r26
	if not state.has("schema"):
		# 只在第一次升級讀舊進度。後續選關重打累計的燈數不再解鎖別關。
		var story: Dictionary = keep.get("r14",{}).get("story",{})
		var old := clampi(int(story.get("cleared",0)),0,10)
		old = maxi(old,clampi(int(keep.get("r22",{}).get("chain",{}).get("cleared",0)),0,10))
		var codes: Array = keep.get("clears",[])
		# 1.x 匯入時 lamps 可能只代表已過關的總數。優先保留明確的關卡代號，避免把跳關算成前幾關。
		if old==0 and (codes.is_empty() or old_lamps>codes.size()):
			old = clampi(old_lamps,0,10)
		if keep.get("cleared_ten",false): old = 10
		state.merge({"schema":1,"passed":{},"gates":{},"legacy":old})
		for n in range(1,old+1):
			state.passed[str(n)] = true
		for code in codes:
			if code in V1: state.passed[str(V1.find(code)+1)] = true
			elif str(code).is_valid_int() and int(code) in range(1,11): state.passed[str(int(code))] = true

## 只供選關時主動選擇重打。切關或讀同一局都不會清掉已收集的碎片。
func request_challenge(stage: int) -> bool:
	if not state.passed.has(str(stage)): return false
	state.challenge = stage
	return true

func begin(route: Dictionary, run_seed: int, challenge := false) -> bool:
	level = int(route.stage)
	if level < 1 or level > 10: return false
	var key := str(level)
	var token := "%d/%d" % [run_seed, int(route.variant)]
	var last: Dictionary = state.gates.get(key,{})
	if last.get("run") == token:
		gate = last
		return true
	var count: int = COUNTS[level-1]
	var bypass: bool = state.passed.has(key) and not challenge
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed ^ (level * 3199)
	var ids := []
	for node in route.nodes:
		if node.id < route.boss and node.kind in ["pack","elite","mini"]:
			ids.append(int(node.id))
	if ids.size() < count: return false
	var specs := []
	for slot in count:
		# 依能量門檻取主路前後的幾個候選點。避免全隊被迫折回出生點。
		var threshold: int = ENERGY[count-1][slot]
		var aim := mini(ids.size()-1, roundi((ids.size()-1)*threshold*.01))
		var options := ids.slice(maxi(0,aim-2),mini(ids.size(),aim+3))
		var prev: Array = last.get("specs",[])
		if slot < prev.size() and options.size()>1: options.erase(int(prev[slot].node))
		var chosen: int = options[rng.randi_range(0,options.size()-1)]
		ids.erase(chosen)
		var n: Dictionary = route.nodes[chosen]
		var skill := (level-1+slot)%3
		var had: bool = slot < prev.size() and prev[slot].taken and not state.passed.has(key)
		specs.append({"id":"%d/%s/%d"%[level,token,slot],"node":chosen,"name":NAMES[level-1][slot],
			"kind":BODIES[skill],"skill":skill,"at":n.at.duplicate(),"zone":route.zones[int(n.zone)],
			"threshold":threshold,"awake":had,"taken":had})
	gate = {"run":token,"specs":specs,"energy":0,"bypass":bypass}
	state.gates[key] = gate
	return true

func charge(percent: int) -> Array:
	var awakened := []
	gate.energy = maxi(int(gate.energy),clampi(percent,0,100))
	if gate.bypass: return awakened
	for spec in gate.specs:
		if not spec.awake and gate.energy >= spec.threshold:
			spec.awake = true
			awakened.append(spec)
	return awakened

func living() -> Array:
	if gate.bypass: return []
	return gate.specs.filter(func(s): return s.awake and not s.taken)

func defeated(uid: String) -> bool:
	for spec in living():
		if uid == spec.id:
			spec.taken = true
			return true
	return false

func door() -> Dictionary:
	var need: int = gate.specs.size()
	var have := 0
	var awake := 0
	var zone := ""
	for s in gate.specs:
		if s.taken: have += 1
		elif s.awake and zone == "": zone = s.zone
		if s.awake: awake += 1
	if gate.bypass:
		have = need
		awake = need
	return {"ready":have==need,"have":have,"need":need,"missing":need-have,"awake":awake,
		"zone":zone,"energy":int(gate.energy),"bypass":gate.bypass}

func won() -> bool:
	if level == 0 or not door().ready: return false
	state.passed[str(level)] = true
	return true
