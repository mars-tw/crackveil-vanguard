extends SceneTree

const VILLAGE_STORY := preload("res://scripts/services/village_story_link_catalog.gd")
const DUNGEON := preload("res://scripts/services/dungeon_catalog.gd")
const BONUS := preload("res://scripts/services/bonus_stage_catalog.gd")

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
	var gm := root.get_node("GameManager")
	var save_path := "user://r95_anti_orphan_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)

	# 1. Campaign first clear also grants linked story reward (no reward eating).
	var shards0: int = int(meta.shards)
	var r1: Dictionary = meta.grant_stage_first_clear_reward("moon")
	_check(bool(r1.get("ok", false)), "stage first clear ok")
	_check(int(r1.get("story_shards", 0)) == 300, "campaign clear grants story ch1 shards")
	_check(int(meta.shards) == shards0 + 150 + 300, "wallet gets stage+story shards once")
	_check(meta.story_chapter_rewards_claimed.has("ch1_moon_alert"), "story reward marked claimed")
	var r1b: Dictionary = meta.grant_stage_first_clear_reward("moon")
	_check(not bool(r1b.get("ok", false)), "stage first clear not double granted")

	# 2. Story clear also grants linked stage first-clear reward.
	var shards1: int = int(meta.shards)
	var r2: Dictionary = meta.record_story_chapter_clear("ch2_bloom_mist", 40)
	_check(bool(r2.get("first_clear", false)), "story ch2 first clear")
	var stage_reward: Dictionary = r2.get("stage_reward", {})
	_check(bool(stage_reward.get("ok", false)), "story clear grants linked stage reward")
	_check(int(meta.shards) == shards1 + 400 + 220, "wallet gets story+stage shards once")

	# 3. Unknown stage never silently fails: toast is queued.
	var ok_void: bool = gm._start_stage("void", "campaign")
	_check(not ok_void, "unknown stage rejected")
	var toasts: Array = gm.consume_pending_toasts()
	_check(toasts.size() > 0, "unknown stage queues player feedback")

	# 4. Dungeon blessing_stride feeds seal speed; dungeon tiers use crit key.
	gm.special_mode = "dungeon"
	gm.dungeon_blessings.assign(["blessing_stride"])
	_check(absf(float(gm.get_dungeon_seal_speed_multiplier()) - 1.25) < 0.001, "stride blessing seal +25%")
	gm.special_mode = ""
	var tier4 := VILLAGE_STORY.current_reconstruction_tier(["ch1_moon_alert", "ch2_bloom_mist", "ch3_forge_oath", "ch4_storm_tower", "ch5_frost_light"])
	_check(tier4.has("crit") and not tier4.has("crit_chance"), "village tier uses crit key")
	meta.story_chapters_cleared.assign(["ch1_moon_alert", "ch2_bloom_mist", "ch3_forge_oath", "ch4_storm_tower", "ch5_frost_light"])
	_check(float(meta.get_relic_bonuses().get("crit", 0.0)) >= 0.049, "village Lv4 crit reaches relic bonuses")

	# 5. Bonus stage speed bonus is +20% and magnet window works.
	_check(absf(BONUS.MOVE_SPEED_BONUS - 0.20) < 0.001, "bonus move speed +20%")
	gm.special_mode = "bonus"
	gm.elapsed_time = 10.0
	gm.trigger_bonus_gold_magnet(5.0)
	_check(gm.has_bonus_gold_magnet(), "bonus gold magnet active after treasure trigger")
	gm.elapsed_time = 16.0
	_check(not gm.has_bonus_gold_magnet(), "bonus gold magnet expires after 5s")
	gm.special_mode = ""

	# 6. Contract reward multiplier reaches trial settlement.
	gm.active_contract_id = "contract_elite_beacon"
	_check(absf(float(gm.get_active_contract_reward_multiplier()) - 1.25) < 0.001, "elite contract pays 1.25x")
	var plain: Dictionary = meta.record_special_trial_clear("trial_dunes", 0, 1.0)
	var boosted: Dictionary = meta.record_special_trial_clear("trial_dunes", 0, 1.25)
	var plain_repeat: Dictionary = meta.record_special_trial_clear("trial_dunes", 0, 1.0)
	_check(absf(float(boosted.get("contract_mult", 0.0)) - 1.25) < 0.001, "settlement records contract multiplier")
	_check(int(boosted.get("shards", 0)) > int(plain_repeat.get("shards", 0)), "contract multiplier raises repeat-clear shards")
	_check(int(plain.get("shards", 0)) > 0, "trial shards credited")

	# 7. Claim-all includes village story side quests.
	_check(meta.is_story_side_quest_ready("sq_ch1_report"), "ch1 story side quest ready")
	var claimed_all: Dictionary = meta.claim_all_ready_rewards()
	var kinds: Array = []
	for s in claimed_all.get("sources", []):
		kinds.append(str(s.get("kind", "")))
	_check(kinds.has("story_side"), "claim-all includes story side quests")
	_check(meta.story_side_quests_claimed.has("sq_ch1_report"), "story side quest claimed by claim-all")
	_check(int(meta.get_village_badges().get("total_claimable", 0)) >= 0, "village badges compute")

	# 8. Dungeon floor defs keep per-floor time limits for the tick gate.
	_check(float(DUNGEON.floor_def(1).time_limit) == 45.0 and float(DUNGEON.floor_def(3).time_limit) == 65.0, "dungeon floor time limits present")

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R95_ANTI_ORPHAN_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
