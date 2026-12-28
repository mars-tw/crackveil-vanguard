extends RefCounted
## 營地和普通關共用一份進度。鍛堂每次成交會換掉 keep.r15，不能持有舊的背包副本。
const OUTFIT := preload("res://r15/outfit.gd")
const ART := preload("res://r15/atlas.gd")
const OLD := preload("res://scripts/run/old_save.gd")
var j := preload("res://r15/journey.gd").new()
var talents := preload("res://r15/talents.gd").new()
var panel: Control
var serial := 0
var tier := 1
var peak := 0
var save_initial := false
var defeat_pending := false
var talent_clock := {}

func active() -> bool:
	return is_instance_valid(panel)

func unlocked(g: Node2D) -> bool:
	return g.feature_open(1) or int(g.keep.get("r15", {}).get("journey", {}).get("merit", 0)) >= 3

func restore(g: Node2D) -> void:
	var s: Dictionary = g.keep.get("r15", {})
	var first := not s.has("journey")
	s.gold = int(g.wardrobe.purse.gold)
	var previous_cycle := int(s.get("journey", {}).get("cycle", -1))
	j.sync(s, g.points.dump())
	save_initial = first or previous_cycle != int(s.journey.cycle)
	if first:
		# 只接續既有的裂度，不自動把新檔推到高階。
		var previous := clampi(int(g.keep.get("rift", 1)), 1, 5)
		s.journey.merit = int(j.tier(previous).need)
		j.choose(s, previous)
	s.talents = talents.restore(s.get("talents", {}), g.points.level)
	g.keep.r15 = s
	bind_state(g)
	g.effects.load_worn(g.wardrobe)

func resume(g: Node2D) -> void:
	if not g.keep.has("r15") or g.save_locked: return
	var s: Dictionary = g.keep.r15
	var last := int(s.journey.cycle)
	j.sync(s, g.points.dump())
	if last == int(s.journey.cycle): return
	if active():
		panel.j.sync(panel.s, g.points.dump())
		panel.cape = int(panel.j.view(panel.s).skin_index)
		panel.refresh()
	g._save()

func bind_state(g: Node2D) -> void:
	var s: Dictionary = g.keep.r15
	g.wardrobe.r15_state = s
	g.wardrobe.r15_forge = j.forge
	g.rift_tier = int(s.journey.tier)
	g.keep.rift = g.rift_tier
	peak = int(j.view(s).rank)
	g.growth.put("r15:peak", j.mods(s))

func outfit(g: Node2D) -> void:
	if not g.wardrobe.r15_forge or not g.keep.has("r15") or not "avatar" in g.hero.look: return
	var stone := j.forge.refresh_worn(g.wardrobe)
	OUTFIT.apply(g.hero.look, g.keep.r15, g.wardrobe, j.forge, stone, g._vfx_bright())

func adjust(g: Node2D, step: int) -> void:
	var n := clampi(int(g.rift_tier) + step, 1, 10)
	var previous: int = g.rift_tier
	if not j.choose(g.keep.r15, n):
		g._open_stage("累積 %d 戰功可開第 %d 階。" % [j.tier(n).need, n])
		return
	bind_state(g)
	if not g._save():
		j.choose(g.keep.r15, previous)
		bind_state(g)
		g._open_stage("儲存失敗，已還原難度。")
		return
	g._open_stage()

func begin(g: Node2D) -> void:
	defeat_pending = false
	talent_clock.clear()
	serial = 0
	if g.daily_mode or not g.keep.has("r15"): return
	var s: Dictionary = g.keep.r15
	j.sync(s, g.points.dump())
	serial = j.next_id(s)
	tier = int(s.journey.tier)
	s.run = {"id": serial, "tier": tier}
	g._save()

func enemy(data: Dictionary) -> Dictionary:
	return j.enemy(tier, data) if serial > 0 else data

