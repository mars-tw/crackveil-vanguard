extends RefCounted
## 由 game.gd 持有。存檔走宿主的原子寫入，戰場暫態只跟本趟營火快照走。
const Paths := preload("res://r25/paths.gd")
const Bar := preload("res://r25/bar.gd")
const PanelView := preload("res://r25/panel.gd")
const ON := "res://r15/art/on.webp"
const OFF := "res://r15/art/off.webp"

var profile := preload("res://r25/profile.gd").new()
var battle := preload("res://r25/battle.gd").new()
var game: Node2D
var bar: Control
var panel: Control
var _return_to := ""
var _classic := false
var _practice_tree := false
var _enabled := false

func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

func _legacy() -> Dictionary:
	return _dict(_dict(game.keep.get("r15")).get("talents"))

# 在 camp.restore 依舊等級過濾招式前，先讀取完整的已學清單。
func restore(g: Node2D) -> void:
	game = g
	g.points.changed.connect(sync)
	var legacy := _legacy()
	var jobs := _dict(legacy.get("jobs"))
	# 鍛堂的 restore 會一次整理所有職業，必須在它動手前連未上場的也一起移轉。
	for id in Paths.JOBS:
		if id == g.active_class or not jobs.has(id):
			continue
		if _enabled:
			profile.sync(id, g.points.level, legacy)
		else:
			profile.setup(_dict(g.keep.get("r25")), legacy, id, g.points.level)
		_enabled = true
	if _enabled:
		g.keep.r25 = profile.data.duplicate(true)
	sync()

func sync() -> void:
	if not game:
		return
	if not Paths.JOBS.has(game.active_class):
		_enabled = false
		return
	if _enabled:
		profile.sync(game.active_class, game.points.level, _legacy())
	else:
		profile.setup(_dict(game.keep.get("r25")), _legacy(), game.active_class, game.points.level)
	_enabled = true
	game.keep.r25 = profile.data.duplicate(true)
	battle.configure(profile.mods())

func _may_save() -> bool:
	return not game.save_locked and not game.cloud.busy and not game.ad_on and game.ad_context == ""

func _changed() -> void:
	var previous: Dictionary = game.keep.r25
	if _may_save():
		game.keep.r25 = profile.data.duplicate(true)
		if game._save():
			battle.configure(profile.mods())
			return
		game.keep.r25 = previous
	# 對照最後儲存的副本，還原畫面和加成，避免下一次營火自存把失敗操作寫回。
	profile.setup(previous, _legacy(), game.active_class, game.points.level)
	battle.configure(profile.mods())
	var msg := "沒能存檔，已還原剛才的變更。"
	if is_open():
		panel.refresh()
		panel.notice(msg)
	else:
		bar.refresh()
		game.fervor.message(msg, 2.0)

func is_open() -> bool:
	return is_instance_valid(panel)

func entry(u: CanvasLayer, home: bool) -> void:
	if not _enabled or game.intro.running or game.intro.pending(game):
		return
	var at := Vector2(u.view.x - u.pad.x - 342, 151)
	if home:
		u.button("r25_tree", ON, at, Vector2(204, 100), u.sheet, "技能樹", 29)
		return
	var c: Vector2 = u.view * 0.5
	u.button("r25_tree", ON, c+Vector2(-250,15), Vector2(230,82), u.sheet, "技能樹", 27)
	u.button("r25_swap", OFF, c+Vector2(0,15), Vector2(230,82), u.sheet, "切換新招" if _old_wheel() else "換回原招", 26)

func press(id: String) -> bool:
	if id not in ["r25_tree", "r25_swap"]:
		return false
	var u: CanvasLayer = game.ui
	if not _enabled or is_open() or game.next.is_valid() or game.hero.dead() or game.trail.expanded or game.ad_on:
		return true
	if id == "r25_swap":
		if u.page in ["", "loot", "pause"]:
			if game.intro.running:
				_practice_tree = not _practice_tree
			else:
				_classic = not _classic
			u.layout()
			if u.page == "pause":
				game._open_pause()
		return true
	if u.page not in ["", "home", "pause"] or game.intro.running or game.intro.pending(game):
		return true
	if not _may_save():
		if u.page == "pause":
			if not u.sheet.has_node("R25SaveBusy"):
				var warning: Label = u.word("正在處理存檔，請稍後再試。", u.sheet, 25, u.sans)
				warning.name = "R25SaveBusy"
				u.put(warning, u.view * 0.5 + Vector2(0, 288))
		else:
			u.tip("gem_on", "正在處理存檔，請稍後再試。", u.page == "home")
		return true
	sync()
	_return_to = u.page
	u.open("r25")
	u.set_process_input(false)
	u.hide()
	var layer := CanvasLayer.new()
	layer.layer = 12
	layer.set_meta("back", game.get_tree().quit_on_go_back)
	game.get_tree().quit_on_go_back = false
	game.add_child(layer)
	panel = PanelView.new()
	layer.add_child(panel)
	_fit()
	game.get_viewport().size_changed.connect(_fit)
	panel.closed.connect(close)
	panel.changed.connect(_changed)
	panel.bind(profile)
	return true

