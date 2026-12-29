extends RefCounted
const FILE:="res://data/gear_catalog.json"
const SETS_FILE:="res://data/gear_sets.json"
const HIDDEN_FILE:="res://data/hidden_abilities.json"
const LOOKS_FILE:="res://data/gear_looks_manifest.json"
const FIT:=preload("res://scripts/run/fitter.gd")

const EXTRA:=["ring1","ring2","relic2","relic3"]
const ATK:={"mainhand":.60,"gloves":.15,"ring1":.15,"core":.15,"amulet":.10}
const HP:={"guard":.30,"helm":.15,"offhand":.15,"cloak":.12,"belt":.10,"boots":.10,"ring2":.10}
const TIER:={"junk":.42,"common":.52,"fine":.62,"rare":.74,"epic":.88,"legendary":1.02,"mythic":1.18,"set":1.06,"unique":1.16,"gold":1.08,"red":1.18}
const TIER_NAME:={"junk":"廢物","common":"普通","fine":"精良","rare":"稀有","epic":"史詩","legendary":"傳說","mythic":"暗金","set":"套裝","unique":"暗金","gold":"傳說","red":"暗金"}
const TIER_NUM_NAME:={1:"廢物",2:"普通",3:"精良",4:"稀有",5:"史詩",6:"傳說",7:"暗金"}
const TIER_COL:={
	1:Color(.62,.66,.72),      # 灰
	2:Color(.92,.94,.97),      # 白
	3:Color(.38,.68,1.0),      # 藍
	4:Color(.98,.84,.32),      # 黃
	5:Color(.78,.46,1.0),      # 紫
	6:Color(1.0,.56,.18),      # 橘
	7:Color(.88,.68,.24),      # 暗金
}
const AB_META:={
	"poison":  {"name":"毒","col":Color(.76,.26,1.0)},
	"electric":{"name":"電","col":Color(1.0,.88,.22)},
	"fire":    {"name":"火","col":Color(1.0,.40,.10)},
	"ice":     {"name":"冰","col":Color(.36,.90,1.0)},
	"blood":   {"name":"血","col":Color(.88,.12,.18)},
	"shadow":  {"name":"影","col":Color(.52,.18,.88)},
	"holy":    {"name":"聖","col":Color(1.0,.96,.78)},
}
const PART:={"mainhand":"weapon","offhand":"offhand","helm":"head","guard":"top","gloves":"gloves","belt":"belt","boots":"shoes","cloak":"back","lamp":"lamp","relic":"relic","amulet":"neck","core":"core","ring1":"ring1","ring2":"ring2"}
const MAX_PLUS := 15
const REID_DAILY_CAP := 3
const TRANSMOG_GOLD := 50

var items:Dictionary={}
var r24_altar_book:Dictionary={}
var worn:Dictionary={}
var inst:Dictionary={}
var affix:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/affixes.json"))
var sets_data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SETS_FILE))
var hidden_data:Dictionary={}
var hidden_list:Array=[]
var hidden_by_track:Dictionary={}
var looks_manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(LOOKS_FILE))

var r15_state:Dictionary={}
var r15_forge:RefCounted
var now_level:=1

func forge_guard(key:String) -> bool:
	return r15_forge!=null and (r15_forge.protected(r15_state,self,key) or inst.get(key,{}).has("r15_line") or inst.get(key,{}).get("r15_taken",false))

func power_key(key:String) -> String:
	var q:Dictionary=inst.get(key,{})
	var src:String=q.get("r15_power","")
	if src!="" and r15_state.get("forge",{}).get("library",{}).get(src,{}).get("assigned","")==key:return src
	return "" if q.get("r15_taken",false) else key

var owned:Array=[]
var locked:Dictionary={}
var unid:Dictionary={}             # key -> true（未鑑定）
var purse:={"gold":0,"sand":0,"ticket":0,"moon":0,"scroll":3,"set_shard":0}
var set_collected:Dictionary={}    # set_key -> Array of member ids
var pity_miss:Dictionary={}        # stage_key -> int 連續未掉缺件次數
var hidden_prog:Dictionary={}      # track_key -> int
var hidden_done:Dictionary={}      # hid_id -> true
var unlocked_looks:Dictionary={}   # look_id -> true
var transmog:Dictionary={}         # slot -> look_id
var tier_seen:Dictionary={}        # "5"/"6"/"7" -> true
var reid_day:=""
var reid_used:=0
var reid_pending:Dictionary={}     # {key, old_aff, new_aff}
var growth:RefCounted
var active_job:="拾燈人"
var reserved_hands:Dictionary={}
var _undo:Dictionary={}
var _rng:=RandomNumberGenerator.new()

signal changed
signal hidden_unlocked(hid:Dictionary)
signal tier_reveal(tier_num:int,id:String)
signal set_completed(set_key:String,set_info:Dictionary)

func _init(g:RefCounted) -> void:
	growth=g
	_rng.randomize()
	var hd:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(HIDDEN_FILE))
	hidden_list=hd.get("abilities",[])
	for h in hidden_list:
		hidden_data[str(h.id)]=h
		hidden_by_track.get_or_add(str(h.track),[]).append(h)
	for d in JSON.parse_string(FileAccess.get_file_as_string(FILE)).items+preload("res://r24/low_gear.gd").rows():
		if d.slot in ["ring1","ring2"] and str(d.get("look","")).is_empty():
			var ring_options:Array=looks_manifest.tiers[d.slot][str(int(d.tier_num))]
			d.look=ring_options[str(d.id).hash()%ring_options.size()]
		d.level=1
		var tnum:=int(d.get("tier_num",3 if int(d.rank)==0 else 4 if int(d.rank)==1 else 6))
		d.tier_num=tnum
		d.tier=str(d.get("tier_key",["junk","common","fine","rare","epic","legendary","mythic"][clampi(tnum-1,0,6)]))
		d.main=0.0 if d.has("look_only") else main(d.slot,d)
		items[d.id]=d
		if _r24_regular(d):
			r24_altar_book[d.id]=d.duplicate(true)

