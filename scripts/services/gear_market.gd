extends RefCounted
const CAT := preload("res://scripts/services/armory_catalog.gd")
const ITEMS := preload("res://scripts/services/gear_items.gd")
const COST := {"legendary":18,"set":24,"unique":36}

static func row(key:String, id:String, name:String, tier: String="", gold:int=0, sand:int=0) -> Dictionary:
	return {"key":key,"id":id,"name":name,"tier":tier,"gold":gold,"sand":sand,"cores":0,
		"sigils":0,"stage":"","sold":false,"held":false,"item":{},"enabled":true,"message":""}

static func lock(offer:Dictionary, cause:String) -> void:
	offer.enabled=false
	offer.message=cause

static func _rotate_stock(inv,s:Dictionary,cycles:int=1) -> void:
	# Holding a slot must never provide a free reroll of the other three.
	if not s.held.is_empty():
		s.hold_age+=cycles
		if s.hold_age>1:
			s.held={}
			s.hold_age=0
	s.merchant_stock=[]
	s.merchant_role=inv.meta.captain_path

static func cycle(inv, s:Dictionary) -> void:
	var day:int=inv.day()
	if day>s.day:
		_rotate_stock(inv,s,day-s.day)
		s.day=day
		s.refreshes=0
		s.buyback=[]
		s.sold={}
	var week:int=inv.week()
	if week>s.week:
		s.week=week
		s.patterns_sold={}
		s.pattern_ids=[]

static func _selection(pool:Array, count:int, rng:RandomNumberGenerator) -> Array:
	var result := []
	while not pool.is_empty() and result.size()<count:
		result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return result

static func _merchant(inv,s:Dictionary,role:String,level:int) -> Array:
	if not inv.cleared("garden"):
		return []
	if s.merchant_stock.is_empty():
		s.merchant_stock=_generate_stock(s,level)
	var result:Array=s.merchant_stock.duplicate(true)
	for offer in result:
		var def := CAT.item(offer.id)
		offer.held=s.held.get("key","")==offer.key
		offer.sold=s.sold.has("merchant/"+offer.id)
		if offer.sold:
			lock(offer,"今天已售出")
		elif not ITEMS.usable(def,role):
			lock(offer,"其他職業使用")
	return result

static func _generate_stock(s:Dictionary,level:int) -> Array:
	var rng := ITEMS.stream("merchant/%d/%d" % [s.day,s.refreshes])
	var pool := []
	var held:Dictionary=s.held
	var result := []
	for info in CAT.all_items():
		if info.kind=="base" and info.source=="drop" and ITEMS.usable(info,s.merchant_role) and info.id!=held.get("id",""):
			pool.append(info)
	if not held.is_empty():
		result.append(held.duplicate(true))
		result[0].held=true
	for def in _selection(pool,4-result.size(),rng):
		var key := "epic/%d/%d/%s" % [s.day,s.refreshes,def.id]
		var offer := row(key,def.id,def.name,"epic",900)
		offer.item=ITEMS.make_item(key,def.id,"epic",level,key,key,0)
		result.append(offer)
	return result

static func _patterns(inv,s:Dictionary) -> Array:
	if inv.meta.spire_best_floor<15:
		return []
	var rng := ITEMS.stream("abyss/%d" % s.week)
	if s.pattern_ids.is_empty():
		# One recipe for each role prevents changing class to refresh the shelf.
		for role in CAT.ROLES:
			var pool:=[]
			for def in CAT.all_items():
				if def.kind=="legendary" and def.role==role and inv.cleared(def.source):
					pool.append(def.id)
			s.pattern_ids.append_array(_selection(pool,1,rng))
	var rows := []
	for id in s.pattern_ids:
		var def:=CAT.item(id)
		var offer := row("pattern/%d/%s"%[s.week,def.id],def.id,def.name+"圖樣","legendary",0,90)
		offer.sold = s.blueprints.has(def.id) or s.patterns_sold.has(def.id)
		offer.stage = def.source
		if offer.sold:
			lock(offer,"已取得圖樣")
		rows.append(offer)
	return rows

