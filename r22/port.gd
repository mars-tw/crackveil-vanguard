extends Node

const CHAIN := preload("res://r22/chain.gd")
const HAVEN := "res://r22/haven.gd"
const SERVICE := "res://scripts/run/village_port.gd"
const SWORD := "base37"
const SFX := {"click":"ui_tap", "hit":"hit_stone", "swing":"swing_light",
	"heal":"seal_done", "skill":"spin_start", "reward":"card_pick"}
var game: Node2D
var state: Dictionary
var chain := CHAIN.new()
var haven: CanvasLayer
var tracker: Label
var _menu := false
var _available := false
var _was_out := false
var _from_save := true
var _before_back := true
var _pending_save := false
var _track_dirty := true
var _line_width := 0.0

func bind(g: Node2D) -> void:
	if is_instance_valid(game):
		return
	game = g
	g.add_child(self)
	# 指定房間預覽和量測保留原本的流程。
	_available = g.force.is_empty() and not g.bot
	for key in ["start", "show", "step"]:
		if g._query(key) != "":
			_available = false
	if _available:
		_attach()
	else:
		set_process(false)

func _attach() -> void:
	# 新建檔由 game 寫 step=0。舊角色缺值時略過，簡版則接續尚未做的步驟。
	if not game.keep.get("r22") is Dictionary:
		if game.intro.pending(game):
			var old: Dictionary = game.keep.r22_intro
			var step := int({"elder":1,"hunt":2,"reward":3,"equip":4,"ready":5}[old.stage])
			var kills := clampi(int(old.get("kills", 0)), 0, 5)
			if step == 2 and kills == 5:
				step = 3
			game.keep.r22 = {"step":step, "kills":kills, "down":range(kills), "blade":step >= 4, "armed":step >= 5,
				"blade_paid":step >= 4, "blade_worn":step >= 5}
		else:
			game.keep.r22 = {"step":6, "veteran":true}
	game.keep.erase("r22_intro")
	state = game.keep.r22
	if not state.get("chain") is Dictionary:
		state.chain = {}
	chain.setup(state.chain, game.tale14.cleared)
	_track_dirty = true
	_menu = false
	_from_save = true
	_was_out = false
	_pending_save = false

func record(metric: String) -> void:
	if not _available or game.daily_mode or game.mode not in ["room", "boss"]:
		return
	if int(state.get("step", 6)) >= 6 and chain.record(metric, game.run_n):
		_track_dirty = true

func _process(_delta: float) -> void:
	if not is_instance_valid(game) or not _available:
		return
	if not is_same(state, game.keep.get("r22")):
		_attach()
	if game.mode != "village":
		if game.mode in ["room","boss"]:
			_was_out = true
			_menu = false
		_show_tracker()
		return
	if is_instance_valid(tracker):
		tracker.hide()
	if game.journey.blocked() or _menu or is_instance_valid(game.village14) or game.ui.page != "home":
		return
	if game.next.is_valid() or game.save_locked or game.cloud.busy or game.ad_on or game.ad_context != "":
		return
	if is_instance_valid(game.expeditions) or game.camp.active() or game.ui.return_active():
		return
	if not game.gift_now.is_empty():
		game._show_gift()
		return
	_visit()

func show_town() -> bool:
	if not _available:
		return false
	_menu = false
	return true

func _visit() -> void:
	var g := game
	var snapshot: Dictionary = g.keep.get("return21", {}).get("now", {})
	state.max_hp = maxf(1.0, g.hero.hp_max)
	# 開門回村從月門下方出現。已逛到別處才重開，仍保留村內最後的位置。
	if _was_out and snapshot.get("portal23", false):
		var gate: Vector2 = preload("res://r22/lanes.gd").FEET.portal
		state.pos = [gate.x, gate.y + 36]
	# 首次載入還原村內進度。營火回村保留那一趟的即時狀態。
	if _from_save or _was_out:
		var hp: float = state.get("hp", g.hero.hp) if _from_save else g.hero.hp
		state.hp = clampf(float(snapshot.get("hp", hp)), 1.0, state.max_hp)
		var bottles := int(state.get("potions", 3)) if _from_save or g.daily_mode else int(g.fire.potions)
		state.potions = clampi(int(snapshot.get("bottles", bottles)), 0, 3)
		_was_out = false
		_from_save = false
	else:
		state.hp = clampf(float(state.get("hp", g.hero.hp)), 1.0, state.max_hp)
	g.fire.potions = int(state.potions)
	g.hero.hp = state.hp
	chain.setup(state.chain, g.tale14.cleared)
	g.ui.hot.clear()
	g.ui.stick_id = -99
	g.ui.stick = Vector2.ZERO
	g.ui.set_process_input(false)
	g.ui.hide()
	_before_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	haven = load(HAVEN).new()
	g.village14 = haven
	add_child(haven)
	haven.route.connect(_route, CONNECT_ONE_SHOT)
	haven.enter(state, g.wardrobe.purse, g.tale14.cleared, bool(state.get("veteran", false)), _commit, _options())
	g.journey.village(haven)