const ICON_ART:={
	"junk_weapon":"base01","junk_offhand":"base05","junk_cloak":"base70",
	"gold_15":"focus_lens","gold_16":"ad_relic_heart_cosmos","red_08":"r12_r08",
	"leg_23":"uniq_08","leg_24":"rift_pendant","set_06_2":"base58",
	"drop_trial_tide_pearl":"r12_r09","uniq_19":"rift_codex",
	"gold_17":"base66","gold_18":"base26","red_09":"r12_r02",
	"leg_26":"boss_garden","leg_27":"r12_r03","set_03_3":"base62","set_05_3":"boss_storm",
	"gold_19":"r12_r06","gold_20":"r12_r01","red_10":"base64",
	"leg_29":"ember_band","leg_30":"r12_r05","set_04_3":"base63","set_06_3":"boss_forge",
	"gold_21":"r12_r12","gold_22":"base32","red_11":"r12_r11",
	"leg_32":"gacha_gear_core_ssr","leg_33":"r12_r10","set_03_4":"leg_31",
	"set_06_4":"abyss_gear_reactor_sr","drop_wb_magma_heart":"boss_dunes","drop_trial_bloom_core":"base68"
}
const SLOT_ART:={
	"mainhand":"base01","offhand":"base05","helm":"base09","guard":"base12",
	"gloves":"base15","belt":"base18","boots":"base21","cloak":"base36",
	"lamp":"lamp_01","relic":"moon_crown","amulet":"base22","ring1":"base25","ring2":"base28","core":"base31"
}

func _icon_path(stem:String) -> String:
	if stem.is_empty():return ""
	var path:="res://art/hero/icons/"+stem+(".webp" if stem.begins_with("r12_") else ".png")
	return path if ResourceLoader.exists(path) else ""

func slot_icon(slot:String) -> String:
	var path:=_icon_path(SLOT_ART.get(slot,""))
	return path if path!="" else "res://art/ui/ic_gear.png"

func icon(id:String) -> String:
	var base_id:=id.get_slice("#",0)
	var d:Dictionary=items.get(id,items.get(base_id,{}))
	if d.is_empty():return ""
	var lk:=str(d.get("look",""))
	var path:=_icon_path(lk) if lk.begins_with("r12_") else ""
	if path!="":return path
	for stem in [base_id,d.get("icon_ref",""),ICON_ART.get(base_id,""),lk]:
		path=_icon_path(stem)
		if path!="":return path
	var source:="res://art/hero/gear/%s.json"%lk
	if lk!="" and FileAccess.file_exists(source):
		var gj:Variant=JSON.parse_string(FileAccess.get_file_as_string(source))
		if gj is Dictionary:
			path=_icon_path(str(gj.get("tex_base","")))
			if path!="":return path
	return slot_icon(d.slot)

static func main(slot:String,d:Dictionary) -> float:
	return float(ATK.get(slot,HP.get(slot,0.0)))*float(TIER.get(d.get("tier","fine"),1.0))*float(d.get("level",1))/30.0*(1.0+.05*int(d.get("plus",0)))*(1.0+.0875*(maxi(1,int(d.get("stars",1)))-1))

func tier_of(id:String) -> int:
	if not items.has(id):return 2
	return clampi(int(items[id].get("tier_num",3)),1,7)

func tier_color(id:String) -> Color:
	return TIER_COL.get(tier_of(id),Color.WHITE)

func ability_of(id:String) -> String:
	if not items.has(id):return ""
	return str(items[id].get("ability",""))

func ability_color(ab:String) -> Color:
	return AB_META[ab].col if AB_META.has(ab) else Color.TRANSPARENT

func is_unid(key:String) -> bool:
	return bool(unid.get(key,false))

func unid_list() -> Array:
	return owned.filter(func(k):return is_unid(k))

static func _tier_floor(tier:String) -> int:
	if tier in ["unique","mythic","red"]:return 7
	if tier in ["legendary","gold","set"]:return 6
	return 1

func _merge(key:String) -> void:
	var id:=key.get_slice("#",0)
	var d:Dictionary=items[id].duplicate()
	var q:Dictionary=inst[key]
	for k in ["tier","tier_num","level","plus","aff","holes","stars","look","pants_look","ability","accent","hidden_id"]:
		if q.has(k):d[k]=q[k]
	if q.has("tier_num"):
		var old_tier:=str(q.get("tier",""))
		var tn:=clampi(int(q.tier_num),_tier_floor(old_tier),7)
		d.tier_num=tn
		d.tier=["junk","common","fine","rare","epic","legendary","mythic"][tn-1]
		if float(TIER.get(old_tier,0))>=float(TIER[d.tier]):d.tier=old_tier
		d.rank=0 if tn<=3 else 1 if tn<=5 else 2
	elif q.has("tier"):
		d.rank={"junk":0,"common":0,"fine":0,"rare":1,"epic":1}.get(q.tier,2)
	d.main=0.0 if d.has("look_only") else main(d.slot,d)
	items[key]=d

func _unlock_look_of(key:String) -> void:
	if not items.has(key):return
	var d:Dictionary=items[key]
	var aliases:Dictionary=looks_manifest.get("r6_aliases",{})
	var lk:String=str(aliases.get(d.get("look",""),d.get("look","")))
	var added:=false
	if lk!="" and not unlocked_looks.has(lk):
		unlocked_looks[lk]=true
		added=true
	var plk:String=str(aliases.get(d.get("pants_look",""),d.get("pants_look","")))
	if plk!="" and not unlocked_looks.has(plk):
		unlocked_looks[plk]=true
		added=true
	var part:String="bottom" if d.slot=="belt" else PART.get(d.slot,"")
	for style in looks_manifest.tiers.get(part,{}).get(str(int(d.tier_num)),[]):
		if not unlocked_looks.has(style):
			unlocked_looks[style]=true
			added=true
	if added:track_hidden("looks_unlocked",0,unlocked_looks.size())