func _fit() -> void:
	var view := panel.get_viewport_rect().size
	var area := Rect2(Vector2.ZERO, view)
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if OS.has_feature("mobile") and win.x > 0 and win.y > 0 and safe.has_area():
		area = area.intersection(Rect2(safe.position * view / win, safe.size * view / win))
	panel.position = area.position
	panel.size = area.size

func close(exiting := false) -> void:
	if not is_open():
		return
	var layer: CanvasLayer = panel.get_parent()
	game.get_viewport().size_changed.disconnect(_fit)
	game.get_tree().quit_on_go_back = layer.get_meta("back")
	panel.set_process_input(false)
	panel = null
	if exiting:
		return
	layer.hide()
	layer.queue_free()
	var u: CanvasLayer = game.ui
	u.clear_page()
	u.layout()
	if _return_to == "home":
		u.open("home")
	elif _return_to == "pause":
		game._open_pause()
	u.show()
	u.set_process_input(true)


# 正式戰鬥的換招與技能樹收進暫停頁，保留石犬教學的換頁鍵。
func _old_wheel() -> bool:
	# 石犬教學先顯示「躍擊」，一級也能切到新招。開正式關卡時獨立記住選擇。
	return not _practice_tree if game.intro.running else _classic

func layout(u: CanvasLayer) -> void:
	cancel()
	if bar:
		bar.hide()
	if not _enabled or u.class_keys.size() < 7:
		return
	var wheel: Control = u.controls.wheel
	if _old_wheel():
		if game.intro.running:
			u.button("r25_swap", OFF, Vector2(u.pad.x + 106, u.view.y - 496), Vector2(166,104), wheel, "切換新招", 25)
			u.buttons.back().page = false
		return
	var centers := []
	for i in 5:
		var key: Control = u.class_keys[i].node
		key.hide()
		if i < 4:
			centers.append(key.position)
	u.buttons = u.buttons.filter(func(b): return b.page or int(b.get("slot", 6)) > 5)
	if game.intro.running:
		u.button("r25_swap", OFF, u.class_keys[4].node.position, Vector2(124,108), wheel, "換回原招", 22)
		u.buttons.back().page = false
	if not bar:
		bar = Bar.new()
		u.hud.add_child(bar)
		bar.bind(profile, battle, {}, game.effects)
		bar.changed.connect(_changed)
	bar.size = u.view
	bar.place(centers, 116.0)
	bar.visible = wheel.visible

func draw(u: CanvasLayer) -> void:
	if not bar:
		return
	var show_bar: bool = _enabled and not _old_wheel() and not game.hero.dead() \
		and game.mode in ["room", "boss"] and u.page in ["", "loot"] and is_instance_valid(u.controls.wheel)
	if bar.visible and not show_bar:
		cancel()
	bar.visible = show_bar
	if show_bar:
		if not game.intro.running or int(game.keep.r20_first.get("lesson", 0)) == 2:
			u.controls.cue.hide()
		bar.refresh()

func handle(event: InputEvent) -> bool:
	if not bar or not bar.is_visible_in_tree() or game.ad_on or game.trail.expanded or game.next.is_valid():
		return false
	if game.ui.page not in ["", "loot"] or game.outing.vault or game.outing.reading():
		return false
	return bar.handle(event)

func cancel() -> void:
	if bar:
		bar.cancel()
	battle.release()

func clear_field() -> void:
	cancel()
	battle.clear_field()

func resume(saved: Variant = {}) -> void:
	cancel()
	battle.resume(_dict(saved))

func tick(dt: float) -> void:
	if _enabled and dt > 0.0 and not game.next.is_valid() and game.mode in ["room", "boss"]:
		battle.tick(dt, {}, game.effects)
