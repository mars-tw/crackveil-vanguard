extends RefCounted
## All irreversible random choices are made when the event is committed.
## Reopening a bag only moves its already rolled item to an inventory bin.
const CAT := preload("res://scripts/services/armory_catalog.gd")
const ITEMS := preload("res://scripts/services/gear_items.gd")
const MARKET := preload("res://scripts/services/gear_market.gd")
const MODES := ["campaign","dungeon","spire","world_boss","boss_rush","endless","daily_rift","special_trial","elemental"]
const FAMILIES := {"fire":"烈焰","frost":"霜潮","light":"雷光","dark":"幽影"}

static func _rune(inv,s:Dictionary,stage:String,key:String,family:String="") -> void:
	var choices:=[]
	for rune in CAT.runes():
		if (family=="" and rune.source==stage) or (family!="" and rune.family==family):
			choices.append(rune.id)
	if not choices.is_empty():
		var rng:=ITEMS.stream("rune/"+key)
		inv.add_rune(s,choices[rng.randi_range(0,choices.size()-1)],1,1)

static func _bag(inv,s:Dictionary,receipt:Dictionary,source:int,level:int,key:String,stage:String,first:bool=false) -> void:
	if s.claims.has(key):return
	var rng:=ITEMS.stream(key)
	var data:=CAT.economy()
	var pity:bool=source==4 and int(s.pity.get(stage,0))>=int(data.pity.threshold)-1
	var weights:Array=data.pity.weights if pity else data.sources[source].weights
	var index:=ITEMS.quality(weights,rng)
	if first:index=maxi(index,1)
	var tier:String=data.tiers[index].id
	if source==4:s.pity[stage]=0 if index>=3 else int(s.pity.get(stage,0))+1
	var pool:=[]
	var usable:=[]
	for def in CAT.all_items():
		if (index<3 and def.kind=="base" and def.source=="drop") or (index>=3 and def.kind==tier and def.source==stage):
			pool.append(def.id)
			if ITEMS.usable(def,inv.meta.captain_path):usable.append(def.id)
	var uid:String=inv._next_uid(s)
	var bag:={"uid":uid,"source":stage,"level":level,"tier":tier,"event":key,"source_index":source,"pity":pity,"item":{}}
	if pool.is_empty() or usable.is_empty():
		bag.any_stage=pool.is_empty()
	else:
		var picks:=usable if first or (index>=3 and rng.randf()<0.8) else pool
		var def_id:String=picks[rng.randi_range(0,picks.size()-1)]
		bag.item=ITEMS.make_item(uid,def_id,tier,level,key,key+"/affixes",s.revision+1)
	s.bags.append(bag)
	s.claims[key]=true
	receipt.added+=1
	receipt.changed=true
	match source:
		0,1,5:s.sand+=1 if source==0 else 2
		3,4,7:s.sigils[stage]=int(s.sigils.get(stage,0))+(1 if source==3 else 2)
		6:
			if level in [15,30]:
				receipt.cores-=1
	if source in [2,4,5]:_rune(inv,s,stage,key)

