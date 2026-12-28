extends RefCounted
## 職業、槽位與實際技能分開。存檔只存技能 id，不存可用等級或本場冷卻。
const MOVES := {
	"vanguard":[
		["charge","衝撞","往前衝，撞暈沿途的敵人。"],
		["leap","躍擊","跳進敵陣，重擊剛被衝撞的敵人。"],
		["axe","擲斧","擲出回旋斧，格擋後能再追擊。"],
		["whirlwind","旋風","揮刀橫掃四周，戰吼後多斬一次。"],
		["shout","戰吼","震退敵人，短時間內提高傷害。"],
		["quake","裂地","震裂前方地面，重擊被鉤回的敵人。"],
		["hook","鉤索拉人","把前方的敵人拉到身邊。"],
		["counter","格擋反擊","擋下一擊，立即揮刀反擊。"],
		["rampage","狂戰突襲","衝入敵陣，接連揮刀三次。"],
		["cataclysm","山崩","讓岩石崩落，震暈大片敵人。"]
	],
	"necromancer":[
		["bone_spear","骨矛","貫穿敵人，替骨兵續命。"],
		["summon","召骨兵","召喚骨兵，替你迎戰。"],
		["corpse","屍爆","引爆屍體或染疫的敵人。"],
		["cage","骨牢","困住敵人，再用骨矛加重傷害。"],
		["drain","吸魂","吸取生命，目標受詛咒時回復更多。"],
		["curse","詛咒","讓敵人受到更多傷害。"],
		["corrosion","瘟疫霧","留下毒霧，持續侵蝕敵人。"],
		["bone_wall","骨牆","升起一道骨牆，擋住敵人的去路。"],
		["legion","亡者軍團","一次召來三名強化骨兵。"],
		["requiem","安魂挽歌","收割周圍重傷的敵人，回復生命。"]
	],
	"storm":[
		["chain","連鎖閃電","讓閃電在敵人之間跳躍。"],
		["bolt","落雷","降雨落雷，淋濕的敵人更怕電。"],
		["orb","電球","沿途放電，留下電荷。"],
		["blink","瞬移","瞬間脫身，穿越雷牆時引爆雷光。"],
		["thunder_wall","雷牆","反覆電擊穿越雷牆的敵人。"],
		["static_field","靜電場","拖慢敵人，累積靜電。"],
		["lance","雷槍","貫穿敵人，引爆電球留下的電荷。"],
		["overload","過載","釋放周圍的靜電，引發爆炸。"],
		["tempest","暴風雨","雷暴追擊敵人，雨水增強電擊。"],
		["judgement","天雷裁決","把雷擊集中在最強的敵人身上。"]
	]
}
const LESSONS := {
	"charge":"先按衝撞，撞暈前方的怪",
	"leap":"再按躍擊，追打剛撞暈的怪",
	"summon":"先按召骨兵，讓骨兵幫你打",
	"bone_spear":"再按骨矛，打中就能幫骨兵續命",
	"bolt":"先按落雷，把怪物淋濕",
	"chain":"再按連鎖閃電，電濕的怪更痛",
	"corpse":"有怪倒下後，按屍爆炸開屍體",
	"counter":"敵人快打中你時，按格擋反擊"
}
var book:Array=[]
var slots:Array=[]
var index:Dictionary={}
var learned:Dictionary={}
var available:=0
var reviewed:=0
var cid:=""
var off_bar:Dictionary={}

func restore(job:String, level:int, cleared:bool, keep:Dictionary) -> void:
	cid=job
	book.clear()
	slots=["","","","",""]
	index.clear()
	off_bar.clear()
	if not keep.get("skill_sets") is Dictionary:keep.skill_sets={}
	var state:Variant=keep.skill_sets.get(job)
	if not state is Dictionary:state={}
	var saved:Array=state.slots if state.get("slots") is Array else []
	learned=state.used if state.get("used") is Dictionary else {}
	reviewed=int(state.get("reviewed",0)) if typeof(state.get("reviewed")) in [TYPE_INT,TYPE_FLOAT] else 0
	available=0
	var rows:Array=MOVES[job]
	for i in rows.size():
		var row:Array=rows[i]
		var hint:=""
		if i>=8:
			if level<8:hint="8 級"
		elif i>=3:
			if level<5:hint="5 級"
		elif i==2 and not cleared:hint="過首關"
		var entry:={"id":row[0],"name":row[1],"desc":row[2],"hint":hint,"open":hint.is_empty(),"ultimate":i>=8}
		book.append(entry)
		index[row[0]]=entry
		if entry.open:available+=1
	# 先還原玩家排好的順序，空槽才補預設招式。舊存檔不額外消耗天賦點。
	for i in mini(5,saved.size()):
		if not slot_open(i+1) or not saved[i] is String:continue
		if can_equip(i+1,saved[i]) and saved[i] not in slots:slots[i]=saved[i]
	for i in 5:
		if slots[i]!="" or not slot_open(i+1):continue
		for move in book:
			if can_equip(i+1,move.id) and move.id not in slots:
				slots[i]=move.id
				break
	keep.skill_sets[job]={"slots":slots,"used":learned,"reviewed":reviewed}

func slot_open(slot:int) -> bool:
	if slot<1 or slot>5 or book.size()!=10:return false
	return book[8 if slot==5 else slot-1].open

func can_equip(slot:int,id:String) -> bool:
	return slot_open(slot) and index.has(id) and index[id].open and index[id].ultimate==(slot==5)

func equip(slot:int,id:String,cooldown:Dictionary) -> bool:
	if not can_equip(slot,id):return false
	var was:String=slots[slot-1]
	var other:=slots.find(id)+1
	var left:=float(cooldown.get(slot,0.0))
	if other==slot:return true
	if other>0:
		slots[other-1]=was
		cooldown[slot]=float(cooldown.get(other,0.0))
		cooldown[other]=left
	else:
		# 暫停換招也不能洗掉上一招的冷卻。
		if was!="" and left>0:off_bar[was]=left
		cooldown[slot]=float(off_bar.get(id,0.0))
		off_bar.erase(id)
	slots[slot-1]=id
	return true

func tick(dt:float) -> void:
	if off_bar.is_empty():return
	for id in off_bar.keys():
		off_bar[id]-=dt
		if off_bar[id]<=0:off_bar.erase(id)

func alert(slot:int) -> bool:
	if not slot_open(slot):return false
	if slots[slot-1]=="":return true
	# 有未查看的替換招時，對應欄位亮起，進技能頁才算看過。
	return (slot==4 and reviewed<8 and available>=8) or (slot==5 and reviewed<10 and available==10)

func prompt() -> String:
	if slots.is_empty():return ""
	for n in ([0,1,2,3,4] if cid=="vanguard" else [1,0,2,3,4]):
		var id:String=slots[n]
		if id=="" or learned.has(id):continue
		if LESSONS.has(id):return LESSONS[id]
		return ("試試大招「%s」" if n==4 else "按「%s」試試新招")%index[id].name
	if alert(4) or alert(5):return "暫停後選「技能」，試試其他招式"
	return ""