extends Node

signal equipment_changed(stats: Dictionary)
signal loot_collected(item: Dictionary, replaced: Dictionary, equipped: bool)
signal loot_dropped(item: Dictionary, position: Vector2)
signal keepsake_found(item: Dictionary)
signal loot_reset

const CATALOG := preload("res://scripts/services/equipment_catalog.gd")
const PICKUP := preload("res://scripts/pickups/equipment_pickup.gd")
const SCATTER := preload("res://scripts/pickups/loot_scatter.gd")
const ARMORY := preload("res://scripts/services/armory_catalog.gd")
const ARMORY_ART := preload("res://scripts/services/armory_art.gd")
const FIRST_DROP_PITY := 12
const REGULAR_DROP_PITY := 28
const REGULAR_WHITE_LIMIT := 10
const MAX_WORLD_DROPS := 10
const RNG_SALT := 32452843

var run_rng := RandomNumberGenerator.new()
var mark_rng := RandomNumberGenerator.new()
var marks: Dictionary = {}
var best_rarity := 0
var compare_mode := false
var offers: Dictionary = {}
var focus := ""
var hunt_elites := false
var arena: Node2D = null
var slots: Dictionary = {}
var bonuses: Dictionary = CATALOG.empty_bonuses()
var kills_since_drop: int = 0
var regular_kills: int = 0
var regular_drops:=0
var common_streak: int = 0
var drop_count: int = 0
var collected_count: int = 0
var salvaged_count: int = 0
var white_salvaged:=0
var scrap_collected:=0
var scrap_gold:=0
var keepsakes:Array[Dictionary]=[]
var _scrap_defs:Array[String]=[]
var _sprays:Array[Node2D]=[]
var serial: int = 0
var run_generation: int = 0
var claimed_items: Dictionary = {}
var drop_history: Array[Dictionary] = []
var pending_items: Dictionary = {}
var world_drops: Array[Node2D] = []
var last_message: String = "擊殺敵人可取得裝備；菁英必掉稀有以上。"


func _ready() -> void:
	add_to_group("loot_director")


func setup(run_arena: Node2D, run_seed: int) -> void:
	arena = run_arena
	reset_run(run_seed)


func reset_run(run_seed: int) -> void:
	# This stream must never consume the globally seeded encounter RNG.
	run_rng.seed = run_seed ^ RNG_SALT
	mark_rng.seed = run_seed ^ 982451653
	marks.clear()
	best_rarity = 0
	offers.clear()
	focus = ""
	compare_mode = false
	hunt_elites = false
	for drop in world_drops:
		if is_instance_valid(drop):
			drop.queue_free()
	world_drops.clear()
	slots.clear()
	bonuses = CATALOG.empty_bonuses()
	kills_since_drop = 0
	regular_kills = 0
	regular_drops=0
	common_streak = 0
	drop_count = 0
	collected_count = 0
	salvaged_count = 0
	white_salvaged=0
	scrap_collected=0
	scrap_gold=0
	keepsakes.clear()
	for s in _sprays:
		if is_instance_valid(s):s.queue_free()
	_sprays.clear()
	loot_reset.emit()
	serial = 0
	run_generation += 1
	claimed_items.clear()
	drop_history.clear()
	pending_items.clear()
	last_message = "擊殺敵人可取得裝備；菁英必掉稀有以上。"
	apply_squad_bonuses()
	_emit_changed()


func on_enemy_defeated(position: Vector2, is_elite: bool = false, is_boss: bool = false, type_id: String = "") -> Dictionary:
	var item := roll_drop(is_elite, is_boss)
	if item.is_empty():
		return {}
	item["source"] = "boss" if is_boss else "elite" if is_elite else type_id
	var debris:=_roll_scrap(is_boss,is_elite)
	if not debris.is_empty():
		# Salvage before the fan plays. Full pickup pools, a pause and the
		# victory overlay can never lose or grant these pieces again.
		var paid:=_recycle(debris.size())
		item["scrap_count"]=debris.size()
		call_deferred("_scatter",position,debris,item if is_boss else {},paid,run_generation)
	if is_boss:
		# The stage-clear modal immediately pauses the world. Claim the reward now
		# and retain a visible burst, rather than strand it beneath that modal.
		collect_all_loot()
		collect_item(item)
		if EntityFactory.has_method("spawn_death_burst"):
			EntityFactory.call_deferred("spawn_death_burst", position, item["color"], 1.6, "elite_death")
	else:
		call_deferred("_spawn_world_drop", item, position, run_generation)
	loot_dropped.emit(item.duplicate(true), position)
	return item


