extends RefCounted
## app-pages/transfer.js 產出的 CV1 備份碼。先在記憶體中建立新角色。
## 不解讀任意路徑，不寫入舊版檔案，也不把備份碼送到換機伺服器。
const OLD := preload("res://scripts/run/old_save.gd")
const VAULT := preload("res://scripts/net/vault.gd")
const BEFORE := "user://before-web.json"
const MAX_CODE := 12 * 1024 * 1024
const BROKEN := "備份碼不完整。請從介紹頁重新複製。"

static func _decode(text:String) -> PackedByteArray:
	if text.is_empty() or text.length() % 4 or RegEx.create_from_string("[^a-zA-Z0-9+/=]").search(text):
		return PackedByteArray()
	var raw := Marshalls.base64_to_raw(text)
	if Marshalls.raw_to_base64(raw) != text:
		return PackedByteArray()
	return raw

static func _config(bytes:PackedByteArray) -> ConfigFile:
	if bytes.is_empty() or bytes.size() > VAULT.MAX_BYTES or bytes.has(0):
		return null
	var text := bytes.get_string_from_utf8()
	# 存檔只含資料。解析前排除會載入資源或建立物件的 Variant 語法。
	if text.to_utf8_buffer() != bytes or RegEx.create_from_string("(?i)\\b(?:Object|Resource|SubResource|ExtResource)\\b").search(text):
		return null
	var config := ConfigFile.new()
	if config.parse(text) != OK or config.get_sections().is_empty():
		return null
	return config

