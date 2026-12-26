extends RefCounted
## Account equipment lives in the existing veil_echo save. Only the wallet
## crosses files; the journal protects that boundary by recording a revision.
const CAT := preload("res://scripts/services/armory_catalog.gd")
const ITEMS := preload("res://scripts/services/gear_items.gd")
const MARKET := preload("res://scripts/services/gear_market.gd")
const REWARDS := preload("res://scripts/services/gear_rewards.gd")
const PRIZE := preload("res://scripts/services/keepsake.gd")
const LEGACY := preload("res://scripts/services/gacha_catalog.gd")
const GROWTH := "res://scripts/services/expedition_growth.gd"
var meta: Node
var state := {}
var busy := false
var blocked := false
var _legacy_slots := {}

func _init(parent:Node) -> void:
	meta=parent
	reset()

func gm() -> Node:
	return meta.get_node("/root/GameManager")

func reset() -> void:
	blocked=false
	state={"schema":1,"revision":0,"serial":0,"items":{},"bag":[],"stash":[],"mail":[],
		"builds":{},"presets":{},"sand":0,"sigils":{},"runes":{},"blueprints":{},
		"collection":{},"cosmetics":{},"track":"","pity":{},"boxes":[],"bags":[],
		"buyback":[],"active":{},"claims":{},"free_socket":true,"refreshes":0,
		"held":{},"sold":{},"patterns_sold":{},"day":0,"week":0,"merchant_role":"captain",
		"hold_age":0,"merchant_stock":[],"pattern_ids":[],
		"last_transaction":{},"auto_salvage":false}
	for role in CAT.ROLES:
		state.builds[role]={}
		state.presets[role]=[{},{},{}]
		state.active[role]={"legendary":[],"words":[]}
		state.cosmetics[role]={}
	for rune in CAT.runes():
		state.runes[rune.id]=[0,0,0]
	for row in CAT.economy().stages:
		state.sigils[row[0]]=0
		state.pity[row[0]]=0

func day() -> int:
	# UTC +8, with a 04:00 local rather than midnight rollover.
	return day_at(Time.get_unix_time_from_system())

static func day_at(timestamp:float) -> int:
	return floori((timestamp+14400.0)/86400.0)

func week() -> int:
	return floori((day()+3)/7.0)

func capacity() -> int:
	if ResourceLoader.exists(GROWTH):
		return clampi(int(load(GROWTH).bag_limit()),40,80)
	return 40

func cleared(stage:String) -> bool:
	return gm().campaign_clears.has(stage) or meta.stage_first_clears_rewarded.has(stage)

func stage_no(stage:String) -> int:
	var n:=0
	for row in CAT.economy().stages:
		n+=1
		if row[0]==stage:return n
	return 0

func highest_level() -> int:
	var lv:=1
	for row in CAT.economy().stages:
		if cleared(row[0]): lv=3*stage_no(row[0])
	return clampi(lv,1,30)

func can_start() -> bool:
	return not blocked and (state.bag.size()<capacity() or state.mail.size()<100)

func _role(id:String) -> String:
	return str(meta.captain_path) if id.is_empty() else id

func item(uid:String) -> Dictionary:
	if uid.begins_with("proto_"):
		var parts:=uid.split("_")
		if parts.size()==3:return ITEMS.prototype(parts[1],parts[2])
	return state.items.get(uid,{})

func _equipped(s:Dictionary,role:String) -> Dictionary:
	var live := {}
	if not role in CAT.ROLES:return live
	for slot in CAT.SLOTS:
		var uid:String=s.builds[role].get(slot,"")
		if s.items.has(uid):
			live[slot]=s.items[uid]
		elif slot in ["mainhand","offhand"]:
			live[slot]=ITEMS.prototype(role,slot)
	return live

func equipped(role:String="") -> Dictionary:
	return _equipped(state,_role(role))

func worn_slot(uid:String) -> String:
	return str(state.builds[meta.captain_path].find_key(uid)) if uid in state.builds[meta.captain_path].values() else ""

func compatible(gear:Dictionary,slot:String="",role:String="") -> bool:
	var def:=CAT.item(str(gear.get("definition_id",gear.get("id",""))))
	if gear.get("prototype")==true:def=gear
	return ITEMS.usable(def,_role(role)) and (slot.is_empty() or ITEMS.same_slot(def.slot,slot))

func max_sockets(gear:Dictionary) -> int:
	return ITEMS.max_sockets(gear)