# Broken gear contributes scrap only. It is never a mark, an armory item, an
# equipment comparison or a way of invoking extra on-loot abilities.
func _roll_scrap(boss:bool,elite:bool) -> Array[String]:
	var result:Array[String]=[]
	var salt:=absi(hash(str(run_rng.seed)+"/salvage/"+str(drop_count)))
	if not boss and not elite and salt%5!=0:return result
	var amount:=5+salt%3 if boss else 2+salt%2 if elite else 1
	if _scrap_defs.is_empty():
		for entry in ARMORY.all_items():
			if entry.get("kind")=="base":_scrap_defs.append(entry.id)
		if _scrap_defs.is_empty():return result
	for i in amount:
		var id:=_scrap_defs[(salt+i*7)%_scrap_defs.size()]
		result.append(id)
	return result


func _recycle(amount:int) -> int:
	scrap_collected+=amount
	var paid:=mini(CATALOG.SCRAP_GOLD_CAP,scrap_collected/CATALOG.SCRAP_PER_GOLD)-scrap_gold
	if paid>0 and GameManager.game_running:
		scrap_gold+=paid
		GameManager.add_gold(paid)
	return paid if GameManager.game_running else 0


func _scatter(pos:Vector2,debris:Array[String],boss_reward:Dictionary,paid:int,generation:int,trophy:Dictionary={}) -> void:
	if generation!=run_generation or not is_instance_valid(arena) or arena.is_queued_for_deletion():return
	for i in range(_sprays.size()-1,-1,-1):
		if not is_instance_valid(_sprays[i]) or _sprays[i].is_queued_for_deletion():_sprays.remove_at(i)
	# Cull transient decorations first. This never despawns a real pickup.
	if _sprays.size()>=6:
		var old:Node2D=null
		for node in _sprays:
			if not node.is_keepsake:
				old=node
				break
		if not old and trophy.is_empty():return
		if not old:old=_sprays[0]
		_sprays.erase(old)
		old.queue_free()
	var spray:=SCATTER.new()
	arena.add_child(spray)
	spray.global_position=pos
	spray.setup(debris,boss_reward,paid,trophy)
	_sprays.append(spray)


# The caller has already persisted the keep. UID is for presentation
# deduplication only. Nothing in this path may create or collect an item.
func show_keepsake(position:Vector2,item:Dictionary) -> void:
	var tier:=str(item.get("tier",""))
	var id:=str(item.get("definition_id",""))
	if not CATALOG.TROPHY_NAMES.has(tier) or id.is_empty() or not ARMORY_ART.icon(id):return
	var uid:=str(item.get("uid",item.get("source_event_id","")))
	if uid!="":
		for row in keepsakes:
			if row.uid==uid:return
	var entry:={"uid":uid,"tier":tier,"definition_id":id,"name":str(item.get("name",ARMORY.label(id))),"slot":str(item.get("slot",""))}
	keepsakes.append(entry)
	var empty:Array[String]=[]
	call_deferred("_scatter",position,empty,{},0,run_generation,entry)
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx("gacha_ssr" if tier=="red" else "gacha_sr",true,-2.0,0.98 if tier=="red" else 1.08)
	keepsake_found.emit(entry.duplicate())


