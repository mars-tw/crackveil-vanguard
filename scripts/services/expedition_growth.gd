extends RefCounted
## Account research is funded only by distinct campaign clears. Equipment is
## weighed at departure, not on every combat frame or on each item pickup.
const CAT := preload("res://scripts/services/armory_catalog.gd")
const WEIGHT := {"mainhand":5,"offhand":3,"helm":3,"guard":7,"gloves":2,"belt":2,"boots":3,"amulet":1,"ring1":1,"ring2":1,"core":2,"cloak":2}
const BRANCHES := ["行軍補給","負重訓練","戰地工藝"]
const NODES := [
	["pouch","側袋","背包擴充至 60 格",""],
	["pack","行軍背包","背包擴充至 80 格","pouch"],
	["magnet","磁力扣","本局拾取範圍增加 18","pack"],
	["strap","肩帶","承重增加 6",""],
	["frame","支架","承重再增加 6","strap"],
	["padding","輕量內襯","護甲和戰靴合計最多減重 4","frame"],
	["grip","穩固握柄","隊長生命上限增加 4 點",""],
	["joint","活動關節","衝刺冷卻縮短 5%","grip"],
	["supply","戰地補給","本局商亭裝備九折","joint"]
]
const PROFILE := {
	"captain":["破陣斬","旋斬","近戰三連斬，第三擊橫掃。點按拔刀突進，按住旋斬。"],
	"necromancer":["幽魂箭","魂潮","遠距咒擊，守靈追敵。點按聚魂，按住引發前方魂潮。"],
	"storm":["雷擊","雷暴","雷擊沿敵群跳躍。點按集中放電，按住掃出錐形雷暴。"]
}

static func _meta() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("MetaProgress") if tree else null

static func clean(raw:Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		if raw.get("hide_helm")==true:out.hide_helm=true
		for row in NODES:
			if raw.get(row[0])==true and (row[3]=="" or out.has(row[3])):
				out[row[0]]=true
	return out

static func known(key:String) -> bool:
	var m := _meta()
	return m!=null and m.research.get(key,false)==true

static func points() -> int:
	var meta := _meta()
	if not meta:return 0
	var gm := meta.get_node("/root/GameManager")
	var n:=0
	for stage in CAT.economy().stages:
		if gm.campaign_clears.has(stage[0]) or meta.stage_first_clears_rewarded.has(stage[0]):
			n+=1
	return maxi(0,mini(n,NODES.size())-meta.research.size()+int(known("hide_helm")))

static func learn(id:String) -> String:
	var m := _meta()
	if not m or m.gear_loadout_locked():return "完成冒險後才能研究。"
	for row in NODES:
		if row[0]!=id:continue
		if known(id):return "已完成研究。"
		if row[3]!="" and not known(row[3]):return "先完成上一項研究。"
		if points()<=0:return "首度通過新關卡可獲得研究點。"
		m.research[id]=true
		if not m.save_progress():
			m.research.erase(id)
			return "未能儲存，研究點已退還。"
		m.progress_changed.emit()
		return "已研究「"+str(row[1])+"」"
	return "沒有這項研究。"

static func bag_limit() -> int:
	return 80 if known("pack") else 60 if known("pouch") else 40

static func limit(role:String) -> int:
	return int({"captain":34,"necromancer":29,"storm":30}.get(role,30)) + 6*int(known("strap")) + 6*int(known("frame"))

static func weight(item:Dictionary) -> int:
	if item.is_empty() or item.get("prototype",false):return 0
	var slot := str(item.get("slot",""))
	var value := int(WEIGHT.get(slot,0))
	if slot in ["guard","boots"] and known("padding"):value-=2
	return maxi(0,value)+int(item.get("tier") in ["legendary","set","unique","gold","red"] and slot not in ["amulet","ring1","ring2"])

static func total(worn:Dictionary) -> int:
	var out:=0
	for item in worn.values():out+=weight(item)
	return out

static func speed(worn:Dictionary, role:String) -> float:
	var excess:=maxi(0,total(worn)-limit(role))
	return 1.0-minf(0.20,excess*0.02)

static func starter_power(step:int, first_moon := false) -> float:
	# Only the first tutorial sortie uses the gentle ramp. Do not apply
	# it to replays, challenge maps, or the campaign-to-endless transition.
	if first_moon:
		return [0.48,0.58,0.68,0.80,0.90,1.0][clampi(step-1,0,5)]
	return minf(1.0,0.62+0.095*maxi(step-1,0))

static func arsenal(role:String, id:String, step:int) -> bool:
	var order:Array={
		"captain":["orbit_blades","riftline_emitter","arc_chain"],
		"necromancer":["riftline_emitter","orbit_blades","arc_chain"],
		"storm":["arc_chain","riftline_emitter","orbit_blades"]
	}.get(role,[])
	var idx:=order.find(id)
	return idx<0 or step >= int([2,4,6][idx])