func resolve_word(gear:Dictionary,slot:String="",role:String="") -> String:
	if slot.is_empty():
		slot=worn_slot(str(gear.get("uid","")))
		if slot.is_empty():slot=str(gear.get("slot",""))
	if not compatible(gear,slot,role):return ""
	return ITEMS.resolve_word(gear,slot,_role(role))

func active_words(role:String="") -> Array:
	return state.active[_role(role)].words.duplicate()

func active_legendary(role:String="") -> Array:
	return state.active[_role(role)].legendary.duplicate()

func box_choices(uid:String) -> Array:
	for box in state.boxes:
		if box.uid==uid:
			var ids:=[]
			for def in CAT.all_items():
				if def.kind==box.tier and cleared(def.source) and (box.get("any_stage",true) or def.source==box.source):
					ids.append(def.id)
			return ids
	return []

func shop_lock(id:String) -> String:
	match id:
		"smith","hunter":
			if not cleared("moon"):return "通過第 1 關開放"
		"merchant","runes":
			if not cleared("garden"):return "通過第 2 關開放"
		"abyss":
			if meta.spire_best_floor<15:return "通過高塔第 15 層開放"
		"battle":
			if not gm().waiting_for_shop:return "請在戰鬥商亭購買"
		"guild":return "目前沒有開放"
		_:return "沒有此商店"
	return ""

func shop(id:String) -> Array:
	# Reading or mutating a displayed offer cannot change the stored shelf,
	# including nested affix arrays and week/day rollover bookkeeping.
	var s:=state.duplicate(true)
	MARKET.cycle(self,s)
	return MARKET.offers(self,s,id)

func buyback_items() -> Array:
	return state.buyback.duplicate(true) if state.day==day() else []

func _next_uid(s:Dictionary) -> String:
	s.serial+=1
	return "e%d" % s.serial

func create_item(s:Dictionary,id:String,tier:String,level:int,event:String,preview_item:Dictionary={}) -> Dictionary:
	var uid:=_next_uid(s)
	if preview_item.is_empty():
		return ITEMS.make_item(uid,id,tier,level,event,event,s.revision+1)
	var copy:=preview_item.duplicate(true)
	copy.uid=uid
	copy.source_event_id=event
	copy.revision=s.revision+1
	return copy

func receive(s:Dictionary,gear:Dictionary,allow_mail:bool) -> bool:
	if gear.is_empty() or s.items.has(gear.uid):return false
	var dest:String="bag" if s.bag.size()<capacity() else "mail"
	if dest=="mail" and (not allow_mail or s.mail.size()>=100):return false
	s.items[gear.uid]=gear
	s[dest].append(gear.uid)
	s.collection[gear.definition_id]=true
	return true

func add_rune(s:Dictionary,id:String,rank:int,delta:int) -> bool:
	if not s.runes.has(id) or rank<1 or rank>3 or s.runes[id][rank-1]+delta<0:return false
	s.runes[id][rank-1]+=delta
	return true

func _error(text:String) -> Dictionary:
	return {"ok":false,"message":text}

func preview(op:String,args:Dictionary={}) -> Dictionary:
	return _prepare(state.duplicate(true),op,args)

func _prepare(s:Dictionary,op:String,args:Dictionary) -> Dictionary:
	if blocked or busy:return _error("資料尚未復原，請稍後再試")
	if op not in ["open_all","open_bag","open_box","favorite","track","move"] and meta.gear_loadout_locked():
		return _error("請先完成進行中的冒險")
	MARKET.cycle(self,s)
	if day()<s.day and op in ["purchase","refresh","hold","sell","buy_back"]:return _error("日期異常，請確認時間")
	var signature:=JSON.stringify([op,args,s.revision,meta.captain_path,s.day])
	var q:={"ok":true,"op":op,"args":args.duplicate(true),"revision":s.revision,
		"tx_id":"gear-%s-%s"%[s.revision,signature.sha256_text().left(16)],
		"message":"已更新裝備","gold":0,"sand":0,"cores":0,"sigils":0,"confirm":false}
	var reason:=""
	if op in ["purchase","refresh","hold"]:
		reason=MARKET.apply(self,s,q)
	else:
		reason=_apply(s,q)
	if not reason.is_empty():
		q.ok=false
		q.message=reason
		return q
	if q.gold>gm().wallet_gold:return _error("金幣不足")
	if q.sand>s.sand:return _error("鍛砂不足")
	if q.cores>meta.forge_cores:return _error("鍛造核心不足")
	return q