func _record_set_piece(id:String) -> bool:
	if not items.has(id):return false
	var skey:String=str(items[id].get("set",""))
	if skey=="" or not sets_data.sets.has(skey):return false
	var arr:Array=set_collected.get(skey,[])
	var base_id:=id.get_slice("#",0)
	if base_id in arr:
		purse.set_shard=int(purse.get("set_shard",0))+1
		return false
	arr.append(base_id)
	set_collected[skey]=arr
	if arr.size()>=sets_data.sets[skey].members.size():
		set_completed.emit(skey,sets_data.sets[skey])
	return true

func gain(id:String,as_unid:=false) -> String:
	if not items.has(id):return ""
	var key:=id
	if not key in owned:
		owned.append(key)
	elif as_unid:
		var n:=2
		while key in owned or inst.has(key):
			key="%s#%d"%[id,n]
			n+=1
		inst[key]={"level":now_level}
		_merge(key)
		owned.append(key)
	elif int(items[id].rank)==2 and int(items[id].get("stars",1))<5:
		inst[id]=inst.get(id,{"level":items[id].level}).merged({"stars":int(items[id].get("stars",1))+1,"level":maxi(now_level,int(items[id].level))},true)
		_merge(id)
		if worn.values().has(id):refresh()
	if key==items[key].id and not worn.values().has(key) and now_level>int(items[key].level):
		inst[key]=inst.get(key,{}).merged({"level":now_level},true)
		_merge(key)
	var tn:=tier_of(key)
	if as_unid and (tn>=4 or str(items[key].get("set",""))!=""):
		unid[key]=true
	else:
		_unlock_look_of(key)
		_record_set_piece(key)
	changed.emit()
	return key

func _roll_affixes(tnum:int,lv:int) -> Dictionary:
	var keys:=affix.keys().filter(func(k):return affix[k] is Dictionary)
	var cnt:=clampi(tnum-2,1,4)
	var picked:=[]
	var is_top:=false
	var used:={}
	for _i in cnt:
		var k:String=str(keys[_rng.randi()%keys.size()])
		var guard:=0
		while used.has(k) and guard<12:
			k=str(keys[_rng.randi()%keys.size()])
			guard+=1
		used[k]=true
		var base_v:=float(2+tnum*2+int(lv/4.0))
		var roll:=_rng.randf_range(0.75,1.25)
		if roll>=1.16:is_top=true
		picked.append([k,maxi(1,int(round(base_v*roll)))])
	return {"aff":picked,"top":is_top}

func identify(key:String,free_in_village:=false) -> Dictionary:
	if not items.has(key) or not is_unid(key):return {"ok":false,"why":"這件已經鑑定過了"}
	if not free_in_village:
		if int(purse.get("scroll",0))<=0:return {"ok":false,"why":"鑑定卷不夠，回村可免費鑑定"}
		purse.scroll=int(purse.scroll)-1
	var tn:=tier_of(key)
	var lv:=int(items[key].get("level",now_level))
	var rolled:=_roll_affixes(tn,lv)
	var q:Dictionary=inst.get(key,{}).duplicate()
	q.aff=rolled.aff
	q.level=maxi(lv,now_level)
	inst[key]=q
	_merge(key)
	unid.erase(key)
	_unlock_look_of(key)
	_record_set_piece(key)
	track_hidden("identifies",1)
	changed.emit()
	var d:Dictionary=items[key]
	var hid_id:String=str(d.get("hidden_id",""))
	var h_hint:=""
	if hid_id!="" and hidden_data.has(hid_id):
		h_hint=hidden_data[hid_id].effect if hidden_done.has(hid_id) else "？？？　提示："+str(hidden_data[hid_id].hint)
	return {
		"ok":true,"key":key,"name":d.name,"tier_num":tn,"tier_name":TIER_NUM_NAME.get(tn,"稀有"),
		"ability":ability_of(key),"affixes":affix_lines(d),"top":rolled.top or tn>=7,
		"hidden_hint":h_hint,"set":str(d.get("set",""))
	}

func identify_all(free_in_village:=false) -> Dictionary:
	var list:=unid_list()
	var done:=[]
	var top_n:=0
	for k in list:
		if not free_in_village and int(purse.get("scroll",0))<=0:break
		var r:=identify(k,free_in_village)
		if r.get("ok",false):
			done.append(r)
			if r.get("top",false):top_n+=1
	return {"ok":done.size()>0,"count":done.size(),"left":unid_list().size(),"top_n":top_n,"items":done}

func _today_key() -> String:
	var dt:=Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d"%[dt.year,dt.month,dt.day]

func reidentify_left() -> int:
	var tk:=_today_key()
	if tk<reid_day:return 0
	if reid_day!=tk:
		reid_day=tk
		reid_used=0
	return maxi(0,REID_DAILY_CAP-reid_used)

func can_reroll(key:String) -> bool:
	return key!=r15_state.get("forge",{}).get("pending",{}).get("key","") and reid_pending.is_empty() and key in owned and items.has(key) and not is_unid(key) and tier_of(key)>=4 and not items[key].has("look_only")

func reidentify_roll(key:String,by_scroll:=false) -> Dictionary:
	if not can_reroll(key):return {"ok":false,"why":"這件裝備無法再鑑定"}
	if by_scroll:
		if int(purse.get("scroll",0))<1:return {"ok":false,"why":"鑑定卷不夠"}
		purse.scroll=int(purse.scroll)-1
	else:
		if reidentify_left()<=0:return {"ok":false,"why":"今天的廣告再鑑定次數已用完"}
		reid_used+=1
	var d:Dictionary=items[key]
	var old_aff:Array=d.get("aff",[]).duplicate(true)
	var tn:=tier_of(key)
	var lv:=int(d.get("level",now_level))
	var rolled:=_roll_affixes(tn,lv)
	reid_pending={"key":key,"old_aff":old_aff,"new_aff":rolled.aff,"top":rolled.top}
	changed.emit()
	return reidentify_options()

