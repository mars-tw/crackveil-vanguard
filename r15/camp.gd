extends "res://r15/altar.gd"

var game: Variant
var snapshot_before := {}
var source_key := ""
var gear_key := ""
var previous_line := 0

func _descriptor(key: String, icon: Texture2D) -> Dictionary:
	var d := f.snapshot(game.wardrobe,game.effects.book.items,key)
	if d.is_empty():
		return {"key":"","id":"","name":"","desc":"","icon":null}
	return {"key":key,"id":d.id,"name":d.name,"desc":str(d.get("text","")),"icon":icon}

## target 為背包實例鍵。source 可空，只有傳說萃取與刻印需要來源。
## 按下確認後才寫入，呼叫端以原裝備卡提供對應貼圖。
func enter(host: Variant, target: String, target_icon: Texture2D, source := "", source_icon: Texture2D = null) -> bool:
	if host.mode != "village" or host.save_locked or target_icon == null or mounted:
		return false
	game = host
	var data: Dictionary = game.keep.get("r15",{}).duplicate(true)
	data.gold = int(game.wardrobe.purse.gold)
	j.sync(data,game.points.dump())
	gear_key = target
	source_key = source if source_icon != null else ""
	if data.forge.pending.get("key",target) != target:
		return false
	var target_info := _descriptor(gear_key,target_icon)
	if target_info.key == "":
		return false
	var source_info := _descriptor(source_key,source_icon)
	# 原裝備已離開背包時，仍可按能力庫的永久識別碼刻印與收回。
	var choice: String = game.wardrobe.inst.get(gear_key,{}).get("r15_power","")
	if choice == "" and source_info.key == "" and source_icon != null:
		choice = source
	if choice != "" and data.forge.library.has(choice):
		var saved: Dictionary = data.forge.library[choice]
		source_info = {"key":saved.source,"name":saved.name,"id":choice,"desc":saved.desc,"icon":source_icon if source_icon != null else target_icon}
		source_key = saved.source
	s = data
	_snapshots()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	changed.connect(_persist)
	open_altar(s,game.active_class,target_info,source_info,_apply)
	return true

func _snapshots() -> void:
	s.forge.items.clear()
	for k in [gear_key,source_key]:
		if k != "":
			s.forge.items[k] = f.snapshot(game.wardrobe,game.effects.book.items,k)

func _apply(key: String, action: String, args: Array) -> Dictionary:
	var w: Variant = game.wardrobe
	var undo := {"key":key,"gold":int(w.purse.gold),"had":w.inst.has(key),
		"value":w.inst.get(key,{}).duplicate(true),"item":w.items.get(key,{}).duplicate(true)}
	var result := f.transact(s,w,game.effects.book.items,key,action,args)
	if result.ok:
		snapshot_before = undo
		_snapshots()
	return result

func dispatch(key: String) -> void:
	if game.save_locked or game.mode != "village":
		close_requested.emit()
		return
	previous_line = line
	super.dispatch(key)

func _persist() -> void:
	var old: Variant = game.keep.get("r15")
	var w: Variant = game.wardrobe
	s.gold = int(w.purse.gold)
	var saved := s.duplicate(true)
	saved.forge.items.clear()
	game.keep.r15 = saved
	if not game._save():
		if old == null:
			game.keep.erase("r15")
		else:
			game.keep.r15 = old
		if not snapshot_before.is_empty():
			var u := snapshot_before
			w.purse.gold = u.gold
			if u.had:
				w.inst[u.key] = u.value
			else:
				w.inst.erase(u.key)
			w.items[u.key] = u.item
			w.refresh()
		line = previous_line
		s = old.duplicate(true) if old != null else {}
		s.gold = int(w.purse.gold)
		j.sync(s,game.points.dump())
		s.talents = t.restore(s.get("talents",{}),game.points.level)
		_snapshots()
		status = "未能儲存，這次變更已取消。請確認儲存空間。"
	snapshot_before = {}
	game._sync_ability_visuals()