func commit(quote:Dictionary) -> Dictionary:
	if quote.get("ok")!=true or not quote.get("args") is Dictionary or quote.get("revision")!=state.revision:
		return _error("資料已更新，請重新確認")
	var s:=state.duplicate(true)
	var q:=_prepare(s,str(quote.get("op","")),quote.args)
	if not q.ok:return q
	if q!=quote:return _error("報價已更新，請重新確認")
	return _persist(s,q)

func act(op:String,args:Dictionary={}) -> Dictionary:
	var s:=state.duplicate(true)
	var q:=_prepare(s,op,args)
	if not q.ok:return q
	if q.confirm and args.get("confirmed")!=true:return _error("請先確認這件珍貴裝備的處理方式")
	return _persist(s,q)

func settle_event(event:Dictionary) -> Dictionary:
	if blocked or busy:return _error("資料尚未復原，請稍後再試")
	var s:=state.duplicate(true)
	var q:=_reward(s,event)
	if not q.ok or not q.get("changed",false):return q
	return _persist(s,q)

func _reward(s:Dictionary,event:Dictionary) -> Dictionary:
	return REWARDS.settle(self,s,event)

# One independent draw for an actual kill. Bind the roll to the saved sortie
# and ordinal, so replaying an old checkpoint cannot reroll or copy a prize.
# Ordinary kills never clone the inventory and never touch the save file.
func defeated_treasure(run:String,kills:int,stage:String,kind:String) -> Dictionary:
	if run.is_empty() or kills<=0 or blocked or busy:return {}
	var event:="field/%d:%s/%d"%[run.length(),run,kills]
	if state.claims.has(event):return {}
	var grade:=PRIZE.grade_for_kill(event,kind)
	if grade=="":return {}
	return _store_treasure(event,stage,grade,kind)

func _store_treasure(event:String,stage:String,grade:String,kind:String) -> Dictionary:
	if blocked or busy or state.claims.has(event) or stage_no(stage)<1 or not kind in PRIZE.ODDS:return {}
	var s:=state.duplicate(true)
	var treasure:=PRIZE.stage_prize(self,s,grade,event)
	if treasure.is_empty():return {}
	treasure.found_in=stage
	treasure.found_on=kind
	if not receive(s,treasure,true):
		s.bags.append({"uid":treasure.uid,"tier":grade,"source":stage,"level":treasure.level,
			"event":event,"source_index":-2,"pity":false,"item":treasure})
	s.claims[event]=true
	var q:=_persist(s,{"ok":true,"op":"keepsake","tx_id":event,"item":treasure,"message":"珍品已保留"})
	if not q.ok:
		gm().announce("這件珍品還沒存起來，請看看手機空間夠不夠。")
		return {}
	return treasure

# Old gear stays in its original collection. The index maps by definition
# instead of creating a second sellable instance with a second set of stats.
func legacy_items() -> Dictionary:
	var entries:={}
	if _legacy_slots.is_empty():
		for def in LEGACY.all_338_codex_items():
			if def.get("category")=="gear":_legacy_slots[def.id]=def.slot
	for id in _legacy_slots:
		var level := int(meta.relic_levels.get(id,0))
		if level<=0:continue
		entries[id]={"slot":_legacy_slots[id],"rank":level,"affix":meta.relic_affixes.get(id,{}),"equipped":meta.gacha_gear_equipped.has(id)}
	return entries

func snapshot() -> Dictionary:
	state.legacy=legacy_items()
	return state

