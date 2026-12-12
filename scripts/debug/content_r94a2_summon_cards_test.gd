extends SceneTree

## R94 A2 P2：召喚選卡說明被切（橫 022），以及 B 線轉來的局內寵物揭曉（手 026）。
## 1. 用實際戰鬥裡最長的候選（法術卡＋說明最長的兩張戰術／質變卡）開選卡畫面：
##    手機橫拿 844×390、安卓橫拿 915×412、小手機橫拿 667×375 時，三張卡打開就整張在卡片區內
##    （文字不會被「返回戰場」或卡片區下緣切掉），返回鍵不壓在卡片區上、≥44px、在畫面內。
##    iPhone 橫拿另含系統安全區（瀏海側 47、手勢條 21）。直拿 390×844 與桌機 1280×720 返回鍵照舊在卡片區下方。
## 2. 局內用金幣抽寵物：出現抽卡揭曉畫面，帶的是抽到的那隻寵物（pet_id），揭曉圖用它自己圖集的待機幀；
##    同一次抽取只播一次。

# 這幾支腳本用到自動載入的 GameManager，要等自動載入就緒後才載入（不能 preload）。
var SHOP: Script
var SKILL: Script
var PREVIEW: Script
var PET: Script
const SIZES := [Vector2i(844, 390), Vector2i(915, 412), Vector2i(667, 375), Vector2i(390, 844), Vector2i(1280, 720)]
## iPhone 橫拿的系統安全區（瀏海側 47、手勢條 21），排版單位。
const IPHONE_LANDSCAPE_INSETS := {"left": 47, "right": 47, "top": 0, "bottom": 21}
const PHONE_HINTS := {"ua_mobile": true, "ua_phone": true, "touch_available": true, "mouse_available": false}