func _options() -> Dictionary:
	var g := game
	var look: Node = g.hero.look
	var pets: bool = g.points.level >= 10 or not g.mates.own.is_empty() or not g.mates.small.is_empty() or g.mates.coats.size() >= 2
	var markers := {}
	for task in g.book14.list_side():
		if task.status == "ready":
			markers[task.npc] = "？"
		elif task.status == "available" and not markers.has(task.npc):
			markers[task.npc] = "！"
	var options := {"camera":g.camera_step, "safe":g.ui.pad, "markers":markers,
		"can_pets":pets, "can_fortune":g.summon_open(), "sound":_sound}
	var snapshot: Dictionary = g.keep.get("return21", {}).get("now", {})
	if not snapshot.is_empty():
		options.back_stage = int(snapshot.map.stage)
		options.town_gate = bool(snapshot.get("portal23", false))
	if g.active_class != "vanguard" and "view" in look:
		options.live_look = look
	elif "avatar" in look and is_instance_valid(look.avatar) and "worn" in look.avatar:
		options.body = look.avatar.base_path
		options.wear = []
		for item in look.avatar.worn.values():
			options.wear.append(str(item.id))
	return options

func _sound(id: String) -> void:
	var ears := get_node_or_null("/root/Ears")
	var audio := get_node_or_null("/root/AudioDirector")
	if id.begins_with("npc:") and ears and ears.extra:
		ears.extra.play("villager", id.get_slice(":", 1), "greet")
	elif audio and SFX.has(id):
		audio.play(SFX[id])

func _grant() -> bool:
	if int(state.get("step", 0)) < 4 or not state.get("blade", false) or state.get("veteran", false):
		return true
	var w: RefCounted = game.wardrobe
	if not state.get("blade_paid", false):
		if not w.can_wear(SWORD):
			return false
		if SWORD not in w.owned and w.gain(SWORD) != SWORD:
			return false
		state.blade_paid = true
		if game.points.level == 1:
			game.points.trip(maxf(0.0, 0.366001 - float(game.points.part)))
			w.now_level = game.OLD.ilv(game.points.level)
			game._refresh_skills()
			state.max_hp = game.hero.hp_max
			state.hp = state.max_hp
	if game.keep.get("r20_first") is Dictionary:
		var first: Dictionary = game.keep.r20_first
		# 村中交劍與第 3 分鐘掉落不同，背包已有劍時後者會選手套。
		if first.get("gear", "") == SWORD and not first.has("offer"):
			first.offer = 0.0
		first.level = true
		first.lesson = 3
		first.seconds = maxf(float(first.get("seconds", 0.0)), minf(60.0, float(first.get("play", 0.0))))
	if state.get("armed", false) and not state.get("blade_worn", false):
		if SWORD not in w.owned or not w.can_wear(SWORD):
			return false
		w.wear(SWORD, game.hero.look)
		if w.worn.get("mainhand") != SWORD:
			return false
		state.blade_worn = true
		var events := get_node_or_null("/root/E")
		if events:
			events.worn.emit(SWORD)
	return true

func _commit(_reason: String) -> bool:
	var g := game
	if g.save_locked or g.cloud.busy or not is_same(state, g.keep.get("r22")):
		return false
	if not _pending_save:
		if not _grant():
			return false
		g.hero.hp = clampf(float(state.get("hp", g.hero.hp)), 1.0, g.hero.hp_max)
		state.potions = clampi(int(state.get("potions", 3)), 0, 3)
		g.fire.potions = state.potions
		var snapshot: Dictionary = g.keep.get("return21", {}).get("now", {})
		if not snapshot.is_empty():
			snapshot.hp = g.hero.hp
			snapshot.bottles = state.potions
		_pending_save = true
	if not g._save():
		return false
	_pending_save = false
	_track_dirty = true
	return true