func migrate_v1(raw:Variant={}) -> void:
	if not raw is Dictionary or raw.get("schema",1)!=1:
		blocked=true
		return
	for key in state:
		if raw.has(key) and typeof(raw[key])!=typeof(state[key]):
			blocked=true
			return
	var restored:=state.duplicate(true)
	restored.merge(raw,true)
	if restored.sand<0 or restored.serial<0 or restored.revision<0:
		blocked=true
		return
	for stage in CAT.economy().stages:
		var id:String=stage[0]
		if not restored.sigils.get(id) is int or restored.sigils[id]<0 or not restored.pity.get(id) is int or restored.pity[id]<0 or restored.pity[id]>=5:
			blocked=true
			return
	for role in CAT.ROLES:
		if not restored.builds.get(role) is Dictionary or not restored.active.get(role) is Dictionary or not restored.presets.get(role) is Array or restored.presets[role].size()!=3 or not restored.cosmetics.get(role) is Dictionary:
			blocked=true
			return
		for key in ["legendary","words"]:
			if not restored.active[role].get(key) is Array:
				blocked=true
				return
		for outfit in [restored.builds[role]]+restored.presets[role]:
			if not outfit is Dictionary:
				blocked=true
				return
			var refs:=[]
			var definitions:=[]
			for slot in outfit:
				var piece:Variant=restored.items.get(outfit[slot])
				if slot not in CAT.SLOTS or not piece is Dictionary or not compatible(piece,slot,role) or outfit[slot] in refs or piece.get("definition_id") in definitions:
					blocked=true
					return
				refs.append(outfit[slot])
				definitions.append(piece.get("definition_id"))
	for rune in CAT.runes():
		var ranks:Variant=restored.runes.get(rune.id)
		if not ranks is Array or ranks.size()!=3:
			blocked=true
			return
		for count in ranks:
			if not count is int or count<0:
				blocked=true
				return
	var used:={}
	for bin in ["bag","stash","mail"]:
		for uid in restored[bin]:
			var gear:Variant=restored.items.get(uid)
			if used.has(uid) or not _valid_gear(gear,uid):
				blocked=true
				return
			used[uid]=true
	if used.size()!=restored.items.size():
		blocked=true
		return
	for row in restored.bags+restored.boxes:
		if not row is Dictionary or not row.has_all(["uid","tier","source","level","event","item","pity"]) or not row.item is Dictionary or not row.uid is String or used.has(row.uid) or stage_no(row.source)==0 or CAT.tier(row.tier).is_empty() or (not row.item.is_empty() and not _valid_gear(row.item,row.uid)):
			blocked=true
			return
		used[row.uid]=true
	for piece in restored.buyback:
		if not piece is Dictionary or not piece.has("uid") or used.has(piece.uid) or not _valid_gear(piece,piece.uid):
			blocked=true
			return
		used[piece.uid]=true
	state=restored
	state.legacy=legacy_items()
	for role in CAT.ROLES:
		if _sync_active(state,role,{})!="":
			reset()
			blocked=true
			return
	exclude_conflicts()

func _valid_gear(gear:Variant,uid:Variant) -> bool:
	if not uid is String or not gear is Dictionary or gear.get("uid")!=uid or not gear.get("sockets") is Array or not gear.get("affixes") is Array:
		return false
	var def:=CAT.item(str(gear.get("definition_id","")))
	var tier:=CAT.tier(str(gear.get("tier","")))
	if def.is_empty() or tier.is_empty() or gear.get("slot")!=def.slot or gear.get("role")!=def.role or gear.get("owner")!="local":
		return false
	if not gear.get("level") is int or gear.level<1 or gear.level>30 or not gear.get("rank") is int or gear.rank<0 or gear.rank>5:
		return false
	if gear.sockets.size()>max_sockets(gear) or gear.affixes.size()!=int(tier.affixes):
		return false
	if not gear.has_all(["name","reforged_index","favorite","revision","source_event_id","bind_scope"]):
		return false
	if def.kind!=("base" if gear.tier in ["fine","rare","epic"] else gear.tier):
		return false
	var groups:=[]
	for aff in gear.affixes:
		if not aff is Dictionary or not aff.has_all(["id","roll","value"]) or not aff.roll is int or aff.roll<0 or aff.roll>100:
			return false
		var rule:=CAT.affix(str(aff.id))
		if rule.is_empty() or not def.slot in rule.slots or rule.group in groups:return false
		groups.append(rule.group)
		if not is_equal_approx(float(aff.value),ITEMS.affix_value(aff.id,aff.roll,gear.level,gear.rank)):return false
	for stone in gear.sockets:
		if not stone is Dictionary:return false
		if not stone.is_empty() and (not stone.get("rank") in [1,2,3] or CAT.rune(str(stone.get("id",""))).is_empty()):return false
	return true

func occupies(slot:String) -> bool:
	return state.builds[meta.captain_path].has(slot)

func exclude_conflicts() -> void:
	for id in meta.gacha_gear_equipped.duplicate():
		if occupies(str(LEGACY.relic(str(id)).get("slot",""))):
			meta.gacha_gear_equipped.erase(id)

func release_slot(slot:String) -> void:
	if not occupies(slot):return
	state=state.duplicate(true)
	var role:String=meta.captain_path
	state.builds[role].erase(slot)
	_sync_active(state,role,{})
	state.revision+=1