static func offers(inv, s:Dictionary, shop:String) -> Array:
	var rows := []
	var role:String=inv.meta.captain_path
	var level:int=inv.highest_level()
	match shop:
		"smith":
			if not inv.cleared("moon"):
				return []
			for def in CAT.all_items():
				if def.kind!="base" or def.source!="village":
					continue
				for tier in ["fine","rare"]:
					var offer := row(def.id+"/"+tier,def.id,def.name,tier,120 if tier=="fine" else 300)
					if not ITEMS.usable(def,role):
						lock(offer,"其他職業使用")
					rows.append(offer)
		"merchant":
			rows=_merchant(inv,s,role,level)
		"hunter":
			for def in CAT.all_items():
				if not COST.has(def.kind) or not inv.cleared(def.source):
					continue
				var offer := row(def.id,def.id,def.name,def.kind)
				offer.sigils=COST[def.kind]
				offer.stage=def.source
				rows.append(offer)
		"runes":
			if not inv.cleared("garden"):
				return []
			for rune in CAT.runes():
				if not inv.cleared(rune.source):
					continue
				var offer := row("rune/%d/%s"%[s.day,rune.id],rune.id,rune.name,"",160,4)
				offer.stage=rune.source
				offer.sold=s.sold.has("runes/"+rune.id)
				if offer.sold:
					lock(offer,"今天已售出")
				rows.append(offer)
		"abyss":
			rows=_patterns(inv,s)
		"battle":
			for slot in ["core","guard","boots"]:
				for tier in ["rare","epic"]:
					var offer := row(slot+"/"+tier,slot,CAT.slot(slot).name,tier,40 if tier=="rare" else 90)
					if load("res://scripts/services/expedition_growth.gd").known("supply"):
						offer.gold=roundi(offer.gold*0.9)
					offer.slot=slot
					offer.rarity=1 if tier=="rare" else 2
					offer.local_only=true
					if not inv.gm().waiting_for_shop:
						lock(offer,"請在戰鬥商亭購買")
					rows.append(offer)
		"guild":
			var only := row("guild/%d"%s.week,"guild","補給")
			only.badges=3
			only.supply_sand=3
			only.rune_count=1
			lock(only,"目前沒有開放")
			rows.append(only)
	for offer in rows:
		if not offer.enabled:
			continue
		if shop in ["smith","merchant","hunter"] and s.bag.size()>=inv.capacity():
			lock(offer,"背包已滿，整理後再購買")
		elif inv.gm().wallet_gold<offer.gold:
			lock(offer,"金幣不足")
		elif s.sand<offer.sand:
			lock(offer,"鍛砂不足")
		elif int(s.sigils.get(offer.stage,0))<offer.sigils:
			lock(offer,"本關印記不足")
	return rows

static func apply(inv,s:Dictionary,q:Dictionary) -> String:
	var args:Dictionary=q.args
	if q.op=="refresh":
		if not inv.cleared("garden"):return "先通過第 2 關"
		if int(s.refreshes)>=2:return "今天已刷新兩次"
		s.refreshes+=1
		_rotate_stock(inv,s)
		q.gold=150
		q.message="已刷新貨架"
		return ""
	var shop:=str(args.get("shop","")) if q.op=="purchase" else "merchant"
	if shop in ["battle","guild"]:
		return "請從該模式的商店進入"
	var key:=str(args.get("key",""))
	var offer := {}
	for candidate in offers(inv,s,shop):
		if candidate.key==key:
			offer=candidate
			break
	if offer.is_empty():return "商品不在本期貨架"
	if offer.sold:return "商品已售出"
	if q.op=="hold":
		s.hold_age=0
		if not s.held.is_empty() and s.held.key==key:
			s.held={}
			q.message="已取消保留"
		else:
			s.held=offer.duplicate(true)
			s.held.enabled=true
			s.held.message=""
			q.message="已保留 "+offer.name
		return ""
	if not offer.enabled:return str(offer.message)
	q.gold=offer.gold
	q.sand=offer.sand
	q.stage=offer.stage
	q.sigils=offer.sigils
	q.message="已取得 "+offer.name
	match shop:
		"runes":
			s.sold["runes/"+offer.id]=true
			inv.add_rune(s,offer.id,1,1)
		"abyss":
			s.patterns_sold[offer.id]=true
			s.blueprints[offer.id]=true
		"merchant","hunter","smith":
			if shop=="merchant":
				s.sold["merchant/"+offer.id]=true
				if s.held.get("key")==offer.key:
					s.held={}
			if offer.sigils>0:
				s.sigils[offer.stage]=int(s.sigils.get(offer.stage,0))-offer.sigils
			var item:Dictionary=inv.create_item(s,offer.id,offer.tier,inv.highest_level(),q.tx_id,offer.item)
			q.item=item
			if not inv.receive(s,item,false):
				return "背包已滿，整理後再購買"
		_:
			return "找不到商店"
	return ""