func settle(g: Node2D, won: bool, now: int = -1) -> Dictionary:
	if g.daily_mode:
		j.sync(g.keep.r15, g.points.dump())
		bind_state(g)
		return {}
	if serial == 0: return {}
	var s: Dictionary = g.keep.r15
	if serial != j.next_id(s) or int(s.get("run", {}).get("id", 0)) != serial: return {}
	s.journey.tier = tier
	s.gold = int(g.wardrobe.purse.gold)
	var r := j.settle(s, serial, won, now, g.points.dump())
	if not r.ok: return {}
	s.erase("run")
	serial = 0
	g.wardrobe.purse.gold = int(s.gold)
	g.wardrobe.now_level = OLD.ilv(g.points.level)
	bind_state(g)
	return r

# 戰敗先保留復活機會。只有正式離場或確認不能復活才結算。
func lose(g: Node2D) -> Dictionary:
	defeat_pending = false
	if g.daily_mode or serial == 0: return {}
	if g.seals > 0 or g.time_used >= 60.0:
		var up: int = g.points.trip(float(j.rules.loss.trip))
		var r := settle(g, false)
		return {"up": up, "gold": int(r.get("gold",0)), "note": ("鍛堂獲得%s"%r.get("gem","")) if r.get("ok",false) else ""}
	serial = 0
	g.keep.r15.erase("run")
	return {}

func fire(g: Node2D, on: String, x: Dictionary) -> void:
	if on not in ["land3", "landskill", "hurt", "dodgeland", "kill"]: return
	if not g.keep.has("r15") or not unlocked(g) or g.mode not in ["room", "boss"]: return
	var result := talents.on_fire(g.keep.r15.talents, g.active_class, on, x, g.effects, talent_clock)
	if not result.is_empty():
		var pos: Vector2 = g.room.to_px(g.hero.spot, 0.85)
		ART.strike(g.room.stage, pos, int(result.v), Color.from_string(result.color, Color.WHITE),
			clampf(g.room.metre(g.hero.spot) * 1.6, 52.0, 145.0))

func open(g: Node2D, pick: String) -> void:
	if active() or g.mode != "village" or g.ui.page != "gear" or not unlocked(g): return
	if g.save_locked or g.cloud.busy or g.ad_on or g.ad_context != "" or not g.wardrobe.reid_pending.is_empty():
		g.ui.open("gear", g.shelf.merged({"note": "請先完成存檔或鑑定。"}, true))
		return
	var s: Dictionary = g.keep.r15
	var target: String = s.forge.pending.get("key", pick)
	if not target in g.wardrobe.owned:
		target = g.wardrobe.worn.get("mainhand", "")
	if not target in g.wardrobe.owned or g.wardrobe.is_unid(target):
		g._shelf({"note": "請先選一件已鑑定的裝備。"})
		return
	var cycle: int = s.journey.cycle
	j.sync(s, g.points.dump())
	if int(s.journey.cycle) != cycle:
		g._save()
	var layer := CanvasLayer.new()
	layer.layer = 12
	layer.set_meta("quit_before", g.get_tree().quit_on_go_back)
	g.add_child(layer)
	panel = load("res://scripts/ui/r16_altar.gd").new()
	layer.add_child(panel)
	if not panel.mount(g, target):
		layer.queue_free()
		panel = null
		g._shelf({"note": "請重新選擇裝備。"})
		return
	g.ui.hot.clear()
	g.ui.stick_id = -99
	g.ui.stick = Vector2.ZERO
	g.ui.set_process_input(false)
	g.ui.hide()
	g.get_tree().quit_on_go_back = false
	panel.changed.connect(func():
		g.r25.sync()
		bind_state(g)
		g.effects.load_worn(g.wardrobe)
		g._aura()
		g._sync_ability_visuals())
	panel.close_requested.connect(func():
		g.get_tree().quit_on_go_back = bool(layer.get_meta("quit_before"))
		layer.hide()
		layer.queue_free()
		panel = null
		g.ui.set_process_input(true)
		g.ui.show()
		g._shelf({"pick": target, "card": "", "note": ""}), CONNECT_ONE_SHOT)