func _sync_active(s:Dictionary,role:String,q:Dictionary) -> String:
	var worn:=_equipped(s,role)
	var legendary:=[]
	var words:=[]
	var unique:=0
	for slot in worn:
		var gear:Dictionary=worn[slot]
		if gear.tier=="legendary":legendary.append(gear.uid)
		if gear.tier=="unique":unique+=1
		var word:=resolve_word(gear,slot,role)
		if word!="" and not words.has(word):words.append(word)
	if unique>1:return "一次只能穿一件奇物"
	var active:={"legendary":legendary,"words":words}
	var chosen:={}
	var old:Dictionary=s.active[role]
	var request:Dictionary=q.get("args",{})
	var need:=false
	for kind in active:
		var limit:=3 if kind=="legendary" else 2
		var options:Array=active[kind]
		if options.size()<=limit:
			chosen[kind]=options
			continue
		var selection:Variant=request.get(kind,old.get(kind,[]))
		if q.is_empty():
			# A legacy swap only removes a slot. Keep the remaining enabled
			# effects in priority order and fill vacancies without stale UIDs.
			var kept_active:=[]
			for id in old.get(kind,[])+options:
				if id in options and id not in kept_active and kept_active.size()<limit:
					kept_active.append(id)
			chosen[kind]=kept_active
			continue
		if not selection is Array or selection.size()!=limit:
			need=true
			continue
		var kept:=[]
		for id in selection:
			if not id in options or id in kept:
				need=true
				break
			kept.append(id)
		# New candidates require a deliberate choice even when prior picks remain.
		if not request.has(kind) and q.has("op"):
			var before:=_equipped(state,role)
			var previous:=[]
			for slot in before:
				var g:Dictionary=before[slot]
				if kind=="legendary" and g.tier=="legendary":previous.append(g.uid)
				elif kind=="words":previous.append(resolve_word(g,slot,role))
			for id in options:
				if not previous.has(id):
					need=true
		chosen[kind]=kept
	if need:
		q.merge({"need_selection":true,"legendary":legendary,"words":words,"equipped":worn},true)
		return "先選要保留的效果"
	s.active[role]=chosen
	q.merge({"legendary":chosen.legendary,"words":chosen.words,"equipped":worn},true)
	return ""

func _journal_path() -> String:
	return str(meta.save_path)+".armory-pending"

func _write_wallet(balance:int) -> bool:
	var manager:=gm()
	manager.wallet_gold=balance
	manager.gold=balance
	if not manager.save_campaign_progress():return false
	var check:=ConfigFile.new()
	return check.load(manager.campaign_save_path)==OK and check.get_value("campaign","wallet_gold",-1)==balance

func recover() -> bool:
	if blocked:return false
	var path:=_journal_path()
	if not FileAccess.file_exists(path):return true
	if not meta._recover_transaction():return false
	var log:=ConfigFile.new()
	if log.load(path)!=OK:return false
	var tx:Variant=log.get_value("pending","transaction",{})
	if not tx is Dictionary or not tx.has_all(["revision","tx_id","old_gold","new_gold"]):return false
	var record:=ConfigFile.new()
	if FileAccess.file_exists(meta.save_path) and record.load(meta.save_path)!=OK:return false
	var data:Variant=record.get_value("armory","inventory",{})
	if not data is Dictionary:return false
	var installed:bool=data.get("last_transaction",{}).get("tx_id","")==tx.tx_id
	if int(data.get("revision",0))!=int(tx.revision)+int(installed):return false
	var goal:int=tx.new_gold if installed else tx.old_gold
	if not _write_wallet(goal):return false
	meta._remove_owned(path)
	return not FileAccess.file_exists(path)

func _record_journal(tx:Dictionary) -> bool:
	var path:=_journal_path()
	var journal:=ConfigFile.new()
	journal.set_value("pending","transaction",tx)
	if not meta._write_verified(path+".tmp",journal.encode_to_text().to_utf8_buffer()):
		return false
	return DirAccess.rename_absolute(path+".tmp",path)==OK