func reidentify_options() -> Dictionary:
	if reid_pending.is_empty():return {}
	return {"ok":true,"key":reid_pending.key,"old_lines":_fmt_affixes(reid_pending.old_aff),"new_lines":_fmt_affixes(reid_pending.new_aff),"left":reidentify_left()}

func reidentify_pick(take_new:bool) -> Dictionary:
	if reid_pending.is_empty():return {"ok":false}
	var key:String=str(reid_pending.key)
	if take_new and items.has(key):
		var q:Dictionary=inst.get(key,{}).duplicate()
		q.aff=reid_pending.new_aff
		inst[key]=q
		_merge(key)
		if worn.values().has(key):refresh()
	reid_pending={}
	changed.emit()
	return {"ok":true,"key":key,"took_new":take_new}

func adopt(id:String,q:Dictionary,veteran_level:=1) -> String:
	if not items.has(id):return ""
	var key:=id
	var n:=2
	while inst.has(key) or key in owned:
		key="%s#%d"%[id,n]
		n+=1
	var q2:=q.duplicate(true)
	if veteran_level>=100:
		var tn:=maxi(_tier_floor(str(q2.get("tier",""))),mini(7,5+int(q2.get("plus",0)/5)+int(q2.get("stars",1)/3)))
		q2.tier_num=tn
		var sl:String=str(items[id].slot)
		var part:String=PART.get(sl,"")
		if part=="belt":
			var bpool:Array=looks_manifest.tiers.get("bottom",{}).get(str(tn),[])
			if bpool.size():q2.pants_look=bpool[abs(hash(key))%bpool.size()]
		elif looks_manifest.tiers.has(part):
			var pool:Array=looks_manifest.tiers[part].get(str(tn),[])
			if pool.size() and not str(items[id].get("look","")).begins_with("set_"):
				q2.look=pool[abs(hash(key))%pool.size()]
	inst[key]=q2
	_merge(key)
	owned.append(key)
	unid.erase(key) # 1.x 舊裝一律已鑑定
	_unlock_look_of(key)
	_record_set_piece(key)
	return key

static func label(q:Dictionary) -> String:
	var tn:=int(q.get("tier_num",3))
	var tname:String=TIER_NUM_NAME.get(tn,TIER_NAME.get(q.get("tier","fine"),"精良"))
	return "%s　%d 級%s%s"%[tname,int(q.get("level",1)),"　+%d"%int(q.plus) if int(q.get("plus",0))>0 else "","　%d 星"%int(q.stars) if int(q.get("stars",0))>1 else ""]

func main_text(q:Dictionary) -> String:
	if float(q.get("main",0))<=0:return ""
	return ("攻擊" if ATK.has(q.slot) else "生命")+" +"+String.num(float(q.main)*100,2)+"%"

func _fmt_affixes(arr:Array) -> Array:
	var out:=[]
	for a in arr:
		if affix.has(a[0]) and affix[a[0]] is Dictionary:
			out.append(affix[a[0]].t%String.num(float(a[1])*float(affix[a[0]].get("k",1.0)),1).trim_suffix(".0"))
	return out

func affix_lines(q:Dictionary) -> Array:
	return _fmt_affixes(q.get("aff",[]))

func affix_text(q:Dictionary) -> String:
	return "、".join(affix_lines(q))

func hidden_info(id:String) -> Dictionary:
	if not items.has(id):return {}
	var hid_id:String=str(items[id].get("hidden_id",""))
	if hid_id=="" or not hidden_data.has(hid_id):return {}
	var h:Dictionary=hidden_data[hid_id]
	var cur:=int(hidden_prog.get(h.track,0))
	return {"id":hid_id,"name":h.name,"unlocked":hidden_done.has(hid_id),"hint":h.hint,"effect":h.effect,"cur":cur,"need":int(h.need),"ability":h.ability}

var _r12_busy:=false

func _r12_progress(event:String,delta:int) -> Array:
	var unlocked:Array=[]
	if delta<=0 or _r12_busy:return unlocked
	_r12_busy=true
	var seen:Dictionary={}
	for slot in worn:
		var item:Dictionary=items.get(power_key(worn[slot]),{})
		var code:String=str(item.get("id",""))
		if not code.begins_with("r12_") or seen.has(code):continue
		seen[code]=true
		var hid:String=str(item.get("hidden_id",""))
		if hidden_done.has(hid):continue
		var entry:Dictionary=hidden_data.get(hid,{})
		if entry.get("event","")!=event or entry.get("track","")!=code:continue
		var total:int=mini(int(entry.need),int(hidden_prog.get(code,0))+delta)
		hidden_prog[code]=total
		if total>=int(entry.need):
			hidden_done[hid]=true
			unlocked.append(entry)
	for entry in unlocked:hidden_unlocked.emit(entry)
	_r12_busy=false
	return unlocked

func r12_event(event:String) -> void:
	if not _r12_progress(event,1).is_empty():refresh()

func record_total(metric:String,daily:bool) -> void:
	if metric=="kills":track_hidden("kills_total",1)
	elif metric=="clear" and not daily:track_hidden("clears_total",1)

func restore_totals(kills:int,clears:int) -> void:
	track_hidden("kills_total",0,maxi(kills,int(hidden_prog.get("kills_total",0))))
	track_hidden("clears_total",0,maxi(clears,int(hidden_prog.get("clears_total",0))))

