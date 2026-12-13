extends SceneTree

## R94.3 第 2 項：局內商亭價格太低（第三次體驗試玩手 031、P2-7：身上 4002 到兩萬多金幣，商亭只賣 8～28 金幣）。
## 使用者選了「金幣照舊跨局累積，加金幣用途」：商亭多一層「高階商品」。
## 1. 不同金幣量時商亭的內容與價格：不到 500 只有原本三張便宜商品（新玩家照舊）；500～2999 多一張「高階」
##    （300～500 金幣）；3000 以上多一張「頂級」（1500～2500 金幣）。原本三張仍是 8～45 金幣。
## 2. 買了有效果、會扣錢：急救包回血加護盾、強攻令全隊傷害變高（不疊加）、改裝取得 2～3 張武器新效果；
##    錢不夠買不了、不扣錢。
## 3. 商亭畫面：四張卡在手機直拿、橫拿、iPad 都整張看得到（不用捲動）、字不小於 12px、高階卡有金色外框。
## 舊寫法（66eea90）：不管身上多少金幣，商亭都只有三張 8～28 金幣的商品。

const TUNING := preload("res://scripts/services/mobile_tuning.gd")
const FLAGS := preload("res://scripts/services/first_run_flags.gd")
const PHONE := {"ua_phone": true, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone"}
const TABLET := {"ua_phone": false, "ua_mobile": true, "touch_available": true, "primary_coarse": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "tablet"}
const GOLD_ROWS: Array[int] = [0, 120, 499, 500, 1800, 2999, 3000, 8000, 25000]

var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var evidence := {}


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(600.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	meta.debug_use_save_path("user://r94_3_shop_meta_%d.cfg" % Time.get_ticks_usec(), true)
	gm.campaign_save_path = "user://r94_3_shop_campaign_%d.cfg" % Time.get_ticks_usec()
	FLAGS.reset()
	FLAGS.mark_all_done()
	meta.seal_lesson_seen = true
	var ctx := await _open(Vector2i(1280, 720), {})
	_recruit(4)
	await _frames(2)
	_contents_by_gold()
	await _purchases()
	await _close(ctx)
	await _screens()
	TUNING.set_device_hints_override_for_tests({})
	meta.debug_use_save_path("", false)
	print("R94_3_PREMIUM_SHOP_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


func _open(size: Vector2i, hints: Dictionary) -> Dictionary:
	var device := hints.duplicate()
	if not device.is_empty():
		device["native_ui_size"] = Vector2(size)
	TUNING.set_device_hints_override_for_tests(device)
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.special_mode = ""
	gm.pending_starting_formal = false
	gm.tactical_launch = false
	gm.forced_run_seed = 94321
	gm.system_pause_owners.clear()
	paused = false
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(3)
	arena.get_node("EnemySpawner").set_process(false)
	gm.auto_upgrade_enabled = true
	gm.next_shop_time = 1.0e9
	return {"view": view, "arena": arena}


func _close(ctx: Dictionary) -> void:
	gm.game_running = false
	gm.waiting_for_shop = false
	gm.system_pause_owners.clear()
	paused = false
	(ctx.view as Node).queue_free()
	await _frames(2)


func _recruit(count: int) -> void:
	var squad: Node = gm.squad_manager
	var data: Resource = squad.get("squad_data")
	var added := 0
	for hero_data in data.get("available_heroes"):
		if added >= count:
			break
		if hero_data != null and squad.recruit_hero(str(hero_data.get("id"))):
			added += 1


func _premium_of(options: Array) -> Dictionary:
	for option in options:
		if int(option.get("premium_tier", 0)) > 0:
			return option
	return {}


# 1. 不同金幣量時的內容與價格
func _contents_by_gold() -> void:
	var rows := {}
	for amount in GOLD_ROWS:
		var tiers := {}
		var costs: Array[int] = []
		var counts: Array[int] = []
		var cheap_max := 0
		for trial in range(24):
			gm.gold = amount
			gm.elapsed_time = 60.0 + float(trial) * 20.0
			var options: Array = gm._build_shop_options()
			counts.append(options.size())
			for option in options:
				if int(option.get("premium_tier", 0)) <= 0:
					cheap_max = maxi(cheap_max, int(option.get("cost", 0)))
			var premium := _premium_of(options)
			if not premium.is_empty():
				tiers[int(premium.premium_tier)] = true
				costs.append(int(premium.cost))
		rows[str(amount)] = {"counts": counts.duplicate(), "tiers": tiers.keys(), "premium_costs": costs.duplicate(), "cheap_max": cheap_max}
		var want_tier := 0 if amount < 500 else (1 if amount < 3000 else 2)
		if want_tier == 0:
			check(counts.max() == 3 and costs.is_empty(), "%d gold: only the three cheap items (%s)" % [amount, str(counts)])
		else:
			check(counts.min() == 4 and counts.max() == 4, "%d gold: a fourth, premium card is in every shop (%s)" % [amount, str(counts)])
			check(tiers.keys() == [want_tier], "%d gold: the premium card is tier %d (%s)" % [amount, want_tier, str(tiers.keys())])
			var low := 300 if want_tier == 1 else 1500
			var high := 500 if want_tier == 1 else 2500
			check(not costs.is_empty() and costs.min() >= low and costs.max() <= high, "%d gold: premium prices %d-%d (%s)" % [amount, low, high, str(costs)])
			check(costs.max() <= amount, "%d gold: a premium card shown is always affordable (%d)" % [amount, costs.max()])
		check(cheap_max <= 45, "%d gold: the three cheap items stay cheap for new players (max %d)" % [amount, cheap_max])
	evidence["by_gold"] = rows


func _member_count_hp() -> Array:
	var out := []
	for member in gm.squad_manager.get_members():
		if is_instance_valid(member):
			out.append([float(member.current_hp), float(member.max_hp)])
	return out


func _qualitative_levels() -> int:
	var total := 0
	for member in gm.squad_manager.get_members():
		if not is_instance_valid(member):
			continue
		var weapons: Dictionary = member.get("weapons")
		for weapon in weapons.values():
			var data: Resource = weapon.get("data") if is_instance_valid(weapon) else null
			if data == null or not data.has_method("get_modifier_level"):
				continue
			for definition in gm.squad_manager.QUALITATIVE_UPGRADES.get(str(data.get("behavior_id")), []) if not data.has_method("get_qualitative_upgrade_definitions") else data.call("get_qualitative_upgrade_definitions"):
				total += int(data.get_modifier_level(str(definition.get("upgrade_kind", ""))))
	return total


func _buy(option: Dictionary) -> Dictionary:
	gm.waiting_for_shop = true
	var before := int(gm.gold)
	gm.apply_shop_purchase(option)
	var spent := before - int(gm.gold)
	gm.waiting_for_shop = false
	gm.system_pause_owners.clear()
	paused = false
	return {"spent": spent}


# 2. 買了有效果、會扣錢
func _purchases() -> void:
	gm.elapsed_time = 200.0
	var rows := {}
	# 強攻令：頂級 +50% 60 秒
	gm.gold = 6000
	var damage: Dictionary = gm.premium_shop_option(6000, "premium_damage")
	check(not damage.is_empty() and int(damage.premium_tier) == 2, "6000 gold offers the top-tier damage order")
	var before_mult := float(gm.get_outgoing_damage_multiplier(null))
	var bought := _buy(damage)
	var after_mult := float(gm.get_outgoing_damage_multiplier(null))
	rows["damage"] = {"cost": damage.get("cost"), "spent": bought.spent, "mult_before": snappedf(before_mult, 0.001), "mult_after": snappedf(after_mult, 0.001), "timer": gm.premium_damage_timer}
	check(int(bought.spent) == int(damage.cost), "buying the damage order spends %d gold (spent %d)" % [int(damage.cost), int(bought.spent)])
	check(is_equal_approx(after_mult, before_mult * 1.5), "the squad deals +50%% damage (%.3f → %.3f)" % [before_mult, after_mult])
	check(is_equal_approx(float(gm.premium_damage_timer), 60.0), "for 60 seconds (%.1f)" % float(gm.premium_damage_timer))
	# 再買一次低階的：不疊加，取較高的
	gm.gold = 1000
	var small: Dictionary = gm.premium_shop_option(1000, "premium_damage")
	_buy(small)
	check(is_equal_approx(float(gm.get_outgoing_damage_multiplier(null)), after_mult) and is_equal_approx(float(gm.premium_damage_timer), 60.0), "a second, smaller order does not stack (%.3f)" % float(gm.get_outgoing_damage_multiplier(null)))
	# 時間到就沒了
	gm.premium_damage_timer = 0.01
	await _frames(3)
	check(is_equal_approx(float(gm.get_outgoing_damage_multiplier(null)), before_mult), "the bonus ends when its time is up")
	# 急救包：頂級回滿血＋護盾
	for member in gm.squad_manager.get_members():
		if is_instance_valid(member):
			member.current_hp = maxf(1.0, float(member.max_hp) * 0.3)
	gm.gold = 5000
	var heal: Dictionary = gm.premium_shop_option(5000, "premium_heal")
	bought = _buy(heal)
	var full := true
	var shielded := true
	for member in gm.squad_manager.get_members():
		if is_instance_valid(member):
			full = full and float(member.current_hp) >= float(member.max_hp) - 0.01
			shielded = shielded and float(member.get("temporary_shield")) > 0.0 if member.get("temporary_shield") != null else shielded
	rows["heal"] = {"cost": heal.get("cost"), "spent": bought.spent, "hp": _member_count_hp()}
	check(int(bought.spent) == 1500, "the top first-aid kit spends 1500 gold (%d)" % int(bought.spent))
	check(full, "every squad member is back to full HP")
	check(shielded, "and gets a shield")
	# 改裝：高階取得兩張武器新效果
	var levels_before := _qualitative_levels()
	gm.gold = 800
	var upgrade: Dictionary = gm.premium_shop_option(800, "premium_upgrade")
	check(not upgrade.is_empty() and int(upgrade.premium_tier) == 1, "800 gold offers the tier-1 refit")
	if not upgrade.is_empty():
		bought = _buy(upgrade)
		var gained := _qualitative_levels() - levels_before
		rows["upgrade"] = {"cost": upgrade.get("cost"), "spent": bought.spent, "gained": gained}
		check(int(bought.spent) == 500 and gained == 2, "the refit spends 500 gold and adds 2 weapon effects (spent %d, +%d)" % [int(bought.spent), gained])
	# 錢不夠
	var dear := PREMIUM_TOP_DAMAGE()
	gm.gold = 1200
	bought = _buy(dear)
	check(int(bought.spent) == 0 and int(gm.gold) == 1200, "without enough gold (1200 for %d) nothing is bought (%d left)" % [int(dear.get("cost", 0)), int(gm.gold)])
	evidence["purchases"] = rows


func PREMIUM_TOP_DAMAGE() -> Dictionary:
	var option: Dictionary = gm.premium_shop_option(9999, "premium_damage")
	return option


# 3. 商亭畫面
func _screens() -> void:
	var rows := {}
	for row in [[Vector2i(390, 844), PHONE], [Vector2i(844, 390), PHONE], [Vector2i(1024, 1366), TABLET], [Vector2i(1366, 1024), TABLET], [Vector2i(320, 568), PHONE]]:
		var size: Vector2i = row[0]
		var label := "%dx%d" % [size.x, size.y]
		var ctx := await _open(size, row[1])
		_recruit(3)
		gm.gold = 4000
		var options: Array = gm._build_shop_options()
		var screen: Node = ctx.arena.get_node_or_null("RiftShopScreen")
		if screen == null:
			for child in ctx.arena.get_children():
				if child.has_method("show_options") and child.get("card_grid") != null:
					screen = child
		check(screen != null, "%s: the shop screen exists" % label)
		if screen == null:
			await _close(ctx)
			continue
		gm.waiting_for_shop = true
		screen.show_options(options)
		await _frames(4)
		var scroll: Control = screen.card_scroll
		var view_rect := scroll.get_global_rect()
		var all_in := true
		var min_font := 99
		var premium_styled := false
		var rects := []
		for button in screen.option_buttons:
			var rect: Rect2 = (button as Control).get_global_rect()
			rects.append([roundi(rect.position.x), roundi(rect.position.y), roundi(rect.size.x), roundi(rect.size.y)])
			if not view_rect.grow(1.0).encloses(rect):
				all_in = false
			min_font = mini(min_font, int((button as Button).get_theme_font_size("font_size")))
			if (button as Button).has_meta("premium_tier") and str((button as Button).text).contains("金幣"):
				premium_styled = true
			check(rect.size.y >= 44.0, "%s: every card is at least 44 px tall" % label)
		rows[label] = {"cards": rects, "scroll": [roundi(view_rect.position.x), roundi(view_rect.position.y), roundi(view_rect.size.x), roundi(view_rect.size.y)], "min_font": min_font}
		check(screen.option_buttons.size() == 4, "%s: four cards with 4000 gold (%d)" % [label, screen.option_buttons.size()])
		check(all_in, "%s: all four cards show whole without scrolling (%s in %s)" % [label, str(rects), str(view_rect)])
		check(min_font >= 12, "%s: card text stays at 12 px or more (%d)" % [label, min_font])
		check(premium_styled, "%s: the premium card has its own gold style and shows its price" % label)
		gm.waiting_for_shop = false
		await _close(ctx)
	evidence["screens"] = rows


func _finish() -> void:
	if failures.is_empty():
		print("R94_3_PREMIUM_SHOP_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3_PREMIUM_SHOP_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