func _persist(s:Dictionary,q:Dictionary) -> Dictionary:
	if not recover():return _error("前次交易尚未完成")
	var manager:=gm()
	var fee:=int(q.get("gold",0))
	var held: int=manager.wallet_gold
	var cores: int=meta.forge_cores
	var equipped_before:Array=meta.gacha_gear_equipped.duplicate()
	var prior:=state
	var tx:={"tx_id":q.tx_id,"op":q.op,"revision":state.revision,
		"uid":q.get("args",{}).get("uid",q.get("item",{}).get("uid","")),
		"old_gold":held,"new_gold":held-fee,"sand":q.get("sand",0),"cores":q.get("cores",0),"sigils":q.get("sigils",0)}
	if fee!=0 and not _record_journal(tx):
		return _error("交易紀錄寫入失敗")
	s.revision+=1
	s.last_transaction=tx
	s.sand-=int(q.get("sand",0))
	var before_gold:int=manager.gold
	var ok:=true
	busy=true
	if fee!=0:
		ok=_write_wallet(held-fee)
	if ok:
		state=s
		meta.forge_cores=cores-int(q.get("cores",0))
		exclude_conflicts()
		ok=meta.save_progress()
	if not ok:
		state=prior
		meta.forge_cores=cores
		meta.gacha_gear_equipped.assign(equipped_before)
		if fee!=0:
			if _write_wallet(held):
				meta._remove_owned(_journal_path())
			manager.gold=before_gold
		busy=false
		return _error("儲存失敗，已取消這次操作")
	if fee!=0:meta._remove_owned(_journal_path())
	busy=false
	meta.progress_changed.emit()
	return q.duplicate(true)


func protected(s:Dictionary,uid:String) -> String:
	if not s.items.has(uid):return "找不到這件裝備"
	if s.items[uid].favorite:return "請先解除最愛鎖定"
	for role in CAT.ROLES:
		if uid in s.builds[role].values():return "有職業正在穿戴這件裝備"
		for preset in s.presets[role]:
			if uid in preset.values():return "請先從預設移除這件裝備"
	return ""

func scrap_candidates(s:Dictionary) -> Array:
	var candidates:=[]
	for uid in s.bag:
		var item:Dictionary=s.items[uid]
		if item.tier!="fine" or item.rank!=0 or item.reforged_index!=-1 or not item.sockets.is_empty():continue
		if not protected(s,uid).is_empty():continue
		candidates.append(uid)
	return candidates

