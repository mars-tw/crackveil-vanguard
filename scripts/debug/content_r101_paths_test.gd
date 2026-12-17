extends SceneTree

var checks := 0
var failures: Array[String] = []
var gm: Node
var meta: Node


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func finish() -> void:
	print("R101 paths checks=", checks, " failures=", failures)
	quit(0 if failures.is_empty() else 1)


func _run() -> void:
	if OS.get_environment("CV_QA_PROFILE") != "r100_paths":
		quit(2)
		return
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	meta.debug_use_save_path("user://paths_qa.cfg", true)
	gm.campaign_save_path = "user://paths_campaign.cfg"
	check(meta.captain_path == "captain", "legacy default")
	check(not meta.select_captain_path("bad"), "unknown path")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(390, 844)
	root.add_child(viewport)
	var menu = load("res://scenes/ui/MainMenu.tscn").instantiate()
	viewport.add_child(menu)
	await frames(6)
	menu._show_panel("more")
	await frames(3)
	var open: Button
	for child in menu.side_content.get_children():
		if child is Button and child.text.contains("隊長職業"):
			open = child
	check(is_instance_valid(open), "path entry")
	if open == null:
		finish()
		return
	open.pressed.emit()
	await frames(6)
	check(menu.active_panel_id == "paths", "panel open")
	for id in ["storm", "captain", "necromancer"]:
		var pick = menu.side_content.find_child("Path_" + id, true, false)
		check(pick != null and not pick.disabled and pick.icon != null, id + " icon")
		if pick == null:
			finish()
			return
		pick.pressed.emit()
		await frames(5)
		check(meta.captain_path == id, id + " selected")
		meta.load_progress()
		check(meta.captain_path == id, id + " persisted")
	viewport.queue_free()
	await frames(3)
	var storm := OS.get_environment("CV_TEST_PATH") == "storm"
	if storm:
		check(meta.select_captain_path("storm"), "switch to storm")
	check(gm._start_stage("moon","campaign"), "start campaign")
	for i in 400:
		await process_frame
		if current_scene and current_scene.has_node("CaptainPath"):
			break
	var path = current_scene.get_node_or_null("CaptainPath") if current_scene else null
	check(path != null, "arena binds chosen path")
	if path == null:
		finish()
		return
	var loot = current_scene.get_node("LootDirector")
	var factory = root.get_node("EntityFactory")
	var actor = gm.player
	check(actor.visual.animated_sprite.sprite_frames.get_frame_count("walk") == 8, "walk cycle")
	check(actor.visual.animated_sprite.sprite_frames.get_frame_count("attack") == 6, "windup and recovery")
	var spawner = current_scene.get_node("EnemySpawner")
	spawner.set_process(false)
	spawner.set_physics_process(false)
	paused = false
	var enemies: Array = []
	for i in 5:
		var enemy = factory.spawn_enemy("grunt", {"max_hp":100000.0, "speed":0.0, "damage":0.0, "xp":0, "gold":0, "radius":14.0}, actor.global_position + Vector2(55 + i * 25, 15))
		enemy.set_physics_process(false)
		enemies.append(enemy)
	await frames(4)
	if storm:
		path.next_cast = 0.0
		var initial: int = path.impacts
		path._on_strike()
		check(path.impacts == initial + 4, "arc capped at four distinct targets")
		path._on_strike()
		check(path.impacts == initial + 4, "no double cast")
		check(path.arcs.size() <= 10, "bounded effects")
		finish()
		return
	check(path.shades.size() == 1, "one starting spirit")
	var unit = path.shades[0]
	path._begin_cast(0, enemies[0])
	check(path.impacts == 0 and unit.frame == 0, "no hit on input")
	unit.frame = 1
	check(path.impacts == 0, "windup")
	unit.frame = 2
	check(path.impacts == 1, "contact")
	path._on_frame(0)
	check(path.impacts == 1, "one hit per animation")
	unit.frame = 5
	check(path.impacts == 1, "recovery")
	path._recover(0)
	path._begin_cast(0, enemies[0])
	path.locks[0].token = -999
	unit.frame = 2
	check(path.impacts == 1, "pooled target cannot inherit hit")
	path._recover(0)
	var catalog = load("res://scripts/services/equipment_catalog.gd")
	var variants := {}
	for slot in catalog.SLOTS:
		for rarity in 4:
			for mark in 4:
				var sample: Dictionary = catalog.make_item(slot, rarity, 1, 1)
				catalog.inscribe(sample, mark)
				variants[sample.name] = true
	check(variants.size() == 48, "48 unique named variants")
	loot.reset_run(1001)
	var epic: Dictionary = loot.roll_drop(true, false, 1)
	while epic.rarity != 2:
		epic = loot.roll_drop(true, false, 1)
	loot.collect_item(epic)
	check(path.shades.size() == 2, "epic summons second")
	var item: Dictionary = loot.roll_drop(false, true, 1)
	check(item.rarity == 3 and item.has("mark"), "boss legendary")
	loot.collect_item(item)
	check(path.shades.size() == 3, "legendary summons third")
	var before: Dictionary = loot.marks.duplicate()
	loot.collect_item(item)
	check(loot.marks == before, "one mark per uid")
	for i in 50:
		loot.collect_item(loot.roll_drop(false, true, 1))
	check(path.shades.size() == 3, "follower cap")
	check(loot.salvaged_count > 30, "weaker duplicates salvage")
	check(loot.marks.size() == 4, "four marks")
	for mark in 4:
		check(loot.marks.get(mark) == 3, "three stack cap")
	check(is_equal_approx(loot.bonuses.damage, 0.24 + 0.075), "capped damage")
	check(is_equal_approx(loot.bonuses.fire_rate, 0.08 + 0.06), "capped speed")
	check(loot.bonuses.max_hp == 66 and loot.bonuses.move_speed == 52, "life and movement")
	gm.save_active_run_snapshot()
	var saved_hp: float = actor.max_hp
	var saved_gold: int = gm.wallet_gold
	var saved: Dictionary = loot.snapshot()
	meta.load_progress()
	check(meta.has_saved_run() and not meta.select_captain_path("storm"), "don't replace a saved role")
	check(meta.saved_run_snapshot.get("run_loot") == saved, "persisted equipment data")
	var old_item: Dictionary = loot.roll_drop(true, true, 1)
	loot.reset_run(1001)
	check(loot.marks.is_empty() and not loot.collect_item(old_item), "old generation rejected")
	check(loot.get_outgoing_damage_multiplier() == 1.0, "no carryover")
	var start_hits: int = path.impacts
	await frames(125)
	check(path.impacts > start_hits, "autonomous attacks")
	check(gm.resume_saved_run(), "resume")
	for i in 400:
		await process_frame
		if current_scene and current_scene.has_node("CaptainPath") and gm.player != actor:
			break
	var restored = current_scene.get_node("LootDirector")
	check(restored.snapshot() == saved, "gear and random sequence restored")
	check(current_scene.get_node("CaptainPath").shades.size() == 3, "three spirits restored")
	check(absf(float(gm.player.max_hp) - saved_hp) < 0.1, "max life applied once")
	check(gm.wallet_gold == saved_gold, "resume cannot salvage twice")
	finish()