func roll_drop(is_elite: bool = false, is_boss: bool = false, run_level: int = -1) -> Dictionary:
	if not is_elite and not is_boss:
		regular_kills += 1
		kills_since_drop += 1
		var pity := FIRST_DROP_PITY if regular_drops==0 else REGULAR_DROP_PITY
		var chance := 0.035 + minf(float(kills_since_drop) * 0.0025, 0.09)
		if kills_since_drop < pity and run_rng.randf() >= chance:
			return {}
	var rarity := _roll_rarity(is_elite, is_boss)
	var slot := _roll_slot()
	serial += 1
	var level := maxi(1, int(GameManager.level) if run_level < 0 else run_level)
	var item := CATALOG.make_item(slot, rarity, level, serial)
	CATALOG.inscribe(item, mark_rng.randi_range(0, CATALOG.MARKS.size() - 1))
	item["generation"] = run_generation
	drop_count += 1
	# Elite packs, bosses, recycled debris and shop purchases do not affect
	# either regular-monster mercy counter.
	if not is_elite and not is_boss:
		regular_drops+=1
		kills_since_drop=0
		common_streak = common_streak + 1 if rarity == 0 else 0
	drop_history.append(item.duplicate(true))
	if drop_history.size() > 64:
		drop_history.pop_front()
	pending_items[serial] = item.duplicate(true)
	return item


func _roll_rarity(is_elite: bool, is_boss: bool) -> int:
	if is_boss:
		return 3
	var roll := run_rng.randf()
	if is_elite:
		return 3 if roll < 0.01 else 2 if roll < 0.13 else 1
	if common_streak >= REGULAR_WHITE_LIMIT:
		return 1
	return 2 if roll < 0.002 else 1 if roll < 0.032 else 0


func _roll_slot() -> String:
	var missing: Array[String] = []
	for slot in CATALOG.SLOTS:
		if not slots.has(slot):
			missing.append(slot)
	if not missing.is_empty():
		# Reserve slots of world drops too, so the opening burst can fill all three.
		for item in pending_items.values():
			missing.erase(str(item.get("slot", "")))
		if not missing.is_empty():
			return missing[run_rng.randi_range(0, missing.size() - 1)]
	return CATALOG.SLOTS[run_rng.randi_range(0, CATALOG.SLOTS.size() - 1)]


func _spawn_world_drop(item: Dictionary, position: Vector2, generation: int) -> void:
	if generation != run_generation or claimed_items.has(int(item.get("uid", 0))):
		return
	if arena == null or not is_instance_valid(arena):
		return
	_clean_world_drops()
	if world_drops.size() >= MAX_WORLD_DROPS:
		var oldest := world_drops.pop_front() as Node2D
		if is_instance_valid(oldest):
			oldest.collect_now()
	var drop := Node2D.new()
	drop.set_script(PICKUP)
	drop.name = "EquipmentDrop%d" % int(item.get("uid", 0))
	arena.add_child(drop)
	drop.global_position = position
	# Visual scatter must not advance the loot stream when deferred spawns run.
	drop.setup(self, item, fmod(float(int(item.get("uid", 0))) * 2.39996323, TAU))
	world_drops.append(drop)


func collect_item(item: Dictionary, purchased: bool = false) -> bool:
	var uid := int(item.get("uid", 0))
	if uid <= 0 or claimed_items.has(uid) or int(item.get("generation", -1)) != run_generation:
		return false
	claimed_items[uid] = true
	best_rarity = maxi(best_rarity, clampi(int(item.get("rarity", 0)), 0, 3))
	var mark := int(item.get("mark", -1))
	var changed := mark >= 0 and mark < CATALOG.MARKS.size() and int(marks.get(mark, 0)) < CATALOG.MARK_CAP
	if changed:
		marks[mark] = int(marks.get(mark, 0)) + 1
	pending_items.erase(uid)
	collected_count += 1
	var slot := str(item.get("slot", ""))
	var old: Dictionary = slots.get(slot, {})
	var equipped := old.is_empty() or float(item.get("power", 0.0)) > float(old.get("power", 0.0)) + 0.001
	# An empty slot always fills. In compare mode retain just the best
	# alternative per slot, never pausing an ongoing fight for a loot prompt.
	var reserve: bool = compare_mode and not old.is_empty() and (equipped or item.get("mark") != old.get("mark"))
	if reserve and offers.has(slot):
		reserve = float(item.power) > float(offers[slot].power)
	if compare_mode and not old.is_empty() and not purchased:
		equipped = false
	if equipped:
		slots[slot] = item.duplicate(true)
		if focus.is_empty():
			focus = slot
		_recompute_bonuses()
		apply_squad_bonuses()
		last_message = "%s裝備：%s · %s" % ["換上更強" if not old.is_empty() else "取得", str(item.get("rarity_name", "")), str(item.get("name", ""))]
		# R33 uses a brief rarity banner; complete benefits remain in the inspector.
	elif reserve:
		var previous: Dictionary = offers.get(slot, {})
		offers[slot] = item.duplicate(true)
		if not previous.is_empty():
			_salvage(previous)
		if changed:
			_recompute_bonuses()
			apply_squad_bonuses()
		last_message = "待比較：" + str(item.name)
	else:
		if changed:
			_recompute_bonuses()
			apply_squad_bonuses()
		_salvage(item)
	if AudioManager != null:
		AudioManager.play_sfx("upgrade" if equipped else "pickup", false, -1.0, 0.88 + float(int(item.get("rarity", 0))) * 0.1)
	loot_collected.emit(item.duplicate(true), old.duplicate(true), equipped)
	if GameManager.loot_director==self:
		GameManager.gear_effects.on_loot(item)
	_emit_changed()
	return equipped