func _apply(s:Dictionary,q:Dictionary) -> String:
	var args:Dictionary=q.args
	var uid:=str(args.get("uid",""))
	var id:=str(args.get("id",""))
	var slot:=str(args.get("slot",""))
	var role:String=meta.captain_path
	var index:=int(args.get("index",-1))
	var gear:Dictionary=s.items.get(uid,{})
	var current:Dictionary=s.builds[role]
	if q.op in ["equip","favorite","move","sell","salvage","enhance","reroll","socket","insert","swap","remove"]:
		if gear.is_empty():return "找不到這件裝備"
		if s.mail.has(uid) and q.op!="move":return "請先領取裝備"
	match q.op:
		"scrap_fine":
			var ids:=scrap_candidates(s)
			if ids.is_empty():return "目前沒有可整理的精良裝備。"
			q.confirm=true
			q.names=[]
			q.scrap_ids=ids
			for key in ids:
				q.names.append("%s　Lv.%d"%[s.items[key].name,s.items[key].level])
				s.bag.erase(key)
				s.items.erase(key)
			q.sand=-int(CAT.tier("fine").sand)*ids.size()
			q.message="已分解 %d 件精良裝，獲得 %d 鍛砂"%[ids.size(),-q.sand]
			return ""
		"equip":
			if slot=="":slot=gear.slot
			if not compatible(gear,slot):return "職業或部位不符"
			if not s.bag.has(uid):return "請先從倉庫取出"
			if current.get(slot)==uid:return "已穿戴這件裝備"
			var other:Variant=current.find_key(uid)
			if other!=null:
				if current.has(slot):current[other]=current[slot]
				else:current.erase(other)
			current[slot]=uid
			q.message="已換上 "+gear.name
		"swap_rings":
			var left:String=current.get("ring1","")
			var right:String=current.get("ring2","")
			if left=="" and right=="":return "目前沒有佩戴戒指"
			current.erase("ring1")
			current.erase("ring2")
			if left!="":current.ring2=left
			if right!="":current.ring1=right
			q.message="已交換左右戒指"
		"unequip":
			if not current.has(slot):return "此部位沒有可卸下的裝備"
			current.erase(slot)
			q.message="已卸下"+str(CAT.slot(slot).name)
		"save_preset","load_preset","clear_preset":
			if index<0 or index>=3:return "找不到這組預設"
			if q.op=="save_preset":
				s.presets[role][index]=current.duplicate()
				q.message="已儲存預設 %d"%(index+1)
				return ""
			if q.op=="clear_preset":
				s.presets[role][index]={}
				q.message="已清除預設 %d"%(index+1)
				return ""
			var plan:Dictionary=s.presets[role][index]
			if plan.is_empty():return "尚未儲存這組預設"
			for k in plan:
				if not s.items.has(plan[k]) or not compatible(s.items[plan[k]],k):return "預設裝備不齊"
				if s.stash.has(plan[k]):
					if s.bag.size()>=capacity():return "背包無空位取回倉庫裝備"
					s.stash.erase(plan[k])
					s.bag.append(plan[k])
			s.builds[role]=plan.duplicate()
			current=s.builds[role]
			q.message="已套用預設 %d"%(index+1)
		"favorite":
			gear.favorite=not gear.favorite
			gear.revision=s.revision+1
			q.message="已加入最愛" if gear.favorite else "已解除最愛鎖定"
			return ""
		"move":
			var dest:=str(args.get("to",""))
			if dest not in ["bag","stash"] or s[dest].has(uid):return "請選另一個存放位置"
			if s[dest].size()>=(capacity() if dest=="bag" else 160):return "沒有空位"
			for k in CAT.ROLES:
				if uid in s.builds[k].values():return "請先卸下裝備"
			for bin in ["bag","stash","mail"]:
				s[bin].erase(uid)
			s[dest].append(uid)
			q.message="已移到背包" if dest=="bag" else "已移到共享倉庫"
			return ""
		"track":
			if id!="":
				var def:=CAT.item(id)
				if def.is_empty():return "找不到目標物品"
				if def.kind=="set" and not cleared("storm"):return "第 4 關後可追蹤套裝"
				if def.kind=="unique" and not cleared("veil"):return "第 6 關後可追蹤奇物"
			s.track=id
			q.message="已更新追蹤目標" if id!="" else "已取消追蹤"
			return ""
		"cosmetic":
			if slot not in CAT.SLOTS:return "找不到此部位"
			if id=="":s.cosmetics[role].erase(slot)
			else:
				if not s.collection.has(id) or not compatible(CAT.item(id),slot):return "尚未收藏或部位不符"
				s.cosmetics[role][slot]=id
			q.message="已更新外觀"
			return ""
		"sell","salvage":
			var why:=protected(s,uid)
			if why!="":return why
			q.confirm=gear.tier in ["legendary","unique","set","gold","red"]
			for i in gear.sockets.size():
				var socket:Dictionary=gear.sockets[i]
				if not socket.is_empty():
					if not add_rune(s,socket.id,socket.rank,1):return "無法退還符文"
					gear.sockets[i]={}
			s.bag.erase(uid)
			s.stash.erase(uid)
			s.items.erase(uid)
			if q.op=="sell":
				q.gold=-18
				s.buyback.push_front(gear)
				if s.buyback.size()>10:s.buyback.pop_back()
				q.message="售出 "+gear.name+"，取得 18 金幣"
			else:
				q.sand=-int(CAT.tier(gear.tier).sand)
				q.message="分解 "+gear.name+"，取得 %d 鍛砂"%(-q.sand)
			return ""
		"buy_back":
			for sold in s.buyback:
				if sold.uid==uid:
					if not receive(s,sold,false):return "背包已滿"
					s.buyback.erase(sold)
					q.gold=18
					q.message="已買回 "+sold.name
					return ""
			return "回購期限已過"
		"craft":
			var def:=CAT.item(id)
			if def.is_empty():return "找不到製作項目"
			var tier:="rare"
			if def.kind=="legendary" and s.blueprints.has(id):
				tier="legendary"
				q.gold=1800
				q.sand=18
				q.cores=2
			elif def.kind=="base" and def.source=="forge":
				q.gold=300
				q.sand=6
			else:return "尚未取得圖樣或無法製作"
			var crafted:=create_item(s,id,tier,highest_level(),q.tx_id)
			if not receive(s,crafted,false):return "背包已滿"
			q.item=crafted
			q.message="已製作 "+def.name
			return ""
		"upgrade_rune":
			var rank:=int(args.get("rank",0))
			if not cleared("garden"):return "第 2 關後開放符文升階"
			if rank<1 or rank>=3:return "符文最高 3 階"
			if not add_rune(s,id,rank,-3):return "需要三枚同名同階符文"
			add_rune(s,id,rank+1,1)
			q.gold=100
			q.message="已升至 %d 階"%(rank+1)
			return ""
		"enhance","reroll","socket","insert","remove","swap":
			var reason:=_forge(s,gear,q)
			if reason!="":return reason
			gear.revision=s.revision+1
			q.item=gear
			# A shared piece may be worn by more than one character. Recompute
			# the effect choices for each without disturbing other gear.
			for other in CAT.ROLES:
				if other!=role and uid in s.builds[other].values():
					var other_state:={}
					var changed:=_sync_active(s,other,other_state)
					if changed!="":return "請先切換職業整理共用裝備的效果"
		"open_bag","open_all","open_box":
			return _open_reward(s,q)
		_:return "不支援此操作"
	if current.has("ring1") and current.has("ring2"):
		if s.items[current.ring1].name==s.items[current.ring2].name:return "不能同時佩戴兩枚同名戒指"
	return _sync_active(s,role,q)