func track_hidden(track_key:String,delta:=1,set_abs:=-1) -> Array:
	var cur:=int(hidden_prog.get(track_key,0))
	cur=set_abs if set_abs>=0 else cur+delta
	hidden_prog[track_key]=cur
	var newly:Array=_r12_progress(track_key,delta) if track_key in ["chain_hits","hit3_count","skill_multi5","skills_cast"] else []
	for h in hidden_by_track.get(track_key,[]):
		if not hidden_done.has(h.id) and cur>=int(h.need):
			hidden_done[h.id]=true
			newly.append(h)
			hidden_unlocked.emit(h)
	if newly.size():refresh()
	return newly

func active_set_counts() -> Dictionary:
	var c:={}
	for s in worn:
		var d:Dictionary=items[worn[s]]
		var sk:String=str(d.get("set",""))
		if sk!="":c[sk]=int(c.get(sk,0))+1
	return c

func completed_sets() -> Array:
	var out:=[]
	for sk in sets_data.sets:
		var need:int=sets_data.sets[sk].members.size()
		if (set_collected.get(sk,[]) as Array).size()>=need:out.append(sk)
	return out

func set_collection_bonus() -> float:
	return minf(float(sets_data.get("max_collect_bonus",0.05)),completed_sets().size()*float(sets_data.get("per_set_bonus",0.004)))

func stage_sets(stage_id:int) -> Array:
	var out:=[]
	for sk in sets_data.sets:
		if sets_data.sets[sk].stages.any(func(n):return int(n)==stage_id):out.append(sk)
	return out

func stage_sets_hint(stage_id:int) -> String:
	var names:=stage_sets(stage_id).map(func(sk):return str(sets_data.sets[sk].name))
	return "、".join(names.slice(0,2))+("等 %d 套"%names.size() if names.size()>2 else "")

func pick_fair_set_drop(stage_id:int) -> String:
	var cands:=stage_sets(stage_id)
	if cands.is_empty():cands=sets_data.sets.keys()
	var skey:String=str(cands[_rng.randi()%cands.size()])
	var mems:Array=sets_data.sets[skey].members
	var have:Array=set_collected.get(skey,[])
	var missing:=mems.filter(func(m):return not m in have)
	var pk:="s%d"%stage_id
	var miss_n:=int(pity_miss.get(pk,0))
	var missing_prob:=minf(0.95,0.45+miss_n*0.15)
	if missing.size()>0 and _rng.randf()<missing_prob:
		pity_miss[pk]=0
		return str(missing[_rng.randi()%missing.size()])
	pity_miss[pk]=miss_n+1
	return str(mems[_rng.randi()%mems.size()])

func exchange_set_piece(skey:String,member_id:String) -> Dictionary:
	var cost:=int(sets_data.get("shard_cost",4))
	if not sets_data.sets.has(skey) or not member_id in sets_data.sets[skey].members:return {"ok":false,"why":"無效套裝部件"}
	if member_id in set_collected.get(skey,[]):return {"ok":false,"why":"這件已經有了，沒扣碎片。"}
	if int(purse.get("set_shard",0))<cost:return {"ok":false,"why":"套裝碎片不足（需 %d 份）"%cost}
	purse.set_shard=int(purse.set_shard)-cost
	var key:=gain(member_id,false)
	return {"ok":true,"key":key,"name":items[key].name}

func total_tier_looks_count() -> int:
	return int(looks_manifest.summary.tier_looks_total)

func collected_looks_count() -> int:
	var seen:Dictionary={}
	for tiers in looks_manifest.tiers.values():
		for row in tiers.values():
			for look in row:
				if unlocked_looks.has(look):seen[look]=true
	return seen.size()

func apply_transmog(slot:String,look_id:String,view:Node) -> Dictionary:
	var part:String="bottom" if slot=="bottom" else PART.get(slot,"")
	if not looks_manifest.tiers.has(part):return {"ok":false,"why":"這個部位不能換外觀。"}
	if look_id=="":
		transmog.erase(slot)
	else:
		if not unlocked_looks.has(look_id):return {"ok":false,"why":"還沒收過這款。"}
		if not looks_manifest.tiers[part].values().any(func(row):return look_id in row):return {"ok":false,"why":"這個部位穿不下。"}
		if transmog.get(slot,"")!=look_id:
			if int(purse.gold)<TRANSMOG_GOLD:return {"ok":false,"why":"需要 50 金幣。"}
			purse.gold-=TRANSMOG_GOLD
			transmog[slot]=look_id
	if view:apply_visuals(view)
	changed.emit()
	return {"ok":true,"slot":slot,"look":look_id}

func u1_regalia(view:Node,bright:float,preview:="") -> void:
	if not "regalia" in view:return
	var key:=preview
	if key.is_empty():
		var totals:=active_set_counts()
		for code in totals:
			if sets_data.sets.has(code) and totals[code]==sets_data.sets[code].members.size():
				key=code
				break
	view.regalia.select_mark(key,bright,view)

func _r17_preferences(view:Node) -> bool:
	var model:=view.get("avatar") as Node
	if model==null or not model.has_method("r17_prefer_pants"):return false
	model.call("r17_prefer_pants",str(transmog.get("bottom","")))
	return true

func apply_visuals(view:Node) -> void:
	if view==null:return
	if _r17_preferences(view):
		if not worn.has("guard") and view.worn("brassard")!="":view.wear("top","")
		if not worn.has("belt"):
			if view.worn("belt") not in ["","lamp_belt"]:view.wear("belt","")
			if not transmog.has("bottom") and view.worn("bottom")!="lamp_pants":view.wear("bottom","")
	for at in PART:
		if not worn.has(at):
			var part:String=PART[at]
			var look:String=transmog.get(at,"")
			if look!="" or (view.has_method("worn") and view.worn(part)!=""):
				view.wear(part,look)
			continue
		var d:Dictionary=items[worn[at]]
		var lk:String=str(transmog.get(at,d.get("look","")))
		view.wear(PART[at],lk)
		if at=="belt":
			var plk:String=str(transmog.get("bottom",d.get("pants_look","")))
			if plk!="":view.wear("bottom",plk)
	if not worn.has("belt"):
		view.wear("bottom",str(transmog.get("bottom","")))
	elif not transmog.has("bottom") and str(items[worn.belt].get("pants_look","")).is_empty() and view.has_method("wear_tier"):
		view.wear("bottom","")

