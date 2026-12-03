extends SceneTree

const VILLAGE_OV := preload("res://scripts/ui/village_sidescroll_overlay.gd")
const STORY_OV := preload("res://scripts/ui/story_dialogue_overlay.gd")
const STORY_CAT := preload("res://scripts/services/story_campaign_catalog.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Verify painted R85 WebP raster art assets exist & load cleanly
	_check(ResourceLoader.exists("res://assets/art/r85/village_panorama.webp"), "R85 painted village_panorama.webp exists")
	_check(ResourceLoader.exists("res://assets/art/r85/banner_talent_tree.webp"), "R85 painted banner_talent_tree.webp exists")

	# 2. VillageSideScrollOverlay loads painted backdrop & real TrueAnimationLibrary sprite frames for Captain + 5 NPCs
	var v_ov := VILLAGE_OV.present(self)
	await process_frame
	_check(v_ov._bg_tex != null, "VillageSideScrollOverlay loads painted village_panorama.webp")
	_check(v_ov._sprite_frames_cache.size() == 6, "VillageSideScrollOverlay preloads 6 real animated character SpriteFrames (Captain + 5 NPCs)")
	v_ov.open_npc_dialogue("npc_oracle")
	await process_frame
	var npc_port := v_ov.find_child("NpcPortraitRect", true, false) as TextureRect
	_check(npc_port != null and npc_port.texture != null, "NPC dialogue renders real painted character portrait")
	v_ov.queue_free()

	# 3. StoryDialogueOverlay renders painted banner + speaker portrait
	var s_ov := STORY_OV.present(self, STORY_CAT.chapter_by_id("ch1_moon_alert"), Callable())
	await process_frame
	var s_ban := s_ov.find_child("StoryBannerArt", true, false) as TextureRect
	var s_port := s_ov.find_child("StorySpeakerPortrait", true, false) as TextureRect
	_check(s_ban != null and s_ban.texture != null, "StoryDialogueOverlay renders painted banner art")
	_check(s_port != null and s_port.texture != null, "StoryDialogueOverlay renders painted speaker portrait")
	s_ov.queue_free()

	# 4. RealmHubBoard renders TalentBannerArt & StoryCampaignBannerArt
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("dungeon")
	await process_frame
	_check(menu.realm_board.find_child("StoryCampaignBannerArt", true, false) != null, "StoryCampaignSection displays painted StoryCampaignBannerArt")
	menu.realm_board.set_tab("village")
	menu.realm_board.village_sub = "totem"
	menu.realm_board.refresh()
	await process_frame
	_check(menu.realm_board.find_child("TalentBannerArt", true, false) != null, "TalentTreeCard displays painted TalentBannerArt")
	menu.queue_free()

	print("R85_PAINTED_ART_UPGRADE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