func offered_gear(slot: String, rarity: int) -> Dictionary:
	if slot not in CATALOG.SLOTS or rarity not in [1,2]:
		return {}
	var item:=CATALOG.make_item(slot,rarity,GameManager.level,serial+1)
	var mark:=absi(("%d/%s/%d/%d"%[GameManager.current_run_seed,slot,rarity,GameManager.shop_schedule_index]).hash())%CATALOG.MARKS.size()
	CATALOG.inscribe(item,mark)
	return item


func apply_paid_gear(grant: Dictionary) -> bool:
	var slot:=str(grant.get("slot",""))
	var rarity:=int(grant.get("rarity",-1))
	var mark:=int(grant.get("mark",-1))
	if slot not in CATALOG.SLOTS or rarity not in [1,2] or mark<0 or mark>=CATALOG.MARKS.size():
		return false
	var item:=CATALOG.make_item(slot,rarity,int(grant.get("level",1)),serial+1)
	if float(slots.get(slot,{}).get("power",0.0))+0.001>=float(item.power):
		return false
	serial+=1
	CATALOG.inscribe(item,mark)
	item["source"]="battle_shop"
	item["generation"]=run_generation
	return collect_item(item,true)


func _salvage(item: Dictionary) -> void:
	salvaged_count += 1
	if item.get("rarity")==0:white_salvaged+=1
	var gold := int(item.get("salvage_gold", 2))
	GameManager.add_gold(gold)
	last_message = "裝備已拆解：%s · +%d 金幣" % [str(item.get("name", "")), gold]


func choose_offer(slot: String, uid: int, equip: bool) -> bool:
	var item: Dictionary = offers.get(slot, {})
	if item.is_empty() or int(item.uid) != uid:
		return false
	offers.erase(slot)
	if equip:
		slots[slot] = item
		_recompute_bonuses()
		apply_squad_bonuses()
		last_message = "已換上：" + str(item.name)
	else:
		_salvage(item)
	_emit_changed()
	return true


func set_compare_mode(value: bool) -> void:
	compare_mode = value
	if not value:
		for slot in offers.keys():
			var item: Dictionary = offers[slot]
			choose_offer(slot, item.uid, float(item.power) > float(slots[slot].power) + 0.001)
	_emit_changed()


func select_focus(slot: String) -> void:
	if slots.has(slot):
		focus = slot
		_emit_changed()


func collect_all_loot() -> void:
	# Include deferred world spawns as well as live pickups.
	for item in pending_items.values():
		if not claimed_items.has(int(item.get("uid", 0))):
			collect_item(item)
	for drop in world_drops:
		if is_instance_valid(drop):
			drop.queue_free()
	world_drops.clear()


func _clean_world_drops() -> void:
	for index in range(world_drops.size() - 1, -1, -1):
		if not is_instance_valid(world_drops[index]) or world_drops[index].is_queued_for_deletion():
			world_drops.remove_at(index)


