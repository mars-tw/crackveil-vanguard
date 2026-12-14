extends SceneTree

const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const PET_JUNK_AD := preload("res://scripts/services/pet_junk_and_ad_catalog.gd")

var checks := 0
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Verify 120 junk pets (90 N + 30 R) and 12 Ad-Exclusive Limited Top-Tier items (total 332 codex)
	var junk := PET_JUNK_AD.all_junk_pets()
	var ad_ex := PET_JUNK_AD.all_ad_exclusive()
	_check(junk.size() == 120, "120 quirky junk pets configured, got %d" % junk.size())
	_check(PET_JUNK_AD.junk_pets_by_rarity("N").size() == 90, "90 N-tier junk pets")
	_check(PET_JUNK_AD.junk_pets_by_rarity("R").size() == 30, "30 R-tier junk pets")
	_check(ad_ex.size() == 12, "12 Ad-Exclusive Limited Top-Tier items configured")
	_check(GACHA.all_332_codex_items().size() == 332, "Total codex expanded to 332 cards, got %d" % GACHA.all_332_codex_items().size())

	# Verify unique IDs across all 332 items
	var seen := {}
	var dup_ids := 0
	for it in GACHA.all_332_codex_items():
		var iid := str(it.id)
		if seen.has(iid):
			dup_ids += 1
		seen[iid] = true
	_check(dup_ids == 0, "All 332 codex IDs are unique")

	# 2. Verify Gold/Shard pulls are strict (mostly junk pets/N/R) and NEVER drop Ad-Exclusive items
	var meta := root.get_node("MetaProgress")
	var save_path := "user://r73_pet_junk_test_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(save_path, true)
	meta.summon_tickets = 0
	meta.shards = 100000
	var rng := RandomNumberGenerator.new()
	rng.seed = 73001
	var ad_ex_ids := {}
	for it in ad_ex:
		ad_ex_ids[str(it.id)] = true
	var n_or_r_count := 0
	var ssr_count := 0
	var junk_pet_hits := 0
	var ad_ex_leaked := 0
	for _b in range(10):
		var res: Dictionary = meta.pull_gacha(10, rng, "all")
		_check(bool(res.ok), "Shard 10-pull succeeds")
		for item in res.results:
			var r := str(item.rarity)
			if r in ["N", "R"]:
				n_or_r_count += 1
			elif r == "SSR":
				ssr_count += 1
			if str(item.get("sub_category", "")) == "pet_junk":
				junk_pet_hits += 1
			if ad_ex_ids.has(str(item.id)):
				ad_ex_leaked += 1
	_check(ad_ex_leaked == 0, "Gold/Shard pulls NEVER drop Ad-Exclusive items (leaked=%d)" % ad_ex_leaked)
	_check(n_or_r_count >= 75, "Gold/Shard 100 pulls yield mostly N/R filler (>=75, got %d)" % n_or_r_count)
	_check(ssr_count <= 2, "Gold/Shard 100 pulls have no SSR pity & 0.05%% rate (<=2, got %d)" % ssr_count)
	# Verify no SSR pity even at pity_ssr=999 and ~0.05% rate over 10,000 rolls
	var sim_rng := RandomNumberGenerator.new()
	sim_rng.seed = 73005
	var sim_ssr := 0
	for _s in range(10000):
		if GACHA.roll_shard_rarity(0, 999, sim_rng) == "SSR":
			sim_ssr += 1
	_check(sim_ssr <= 15, "10,000 shard rolls with pity_ssr=999 confirm no SSR pity & ~0.05%% rate (got %d/10000)" % sim_ssr)
	_check(junk_pet_hits >= 25, "Gold/Shard pulls drop plenty of quirky junk pets (>=25, got %d)" % junk_pet_hits)
	var sum_after_shards: Dictionary = meta.get_pet_junk_and_ad_summary()
	_check(int(sum_after_shards.grand_owned) < 120, "100 shard pulls cannot clear the 332-card pool (owned=%d)" % int(sum_after_shards.grand_owned))
	_check(int(sum_after_shards.ad_limited_owned) == 0, "Ad-limited owned remains 0 after 100 shard pulls")

	# 3. Verify Gold/Shard pull_gacha blocks ad_limited, abyss, and celestial special pools
	var blocked: Dictionary = meta.pull_gacha(1, rng, "ad_limited")
	_check(not bool(blocked.ok) and str(blocked.get("reason", "")) == "ad_only", "Standard pull_gacha rejects ad_limited pool")
	var blocked_abyss: Dictionary = meta.pull_gacha(1, rng, "abyss")
	_check(not bool(blocked_abyss.ok) and str(blocked_abyss.get("reason", "")) == "tickets_only", "Gold/Shards cannot pull Abyss special pool without tickets")
	var blocked_cel: Dictionary = meta.pull_gacha(1, rng, "celestial")
	_check(not bool(blocked_cel.ok) and str(blocked_cel.get("reason", "")) == "tickets_only", "Gold/Shards cannot pull Celestial special pool without tickets")

	# 4. Verify Ad-Exclusive Limited Banner grants top-tier items via independent 3/day Ad quota or Ad Tokens (5-pull pity)
	var ad_claim: Dictionary = meta.claim_ad_reward("ad_supply_shards")
	_check(bool(ad_claim.ok) and meta.ad_summon_tokens == 1, "Claiming ad supply also grants +1 ad_summon_token")
	var tok_pull: Dictionary = meta.pull_ad_limited_gacha(1, rng, false)
	_check(bool(tok_pull.ok) and meta.ad_summon_tokens == 0, "Ad token pull consumes token and succeeds")
	var got_ad_ex := false
	for _i in range(3):
		var ap: Dictionary = meta.pull_ad_limited_gacha(1, rng, true)
		_check(bool(ap.ok), "Direct ad-watch limited pull succeeds within 3/day independent quota")
		for it in ap.results:
			if bool(it.get("ad_exclusive", false)):
				got_ad_ex = true
	var over_lim: Dictionary = meta.pull_ad_limited_gacha(1, rng, true)
	_check(not bool(over_lim.ok) and str(over_lim.get("reason", "")) == "daily_cap", "4th free ad limited pull blocked by independent 3/day cap")
	# Use 2 more ad tokens (from other supply boxes) to guarantee hitting 5-pull pity
	meta.claim_ad_reward("ad_supply_gold")
	meta.claim_ad_reward("ad_supply_tickets")
	for _j in range(2):
		var tp: Dictionary = meta.pull_ad_limited_gacha(1, rng, false)
		_check(bool(tp.ok), "Token limited pull succeeds")
		for it in tp.results:
			if bool(it.get("ad_exclusive", false)):
				got_ad_ex = true
	_check(got_ad_ex, "5-pull pity on Ad-Exclusive Limited Banner guarantees at least one Ad-Exclusive top-tier item")

	# 5. Persistence round-trip
	var expected_ad_owned := int(meta.get_pet_junk_and_ad_summary().ad_limited_owned)
	meta.load_progress()
	_check(int(meta.get_pet_junk_and_ad_summary().ad_limited_owned) == expected_ad_owned and expected_ad_owned >= 1, "Ad-exclusive top-tier items survive save/load")

	# 6. UI check: AdLimitedBannerCard & Pool_pet_junk render cleanly in RealmHubBoard
	var menu_scene: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_panel("realm")
	await process_frame
	menu.realm_board.set_tab("gacha")
	await process_frame
	_check(menu.realm_board.find_child("AdLimitedBannerCard", true, false) != null, "AdLimitedBannerCard renders in Gacha tab")
	_check(menu.realm_board.find_child("Pool_pet_junk", true, false) != null, "Pool_pet_junk button renders in Gacha tab")
	_check(menu.realm_board.find_child("Pool_ad_limited", true, false) != null, "Pool_ad_limited button renders in Gacha tab")
	menu.queue_free()

	meta.debug_use_save_path("", false)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("R73_PET_JUNK_AD_BANNER_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