func dominant_abilities() -> Dictionary:
	var scores:={}
	var max_tier:=1
	for s in worn:
		var d:Dictionary=items[worn[s]]
		var tn:=int(d.get("tier_num",3))
		max_tier=maxi(max_tier,tn)
		if tn<=2:continue
		var wgt:float=float(tn-2)*(.8 if s in ["mainhand","offhand","guard"] else .55)
		var ab:String=str(d.get("ability",""))
		if ab!="":scores[ab]=float(scores.get(ab,0.0))+wgt
		var ac:String=str(d.get("accent",""))
		if ac!="":scores[ac]=float(scores.get(ac,0.0))+wgt*.35
	var set_c:=active_set_counts()
	var best_set_n:=0
	for sk in set_c:
		var n:=int(set_c[sk])
		best_set_n=maxi(best_set_n,n)
		if n>=2 and sets_data.sets.has(sk):
			var ab:String=str(sets_data.sets[sk].ability)
			scores[ab]=float(scores.get(ab,0.0))+float(n)*2.5
			var ac:String=str(sets_data.sets[sk].get("accent",""))
			if ac!="":scores[ac]=float(scores.get(ac,0.0))+float(n)*0.9
	if max_tier<=2 or scores.is_empty():
		return {"primary":"","accent":"","power":0.0,"max_tier":max_tier,"set_n":best_set_n}
	var arr:=scores.keys()
	arr.sort_custom(func(a,b):return float(scores[a])>float(scores[b]))
	var pri:String=str(arr[0])
	var acc:String=str(arr[1]) if arr.size()>1 else ""
	var pwr:float=clampf(0.28+(max_tier-3)*0.18+(0.35 if best_set_n>=6 else 0.16 if best_set_n>=4 else 0.0),0.0,1.28)
	return {"primary":pri,"accent":acc,"power":pwr,"max_tier":max_tier,"set_n":best_set_n}

func wear(id:String,view:Node,at:="") -> void:
	if not items.has(id) or is_unid(id):return
	var d:Dictionary=items[id]
	if at=="":at=d.slot
	worn[at]=id
	if not id in owned:gain(id,false)
	_unlock_look_of(id)
	if view and PART.has(at):
		if at=="belt":_r17_preferences(view)
		var lk:String=str(transmog.get(at,d.get("look","")))
		view.wear(PART[at],lk)
		if at=="belt":
			var plk:String=str(transmog.get("bottom",d.get("pants_look","")))
			if plk!="":view.wear("bottom",plk)
	growth.put("gear:"+at,d.get("mods",{}))
	var tn:=tier_of(id)
	if tn>=5 and not tier_seen.has(str(tn)):
		tier_seen[str(tn)]=true
		tier_reveal.emit(tn,id)
	refresh()

func refresh() -> void:
	var a:=0.0
	var h:=0.0
	if r15_forge:r15_forge.refresh_worn(self)
	growth.drop("aff:")
	growth.drop("hid:")
	var cb:=set_collection_bonus()
	if cb>0:growth.put("set_codex",{"atk.power":["x",1.0+cb],"hp":["x",1.0+cb]})
	else:growth.drop("set_codex")
	for s in worn:
		var d:Dictionary=items[worn[s]]
		if ATK.has(d.slot):a+=float(d.main)
		else:h+=float(d.main)
		var i:=0
		for q in d.get("aff",[]):
			var rule:Dictionary=affix.get(q[0],{})
			var m:={}
			for k in rule.get("m",{}):
				var v:=float(q[1])*float(rule.get("k",1.0))*float(rule.m[k][1])
				m[k]=["x",1.0+v] if rule.m[k][0]=="x" else ["+",v]
			growth.put("aff:%s%d"%[s,i],m)
			i+=1
		var hid_id:String=str(d.get("hidden_id",""))
		if hid_id!="" and hidden_done.has(hid_id) and hidden_data.has(hid_id):
			growth.put("hid:"+s,hidden_data[hid_id].get("mods",{}))
	growth.put("main",{"atk.power":["x",1.0+a],"skill.power":["x",1.0+a],"hp":["x",1.0+h]} if a+h>0 else {})
	changed.emit()

func can_wear(id:String) -> bool:
	if not items.has(id) or is_unid(id):return false
	var d:Dictionary=items[id]
	return not d.has("look_only") and (d.job in ["通用",active_job] or not d.slot in ["mainhand","offhand"])

func can_drop(id:String) -> bool:
	return items[id].job in ["通用",active_job] and items[id].get("drop",true)

func about(id:String) -> String:
	if is_unid(id):return "【未鑑定】需鑑定後才能穿戴並顯露詞條與能力（回村免費鑑定）。"
	var d:Dictionary=items[id]
	if d.job in ["通用",active_job]:return str(d.text).replace("影偶","骨兵")
	var title:String={"拾燈人":"先鋒隊長","皮影師":"死靈法師","引雷人":"雷鳴術士"}.get(d.job,d.job)
	return "這是%s的裝備。"%title+("換職業後才能穿。" if not can_wear(id) else "現在只算主屬性，換職業後才有額外效果。")

func _job_hand(tag:String,slot:String,starters:Array) -> String:
	var best_id:=""
	var best_score:=-INF
	for id in owned+starters:
		if not items.has(id) or is_unid(id):continue
		var row:Dictionary=items[id]
		if row.slot!=slot or row.job!=tag or row.has("look_only"):continue
		var value:=FIT.score(row,{})
		if value>best_score:
			best_id=id
			best_score=value
	return best_id