func _recompute_bonuses() -> void:
	bonuses = CATALOG.empty_bonuses()
	for mark in marks:
		var stat: String = CATALOG.MARK_STATS[mark]
		bonuses[stat] = float(bonuses[stat]) + float(marks[mark]) * float(CATALOG.MARK_GAINS[mark])
	for item in slots.values():
		var item_bonuses: Dictionary = item.get("bonuses", {})
		for key in bonuses:
			bonuses[key] = float(bonuses[key]) + float(item_bonuses.get(key, 0.0))


func apply_squad_bonuses() -> void:
	if GameManager.squad_manager != null and is_instance_valid(GameManager.squad_manager):
		for member in GameManager.squad_manager.get_members():
			apply_member_bonuses(member)
	elif GameManager.player != null and is_instance_valid(GameManager.player):
		apply_member_bonuses(GameManager.player)


func apply_member_bonuses(member: Node) -> void:
	if member == null or not is_instance_valid(member) or member.get("is_alive") == false:
		return
	var previous: Dictionary = member.get_meta("run_equipment_bonuses", CATALOG.empty_bonuses())
	for key in ["max_hp", "move_speed", "pickup_radius"]:
		if member.get(key) == null:
			continue
		var delta := float(bonuses.get(key, 0.0)) - float(previous.get(key, 0.0))
		member.set(key, float(member.get(key)) + delta)
		if key == "max_hp" and member.get("current_hp") != null:
			member.set("current_hp", clampf(float(member.get("current_hp")) + maxf(delta, 0.0), 0.0, float(member.get("max_hp"))))
	member.set_meta("run_equipment_bonuses", bonuses.duplicate(true))


func get_outgoing_damage_multiplier() -> float:
	return 1.0 + float(bonuses.get("damage", 0.0))


func get_incoming_damage_multiplier() -> float:
	# GM must combine this with contracts/bonds before its global soft cap.
	return 1.0 - minf(0.15, float(bonuses.get("damage_reduction", 0.0)))


func get_fire_rate_multiplier() -> float:
	return 1.0 + float(bonuses.get("fire_rate", 0.0))


func get_stats() -> Dictionary:
	var equipment_slots: Array[Dictionary] = []
	for slot in CATALOG.SLOTS:
		var item: Dictionary = slots.get(slot, {})
		equipment_slots.append(item.duplicate(true) if not item.is_empty() else {"slot": slot, "slot_name": CATALOG.SLOT_NAMES[slot], "name": "空槽", "rarity": -1})
	return {
		"equipment_slots": equipment_slots,
		"equipment_marks": marks.duplicate(),
		"equipment_pending": offers.size(),
		"equipment_compare": compare_mode,
		"equipment_bonuses": bonuses.duplicate(true),
		"equipment_drop_count": drop_count,
		"equipment_collected": collected_count,
		"equipment_salvaged": salvaged_count,
		"equipment_white_salvaged":white_salvaged,
		"equipment_scrap":scrap_collected,
		"equipment_scrap_gold":scrap_gold,
		"equipment_keepsakes":keepsakes.duplicate(true),
		"loot_pity_remaining": maxi(0, (FIRST_DROP_PITY if regular_drops==0 else REGULAR_DROP_PITY) - kills_since_drop),
		"loot_white_streak": common_streak,
		"loot_regular_drops":regular_drops,
		"loot_last_message": last_message
	}


func snapshot() -> Dictionary:
	var equipped := {}
	for slot in slots:
		var item: Dictionary = slots[slot]
		equipped[slot] = [item.rarity, item.item_level, item.get("mark", -1)]
	var count := []
	for i in CATALOG.MARKS.size():
		count.append(marks.get(i, 0))
	var pending := {}
	for slot in offers:
		var item: Dictionary = offers[slot]
		pending[slot] = [item.rarity, item.item_level, item.mark]
	return {"gear": equipped, "marks": count, "peak": best_rarity,
		"compare": compare_mode, "focus": focus, "hunt": hunt_elites, "pending": pending,
		"collected": collected_count, "salvaged": salvaged_count, "drops": drop_count,
		"white_recycled":white_salvaged,"scrap":scrap_collected,
		"keepsakes":keepsakes.duplicate(true),
		"dry": kills_since_drop, "common": common_streak,
		"regular_drops":regular_drops,"regular_kills":regular_kills,
		"rng": str(run_rng.state), "mark_rng": str(mark_rng.state)}