static func settle(inv,s:Dictionary,event:Dictionary) -> Dictionary:
	var run:=str(event.get("run",""))
	var stage:=str(event.get("stage",""))
	var mode:=str(event.get("mode","campaign"))
	if mode=="":mode="campaign"
	var no:int=inv.stage_no(stage)
	if run=="" or no<1 or not mode in MODES or event.get("practice",false) or event.get("online",false) or event.get("bot",false):
		return inv._error("此場次無單機遠征獎勵")
	var q:={"ok":true,"op":"reward","tx_id":"reward-%d"%s.revision,"message":"沒有新增獎勵","added":0,"cores":0,"changed":false}
	var prefix:="%d:%s/%s/"%[run.length(),run,mode]
	var win:bool=event.get("win",false)==true
	var floor_id:=int(event.get("floor",0))
	var level:=mini(30,3*no)
	match mode:
		"campaign":
			var regular:=clampi(int(event.get("kills",0))/300,0,2)
			# Mark the first qualifying bag as soon as it is earned. Quitting
			# after 300 kills must not re-enable the starter guarantee.
			var starter:bool=stage=="moon" and not s.claims.has("first_moon")
			if starter and win:regular=maxi(regular,1)
			for i in regular:
				var key:=prefix+"regular"+str(i)
				_bag(inv,s,q,0,level,key,stage,starter and i==0)
			if starter and regular>0:
				s.claims.first_moon=true
				q.changed=true
			for i in clampi(int(event.get("elites",0))/3,0,2):
				_bag(inv,s,q,1,level,prefix+"elite"+str(i),stage)
			if int(event.get("seals",0))>=3:_bag(inv,s,q,2,level,prefix+"seals",stage)
			if int(event.get("bosses",0))>0:_bag(inv,s,q,3,level,prefix+"boss",stage)
			if win and event.get("final",false):_bag(inv,s,q,4,level,prefix+"final",stage)
		"endless":
			var groups:=maxi(0,int(event.get("wave",0))/5)
			for i in mini(groups,2):
				_bag(inv,s,q,9,mini(30,level+i+1),prefix+"group"+str(i),stage)
		"dungeon":
			if win and floor_id==3:_bag(inv,s,q,5,level,prefix+"clear",stage)
		"spire":
			if win and floor_id>0 and floor_id<=30 and floor_id%5==0:
				_bag(inv,s,q,6,floor_id,"spire/"+str(floor_id),stage)
		_:
			if inv.day()<s.day:return inv._error("日期異常，請確認時間")
			var day_key:="day/%d/%s"%[inv.day(),mode]
			var suffix:=""
			if mode=="boss_rush":suffix="/"+str(event.get("difficulty",""))
			if mode=="elemental":suffix="/"+str(event.get("element","")).trim_prefix("elem_")
			day_key+=suffix
			if s.claims.has(prefix+"paid") or s.claims.has(day_key):return q
			if mode=="world_boss":
				if str(event.get("grade","")).to_upper() not in ["A","S"]:return q
				_bag(inv,s,q,7,level,day_key,stage)
			elif win:
				if mode=="boss_rush":
					_bag(inv,s,q,8,level,day_key,stage)
				else:
					var family:=str(FAMILIES.get(suffix.trim_prefix("/"),""))
					if mode=="elemental" and family=="":return inv._error("沒有此元素")
					_rune(inv,s,stage,day_key,family)
					q.changed=true
					q.message="取得一枚符文"
					s.claims[day_key]=true
			if q.changed:
				s.claims[prefix+"paid"]=true
				MARKET.cycle(inv,s)
	if q.added>0:q.message="新增 %d 個裝備袋"%q.added
	return q

static func open(inv,s:Dictionary,q:Dictionary) -> String:
	var uid:=str(q.args.get("uid",""))
	if q.op=="open_box":
		var id:=str(q.args.get("id",""))
		if id not in inv.box_choices(uid):return "請選已解鎖的同品質裝備"
		for box in s.boxes:
			if box.uid!=uid:continue
			var gear:=ITEMS.make_item(uid,id,box.tier,box.level,box.event,box.event+"/affixes",s.revision+1)
			if not inv.receive(s,gear,true):return "背包與待領箱已滿，物品仍在選擇箱"
			s.boxes.erase(box)
			q.item=gear
			q.message="已領取 "+gear.name
			return ""
		return "找不到選擇箱"
	var opened:=0
	var boxed:=0
	for bag in s.bags.duplicate():
		if q.op!="open_all" and bag.uid!=uid:continue
		if bag.item.is_empty():
			s.boxes.append(bag)
			boxed+=1
		elif not inv.receive(s,bag.item,true):
			break
		else:
			q.item=bag.item
		s.bags.erase(bag)
		opened+=1
	if opened==0:
		return "背包與待領箱已滿，請先整理" if not s.bags.is_empty() else "目前沒有裝備袋"
	q.opened=opened
	q.message="已開啟 %d 個裝備袋"%opened
	if boxed>0:q.message+="，其中 %d 個為選擇箱"%boxed
	if not s.bags.is_empty():q.message+="，尚餘 %d 袋"%s.bags.size()
	return ""
