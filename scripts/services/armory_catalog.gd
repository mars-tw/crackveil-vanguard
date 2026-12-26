extends RefCounted
## Shared, immutable lookups for all instances. The old expedition_catalog is
## the journal of stage commissions, which continues to use its own schema.
const PATH := "res://resources/gear/"
const SLOTS := ["mainhand","offhand","helm","guard","gloves","belt","boots","amulet","ring1","ring2","core","cloak"]
const ROLES := ["captain","necromancer","storm"]
const TIER_COLORS := {"fine":"d5dbe4","rare":"83c4ff","epic":"bbabff","legendary":"de9dff","unique":"f3a1e4","set":"76efd0","gold":"ffd447","red":"ff574f"}
const LEGACY_COUNT:=108
const TOTAL:=180
const COLUMNS:=15
static var _data := {}
static var _items := {}
static var _lookups := {}
static var _rows := {}

static func _ensure() -> void:
	if not _items.is_empty():
		return
	for file in ["economy","bases","named","runes","treasures"]:
		var source: String = PATH+file+".json"
		var content: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
		if not content is Dictionary:
			push_error("Missing armory content "+source)
			return
		_data.merge(content,true)
	for group in ["sets","recipes","runes","tiers","affixes"]:
		var bucket := {}
		for row in _data[group]:
			bucket[row.id] = row
		_lookups[group] = bucket
	for slot_id in SLOTS:
		_rows[slot_id] = []
	for group in ["bases","legendary","unique"]:
		for row in _data[group]:
			_register(row,"base" if group=="bases" else group,{})
	for collection in _data.sets:
		for piece in collection.pieces:
			_register(piece,"set",collection)
	# The original weighted bags keep their exact six quality buckets.
	# The two new grades can only be issued by the independent drop rolls.
	for grade in _data.rare_tiers:
		_lookups.tiers[grade.id]=grade
	for extra in _data.treasures:
		_register(extra,extra.kind,{})
	if _items.size()!=TOTAL:
		push_error("Missing or duplicated equipment IDs")

static func _register(row: Dictionary, kind: String, collection: Dictionary) -> void:
	var entry := row.duplicate(true)
	entry.kind = kind
	entry.role = collection.get("role",entry.get("role","all"))
	entry.set_id = collection.get("id","")
	entry.trait = entry.get("trait","")
	entry.effect = entry.get("effect",entry.trait)
	entry.cost = entry.get("cost","")
	entry.art = LEGACY_COUNT+int(entry.cell) if entry.has("cell") else SLOTS.find(entry.slot)*9+_rows[entry.slot].size()
	_rows[entry.slot].append(entry.id)
	_items[entry.id] = entry

static func all_items() -> Array:
	_ensure()
	return _items.values()

static func item(id:String) -> Dictionary:
	_ensure()
	return _items.get(id,{})

static func economy() -> Dictionary:
	_ensure()
	return _data

static func slot(id:String) -> Dictionary:
	return economy().slots.get(id,{})

static func sets() -> Array:
	return economy().sets

static func recipes() -> Array:
	return economy().recipes

static func runes() -> Array:
	return economy().runes

static func affixes() -> Array:
	return economy().affixes

static func set_def(id:String) -> Dictionary:
	_ensure()
	return _lookups.sets.get(id,{})

static func recipe(id:String) -> Dictionary:
	_ensure()
	return _lookups.recipes.get(id,{})

static func rune(id:String) -> Dictionary:
	_ensure()
	return _lookups.runes.get(id,{})

static func affix(id:String) -> Dictionary:
	_ensure()
	return _lookups.affixes.get(id,{})

static func tier(id:String) -> Dictionary:
	_ensure()
	return _lookups.tiers.get(id,{})

static func label(id:String) -> String:
	return str(item(id).get("name",id))

static func origin(id:String) -> String:
	var def := item(id)
	if def.get("source")=="keepsake":return "擊殺敵人或召喚"
	if def.get("kind") == "base":
		return {"forge":"工坊製作","village":"村莊鐵匠","drop":"一般掉落"}.get(def.source,"")
	return stage_label(str(def.get("source","")))

static func stage_label(stage:String) -> String:
	for row in economy().stages:
		if row[0]==stage:
			return row[1]+" · "+row[2]
	return ""

static func tracking(state:Dictionary) -> String:
	var def:=item(str(state.get("track","")))
	if def.is_empty():return ""
	var s:String=def.name+"　"+origin(def.id)
	if def.kind in ["legendary","set","unique"]:
		var count:=int(state.sigils.get(def.source,0))
		var cost:=int({"legendary":18,"set":24,"unique":36}[def.kind])
		s+="　可換 %d 件"%floori(float(count)/cost) if count>=cost else "　差 %d 枚印記"%(cost-count)
	return s

static func validate_catalog() -> Array:
	_ensure()
	var errors := []
	for k in SLOTS:
		if _rows[k].size()!=COLUMNS:
			errors.append(k)
	for group in ["sets","recipes","runes","tiers","affixes"]:
		if _lookups[group].size()!=int({"sets":6,"recipes":18,"runes":24,"tiers":8,"affixes":24}[group]):
			errors.append(group)
	for word in recipes():
		for key in word.seq:
			if rune(key).is_empty(): errors.append(word.id)
		for target in word.slots:
			if slot(target).get("max",0)<word.seq.size(): errors.append(word.id)
	return errors