var gm: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(180.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _same_texture(a: Texture2D, b: Texture2D) -> bool:
	if a == b:
		return true
	if a is AtlasTexture and b is AtlasTexture:
		return (a as AtlasTexture).atlas == (b as AtlasTexture).atlas and (a as AtlasTexture).region == (b as AtlasTexture).region
	return false


func _run() -> void:
	SHOP = load("res://scripts/ui/summon_shop_screen.gd")
	SKILL = load("res://scripts/services/skill_catalog.gd")
	PREVIEW = load("res://scripts/services/upgrade_preview.gd")
	PET = load("res://scripts/services/pet_catalog.gd")
	gm = root.get_node("GameManager")
	var meta: Node = root.get_node("MetaProgress")
	meta.debug_use_save_path("user://r94a2_summon_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94a2_summon_campaign_%d.cfg" % Time.get_ticks_usec()
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 94205
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(6)
	arena.get_node("EnemySpawner").set_process(false)
	gm.xp_required = 9999999
	var director: Node = arena.get_node("CoinSummonDirector")

	# 最長的實際候選
	var options: Array = []
	var spells: Array = director.call("_summon_candidates")
	if not spells.is_empty():
		options.append((spells[0] as Dictionary).duplicate(true))
	var pool: Array = SKILL.get_live_legal_pool()
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return PREVIEW.describe(a).length() > PREVIEW.describe(b).length())
	for option in pool:
		if options.size() >= 3:
			break
		options.append((option as Dictionary).duplicate(true))
	_check(options.size() == 3, "three real candidates to show (%d)" % options.size())
	print("R94A2_SUMMON_OPTIONS %s" % str(options.map(func(o: Dictionary) -> String: return "%s:%d" % [str(o.get("name", "")), (str(o.get("description", "")) if str(o.get("id", "")) == "summon_skill" else PREVIEW.describe(o)).length()])))

	var cases: Array = []
	for size in SIZES:
		cases.append({"size": size, "insets": {}, "hints": PHONE_HINTS if size.x < 1000 else {}})
	cases.append({"size": Vector2i(844, 390), "insets": IPHONE_LANDSCAPE_INSETS, "hints": PHONE_HINTS})
	for case in cases:
		var size: Vector2i = case.size
		MobileTuning.set_device_hints_override_for_tests(case.hints)
		MobileTuning.set_safe_area_override_for_tests(case.insets)
		var box := SubViewport.new()
		box.size = size
		box.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(box)
		var shop: Node = SHOP.new()
		box.add_child(shop)
		shop.show_shop(director)
		await _frames(4)
		shop.show_result({"ok": true, "kind": "skill", "draw_id": "r94a2_cards", "choice_options": options})
		await _frames(10)
		var name: String = "%dx%d%s" % [size.x, size.y, " (iPhone safe area)" if not (case.insets as Dictionary).is_empty() else ""]
		var scroll_rect: Rect2 = (shop.scroll as Control).get_global_rect()
		var close_rect: Rect2 = (shop.close_button as Control).get_global_rect()
		var bounds := Rect2(Vector2.ZERO, Vector2(size))
		var short: bool = size.y < 450
		_check(bounds.grow(1.0).encloses(close_rect) and close_rect.size.y >= 44.0 and (shop.close_button as Control).is_visible_in_tree(), "%s: 返回戰場 is visible, on screen and at least 44 px (%s)" % [name, close_rect])
		_check(not close_rect.intersects(scroll_rect), "%s: 返回戰場 never sits on the card area (%s vs %s)" % [name, close_rect, scroll_rect])
		if not short:
			_check(close_rect.position.y >= scroll_rect.end.y - 1.0, "%s: 返回戰場 stays below the cards" % name)
		var worst_overflow := 0.0
		for button in shop.choice_buttons:
			var card: Rect2 = (button as Control).get_global_rect()
			var stack: Control = (button.get_child(0) as Control).get_child(0) as Control
			for label in stack.get_children():
				if label is Label:
					_check((label as Control).get_global_rect().end.y <= card.end.y + 1.0, "%s: card text stays inside its card" % name)
			if short:
				worst_overflow = maxf(worst_overflow, card.end.y - scroll_rect.end.y)
		print("R94A2_SUMMON_LAYOUT %s scroll=%s close=%s overflow=%.1f" % [name, scroll_rect, close_rect, worst_overflow])
		if short:
			_check(worst_overflow <= 1.0, "%s: every card is whole on opening, no text cut off at the card area's bottom (over by %.1f px)" % [name, worst_overflow])
		director.cancel_draw("r94a2_cards")
		MobileTuning.set_safe_area_override_for_tests()
		MobileTuning.set_device_hints_override_for_tests()
		box.queue_free()
		await _frames(2)

	# 2. 局內抽寵物的揭曉
	gm.add_gold(1000)
	gm.open_summon_shop()
	await _frames(2)
	var before: Dictionary = (director.get("collection") as Dictionary).duplicate()
	gm.purchase_summon("pet")
	await _frames(3)
	var drawn := ""
	for id in (director.get("collection") as Dictionary).keys():
		if int(director.collection[id]) != int(before.get(id, 0)):
			drawn = str(id)
	_check(drawn != "", "a real coin pet draw added a pet (%s)" % str(director.get("collection")))
	var overlay: Node = root.get_node_or_null("GachaRevealOverlay")
	_check(overlay != null, "drawing a pet in battle opens the reveal")
	if overlay != null:
		var results: Array = overlay.get("_results")
		_check(results.size() == 1 and str((results[0] as Dictionary).get("pet_id", "")) == drawn, "the reveal shows the pet that was drawn (%s vs %s)" % [str(results), drawn])
		var frames: SpriteFrames = PET.get_frames(drawn) if drawn != "" else null
		var seen_own_frame := false
		for frame in range(40):
			await process_frame
			var portrait := overlay.find_child("PetRevealPortrait", true, false) as TextureRect
			if portrait != null and portrait.texture != null and frames != null:
				for i in range(frames.get_frame_count(&"idle")):
					if _same_texture(portrait.texture, frames.get_frame_texture(&"idle", i)):
						seen_own_frame = true
			if seen_own_frame:
				break
		_check(seen_own_frame, "the reveal plays the pet's own idle frames")
		var shop_screen: Node = arena.get_node("SummonShopScreen")
		var again := {"kind": "pet", "draw_id": str(shop_screen.get("revealed_pet_draw")), "pet": PET.get_pet(drawn)}
		shop_screen.call("_present_pet_reveal", again)
		await _frames(1)
		_check(root.get_node_or_null("GachaRevealOverlay") == overlay and not overlay.is_queued_for_deletion(), "the same draw does not restart the reveal")
		overlay.queue_free()
	gm.close_summon_shop()
	await _frames(2)
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("R94A2_SUMMON_CARDS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94A2_SUMMON_CARDS_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
