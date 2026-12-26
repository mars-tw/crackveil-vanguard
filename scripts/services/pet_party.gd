extends RefCounted
## One roster per class. Collection and deployment are separate. The IDs
## reference the original saves; no pet, star or duplicate is copied here.
const OATH:=preload("res://scripts/services/oath_book.gd")
const COIN:=preload("res://scripts/services/pet_catalog.gd")
const DRAW:=preload("res://scripts/services/pet_junk_and_ad_catalog.gd")
const ICONS:=preload("res://scripts/services/equipment_icon_catalog.gd")
const MAX_SIZE:=3
const ROLE_NAMES:=["先鋒隊長","死靈法師","雷鳴術士"]
const TIERS:=["SSR","SR","R","N"]
const TIER_COLOR:={"N":Color("c6d3dc"),"R":Color("8cc7ff"),"SR":Color("d5a8ff"),"SSR":Color("ffcf73")}
const STATS:={"damage":"傷害","max_hp":"生命","pickup":"拾取","move_speed":"移速","crit":"爆擊","seal_speed":"封隙","shard_bonus":"殘響"}
static var catalog:Dictionary={}

static func prepare() -> void:
	if not catalog.is_empty():return
	for i in range(3,6):
		var id:="oath_"+str(i)
		catalog[id]={"id":id,"name":OATH.NAMES[i],"rarity":"SSR","source":"星契召喚","kind":"oath","index":i,"desc":OATH.TRAITS[i]}
	for raw in DRAW.all_ad_exclusive():
		if str(raw.id).begins_with("ad_pet_"):
			catalog[raw.id]=raw.merged({"kind":"limited","source":"一般召喚、限定召喚"})
	for id in COIN.IDS:
		var data:=COIN.get_pet(id)
		catalog[id]=data.merged({"kind":"coin","source":"戰場星紋召喚","rarity":"SR","desc":data.description})
	for raw in DRAW.all_junk_pets():
		catalog[raw.id]=raw.merged({"kind":"support","source":"一般召喚 · 寵物"})

static func pet(id:String) -> Dictionary:
	prepare()
	return catalog.get(id,{})

static func is_card(id:String) -> bool:
	return id.begins_with("ad_pet_") or id.begins_with("junk_pet_")

static func icon(id:String) -> Texture2D:
	var data:=pet(id)
	match data.get("kind"):
		"oath":return OATH.card(int(data.index))
		"coin":return COIN.get_frames(id).get_frame_texture("idle",0)
		"limited","support":return ICONS.get_item_icon_for(data)
	return null

static func coin_collection(path:String) -> Dictionary:
	var cfg:=ConfigFile.new()
	var result:={}
	if cfg.load(path)!=OK:return result
	var raw:Variant=cfg.get_value("pets","collection",{})
	if raw is Dictionary:
		for id in COIN.IDS:
			var stars:=clampi(str(raw.get(id,0)).to_int(),0,COIN.MAX_STARS)
			if stars:result[id]=stars
	return result

static func owned(meta:Node,id:String,coins:Dictionary) -> int:
	var p:=pet(id)
	match p.get("kind"):
		"oath":return int(p.index in meta.wardrobe.owned)
		"coin":return int(coins.get(id,0))
		"limited","support":return int(meta.relic_levels.get(id,0))
	return 0

static func unlocked(meta:Node,gm:Node) -> int:
	var limit:=1
	for stage in ["moon","storm"]:
		if stage in gm.campaign_clears or stage in meta.stage_first_clears_rewarded:limit+=1
		else:break
	return limit

static func conflict(team:Array,id:String,cap:int) -> String:
	var row:=pet(id)
	if row.is_empty():return "找不到戰寵。"
	if team.has(id):return "這隻戰寵已出戰。"
	for other in team:
		var old:=pet(other)
		if old.get("name","")==row.name:return "同名戰寵只能帶一隻。"
		if old.get("rarity","")=="SSR" and row.rarity=="SSR":return "最多一隻 SSR。請先換下原本的 SSR。"
	if team.size()>=mini(MAX_SIZE,cap):return "戰寵隊已滿。請先選擇要替換的夥伴。"
	return ""

static func normalize(meta:Node,listed:Variant,cap:int,coins:Dictionary) -> Array:
	var team:=[]
	if listed is Array:
		for id in listed:
			if not id is String or owned(meta,id,coins)<=0:continue
			if conflict(team,id,cap).is_empty():team.append(id)
			if team.size()>=cap:break
	return team

static func oath_number(ids:Array) -> int:
	for id in ids:
		if str(id).begins_with("oath_"):return int(pet(id).get("index",-1))
	return -1

static func migrate(meta:Node,gm:Node,raw:Variant,coins:Dictionary) -> Dictionary:
	var result:={}
	var limit:=unlocked(meta,gm)
	for role in OATH.ROLES:
		var chosen:=[]
		if raw is Dictionary and raw.get(role) is Array:
			chosen=raw[role]
		else:
			# Previously a signed star, up to two ad followers and every
			# coin pet could all enter at once. Keep ownership of all.
			var oath:int=meta.wardrobe.styles[role].pet
			if oath>=3:chosen.append("oath_"+str(oath))
			for list in [meta.gacha_followers_equipped,meta.relic_equipped]:
				for id in list:
					if is_card(id):chosen.append(id)
			for id in COIN.IDS:
				if coins.has(id):chosen.append(id)
		result[role]=normalize(meta,chosen,limit,coins)
		meta.wardrobe.styles[role].pet=oath_number(result[role])
	for list in [meta.gacha_followers_equipped,meta.relic_equipped,meta.gacha_skills_equipped,meta.gacha_gear_equipped]:
		for id in list.duplicate():
			if is_card(id):list.erase(id)
	return result

static func modifier_text(id:String,stars:int) -> String:
	var data:=pet(id)
	if data.is_empty():return ""
	match data.kind:
		"oath":return data.desc
		"coin":return data.description+"　"+COIN.describe_stars(id,maxi(1,stars))
	var lines:=PackedStringArray()
	var scale:=preload("res://scripts/services/gacha_catalog.gd").star_scale(maxi(1,stars))
	for k in STATS:
		if data.has(k):
			var n:float=float(data[k])*scale
			lines.append(STATS[k]+" +"+str(snappedf(n if k=="pickup" else 100*n,.01))+("" if k=="pickup" else "%"))
	return "、".join(lines)