func _forge(s:Dictionary,gear:Dictionary,q:Dictionary) -> String:
	var args:Dictionary=q.args
	var index:=int(args.get("index",-1))
	var sockets:Array=gear.sockets
	if q.op in ["insert","socket","remove","swap"] and not cleared("garden"):
		return "第 2 關後開放鑲嵌"
	match q.op:
		"enhance":
			if gear.rank>=5:return "強化已達上限"
			gear.rank+=1
			q.gold=100*gear.rank
			q.sand=2*gear.rank
			for entry in gear.affixes:
				entry.value=ITEMS.affix_value(entry.id,entry.roll,gear.level,gear.rank)
			q.message="已強化至 +%d"%gear.rank
		"reroll":
			var candidates:=ITEMS.reforge_choices(gear,index)
			if candidates.size()!=2:return "請選可重鑄的詞綴"
			var choice:=int(args.get("choice",-1))
			if choice not in [-1,0,1]:return "請選重鑄結果"
			q.choices=candidates
			q.gold=200
			q.sand=4
			gear.reforged_index=index
			gear.reforges=int(gear.get("reforges",0))+1
			if choice>=0:gear.affixes[index]=candidates[choice]
			q.message="已保留原詞綴" if choice<0 else "重鑄完成"
		"socket":
			if sockets.size()>=max_sockets(gear):return "已達開孔上限"
			if s.free_socket:s.free_socket=false
			else:
				q.gold=150*(sockets.size()+1)
				q.sand=3*(sockets.size()+1)
			sockets.append({})
			q.message="已開第 %d 孔"%sockets.size()
		"insert","swap","remove":
			if index<0 or index>=sockets.size():return "請先開孔"
			var old:Dictionary=sockets[index]
			if q.op=="swap":
				var other:=int(args.get("other",-1))
				if other==index or other<0 or other>=sockets.size():return "請選另一個孔位"
				sockets[index]=sockets[other]
				sockets[other]=old
				q.message="已交換符文"
				return ""
			if q.op=="remove" and old.is_empty():return "這個孔位是空的"
			if not old.is_empty() and not add_rune(s,old.id,old.rank,1):return "無法退還符文"
			sockets[index]={}
			if q.op=="insert":
				var id:=str(args.get("id",""))
				var rank:=int(args.get("rank",1))
				if not add_rune(s,id,rank,-1):return "符文數量不足"
				sockets[index]={"id":id,"rank":rank}
			q.message="已鑲嵌符文" if q.op=="insert" else "已拆下符文"
	return ""

func _open_reward(s:Dictionary,q:Dictionary) -> String:
	return REWARDS.open(self,s,q)

func battle_purchase(snapshot_data:Dictionary,cost:int,sku:String) -> bool:
	# The already-paid item belongs only to this checkpoint. On a crash the
	# original checkpoint + one pending purchase reconstruct the same loadout.
	if busy or blocked or not gm().waiting_for_shop or cost<=0 or gm().wallet_gold<cost:
		return false
	var before:Dictionary=meta.saved_run_snapshot
	meta.saved_run_snapshot=snapshot_data
	var q:={"ok":true,"tx_id":"battle-%d-%s"%[state.revision,sku],"op":"battle","gold":cost}
	var result:=_persist(state.duplicate(true),q)
	if not result.ok:meta.saved_run_snapshot=before
	return result.ok

func earned_bags(run:String,mode:String) -> int:
	var prefix:="%d:%s/%s/"%[run.length(),run,mode]
	var count:=0
	for event_id in state.claims:
		if str(event_id).begins_with(prefix):
			count+=1
	return count

