extends SceneTree

const NPC_CATALOG := preload("res://scripts/services/village_npc_catalog.gd")
const VILLAGE_OV := preload("res://scripts/ui/village_sidescroll_overlay.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var meta := root.get_node("MetaProgress")
	var save_path := "user://r83_sidescroll_village_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	_check(NPC_CATALOG.all_npcs().size() == 5, "5 interactive Village NPCs configured along side-scrolling street")

	# 1. Present VillageSideScrollOverlay, walk right toward Chief NPC, and interact
	var routed := {"target": ""}
	var ov: CanvasLayer = VILLAGE_OV.present(self, func(tid: String):
		routed.target = tid)
	await process_frame
	_check(is_instance_valid(ov) and ov.find_child("VillageWorldCanvas", true, false) != null, "VillageSideScrollOverlay renders world canvas")
	var start_x: float = float(ov.player_x)
	ov.move_right_held = true
	ov._process(0.35)
	ov.move_right_held = false
	_check(float(ov.player_x) > start_x + 80.0, "Holding right moves Captain horizontally across village")

	# 2. Interact with Chief NPC -> unlocks talk_chief quest -> claim reward -> save/load persists
	ov.open_npc_dialogue("npc_chief")
	await process_frame
	var dlg := ov.find_child("NpcDialoguePanel", true, false) as Control
	var claim_btn := ov.find_child("NpcQuestClaimBtn", true, false) as Button
	_check(dlg != null and dlg.visible, "NPC dialogue panel opens for npc_chief")
	_check(claim_btn != null and not claim_btn.disabled, "Chief patrol quest becomes claimable immediately on talk")
	var shards_before: int = int(meta.shards)
	var tickets_before: int = int(meta.summon_tickets)
	claim_btn.pressed.emit()
	await process_frame
	_check(int(meta.shards) == shards_before + 250 and int(meta.summon_tickets) == tickets_before + 2, "Claiming Chief NPC quest grants 250 shards & 2 summon tickets")
	meta.load_progress()
	_check(meta.village_npc_quests_claimed.has("vq_chief_patrol"), "Claimed NPC quest survives save/load")

	# 3. Clicking NPC feature action closes village and routes to target feature
	var feat_btn := ov.find_child("NpcOpenFeatureBtn", true, false) as Button
	feat_btn.pressed.emit()
	await process_frame
	_check(str(routed.target) == "story", "Chief NPC feature button routes to story campaign")

	# 4. MainMenu exposes unified single RealmHubButton (Decision A2) opening VillageSideScrollOverlay + VillageQuickListBtn
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	if not (menu.get("mobile_home") != null and menu.mobile_home.visible) and bool(menu.get("expanded_modes")) == false:
		var more_btn: Button = menu.get("other_modes") as Button
		if more_btn != null:
			more_btn.pressed.emit()
			await process_frame
	var hub_btn: Button = (menu.mobile_home.buttons.village if (menu.get("mobile_home") != null and menu.mobile_home.visible) else menu.get("realm_button")) as Button
	_check(hub_btn != null and hub_btn.is_visible_in_tree(), "MainMenu displays unified single RealmHubButton")
	_check(menu.find_child("WalkVillageBtn", true, false) == null, "Duplicate WalkVillageBtn removed (Decision A2)")
	hub_btn.pressed.emit()
	await process_frame
	var live_v := root.get_node_or_null("VillageSideScrollOverlay")
	_check(live_v != null and live_v.find_child("VillageQuickListBtn", true, false) != null, "RealmHubButton opens Living Side-Scroll Village with VillageQuickListBtn")
	if live_v != null:
		(live_v.find_child("VillageQuickListBtn", true, false) as Button).pressed.emit()
		await process_frame
	_check(menu.side_panel.visible and menu.realm_board != null and menu.realm_board.find_child("EnterSideScrollVillageBtn", true, false) != null, "VillageQuickListBtn switches 1-tap into RealmHubBoard with EnterSideScrollVillageBtn")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R83_SIDESCROLL_VILLAGE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