func preview_mainhand(job:Dictionary,loadouts:Dictionary) -> String:
	var tag:=str(job.job_tag)
	if tag==active_job:return str(worn.get("mainhand",""))
	var saved:=str(loadouts.get(job.id,{}).get("mainhand",""))
	if saved in owned and items.has(saved) and not is_unid(saved):
		var row:Dictionary=items[saved]
		if row.slot=="mainhand" and row.job in [tag,"通用"] and not row.has("look_only"):return saved
	return _job_hand(tag,"mainhand",job.start)

func switch_job(job_tag:String,start_ids:Array,view:Node,first_switch:=false) -> void:
	if active_job!=job_tag:_wore.clear()
	active_job=job_tag
	for sid in start_ids:
		if items.has(sid) and not sid in owned:gain(sid,false)
	for sl in ["mainhand","offhand"]:
		var cur:String=worn.get(sl,"")
		if first_switch:
			var preferred:=_job_hand(job_tag,sl,start_ids)
			if preferred!="":
				wear(preferred,view,sl)
				continue
		if cur!="" and can_wear(cur):continue
		var cands:Array=owned.filter(func(i):return items[i].slot==sl and can_wear(i))
		if cands.size():
			cands.sort_custom(func(a,b):return FIT.score(items[a],{})>FIT.score(items[b],{}))
			wear(cands[0],view,sl)
		elif cur!="":
			worn.erase(sl)
			growth.drop("gear:"+sl)
			if view and PART.has(sl):view.wear(PART[sl],"")
	apply_visuals(view)
	refresh()

func bag(slot:="") -> Array:
	return owned.filter(func(i):return slot=="" or items[i].slot==slot)

func versus(id:String) -> int:
	if is_unid(id):return 0
	return FIT.versus(items,id,worn.get(items[id].slot,""))

func best(weights:={}) -> Dictionary:
	return FIT.best(items,owned.filter(can_wear),slots(),weights)

func slots() -> Array:
	return PART.keys()

func plan(taste:String) -> Array:
	return FIT.plan(items,owned.filter(can_wear),worn,slots(),FIT.TASTE.get(taste,{}),locked)

var _wore:Dictionary={}
func dress(taste:String,view:Node) -> int:
	var list:=plan(taste)
	_wore=worn.duplicate()
	for q in list:wear(q.to,view)
	return list.size()

func can_undress() -> bool:
	return not _wore.is_empty()

func undress(view:Node) -> void:
	for s in _wore:
		if worn.get(s,"")!=_wore[s]:wear(_wore[s],view)
	_wore={}

func junk() -> Array:
	return owned.filter(func(i):return not forge_guard(i) and not reserved_hands.has(i) and i!=reid_pending.get("key","") and not is_unid(i) and items[i].rank<2 and str(items[i].get("set",""))=="" and not locked.has(i) and not worn.values().has(i) and not i in _wore.values() and versus(i)<0)

func worth(ids:Array,how:String) -> int:
	var n:=0
	for i in ids:n+=(20 if how=="gold" else 1)*int(pow(3,items[i].rank))
	return n

func can_restore() -> bool:
	return not _undo.is_empty() and _undo.ids.any(func(k):return not k in owned)

func upgrade_cost(id:String) -> Dictionary:
	if not items.has(id) or is_unid(id):return {}
	var d:Dictionary=items[id]
	if d.has("look_only"):return {}
	var cur_p:=int(d.get("plus",0))
	var cur_lv:=int(d.get("level",1))
	var next_p:=mini(MAX_PLUS,cur_p+1)
	var next_lv:=maxi(cur_lv,now_level)
	if next_p==cur_p and next_lv==cur_lv:return {}
	var rk:=int(d.get("rank",0))+1
	var gold:=(120+cur_p*90)*rk+(maxi(0,next_lv-cur_lv)*40)
	var sand:=(2+cur_p)*rk+maxi(0,(next_lv-cur_lv)/3)
	var sim:=d.duplicate()
	sim.plus=next_p
	sim.level=next_lv
	var next_m:=main(d.slot,sim)
	return {"gold":gold,"sand":sand,"cur_plus":cur_p,"next_plus":next_p,"cur_level":cur_lv,"next_level":next_lv,"cur_main":float(d.get("main",0)),"next_main":next_m}

func can_upgrade(id:String) -> bool:
	if not id in owned or is_unid(id):return false
	var c:=upgrade_cost(id)
	return not c.is_empty() and int(purse.gold)>=int(c.gold) and int(purse.sand)>=int(c.sand)

func upgrade(id:String) -> Dictionary:
	if not id in owned or is_unid(id):return {"ok":false,"why":"無法強化此裝備"}
	var c:=upgrade_cost(id)
	if c.is_empty():return {"ok":false,"why":"已經強化到頂了"}
	if int(purse.gold)<int(c.gold) or int(purse.sand)<int(c.sand):return {"ok":false,"why":"金幣或鍛砂不夠"}
	purse.gold-=int(c.gold)
	purse.sand-=int(c.sand)
	var q:Dictionary=inst.get(id,{}).duplicate()
	q.plus=int(c.next_plus)
	q.level=int(c.next_level)
	inst[id]=q
	_merge(id)
	track_hidden("upgrades",1)
	if int(q.plus)>=5:track_hidden("plus5_owned",0,1)
	if worn.values().has(id):refresh()
	else:changed.emit()
	return {"ok":true,"plus":q.plus,"level":q.level,"gold":c.gold,"sand":c.sand}