func restore_snapshot(data: Dictionary) -> void:
	# Only restore a fresh director. Keep stats and rewards out of the save.
	if serial != 0 or not data.get("gear") is Dictionary or not data.get("marks") is Array:
		return
	var count: Array = data.marks
	if count.size() != CATALOG.MARKS.size():
		return
	for i in count.size():
		var value := clampi(str(count[i]).to_int(), 0, CATALOG.MARK_CAP)
		if value > 0:
			marks[i] = value
	for slot in CATALOG.SLOTS:
		var entry: Variant = data.gear.get(slot)
		if not entry is Array or entry.size() != 3:
			continue
		serial += 1
		var item := CATALOG.make_item(slot, str(entry[0]).to_int(), str(entry[1]).to_int(), serial)
		var mark := str(entry[2]).to_int()
		if mark >= 0 and mark < CATALOG.MARKS.size():
			CATALOG.inscribe(item, mark)
		item["generation"] = run_generation
		claimed_items[serial] = true
		slots[slot] = item
	compare_mode = data.get("compare", false) == true
	hunt_elites = data.get("hunt", false) == true
	focus = str(data.get("focus", ""))
	if not slots.has(focus):
		focus = "" if slots.is_empty() else str(slots.keys()[0])
	if compare_mode and data.get("pending") is Dictionary:
		for slot in slots:
			var pending: Variant = data.pending.get(slot)
			if not pending is Array or pending.size() != 3:
				continue
			var mark := str(pending[2]).to_int()
			if mark < 0 or mark >= CATALOG.MARKS.size():
				continue
			serial += 1
			var offer := CATALOG.make_item(slot, str(pending[0]).to_int(), str(pending[1]).to_int(), serial)
			CATALOG.inscribe(offer, mark)
			offer["generation"] = run_generation
			claimed_items[serial] = true
			offers[slot] = offer
	best_rarity = clampi(str(data.get("peak", 0)).to_int(), 0, 3)
	collected_count = clampi(str(data.get("collected", 0)).to_int(), slots.size(), 1000000)
	salvaged_count = clampi(str(data.get("salvaged", 0)).to_int(), 0, collected_count)
	white_salvaged=clampi(str(data.get("white_recycled",0)).to_int(),0,salvaged_count)
	scrap_collected=clampi(str(data.get("scrap",0)).to_int(),0,7000000)
	scrap_gold=mini(CATALOG.SCRAP_GOLD_CAP,scrap_collected/CATALOG.SCRAP_PER_GOLD)
	# Display history only. Do not play or award on restore.
	if data.get("keepsakes") is Array:
		for row in data.keepsakes:
			if not row is Dictionary or not CATALOG.TROPHY_NAMES.has(row.get("tier","")):continue
			var def:=ARMORY.item(str(row.get("definition_id","")))
			if def.is_empty():continue
			keepsakes.append({"uid":str(row.get("uid","")),"tier":str(row.tier),"definition_id":str(def.id),"name":str(row.get("name",def.name)).left(40),"slot":str(def.slot)})
	drop_count = clampi(str(data.get("drops", 0)).to_int(), collected_count, 1000000)
	kills_since_drop = clampi(str(data.get("dry", 0)).to_int(), 0, REGULAR_DROP_PITY)
	common_streak = clampi(str(data.get("common", 0)).to_int(), 0, REGULAR_WHITE_LIMIT)
	regular_drops=clampi(str(data.get("regular_drops",drop_count)).to_int(),0,drop_count)
	regular_kills=clampi(str(data.get("regular_kills",regular_drops)).to_int(),regular_drops,100000000)
	if str(data.get("rng", "")).is_valid_int():
		run_rng.state = str(data.rng).to_int()
	if str(data.get("mark_rng", "")).is_valid_int():
		mark_rng.state = str(data.mark_rng).to_int()
	_recompute_bonuses()
	apply_squad_bonuses()
	_emit_changed()


func _emit_changed() -> void:
	equipment_changed.emit(get_stats())
	if GameManager != null:
		GameManager.queue_stats_emit()