func _route(key: String, npc: String) -> void:
	# 先釋放輸入權和暫停鎖。等指尖放開的事件結束再切頁。
	var g := game
	haven.hide()
	haven.process_mode = Node.PROCESS_MODE_DISABLED
	haven.queue_free()
	haven = null
	g.village14 = null
	get_tree().quit_on_go_back = _before_back
	g.ui.set_process_input(true)
	g.ui.show()
	g.ui.guard_t = 0.35
	_menu = true
	_depart.call_deferred(key, npc)

func _depart(key: String, npc: String) -> void:
	var g := game
	_menu = false
	if g.mode != "village" or g.next.is_valid():
		return
	match key:
		"first":
			# 預設自動選關，避免指定第 1 關後一直重打同一關。
			if int(state.step) >= 6 and not g.keep.has("return21"):
				g.chosen_run = 0
				g.start(false)
		"stage":
			if g.keep.has("return21"):
				g._press("r21_return")
				# 舊檔的地圖若失效，保留宿主的說明與「另開新局」確認。
				_menu = not g.next.is_valid()
			elif g.feature_open(2):
				g._press("stage")
			elif int(state.step) >= 6:
				g.start(false)
		"menu":
			# 教學中也能改設定，離開設定直接回到教學。
			if int(state.step) < 6:
				g._press("set")
			else:
				_menu = true
				g.ui.open("home")
		"talk", "board", "tavern", "story":
			var panel: CanvasLayer = load(SERVICE).new()
			g.village14 = panel
			g.add_child(panel)
			panel.enter(g, key, npc)
		"forge", "identify", "gems":
			g._press("gear")
			if g.ui.page != "gear":
				return
			if key == "forge":
				g._press("forge")
			elif key == "gems" and g.camp.unlocked(g):
				g.camp.open(g, str(g.wardrobe.worn.get("mainhand", "")))
				if g.camp.active() and g.keep.r15.forge.pending.is_empty():
					g.camp.panel.page = 1
					g.camp.panel.refresh()
		"pets":
			g._press("mates")
		"fortune":
			g._press("summon")
		"archive":
			g._press("codex")

func _show_tracker() -> void:
	var g := game
	var u: CanvasLayer = g.ui
	# 委託可在暫停頁查閱。玩家選「多」才會在戰鬥空檔多看見一行。
	var active: bool = g.mode == "room" and not g.daily_mode and not g.intro.running \
		and not g.journey.inside() and g.keep.get("r26",{}).get("hints",{}).get("mode","少") == "多" \
		and g.fervor.chain<2 and g.fervor.flare<=0 and g.fervor.note_time<=0 \
		and u.tips.is_empty() and not is_instance_valid(u.prizes.banner) and not u.rect_of("r24_pick").has_area()
	if not active or u.page != "" or g.hero.dead() or g.won or g.trail.expanded or g.outing.reading() or g.outing.vault:
		if is_instance_valid(tracker):
			tracker.hide()
		return
	if not is_instance_valid(tracker):
		var face := FontVariation.new()
		face.base_font = load("res://r22/text.ttf")
		var fallback: Array[Font] = [u.sans]
		face.fallbacks = fallback
		tracker = u.word("", u.hud, 25, face, Color("ffe6a4"), false)
		tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tracker.add_theme_constant_override("outline_size", 6)
		tracker.add_theme_color_override("font_outline_color", Color("170f0a"))
		_track_dirty = true
	if _track_dirty:
		tracker.text = chain.tracker()
		tracker.reset_size()
		_line_width = maxf(1.0, tracker.get_combined_minimum_size().x)
		_track_dirty = false
	tracker.position = Vector2(u.pad.x + 27.0, 25.0)
	var space := minf(420.0, u.view.x * 0.5 - u.pad.x - 352.0)
	tracker.scale = Vector2.ONE * minf(1.0, space / _line_width)
	tracker.show()

func _exit_tree() -> void:
	if is_instance_valid(haven):
		get_tree().quit_on_go_back = _before_back
	if is_instance_valid(tracker):
		tracker.queue_free()