static func _r24_regular(d:Dictionary) -> bool:
	var code:=str(d.get("id",""))
	return (not code.is_empty() and not "#" in code and not code.begins_with("set_")
		and not d.has("look_only") and bool(d.get("drop",true)) and str(d.get("set","")).is_empty()
		and int(d.get("tier_num",0)) in [1,2,3,4,5] and _tier_floor(str(d.get("tier","")))<=5)

func r24_altar_key(code:String) -> String:
	var base:Dictionary=r24_altar_book[code]
	if _r24_regular(items[code]) and tier_of(code)==int(base.tier_num) and not is_unid(code):
		return code
	var key:=code+"#altar24"
	if not inst.has(key):
		inst[key]={"tier":base.tier,"tier_num":base.tier_num,"level":now_level,
			"plus":0,"stars":1,"aff":[],"holes":[],"look":base.get("look",""),
			"pants_look":base.get("pants_look","")}
		_merge(key)
	return key

func _r24_craftable(id:String) -> bool:
	return (not "#" in id and items.has(id) and _r24_regular(items[id])
		and items[id].job in ["通用",active_job] and not is_unid(id))

func craft_pool() -> Array:
	var out:=[]
	for id in items:
		if _r24_craftable(id):out.append(id)
	out.sort_custom(func(a,b):return int(items[a].tier_num)>int(items[b].tier_num) or (int(items[a].tier_num)==int(items[b].tier_num) and str(a)<str(b)))
	return out

func craft_cost(id:String) -> Dictionary:
	if not _r24_craftable(id):return {}
	var r:=int(items[id].rank)
	return [{"gold":240,"sand":4},{"gold":680,"sand":10},{"gold":2400,"sand":28}][clampi(r,0,2)]

func craft(id:String) -> Dictionary:
	if not _r24_craftable(id):return {"ok":false,"why":"這件裝備不能指定打造，材料沒扣。"}
	var c:=craft_cost(id)
	if int(purse.gold)<int(c.gold) or int(purse.sand)<int(c.sand):return {"ok":false,"why":"金幣或鍛砂不夠"}
	purse.gold-=int(c.gold)
	purse.sand-=int(c.sand)
	gain(id,false)
	changed.emit()
	return {"ok":true,"id":id,"gold":c.gold,"sand":c.sand}

func clear(ids:Array,how:String) -> Dictionary:
	var ok:=ids.filter(func(i):return not forge_guard(i) and not reserved_hands.has(i) and i!=reid_pending.get("key","") and i in owned and not is_unid(i) and not locked.has(i) and not worn.values().has(i))
	if ok.is_empty() or not how in ["gold","sand"]:return {"count":0,"got":0}
	_undo={"ids":ok,"how":how,"prices":{}}
	for i in ok:_undo.prices[i]=worth([i],how)
	var got:=worth(ok,how)
	for i in ok:owned.erase(i)
	purse[how]+=got
	return {"count":ok.size(),"got":got}

func undo() -> bool:
	if not can_restore():return false
	var pending:Array=_undo.ids.filter(func(k):return not k in owned)
	var cost:=0
	for k in pending:cost+=int(_undo.prices[k])
	var how:String=_undo.how
	if int(purse[how])<cost:return false
	purse[how]=int(purse[how])-cost
	owned.append_array(pending)
	_undo={}
	return true

func dump() -> Dictionary:
	return {
		"worn":worn,"owned":owned,"locked":locked.keys(),"purse":purse,"inst":inst,
		"unid":unid.keys(),"set_collected":set_collected,"pity_miss":pity_miss,
		"hidden_prog":hidden_prog,"hidden_done":hidden_done.keys(),
		"unlocked_looks":unlocked_looks.keys(),"transmog":transmog,
		"tier_seen":tier_seen.keys(),"reid_day":reid_day,"reid_used":reid_used,"reid_pending":reid_pending,
	}

func restore(d:Dictionary,view:Node) -> void:
	inst=d.get("inst",{})
	for k in inst:
		if items.has(str(k).get_slice("#",0)):_merge(k)
	for k in d.get("purse",{}):purse[k]=int(d.purse[k])
	for k in d.get("locked",[]):locked[k]=true
	for k in d.get("unid",[]):unid[k]=true
	set_collected=d.get("set_collected",{})
	pity_miss=d.get("pity_miss",{})
	hidden_prog=d.get("hidden_prog",{})
	for k in d.get("hidden_done",[]):hidden_done[k]=true
	var aliases:Dictionary=looks_manifest.get("r6_aliases",{})
	for k in d.get("unlocked_looks",[]):
		unlocked_looks[aliases.get(k,k)]=true
	transmog=d.get("transmog",{})
	for slot in transmog:
		var current:String=transmog[slot]
		if aliases.has(current):
			transmog[slot]=aliases[current]
			unlocked_looks[aliases[current]]=true
	for k in d.get("tier_seen",[]):tier_seen[str(k)]=true
	reid_day=str(d.get("reid_day",""))
	reid_used=clampi(int(d.get("reid_used",0)),0,REID_DAILY_CAP)
	for k in d.get("owned",[]):
		if items.has(k) and not k in owned:
			owned.append(k)
			if not is_unid(k):_unlock_look_of(k)
	var pending:Variant=d.get("reid_pending",{})
	if pending is Dictionary and pending.get("key","") in owned and pending.get("old_aff") is Array and pending.get("new_aff") is Array:
		reid_pending=pending.duplicate(true)
	for s in d.get("worn",{}):
		if items.has(d.worn[s]) and not is_unid(d.worn[s]):wear(d.worn[s],view,s)
	apply_visuals(view)
	var keep:Dictionary=d.get("keep",{})
	var clears:=maxi(int(d.get("lamps",0)),int(keep.get("r14",{}).get("story",{}).get("cleared",0)))
	clears=maxi(clears,keep.get("clears",[]).size())
	var kills:=int(keep.get("dgoals",{}).get("kills",0)) if not hidden_prog.has("kills_total") else 0
	restore_totals(kills,clears)