static func _number(value:Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and absf(value) <= 1e12

static func _inventory(inv:Dictionary) -> bool:
	for key in ["items","builds","sigils","runes"]:
		if not inv.get(key,{}) is Dictionary:
			return false
	for key in ["bags","buyback"]:
		if not inv.get(key,[]) is Array:
			return false
	if not _number(inv.get("sand",0)):
		return false
	for value in inv.get("sigils",{}).values():
		if not _number(value):return false
	for runes in inv.get("runes",{}).values():
		if not runes is Array or runes.size() < 3 or not runes.all(_number):return false
	for build in inv.get("builds",{}).values():
		if not build is Dictionary:return false
	var all_items:Array = inv.get("items",{}).values() + inv.get("buyback",[])
	for bag in inv.get("bags",[]):
		if not bag is Dictionary:return false
		all_items.append(bag.get("item",{}))
	if all_items.size() > 4096:return false
	for item in all_items:
		if not item is Dictionary or not _number(item.get("level",1)) or not _number(item.get("rank",0)):return false
		if not item.get("affixes",[]) is Array or not item.get("sockets",[]) is Array:return false
		for a in item.get("affixes",[]):
			if not a is Dictionary or not a.get("id") is String or not _number(a.get("value")):return false
		for s in item.get("sockets",[]):
			if not s is Dictionary or (not s.is_empty() and (not s.get("id") is String or not _number(s.get("rank")))):return false
	return true

static func _check(o:RefCounted) -> bool:
	if o.c:
		if not o.c.has_section("campaign") or not _number(o.c.get_value("campaign","wallet_gold",0)):return false
		var clears:Variant = o.c.get_value("campaign","clears",[])
		if not clears is Array or clears.size() > 10:return false
		var seen := {}
		for stage in clears:
			if stage not in OLD.BOSS or seen.has(stage):return false
			seen[stage]=true
	if not o.m:return o.c != null
	if not ["echo","r90","armory","captain","r56"].any(func(s):return o.m.has_section(s)):return false
	var inventory:Variant = o.m.get_value("armory","inventory",{})
	if not inventory is Dictionary or not _inventory(inventory):return false
	# 舊版換算會逐級退還資源，先限制每個項目可走訪的等級。
	for levels in [o.section("upgrades"),o.get_("r79.talent_levels",{}),o.get_("r76.elemental_totem_levels",{}),o.get_("r77.wave_shop_owned",{}),o.get_("r94c.gold_upgrade_levels",{}),o.get_("r56.relic_levels",{}),o.get_("r67.special_drop_levels",{}),o.get_("r67.special_trial_clears",{})]:
		if levels.size() > 2048:return false
		for value in levels.values():
			if not _number(value) or value < 0 or value > 1000:return false
	return true

static func preview(text:String) -> Dictionary:
	if text.length() > MAX_CODE:return {"error":"備份碼太長，請一次貼上一份。"}
	var code := text.strip_edges().trim_prefix("\ufeff")
	if not code.begins_with("CV1."):return {"error":"請貼上以 CV1. 開頭的網頁版備份碼。"}
	var raw := _decode(code.substr(4).replace("\n","").replace("\r",""))
	if raw.is_empty():return {"error":BROKEN}
	var parser := JSON.new()
	if parser.parse(raw.get_string_from_utf8()) != OK:return {"error":BROKEN}
	var data:Variant = parser.data
	if not data is Dictionary or data.get("schema") != 1 or not data.get("files") is Dictionary:return {"error":BROKEN}
	var files:Dictionary = data.files
	if not files.has(OLD.FILES.meta) and not (files.has(OLD.FILES.campaign) and files.keys().any(func(key):return key.begins_with("crackveil_"))):
		return {"error":"備份裡找不到裂隙先鋒的角色或戰役進度。"}
	var configs := {}
	for name in files:
		if name not in VAULT.FILES or name == VAULT.NEW or not files[name] is String:return {"error":BROKEN}
		var cfg := _config(_decode(files[name]))
		if not cfg:return {"error":BROKEN}
		configs[name] = cfg
	var o := OLD.new()
	o.m = configs.get(OLD.FILES.meta)
	o.c = configs.get(OLD.FILES.campaign)
	o.a = configs.get(OLD.FILES.ach)
	for name in [OLD.FILES.coin,OLD.FILES.coin0]:
		if not configs.has(name):continue
		var pets:Variant = configs[name].get_value("pets","collection",{})
		if not pets is Dictionary:return {"error":BROKEN}
		for id in pets:o.coins[str(id)] = maxi(int(o.coins.get(str(id),0)), str(pets[id]).to_int())
	if not _check(o):return {"error":BROKEN}
	var partial := "缺戰役檔，通關和金幣可能不完整。" if not o.c else "缺角色檔，只能匯入戰役等現有進度。" if not o.m else ""
	var result := _convert(o)
	if result.is_empty():return {"error":BROKEN}
	return {"save":result,"partial":partial,"files":files.size()}

static func _convert(o:RefCounted) -> Dictionary:
	var growth := preload("res://scripts/run/growth.gd").new()
	var wardrobe := preload("res://scripts/run/wardrobe.gd").new(growth)
	var points := preload("res://scripts/run/points.gd").new(growth)
	var mates := preload("res://scripts/run/mates.gd").new()
	var news:Dictionary = o.move(wardrobe,points,growth,int(Time.get_unix_time_from_system()))
	if news.is_empty():return {}
	if not wardrobe.worn.has("mainhand"):wardrobe.wear("base01",null)
	mates.adopt(o)
	var keep:Dictionary = o.make_keep(news)
	keep.mates = mates.data()
	keep.stage_imported = true
	keep.unmatched = news.lost
	var lamps := clampi(maxi(int(news.lamps),news.clears.size()),0,10)
	wardrobe.restore_totals(o.num("r63.total_lifetime_kills"),lamps)
	preload("res://r8/records.gd").new(keep,wardrobe.purse).import_legacy(o)
	var save := wardrobe.dump()
	save.lamps = lamps
	save.points = points.dump()
	save.keep = keep
	return save

static func commit(game:Node2D, save:Dictionary, undo:bool) -> String:
	var cloud:Node = game.cloud
	if game.iron.active or game.save_locked or cloud.busy or not cloud.idle.call() or game.next.is_valid():
		return "請回村子，等存檔完成後再試。"
	if save.is_empty():return "讀不到這份進度，沒有換檔。"
	var raw := JSON.stringify(save).to_utf8_buffer()
	if raw.size() > VAULT.MAX_BYTES:return "備份太大，這台的進度沒有變。"
	if not game._save():return "這台的進度還沒存好，請先檢查儲存空間。"
	if not undo:
		var current := FileAccess.get_file_as_bytes(game.SAVE)
		if current.is_empty() or game._read_progress(game.SAVE).is_empty() or not VAULT.put(BEFORE,current):
			return "無法保留原本的進度，沒有匯入。"
	# 不能讓下一次自動備份直接覆蓋雲端的舊角色。
	if cloud.info.get("auto",false):
		cloud.info.auto = false
		if not cloud._remember():
			cloud.info.auto = true
			return "無法暫停自動備份，沒有換檔。"
	if not VAULT.put(game.SAVE,raw):
		return "無法寫入進度，請檢查儲存空間。"
	if undo:DirAccess.remove_absolute(ProjectSettings.globalize_path(BEFORE))
	game.save_locked = true
	cloud.replaced.emit()
	return ""
