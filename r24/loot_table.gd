extends RefCounted
## 所有機率以一次擊殺或開箱為分母。階級先決，套裝不升階。
const ROWS := {
	# 掉裝率、保底進度、未抽中六七階時的一至五階權重
	"normal": [.035, 1, [43, 36, 17, 3.6, .4]],
	"elite":  [.20, 9, [12, 34, 35, 16, 3]],
	"rare":   [.66, 36, [0, 9, 36, 45, 10]],
	"chest":  [.42, 13, [8, 29, 39, 20, 4]],
	"boss":   [1., 60, [0, 0, 0, 83, 17]],
}
const LABELS := {"normal":"小怪","elite":"精英","rare":"稀有首領","chest":"寶箱","boss":"關底王"}
# 8 趟主路含整理，每趟 180 / 8 / 1 / 4 / 1。閒置、廣告、召喚不計。
const PACE := 3200.0
const TIER := ["", "junk","common","fine","rare","epic","legendary","mythic"]
var rng := RandomNumberGenerator.new()
var catalog:Dictionary = {}
var pools:Dictionary = {}
var set_ids:Dictionary = {}

func _init(extra:Array=[]) -> void:
	var book:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gear_catalog.json"))
	var sets:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gear_sets.json"))
	for row in sets.sets.values():
		for id in row.members:set_ids[id]=true
	for row in book.items+preload("res://r24/low_gear.gd").rows()+extra:
		var id:String=row.id
		if row.has("look_only") or "#" in id:continue
		if row.get("set","")!="" or id.begins_with("set_"):set_ids[id]=true
		if row.get("drop",true) or row.has("drop_source") or set_ids.has(id):
			catalog[id]=row

func _pool(job:String,stage:int) -> Dictionary:
	var key:=job+"@"+str(stage)
	if pools.has(key):return pools[key]
	var p:Dictionary={}
	for t in range(1,8):p[t]=[[],[],[]]
	for id in catalog:
		var d:Dictionary=catalog[id]
		if d.job!="通用" and d.job!=job:continue
		var table:Array=p[int(d.tier_num)]
		if set_ids.has(id):
			if stage>5:table[1].append(id)
		elif d.has("drop_source"):
			if int(d.drop_source.get("stage",-1))==stage:table[2].append(id)
		else:table[0].append(id)
	pools[key]=p
	return p

func pick(t:int, job:String, stage:int) -> String:
	var all_pools:Array=_pool(job,stage)[t]
	var choices:Array=all_pools[0]
	if not all_pools[1].is_empty() and rng.randf()<.22:
		choices=all_pools[1]
	elif not all_pools[2].is_empty() and rng.randf()<.40:
		choices=all_pools[2]
	assert(not choices.is_empty(), "掉寶池沒有符合職業與階級的裝備")
	return choices[rng.randi_range(0,choices.size()-1)]

## 保底採加權戰果，避免掛機累積。只在抽中該階時歸零，首殺禮不碰保底。
func odds(s:Dictionary, source:String, rift:int) -> Dictionary:
	if not ROWS.has(source):return {}
	var row:Array=ROWS[source]
	var factor:=1.0+.18*(clampi(rift,1,10)-1)
	var step:=float(row[1])/PACE
	var dry:=float(s.get("dry",0.0))
	var dusk:=float(s.get("dusk",0.0))
	var first:bool=not s.get("legend",false)
	var hazard:= (1.20 if first else .42)+minf(2.5,1.55*maxf(0.,dry-.75))
	var legend:=minf(.52*row[0],step*factor*hazard)
	var gold:=minf(.20*row[0],step*factor*(.011+minf(1.2,.016*pow(maxf(0.,dusk-5.),2))))
	return {"equipment":row[0],"step":step,"legend":legend,"gold":gold,"first":first}

func roll(s:Dictionary, source:String, stage:int, rift:int, job:String, boss_id:="") -> Array:
	var p:=odds(s,source,rift)
	if p.is_empty():return []
	var out: Array=[]
	var u:=rng.randf()
	var t:=0
	if u<p.gold:t=7
	elif u<p.gold+p.legend:t=6
	elif u<p.equipment or source=="boss":
		var x:=rng.randf()*100.
		for weight in ROWS[source][2]:
			t+=1
			x-=float(weight)
			if x<0.:break
	s.dry=0.0 if t==6 else float(s.get("dry",0.0))+p.step
	s.dusk=0.0 if t==7 else float(s.get("dusk",0.0))+p.step
	if t==6:s.legend=true
	if t>0:out.append({"id":pick(t,job,stage),"tier":t,"source":source})
	if source=="boss" and not boss_id.is_empty():
		var wins:Dictionary=s.get_or_add("wins",{})
		if not wins.has(boss_id):
			wins[boss_id]=true
			out.append({"id":pick(5,job,stage),"tier":5,"source":"first"})
	return out

func details(s:Dictionary,rift:int) -> String:
	var lines:=PackedStringArray(["裂度 %d　每擊倒一隻或開一箱的機率"%rift,"　　　　　掉裝　　　傳說　　　 暗金"])
	for source in ROWS:
		var p:=odds(s,source,rift)
		lines.append("%s　%5.1f%%　%7.4f%%　%7.4f%%"%[LABELS[source],p.equipment*100.,p.legend*100.,p.gold*100.])
	lines.append("第一件傳說機率提高中" if not s.get("legend",false) else "傳說保底加成　＋%.1f%%"%(minf(2.5,1.55*maxf(0.,float(s.dry)-.75))/.42*100.))
	lines.append("打怪、開箱越久沒出傳說，機率越高。廣告不加成。")
	lines.append("第六關起會掉套裝。各王首勝多送一件史詩。")
	return "\n".join(lines)
