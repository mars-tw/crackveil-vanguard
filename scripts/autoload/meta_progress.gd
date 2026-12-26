extends Node

func starting_choice_progress_text() -> String:
	# R52: plain words (was 第二次免費選擇 1/4 次結算): how many more runs.
	if starting_second_granted:
		return "已打完 4 局・免費解鎖 %d 次可用" % starting_vouchers if starting_vouchers>0 else "免費解鎖已用完"
	return "再打完 %d 局送 1 次免費解鎖" % maxi(0,4-starting_settlements.size())

signal progress_changed

const SAVE_PATH := "user://veil_echo.cfg"
const TACTICAL := preload("res://scripts/services/tactical_catalog.gd")
const STARTING := preload("res://scripts/services/starting_build_catalog.gd")
const ECHO_SHARDS := preload("res://scripts/services/echo_shard_breakdown.gd")
const EXPEDITIONS := preload("res://scripts/services/expedition_catalog.gd")
const GACHA := preload("res://scripts/services/gacha_catalog.gd")
const DUNGEON := preload("res://scripts/services/dungeon_catalog.gd")
const BOUNTY := preload("res://scripts/services/bounty_catalog.gd")
const BONUS_STAGE := preload("res://scripts/services/bonus_stage_catalog.gd")
const DAILY_CHECKIN := preload("res://scripts/services/daily_checkin_catalog.gd")
const WORLD_BOSS := preload("res://scripts/services/world_boss_catalog.gd")
const RELIC_REFORGE := preload("res://scripts/services/relic_reforge_catalog.gd")
const BREAKTHROUGH := preload("res://scripts/services/hero_breakthrough_catalog.gd")
const SPIRE_TOWER := preload("res://scripts/services/spire_tower_catalog.gd")
const RELIC_SETS := preload("res://scripts/services/relic_set_catalog.gd")
const SKINS := preload("res://scripts/services/skin_catalog.gd")
const SEASON_TRIAL := preload("res://scripts/services/season_trial_catalog.gd")
const AD_REWARDS := preload("res://scripts/services/ad_reward_catalog.gd")
const QUEST_CAMPAIGN := preload("res://scripts/services/quest_campaign_catalog.gd")
const LEADERBOARD := preload("res://scripts/services/leaderboard_catalog.gd")
const PVP_ARENA := preload("res://scripts/services/pvp_arena_catalog.gd")
const ABYSS_GACHA := preload("res://scripts/services/abyss_gacha_catalog.gd")
const ABYSS_EXPEDITION := preload("res://scripts/services/abyss_expedition_catalog.gd")
const DAILY_RIFT := preload("res://scripts/services/daily_rift_catalog.gd")
const VILLAGE := preload("res://scripts/services/village_progression_catalog.gd")
const ASCENSION := preload("res://scripts/services/ascension_catalog.gd")
const CELESTIAL_GACHA := preload("res://scripts/services/celestial_gacha_catalog.gd")
const GUILD_RAID := preload("res://scripts/services/guild_raid_catalog.gd")
const SPECIAL_DROP := preload("res://scripts/services/special_drop_catalog.gd")
const SPECIAL_TRIAL := preload("res://scripts/services/special_trial_catalog.gd")
const PET_JUNK_AD := preload("res://scripts/services/pet_junk_and_ad_catalog.gd")
const ELEMENTAL_STAGE := preload("res://scripts/services/elemental_stage_catalog.gd")
const ELEMENTAL_SSS := preload("res://scripts/services/elemental_sss_catalog.gd")
const BOSS_RUSH := preload("res://scripts/services/boss_rush_catalog.gd")
const ELEMENTAL_TOTEM := preload("res://scripts/services/elemental_totem_catalog.gd")
const TITLE_CATALOG := preload("res://scripts/services/title_catalog.gd")
const PET_FUSION_AFK := preload("res://scripts/services/pet_fusion_afk_catalog.gd")
const LUCKY_WHEEL_EVO := preload("res://scripts/services/lucky_wheel_evo_catalog.gd")
const GOD_BLESSING := preload("res://scripts/services/god_blessing_catalog.gd")
const WAVE_SHOP := preload("res://scripts/services/wave_shop_catalog.gd")
const SPIRE_BOARD := preload("res://scripts/services/spire_board_catalog.gd")
const STORY_CAMPAIGN := preload("res://scripts/services/story_campaign_catalog.gd")
const TALENT_TREE := preload("res://scripts/services/talent_tree_catalog.gd")
const VILLAGE_NPC := preload("res://scripts/services/village_npc_catalog.gd")
const VILLAGE_STORY := preload("res://scripts/services/village_story_link_catalog.gd")
const ELITE_BOUNTY := preload("res://scripts/services/elite_bounty_catalog.gd")
const GOLD_UPGRADES := preload("res://scripts/services/gold_upgrade_catalog.gd")
const LOGIN_GIFT := preload("res://scripts/services/login_gift_catalog.gd")
const STAGES := preload("res://scripts/services/stage_catalog.gd")

const TRACKS: Array[Dictionary] = [
	{
		"id": "echo_vitality",
		"name": "裂隙韌性",
		"description": "每階 +2% 最大 HP。",
		"max_level": 5,
		"base_cost": 18,
		"cost_step": 10
	},
	{
		"id": "echo_magnetism",
		"name": "回收餘波",
		"description": "每階 +6 拾取範圍。",
		"max_level": 5,
		"base_cost": 16,
		"cost_step": 9
	},
	{
		"id": "echo_focus",
		"name": "共鳴火花",
		"description": "每階 +1.5% 全隊傷害。",
		"max_level": 5,
		"base_cost": 22,
		"cost_step": 12
	}
]

const UNLOCKS: Array[Dictionary] = [
	{
		"id": "contract_slot",
		"name": "第 4 張契約",
		"description": "開局契約候選從 3 張提升到 4 張。",
		"required_lifetime_shards": 60
	},
	{
		"id": "opening_choice",
		"name": "起始選擇 +1",
		"description": "第一次升級多 1 張候選。",
		"required_lifetime_shards": 120
	}
]

var shards: int = 0
var lifetime_shards: int = 0
var beacon_routes: int = 0
var relay_trials: Array[String] = []
var upgrades: Dictionary = {}
var tactical_medals: Dictionary = {}
var formation_seals: Dictionary = {}
var seal_lesson_seen := false
var captain_path := "captain"
const MASTERY := preload("res://scripts/services/path_mastery.gd")
var mastery := MASTERY.clean({})
const OATH := preload("res://scripts/services/oath_book.gd")
var wardrobe := OATH.clean({})
const PET_PARTY:=preload("res://scripts/services/pet_party.gd")
var pet_teams:Dictionary={}
var pet_party_note:=""
var armory := preload("res://scripts/services/gear_inventory.gd").new(self)


func current_suit() -> Dictionary:
	return wardrobe.styles[captain_path].duplicate()


func pet_capacity() -> int:
	return PET_PARTY.unlocked(self,GameManager)


func pet_lineup(role:="") -> Array:
	return pet_teams.get(captain_path if role=="" else role,[]).duplicate()


func owned_coin_pets() -> Dictionary:
	return PET_PARTY.coin_collection(GameManager.campaign_save_path.replace(".cfg","_pets.cfg"))


func _save_pet_team(team:Array) -> bool:
	var previous:=pet_teams.duplicate(true)
	var old_oath:int=wardrobe.styles[captain_path].pet
	pet_teams[captain_path]=team.duplicate()
	wardrobe.styles[captain_path].pet=PET_PARTY.oath_number(team)
	if not save_progress():
		pet_teams=previous
		wardrobe.styles[captain_path].pet=old_oath
		pet_party_note="未能存檔，保留原編隊。"
		return false
	progress_changed.emit()
	return true


func deploy_pet(id:String,replace_id:="") -> bool:
	if gear_loadout_locked():
		pet_party_note="請先完成這場冒險。"
		return false
	var team:=pet_lineup()
	var pos:=team.size()
	if replace_id!="":
		pos=team.find(replace_id)
		if pos<0:
			pet_party_note="原本的編隊已變更。"
			return false
		team.remove_at(pos)
	if id!="":
		if PET_PARTY.owned(self,id,owned_coin_pets())<=0:
			pet_party_note="尚未取得這隻戰寵。"
			return false
		var reason:=PET_PARTY.conflict(team,id,pet_capacity())
		if reason!="":
			pet_party_note=reason
			return false
		team.insert(pos,id)
	elif replace_id=="":
		pet_party_note="請先選擇出戰夥伴。"
		return false
	pet_party_note="已換下 "+str(PET_PARTY.pet(replace_id).name) if id=="" else "已出戰 "+str(PET_PARTY.pet(id).name)
	return _save_pet_team(team)


func try_field_coin_pet(id:String) -> bool:
	# The coin purchase was already saved. Failure to save this optional
	# assignment leaves the pet in the collection and never charges twice.
	if not PET_PARTY.COIN.IDS.has(id) or int(owned_coin_pets().get(id,0))<=0:return false
	var team:=pet_lineup()
	if team.has(id):return true
	if PET_PARTY.conflict(team,id,pet_capacity())!="":return false
	team.append(id)
	return _save_pet_team(team)


func _pet_reserved(id:String) -> bool:
	for team in pet_teams.values():
		if id in team:return true
	return false


func draw_oath(pet: bool) -> int:
	if OATH.credits(wardrobe, pet, gacha_total_pulls) <= 0:
		return -1
	var ids := OATH.available(wardrobe, pet)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var key := int(ids[rng.randi_range(0,ids.size()-1)])
	var next := wardrobe.duplicate(true)
	next.owned.append(key)
	if not _store_wardrobe(next):
		return -1
	return key


func wear_piece(slot: String, number: int) -> bool:
	if slot=="pet":
		if number< -1 or number>5 or number in [0,1,2]:return false
		var current:int=wardrobe.styles[captain_path].pet
		if current==number:return not gear_loadout_locked()
		return deploy_pet("oath_"+str(number) if number>=3 else "","oath_"+str(current) if current>=3 else "")
	if has_saved_run() and slot in ["hero","pet"]:
		return false
	var next := wardrobe.duplicate(true)
	if not next.styles[captain_path].has(slot):
		return false
	next.styles[captain_path][slot]=number
	next=OATH.clean(next)
	if next.styles[captain_path][slot] != number:
		return false
	return _store_wardrobe(next)


func _store_wardrobe(next: Dictionary) -> bool:
	var previous := wardrobe
	wardrobe = next
	if not save_progress():
		wardrobe = previous
		return false
	progress_changed.emit()
	return true


func _save_mastery(next: Dictionary) -> bool:
	var previous := mastery
	mastery = MASTERY.clean(next)
	if not save_progress():
		mastery = previous
		return false
	progress_changed.emit()
	return true


func change_mastery(branch: int, step: int, reset := false) -> bool:
	if has_saved_run() or branch not in [0, 1] or not MASTERY.ROLES.has(captain_path):
		return false
	var next := mastery.duplicate(true)
	var levels: Array = next.ranks.get(captain_path, [0, 0])
	if reset:
		levels = [0, 0]
	else:
		if step != levels[branch] + 1 or step > 3 or levels[0] + levels[1] >= MASTERY.budget(next):
			return false
		levels[branch] = step
	next.ranks[captain_path] = levels
	return _save_mastery(next)


func equip_legend(group: int) -> bool:
	if has_saved_run() or group < 0 or group > 2 or MASTERY.count_set(mastery.pieces, group) == 0:
		return false
	var next := mastery.duplicate(true)
	next.set_id = group
	return _save_mastery(next)


func award_legend(stage: String) -> String:
	if not MASTERY.DROPS.has(stage):
		return ""
	var next := mastery.duplicate(true)
	var previous := int(next.pieces.get(stage, 0))
	var item := str(MASTERY.DROPS[stage][1])
	if previous >= 3:
		return item + " 已滿階"
	var old_points := MASTERY.budget(next)
	next.pieces[stage] = previous + 1
	if MASTERY.count_set(next.pieces, next.set_id) == 0 and stage != "forge":
		next.set_id = MASTERY.DROPS[stage][0]
	if not _save_mastery(next):
		return "收藏未能儲存"
	return "%s %d 階%s" % [item, previous + 1, "　技能點 +1" if MASTERY.budget(next) > old_points else ""]


func select_captain_path(choice: String) -> bool:
	if choice not in ["captain", "necromancer", "storm"] or gear_loadout_locked():
		return false
	var previous := captain_path
	var original_gear := gacha_gear_equipped.duplicate()
	captain_path = choice
	armory.exclude_conflicts()
	if not save_progress():
		captain_path = previous
		gacha_gear_equipped.assign(original_gear)
		return false
	progress_changed.emit()
	return true
var expedition_progress: Dictionary = {}
var expedition_claimed: Dictionary = {}
var save_path: String = SAVE_PATH
var starting_owned: Array[String] = []
var starting_equipped := ""
var starting_team := "legacy"
var starting_vouchers := 1
var starting_settlements: Array[String] = []
var starting_second_granted := false
var starting_ready := true
var summon_tickets: int = 3
var gacha_pity_sr: int = 0
var shard_pity_sr: int = 0
var gacha_pity_ssr: int = 0
var gacha_total_pulls: int = 0
var relic_levels: Dictionary = {}
var relic_equipped: Array[String] = []
var dungeon_best_floor: int = 0
var dungeon_clears: int = 0
var bonus_clears: int = 0
var bounty_progress: Dictionary = {}
var bounty_claimed: Dictionary = {}
var bounty_cycle: int = 1
var forge_cores: int = 2
var daily_streak: int = 0
var last_checkin_date: String = ""
var total_checkins: int = 0
var world_boss_clears: int = 0
var world_boss_best_score: Dictionary = {}
var world_boss_best_rank: Dictionary = {}
var relic_affixes: Dictionary = {}
var breakthrough_rank: int = 0
var spire_best_floor: int = 0
var spire_clears: int = 0
var skins_owned: Array[String] = ["skin_default"]
var skin_equipped: String = "skin_default"
var season_xp: int = 0
var season_claimed_tiers: Array[int] = []
var ad_rewards_claimed: int = 0
var ad_rewards_by_id: Dictionary = {}
var ad_rewards_today_date: String = ""
var ad_rewards_today_count: int = 0
var ad_channel_today_counts: Dictionary = {}
var ad_supply_today_ids: Array[String] = []
var ad_watch_today_total: int = 0
const SERIES_ADS := 3
const SERIES_BATCHES := 3
const SUMMON_PRIZES := preload("res://scripts/services/summon_prizes.gd")
var limited_ad_busy := false
var _limited_serial := 0
var _limited_earned := false
var _limited_retry_seed: Variant = null
var _limited_result:Dictionary={}
signal series_updated
var series_step := 0
var series_claimed := ""
var series_last: Array = []
var series_busy := false
var series_unsaved := false
var series_notice := ""
var _series_serial := 0
var _series_earned := false
var ad_milestones_claimed_today: Array[int] = []
var stage_first_clears_rewarded: Array[String] = []
var daily_pvp_instant_count: int = 0
var daily_abyss_dispatch_count: int = 0
var daily_guild_strike_count: int = 0
var daily_god_door_count: int = 0
var daily_bounty_refresh_count: int = 0
var spire_board_credits: int = 2
var ad_summon_tokens: int = 0
var ad_limited_pity_ssr: int = 0
var elemental_clears: Dictionary = {}
var boss_rush_clears: Dictionary = {}
var elemental_totem_levels: Dictionary = {}
var unlocked_titles: Array[String] = ["title_vanguard_rookie"]
var equipped_title_id: String = "title_vanguard_rookie"
var pet_fusions_done: int = 0
var afk_last_claim_unix: int = 0
var boss_wheel_keys: int = 2
var unlocked_evolutions: Array[String] = []
var active_god_blessing_id: String = ""
var god_door_seed: int = 1
var wave_shop_owned: Dictionary = {}
var wave_shop_shelf: Array[String] = ["shop_berserk_band", "shop_crit_coil", "shop_swift_boots"]
var wave_shop_locked: Array[String] = []
var spire_board_floor: int = 1
var spire_board_buff: float = 0.0
var spire_board_clears: int = 0
var story_chapters_cleared: Array[String] = []
var story_chapter_rewards_claimed: Array[String] = []
var talent_levels: Dictionary = {}
var village_npc_talked: Array[String] = []
var village_npc_quests_claimed: Array[String] = []
var active_campfire_buff: String = ""
var story_side_quests_claimed: Array[String] = []
var saved_run_snapshot: Dictionary = {}
var perfect_dodges_total: int = 0
var best_combo_streak: int = 0
var elite_bounties_claimed: Array[String] = []
var persistent_hero_level: int = 1
var persistent_hero_xp: int = 0
var persistent_hero_xp_required: int = 24
var gacha_followers_equipped: Array[String] = []
var gacha_skills_equipped: Array[String] = []
var gacha_gear_equipped: Array[String] = []
var research: Dictionary = {}
var newbie_pack_claimed: bool = false
## R94C：金幣強化等級（局外用金幣強化隊伍）。舊存檔沒有這一節，三條都是 0 級。
var gold_upgrade_levels: Dictionary = {}
## R94C：7 天登入禮。已領幾天（0～7）、最後一次領的那天（本機日期換成的天數，-1＝還沒領）。
var login_gift_days: int = 0
var login_gift_last_day: int = -1
## 只給測試用：≥0 時當作「今天」的天數。
var debug_login_today: int = -1
var relic_reforge_total: int = 0
var campaign_quests_claimed: Array[String] = []
var player_callsign: String = "先鋒隊長"
var total_lifetime_kills: int = 0
var best_run_kills: int = 0
var pvp_rating: int = 1000
var pvp_wins: int = 0
var pvp_losses: int = 0
var pvp_streak: int = 0
var leaderboard_rewards_claimed: Array[String] = []
var codex_milestones_claimed: Array[String] = []
var expedition_clears: int = 0
var expedition_clears_by_id: Dictionary = {}
var daily_rift_clears: int = 0
var daily_rift_cleared_ids: Array[String] = []
var ascension_rank: int = 0
var guild_raid_damage: int = 0
var guild_raid_strikes: int = 0
var guild_raid_claimed: Array[String] = []
var special_drop_levels: Dictionary = {}
var special_trial_clears: Dictionary = {}
var achievement_rewards_claimed: Dictionary = {}
var abyss_max_unlocked_tier: int = 1
var abyss_selected_tier: int = 1
const SAFE_CONFIG := preload("res://scripts/services/safe_config.gd")
var debug_save_fault := "" # Honoured only by debug builds with an explicit QA profile.
var debug_save_fault_remaining := -1


func _ready() -> void:
	save_path=preload("res://scripts/services/qa_bridge.gd").save_path(SAVE_PATH)
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_progress()


var _autosave_timer: float = 0.0

## 看完廣告拿到的獎勵存不進去時（手機空間不夠），先留在記憶體，之後再試，不收回也不用重看。
var save_pending := false


func save_or_retry() -> bool:
	save_pending = not save_progress()
	return not save_pending


func _process(delta: float) -> void:
	_autosave_timer += delta
	if _autosave_timer < (15.0 if save_pending else 30.0):
		return
	_autosave_timer = 0.0
	if starting_ready and (save_pending or (GameManager != null and GameManager.game_running)):
		save_or_retry()


func _notification(what: int) -> void:
	if what in [
		NOTIFICATION_APPLICATION_PAUSED,
		NOTIFICATION_APPLICATION_FOCUS_OUT,
		NOTIFICATION_WM_CLOSE_REQUEST,
	]:
		if starting_ready:
			save_progress()


func _mirror_web_storage_write(text_payload: String) -> void:
	if not OS.has_feature("web") or save_path != SAVE_PATH:
		return
	var b64 := Marshalls.utf8_to_base64(text_payload)
	JavaScriptBridge.eval("try{window.localStorage.setItem('crackveil_meta_v1','%s');}catch(e){}" % b64, true)


func _mirror_web_storage_read() -> String:
	if not OS.has_feature("web") or save_path != SAVE_PATH:
		return ""
	var raw: Variant = JavaScriptBridge.eval("try{window.localStorage.getItem('crackveil_meta_v1')||''}catch(e){''}", true)
	var s := str(raw)
	if s == "":
		return ""
	return Marshalls.base64_to_utf8(s)


func load_progress() -> void:
	_reset_runtime_defaults()
	var recovered := _recover_transaction()
	var config := ConfigFile.new()
	var source := save_path
	if not recovered and FileAccess.file_exists(save_path+".r3-backup"): source=save_path+".r3-backup"
	# 交易紀錄正常時走安全讀取：主檔壞掉或被截成空檔，就用上次讀成功的那一份。
	var error := config.load(source) if not recovered else SAFE_CONFIG.fetch(config, source)
	if error != OK and OS.has_feature("web") and save_path == SAVE_PATH:
		var web_txt := _mirror_web_storage_read()
		if web_txt != "" and config.parse(web_txt) == OK:
			error = OK
			_write_verified(save_path, web_txt.to_utf8_buffer())
	if error != OK:
		armory.recover()
		pet_teams=PET_PARTY.migrate(self,GameManager,{},owned_coin_pets())
		if not recovered:
			starting_ready=false
			_queue_save_failure()
			return
		if error != ERR_FILE_NOT_FOUND:
			_queue_load_failure_toast()
		return
	seal_lesson_seen = bool(config.get_value("tutorial", "seal_trade", false))
	var path_id := str(config.get_value("captain", "path", "captain"))
	captain_path = path_id if path_id in ["captain", "necromancer", "storm"] else "captain"
	mastery = MASTERY.clean(config.get_value("captain", "mastery", {}))
	wardrobe = OATH.clean(config.get_value("oath","wardrobe",{}))
	starting_ready=recovered
	shards = max(0, int(config.get_value("echo", "shards", 0)))
	lifetime_shards = max(0, int(config.get_value("echo", "lifetime_shards", 0)))
	beacon_routes = clampi(int(config.get_value("echo", "beacon_routes", 0)), 0, 7)
	relay_trials.clear()
	var completed_trials: Variant = config.get_value("r98","relay_trials",[])
	if completed_trials is Array:
		for stage in completed_trials:
			if stage is String and STAGES.RELAY_TRIALS.has(stage) and not relay_trials.has(stage):
				relay_trials.append(stage)
	for id in config.get_value("starting", "owned", []):
		if not STARTING.node(str(id)).is_empty() and not starting_owned.has(str(id)): starting_owned.append(str(id))
	starting_equipped = str(config.get_value("starting","equipped",""))
	if not starting_owned.has(starting_equipped): starting_equipped=""
	starting_team = str(config.get_value("starting","team","legacy"))
	if not STARTING.TEAMS.has(starting_team): starting_team="legacy"
	starting_vouchers = maxi(0,int(config.get_value("starting","vouchers",1)))
	for id in config.get_value("starting","settlements",[]):
		if not starting_settlements.has(str(id)): starting_settlements.append(str(id))
	starting_second_granted = bool(config.get_value("starting","second_granted",false))
	for stage in TACTICAL.STAGES.get_stages():
		tactical_medals[str(stage.id)] = clampi(int(config.get_value("tactical", str(stage.id), 0)), 0, 7)
		formation_seals[str(stage.id)] = bool(config.get_value("formation_seals", str(stage.id), false))
	for mission in EXPEDITIONS.MISSIONS:
		var mission_id := str(mission.id)
		var claimed := bool(config.get_value("expedition_claimed", mission_id, false))
		expedition_claimed[mission_id] = claimed
		expedition_progress[mission_id] = int(mission.target) if claimed else clampi(int(config.get_value("expedition_progress", mission_id, 0)), 0, int(mission.target))
	for track in TRACKS:
		var track_id := str(track.get("id", ""))
		upgrades[track_id] = clamp(
			int(config.get_value("upgrades", track_id, 0)),
			0,
			int(track.get("max_level", 1))
		)
	summon_tickets = maxi(0, int(config.get_value("r56", "summon_tickets", 3)))
	shard_pity_sr = clampi(int(config.get_value("r98", "shard_pity_sr", 0)), 0, GACHA.SHARD_PITY_SR - 1)
	gacha_pity_sr = clampi(int(config.get_value("r56", "gacha_pity_sr", 0)), 0, maxi(GACHA.PITY_SR, 10))
	gacha_pity_ssr = clampi(int(config.get_value("r56", "gacha_pity_ssr", 0)), 0, GACHA.PITY_SSR)
	gacha_total_pulls = maxi(0, int(config.get_value("r56", "gacha_total_pulls", 0)))
	var saved_relics: Variant = config.get_value("r56", "relic_levels", {})
	if saved_relics is Dictionary:
		for rid in saved_relics.keys():
			if not GACHA.relic(str(rid)).is_empty():
				var lv := clampi(int(saved_relics[rid]), 0, GACHA.MAX_STAR)
				if lv > 0:
					relic_levels[str(rid)] = lv
	# 1.2.9 以前的存檔沒有這張名單：當時已經有的就是早期版本，能力不變。
	_set_first_edition(config.get_value("r112", "first_edition", PET_JUNK_AD.all_ad_exclusive().map(func(item: Dictionary) -> String: return str(item.id)).filter(func(id: String) -> bool: return relic_levels.has(id))))
	var legacy_gear := []
	for rid in config.get_value("r56", "relic_equipped", []):
		var sid := str(rid)
		if GACHA.category_of(sid) == "gear":
			legacy_gear.append(sid)
			continue
		if int(relic_levels.get(sid, 0)) > 0 and not relic_equipped.has(sid) and relic_equipped.size() < GACHA.MAX_EQUIPPED:
			relic_equipped.append(sid)
	dungeon_best_floor = clampi(int(config.get_value("r56", "dungeon_best_floor", 0)), 0, DUNGEON.MAX_FLOOR)
	dungeon_clears = maxi(0, int(config.get_value("r56", "dungeon_clears", 0)))
	bonus_clears = maxi(0, int(config.get_value("r56", "bonus_clears", 0)))
	bounty_cycle = maxi(1, int(config.get_value("r56", "bounty_cycle", 1)))
	for b in BOUNTY.BOUNTIES:
		var bid := str(b.id)
		bounty_claimed[bid] = bool(config.get_value("r56_bounty_claimed", bid, false))
		bounty_progress[bid] = clampi(int(config.get_value("r56_bounty_progress", bid, 0)), 0, int(b.target))
	forge_cores = maxi(0, int(config.get_value("r57", "forge_cores", 2)))
	daily_streak = maxi(0, int(config.get_value("r57", "daily_streak", 0)))
	last_checkin_date = str(config.get_value("r57", "last_checkin_date", ""))
	total_checkins = maxi(0, int(config.get_value("r57", "total_checkins", 0)))
	world_boss_clears = maxi(0, int(config.get_value("r57", "world_boss_clears", 0)))
	breakthrough_rank = clampi(int(config.get_value("r57", "breakthrough_rank", 0)), 0, BREAKTHROUGH.MAX_RANK)
	var saved_wb_scores: Variant = config.get_value("r57", "world_boss_best_score", {})
	if saved_wb_scores is Dictionary:
		world_boss_best_score = saved_wb_scores.duplicate(true)
	var saved_wb_ranks: Variant = config.get_value("r57", "world_boss_best_rank", {})
	if saved_wb_ranks is Dictionary:
		world_boss_best_rank = saved_wb_ranks.duplicate(true)
	var saved_affixes: Variant = config.get_value("r57", "relic_affixes", {})
	if saved_affixes is Dictionary:
		relic_affixes = saved_affixes.duplicate(true)
	spire_best_floor = clampi(int(config.get_value("r58", "spire_best_floor", 0)), 0, SPIRE_TOWER.MAX_FLOOR)
	spire_clears = maxi(0, int(config.get_value("r58", "spire_clears", 0)))
	skins_owned = ["skin_default"]
	for sid in config.get_value("r58", "skins_owned", ["skin_default"]):
		var s := str(sid)
		if not skins_owned.has(s):
			skins_owned.append(s)
	skin_equipped = str(config.get_value("r58", "skin_equipped", "skin_default"))
	if not skins_owned.has(skin_equipped):
		skin_equipped = "skin_default"
	season_xp = maxi(0, int(config.get_value("r58", "season_xp", 0)))
	season_claimed_tiers.clear()
	for t in config.get_value("r58", "season_claimed_tiers", []):
		var ti := int(t)
		if ti >= 1 and not season_claimed_tiers.has(ti):
			season_claimed_tiers.append(ti)
	ad_rewards_claimed = maxi(0, int(config.get_value("r59", "ad_rewards_claimed", 0)))
	var saved_ads: Variant = config.get_value("r59", "ad_rewards_by_id", {})
	if saved_ads is Dictionary:
		ad_rewards_by_id = saved_ads.duplicate(true)
	ad_rewards_today_date = str(config.get_value("r72", "ad_rewards_today_date", ""))
	ad_rewards_today_count = maxi(0, int(config.get_value("r72", "ad_rewards_today_count", 0)))
	ad_summon_tokens = maxi(0, int(config.get_value("r73", "ad_summon_tokens", 0)))
	ad_limited_pity_ssr = clampi(int(config.get_value("r73", "ad_limited_pity_ssr", 0)), 0, PET_JUNK_AD.AD_LIMITED_PITY_SSR)
	var saved_ec: Variant = config.get_value("r74", "elemental_clears", {})
	if saved_ec is Dictionary:
		elemental_clears = saved_ec.duplicate(true)
	var saved_br: Variant = config.get_value("r76", "boss_rush_clears", {})
	if saved_br is Dictionary:
		boss_rush_clears = saved_br.duplicate(true)
	var saved_et: Variant = config.get_value("r76", "elemental_totem_levels", {})
	if saved_et is Dictionary:
		elemental_totem_levels = saved_et.duplicate(true)
	unlocked_titles.clear()
	unlocked_titles.append("title_vanguard_rookie")
	for tid_v in config.get_value("r76", "unlocked_titles", []):
		var tid := str(tid_v)
		if tid != "" and not unlocked_titles.has(tid):
			unlocked_titles.append(tid)
	equipped_title_id = str(config.get_value("r76", "equipped_title_id", "title_vanguard_rookie"))
	if not unlocked_titles.has(equipped_title_id):
		equipped_title_id = "title_vanguard_rookie"
	pet_fusions_done = maxi(0, int(config.get_value("r77", "pet_fusions_done", 0)))
	afk_last_claim_unix = int(config.get_value("r77", "afk_last_claim_unix", int(Time.get_unix_time_from_system()) - 1800))
	boss_wheel_keys = maxi(0, int(config.get_value("r77", "boss_wheel_keys", 2)))
	unlocked_evolutions.clear()
	for ev_v in config.get_value("r77", "unlocked_evolutions", []):
		var ev_s := str(ev_v)
		if not LUCKY_WHEEL_EVO.evo_by_id(ev_s).is_empty() and not unlocked_evolutions.has(ev_s):
			unlocked_evolutions.append(ev_s)
	active_god_blessing_id = str(config.get_value("r77", "active_god_blessing_id", ""))
	god_door_seed = maxi(1, int(config.get_value("r77", "god_door_seed", 1)))
	var saved_ws: Variant = config.get_value("r77", "wave_shop_owned", {})
	if saved_ws is Dictionary:
		wave_shop_owned = saved_ws.duplicate(true)
	wave_shop_shelf.clear()
	for sh_v in config.get_value("r77", "wave_shop_shelf", ["shop_berserk_band", "shop_crit_coil", "shop_swift_boots"]):
		wave_shop_shelf.append(str(sh_v))
	if wave_shop_shelf.is_empty():
		wave_shop_shelf.assign(["shop_berserk_band", "shop_crit_coil", "shop_swift_boots"])
	wave_shop_locked.clear()
	for lk_v in config.get_value("r77", "wave_shop_locked", []):
		wave_shop_locked.append(str(lk_v))
	spire_board_floor = clampi(int(config.get_value("r77", "spire_board_floor", 1)), 1, SPIRE_BOARD.MAX_FLOOR)
	spire_board_buff = clampf(float(config.get_value("r77", "spire_board_buff", 0.0)), 0.0, 0.8)
	spire_board_clears = maxi(0, int(config.get_value("r77", "spire_board_clears", 0)))
	story_chapters_cleared.clear()
	for sc_v in config.get_value("r79", "story_chapters_cleared", []):
		var sc_s := str(sc_v)
		if sc_s != "" and not story_chapters_cleared.has(sc_s):
			story_chapters_cleared.append(sc_s)
	story_chapter_rewards_claimed.clear()
	for sr_v in config.get_value("r79", "story_chapter_rewards_claimed", []):
		var sr_s := str(sr_v)
		if sr_s != "" and not story_chapter_rewards_claimed.has(sr_s):
			story_chapter_rewards_claimed.append(sr_s)
	if story_chapter_rewards_claimed.is_empty():
		# Old saves: chapters already cleared keep their claimed state (no retroactive double grant).
		story_chapter_rewards_claimed.assign(story_chapters_cleared)
	var saved_tal: Variant = config.get_value("r79", "talent_levels", {})
	if saved_tal is Dictionary:
		talent_levels = saved_tal.duplicate(true)
	village_npc_talked.clear()
	for vt_v in config.get_value("r83", "village_npc_talked", []):
		var vt_s := str(vt_v)
		if vt_s != "" and not village_npc_talked.has(vt_s):
			village_npc_talked.append(vt_s)
	village_npc_quests_claimed.clear()
	for vq_v in config.get_value("r83", "village_npc_quests_claimed", []):
		var vq_s := str(vq_v)
		if vq_s != "" and not village_npc_quests_claimed.has(vq_s):
			village_npc_quests_claimed.append(vq_s)
	active_campfire_buff = str(config.get_value("r87", "active_campfire_buff", ""))
	story_side_quests_claimed.clear()
	for sq_v in config.get_value("r87", "story_side_quests_claimed", []):
		var sq_s := str(sq_v)
		if sq_s != "" and not story_side_quests_claimed.has(sq_s):
			story_side_quests_claimed.append(sq_s)
	var saved_snap: Variant = config.get_value("r88", "saved_run_snapshot", {})
	if saved_snap is Dictionary:
		saved_run_snapshot = saved_snap.duplicate(true)
	perfect_dodges_total = maxi(0, int(config.get_value("r89", "perfect_dodges_total", 0)))
	best_combo_streak = maxi(0, int(config.get_value("r89", "best_combo_streak", 0)))
	elite_bounties_claimed.clear()
	for eb_v in config.get_value("r89", "elite_bounties_claimed", []):
		var eb_s := str(eb_v)
		if eb_s != "" and not elite_bounties_claimed.has(eb_s):
			elite_bounties_claimed.append(eb_s)
	persistent_hero_level = maxi(1, int(config.get_value("r90", "persistent_hero_level", 1)))
	persistent_hero_xp = maxi(0, int(config.get_value("r90", "persistent_hero_xp", 0)))
	persistent_hero_xp_required = maxi(24, int(config.get_value("r90", "persistent_hero_xp_required", 24)))
	var saved_ch: Variant = config.get_value("r100", "ad_channel_today_counts", {})
	ad_channel_today_counts.clear()
	if saved_ch is Dictionary:
		for ck in saved_ch.keys():
			ad_channel_today_counts[str(ck)] = maxi(0, int(saved_ch[ck]))
	ad_supply_today_ids.clear()
	for sid_v in config.get_value("r100", "ad_supply_today_ids", []):
		var sid_s := str(sid_v)
		if sid_s != "" and not ad_supply_today_ids.has(sid_s):
			ad_supply_today_ids.append(sid_s)
	ad_watch_today_total = maxi(0, int(config.get_value("r100", "ad_watch_today_total", 0)))
	series_step = clampi(str(config.get_value("r102", "series_step", 0)).to_int(), 0, SERIES_ADS)
	series_claimed = str(config.get_value("r102", "series_claimed", ""))
	var saved_results: Variant = config.get_value("r102", "series_last", [])
	if saved_results is Array and saved_results.size() == SERIES_BATCHES * 10:
		for row in saved_results:
			if not row is Dictionary or not row.has("id") or not row.has("rarity") or not row.has("name"):
				series_last.clear()
				break
			series_last.append(row.duplicate(true))
	ad_milestones_claimed_today.clear()
	for ms_v in config.get_value("r100", "ad_milestones_claimed_today", []):
		var ms_i := int(ms_v)
		if ms_i > 0 and not ad_milestones_claimed_today.has(ms_i):
			ad_milestones_claimed_today.append(ms_i)
	stage_first_clears_rewarded.clear()
	for fc_v in config.get_value("r100", "stage_first_clears_rewarded", []):
		var fc_s := str(fc_v)
		if fc_s != "" and not stage_first_clears_rewarded.has(fc_s):
			stage_first_clears_rewarded.append(fc_s)
	daily_pvp_instant_count = maxi(0, int(config.get_value("r100", "daily_pvp_instant_count", 0)))
	daily_abyss_dispatch_count = maxi(0, int(config.get_value("r100", "daily_abyss_dispatch_count", 0)))
	daily_guild_strike_count = maxi(0, int(config.get_value("r100", "daily_guild_strike_count", 0)))
	daily_god_door_count = maxi(0, int(config.get_value("r100", "daily_god_door_count", 0)))
	daily_bounty_refresh_count = maxi(0, int(config.get_value("r100", "daily_bounty_refresh_count", 0)))
	spire_board_credits = maxi(0, int(config.get_value("r100", "spire_board_credits", 2)))
	_sync_ad_daily_window()
	gacha_followers_equipped.clear()
	for fid in config.get_value("r60", "gacha_followers_equipped", []):
		var s := str(fid)
		if int(relic_levels.get(s, 0)) > 0 and GACHA.category_of(s) == "follower" and not gacha_followers_equipped.has(s) and gacha_followers_equipped.size() < GACHA.MAX_EQUIPPED_FOLLOWERS:
			gacha_followers_equipped.append(s)
	gacha_skills_equipped.clear()
	for sid in config.get_value("r60", "gacha_skills_equipped", []):
		var s := str(sid)
		if int(relic_levels.get(s, 0)) > 0 and GACHA.category_of(s) == "skill" and not gacha_skills_equipped.has(s) and gacha_skills_equipped.size() < GACHA.MAX_EQUIPPED_SKILLS:
			gacha_skills_equipped.append(s)
	gacha_gear_equipped.clear()
	# Older saves could stack two cores. Keep the last visible item per
	# slot, leaving every owned item and its stars in the inventory.
	var by_slot := {}
	var saved_gear: Variant = config.get_value("r60", "gacha_gear_equipped", [])
	if saved_gear is Array:
		legacy_gear.append_array(saved_gear)
	for gid in legacy_gear:
		var s := str(gid)
		var definition := GACHA.relic(s)
		var slot := str(definition.get("slot", ""))
		if int(relic_levels.get(s,0)) > 0 and definition.get("category") == "gear" and slot in ["core","guard","boots"]:
			by_slot[slot] = s
	gacha_gear_equipped.assign(by_slot.values())
	pet_teams=PET_PARTY.migrate(self,GameManager,config.get_value("pet_party","teams",{}),owned_coin_pets())
	if has_saved_run():
		saved_run_snapshot["gear_levels"] = gear_levels_for_run(saved_run_snapshot)
	newbie_pack_claimed = bool(config.get_value("r61", "newbie_pack_claimed", false))
	gold_upgrade_levels.clear()
	var saved_gold_up: Variant = config.get_value("r94c", "gold_upgrade_levels", {})
	if saved_gold_up is Dictionary:
		for gk in saved_gold_up:
			var glv := clampi(int(saved_gold_up[gk]), 0, GOLD_UPGRADES.MAX_LEVEL)
			if glv > 0 and not GOLD_UPGRADES.track(str(gk)).is_empty():
				gold_upgrade_levels[str(gk)] = glv
	login_gift_days = clampi(int(config.get_value("r94c", "login_gift_days", 0)), 0, LOGIN_GIFT.DAYS)
	login_gift_last_day = int(config.get_value("r94c", "login_gift_last_day", -1))
	relic_reforge_total = maxi(0, int(config.get_value("r61", "relic_reforge_total", 0)))
	campaign_quests_claimed.clear()
	for qid in config.get_value("r61", "campaign_quests_claimed", []):
		var s := str(qid)
		if s != "" and not campaign_quests_claimed.has(s):
			campaign_quests_claimed.append(s)
	player_callsign = str(config.get_value("r63", "player_callsign", "先鋒隊長"))
	total_lifetime_kills = maxi(0, int(config.get_value("r63", "total_lifetime_kills", 0)))
	best_run_kills = maxi(0, int(config.get_value("r63", "best_run_kills", 0)))
	pvp_rating = maxi(600, int(config.get_value("r63", "pvp_rating", 1000)))
	pvp_wins = maxi(0, int(config.get_value("r63", "pvp_wins", 0)))
	pvp_losses = maxi(0, int(config.get_value("r63", "pvp_losses", 0)))
	pvp_streak = maxi(0, int(config.get_value("r63", "pvp_streak", 0)))
	leaderboard_rewards_claimed.clear()
	codex_milestones_claimed.clear()
	expedition_clears = 0
	expedition_clears_by_id.clear()
	daily_rift_clears = 0
	daily_rift_cleared_ids.clear()
	ascension_rank = 0
	guild_raid_damage = 0
	guild_raid_strikes = 0
	guild_raid_claimed.clear()
	special_drop_levels.clear()
	special_trial_clears.clear()
	for lid in config.get_value("r63", "leaderboard_rewards_claimed", []):
		var s := str(lid)
		if s != "" and not leaderboard_rewards_claimed.has(s):
			leaderboard_rewards_claimed.append(s)
	codex_milestones_claimed.clear()
	for cid in config.get_value("r65", "codex_milestones_claimed", []):
		var s := str(cid)
		if s != "" and not codex_milestones_claimed.has(s):
			codex_milestones_claimed.append(s)
	expedition_clears = maxi(0, int(config.get_value("r65", "expedition_clears", 0)))
	expedition_clears_by_id.clear()
	var saved_exp: Variant = config.get_value("r65", "expedition_clears_by_id", {})
	if saved_exp is Dictionary:
		for k in saved_exp:
			expedition_clears_by_id[str(k)] = maxi(0, int(saved_exp[k]))
	daily_rift_clears = maxi(0, int(config.get_value("r65", "daily_rift_clears", 0)))
	daily_rift_cleared_ids.clear()
	for rid in config.get_value("r65", "daily_rift_cleared_ids", []):
		var s := str(rid)
		if s != "" and not daily_rift_cleared_ids.has(s):
			daily_rift_cleared_ids.append(s)
	ascension_rank = clampi(int(config.get_value("r66", "ascension_rank", 0)), 0, ASCENSION.MAX_RANK)
	guild_raid_damage = maxi(0, int(config.get_value("r66", "guild_raid_damage", 0)))
	guild_raid_strikes = maxi(0, int(config.get_value("r66", "guild_raid_strikes", 0)))
	guild_raid_claimed.clear()
	for gid in config.get_value("r66", "guild_raid_claimed", []):
		var s := str(gid)
		if s != "" and not guild_raid_claimed.has(s):
			guild_raid_claimed.append(s)
	special_drop_levels.clear()
	var saved_drops: Variant = config.get_value("r67", "special_drop_levels", {})
	if saved_drops is Dictionary:
		for k in saved_drops:
			var lv := clampi(int(saved_drops[k]), 0, SPECIAL_DROP.MAX_LEVEL)
			if lv > 0:
				special_drop_levels[str(k)] = lv
	special_trial_clears.clear()
	var saved_trials: Variant = config.get_value("r67", "special_trial_clears", {})
	if saved_trials is Dictionary:
		for k in saved_trials:
			special_trial_clears[str(k)] = maxi(0, int(saved_trials[k]))
	achievement_rewards_claimed.clear()
	var saved_ach_claimed: Variant = config.get_value("r96", "achievement_rewards_claimed", {})
	if saved_ach_claimed is Dictionary:
		for ak in saved_ach_claimed.keys():
			if bool(saved_ach_claimed[ak]):
				achievement_rewards_claimed[str(ak)] = true
	abyss_max_unlocked_tier = clampi(int(config.get_value("r96", "abyss_max_unlocked_tier", 1)), 1, 10)
	abyss_selected_tier = clampi(int(config.get_value("r96", "abyss_selected_tier", 1)), 1, abyss_max_unlocked_tier)
	research = preload("res://scripts/services/expedition_growth.gd").clean(config.get_value("armory","research",{}))
	armory.migrate_v1(config.get_value("armory","inventory",{}))
	if not armory.recover():
		starting_ready=false
	if starting_ready and not config.has_section_key("starting","schema"):
		starting_ready=save_progress()


func save_progress() -> bool:
	if not armory.busy and not armory.recover():
		return false
	if not _recover_transaction():
		starting_ready=false
		_queue_save_failure()
		return false
	var config := ConfigFile.new()
	# Keep unknown future/legacy sections rather than erasing them on migration.
	# 檔案壞掉時先讓開再存新的。以前這裡直接放棄，之後每一次都存不進去。
	if FileAccess.file_exists(save_path) and config.load(save_path)!=OK:
		SAFE_CONFIG.set_aside(save_path)
		config.clear()
	config.set_value("armory","inventory",armory.snapshot())
	config.set_value("tutorial", "seal_trade", seal_lesson_seen)
	config.set_value("captain", "path", captain_path)
	config.set_value("captain", "mastery", mastery)
	config.set_value("oath","wardrobe",wardrobe)
	config.set_value("pet_party","teams",pet_teams)
	config.set_value("starting","schema",1)
	config.set_value("starting","owned",starting_owned)
	config.set_value("starting","equipped",starting_equipped)
	config.set_value("starting","team",starting_team)
	config.set_value("starting","vouchers",starting_vouchers)
	config.set_value("starting","settlements",starting_settlements)
	config.set_value("starting","second_granted",starting_second_granted)
	config.set_value("echo", "shards", shards)
	config.set_value("echo", "lifetime_shards", lifetime_shards)
	config.set_value("echo", "beacon_routes", beacon_routes)
	config.set_value("r98","relay_trials",relay_trials)
	for stage in TACTICAL.STAGES.get_stages():
		config.set_value("tactical", str(stage.id), int(tactical_medals.get(str(stage.id), 0)))
		config.set_value("formation_seals", str(stage.id), bool(formation_seals.get(str(stage.id), false)))
	for mission in EXPEDITIONS.MISSIONS:
		config.set_value("expedition_progress", str(mission.id), int(expedition_progress.get(str(mission.id), 0)))
		config.set_value("expedition_claimed", str(mission.id), bool(expedition_claimed.get(str(mission.id), false)))
	for track in TRACKS:
		var track_id := str(track.get("id", ""))
		config.set_value("upgrades", track_id, get_upgrade_level(track_id))
	config.set_value("r56", "summon_tickets", summon_tickets)
	config.set_value("r98", "shard_pity_sr", shard_pity_sr)
	config.set_value("r56", "gacha_pity_sr", gacha_pity_sr)
	config.set_value("r56", "gacha_pity_ssr", gacha_pity_ssr)
	config.set_value("r56", "gacha_total_pulls", gacha_total_pulls)
	config.set_value("r56", "relic_levels", relic_levels)
	config.set_value("r112", "first_edition", PET_JUNK_AD.first_edition.keys())
	config.set_value("r56", "relic_equipped", relic_equipped)
	config.set_value("r56", "dungeon_best_floor", dungeon_best_floor)
	config.set_value("r56", "dungeon_clears", dungeon_clears)
	config.set_value("r56", "bonus_clears", bonus_clears)
	config.set_value("r56", "bounty_cycle", bounty_cycle)
	for b in BOUNTY.BOUNTIES:
		var bid := str(b.id)
		config.set_value("r56_bounty_progress", bid, int(bounty_progress.get(bid, 0)))
		config.set_value("r56_bounty_claimed", bid, bool(bounty_claimed.get(bid, false)))
	config.set_value("r57", "forge_cores", forge_cores)
	config.set_value("r57", "daily_streak", daily_streak)
	config.set_value("r57", "last_checkin_date", last_checkin_date)
	config.set_value("r57", "total_checkins", total_checkins)
	config.set_value("r57", "world_boss_clears", world_boss_clears)
	config.set_value("r57", "world_boss_best_score", world_boss_best_score)
	config.set_value("r57", "world_boss_best_rank", world_boss_best_rank)
	config.set_value("r57", "relic_affixes", relic_affixes)
	config.set_value("r57", "breakthrough_rank", breakthrough_rank)
	config.set_value("r58", "spire_best_floor", spire_best_floor)
	config.set_value("r58", "spire_clears", spire_clears)
	config.set_value("r58", "skins_owned", skins_owned)
	config.set_value("r58", "skin_equipped", skin_equipped)
	config.set_value("r58", "season_xp", season_xp)
	config.set_value("r58", "season_claimed_tiers", season_claimed_tiers)
	config.set_value("r59", "ad_rewards_claimed", ad_rewards_claimed)
	config.set_value("r59", "ad_rewards_by_id", ad_rewards_by_id)
	config.set_value("r72", "ad_rewards_today_date", ad_rewards_today_date)
	config.set_value("r72", "ad_rewards_today_count", ad_rewards_today_count)
	config.set_value("r73", "ad_summon_tokens", ad_summon_tokens)
	config.set_value("r73", "ad_limited_pity_ssr", ad_limited_pity_ssr)
	config.set_value("r74", "elemental_clears", elemental_clears)
	config.set_value("r76", "boss_rush_clears", boss_rush_clears)
	config.set_value("r76", "elemental_totem_levels", elemental_totem_levels)
	config.set_value("r76", "unlocked_titles", unlocked_titles)
	config.set_value("r76", "equipped_title_id", equipped_title_id)
	config.set_value("r77", "pet_fusions_done", pet_fusions_done)
	config.set_value("r77", "afk_last_claim_unix", afk_last_claim_unix)
	config.set_value("r77", "boss_wheel_keys", boss_wheel_keys)
	config.set_value("r77", "unlocked_evolutions", unlocked_evolutions)
	config.set_value("r77", "active_god_blessing_id", active_god_blessing_id)
	config.set_value("r77", "god_door_seed", god_door_seed)
	config.set_value("r77", "wave_shop_owned", wave_shop_owned)
	config.set_value("r77", "wave_shop_shelf", wave_shop_shelf)
	config.set_value("r77", "wave_shop_locked", wave_shop_locked)
	config.set_value("r77", "spire_board_floor", spire_board_floor)
	config.set_value("r77", "spire_board_buff", spire_board_buff)
	config.set_value("r77", "spire_board_clears", spire_board_clears)
	config.set_value("r79", "story_chapters_cleared", story_chapters_cleared)
	config.set_value("r79", "story_chapter_rewards_claimed", story_chapter_rewards_claimed)
	config.set_value("r79", "talent_levels", talent_levels)
	config.set_value("r83", "village_npc_talked", village_npc_talked)
	config.set_value("r83", "village_npc_quests_claimed", village_npc_quests_claimed)
	config.set_value("r87", "active_campfire_buff", active_campfire_buff)
	config.set_value("r87", "story_side_quests_claimed", story_side_quests_claimed)
	config.set_value("r88", "saved_run_snapshot", saved_run_snapshot)
	config.set_value("r89", "perfect_dodges_total", perfect_dodges_total)
	config.set_value("r89", "best_combo_streak", best_combo_streak)
	config.set_value("r89", "elite_bounties_claimed", elite_bounties_claimed)
	config.set_value("r90", "persistent_hero_level", persistent_hero_level)
	config.set_value("r90", "persistent_hero_xp", persistent_hero_xp)
	config.set_value("r90", "persistent_hero_xp_required", persistent_hero_xp_required)
	config.set_value("r100", "ad_channel_today_counts", ad_channel_today_counts)
	config.set_value("r100", "ad_supply_today_ids", ad_supply_today_ids)
	config.set_value("r100", "ad_watch_today_total", ad_watch_today_total)
	config.set_value("r102", "series_step", series_step)
	config.set_value("r102", "series_claimed", series_claimed)
	config.set_value("r102", "series_last", series_last)
	config.set_value("r100", "ad_milestones_claimed_today", ad_milestones_claimed_today)
	config.set_value("r100", "stage_first_clears_rewarded", stage_first_clears_rewarded)
	config.set_value("r100", "daily_pvp_instant_count", daily_pvp_instant_count)
	config.set_value("r100", "daily_abyss_dispatch_count", daily_abyss_dispatch_count)
	config.set_value("r100", "daily_guild_strike_count", daily_guild_strike_count)
	config.set_value("r100", "daily_god_door_count", daily_god_door_count)
	config.set_value("r100", "daily_bounty_refresh_count", daily_bounty_refresh_count)
	config.set_value("r100", "spire_board_credits", spire_board_credits)
	config.set_value("r60", "gacha_followers_equipped", gacha_followers_equipped)
	config.set_value("r60", "gacha_skills_equipped", gacha_skills_equipped)
	config.set_value("r60", "gacha_gear_equipped", gacha_gear_equipped)
	config.set_value("r61", "newbie_pack_claimed", newbie_pack_claimed)
	config.set_value("r94c", "gold_upgrade_levels", gold_upgrade_levels)
	config.set_value("r94c", "login_gift_days", login_gift_days)
	config.set_value("r94c", "login_gift_last_day", login_gift_last_day)
	config.set_value("r61", "relic_reforge_total", relic_reforge_total)
	config.set_value("r61", "campaign_quests_claimed", campaign_quests_claimed)
	config.set_value("r63", "player_callsign", player_callsign)
	config.set_value("r63", "total_lifetime_kills", total_lifetime_kills)
	config.set_value("r63", "best_run_kills", best_run_kills)
	config.set_value("r63", "pvp_rating", pvp_rating)
	config.set_value("r63", "pvp_wins", pvp_wins)
	config.set_value("r63", "pvp_losses", pvp_losses)
	config.set_value("r63", "pvp_streak", pvp_streak)
	config.set_value("r63", "leaderboard_rewards_claimed", leaderboard_rewards_claimed)
	config.set_value("r65", "codex_milestones_claimed", codex_milestones_claimed)
	config.set_value("r65", "expedition_clears", expedition_clears)
	config.set_value("r65", "expedition_clears_by_id", expedition_clears_by_id)
	config.set_value("r65", "daily_rift_clears", daily_rift_clears)
	config.set_value("r65", "daily_rift_cleared_ids", daily_rift_cleared_ids)
	config.set_value("r66", "ascension_rank", ascension_rank)
	config.set_value("r66", "guild_raid_damage", guild_raid_damage)
	config.set_value("r66", "guild_raid_strikes", guild_raid_strikes)
	config.set_value("r66", "guild_raid_claimed", guild_raid_claimed)
	config.set_value("r67", "special_drop_levels", special_drop_levels)
	config.set_value("r67", "special_trial_clears", special_trial_clears)
	config.set_value("r96", "achievement_rewards_claimed", achievement_rewards_claimed)
	config.set_value("r96", "abyss_max_unlocked_tier", abyss_max_unlocked_tier)
	config.set_value("r96", "abyss_selected_tier", abyss_selected_tier)
	config.set_value("armory","research",research)
	return _save_verified_transaction(config)


func reset_progress() -> void:
	_reset_runtime_defaults()
	save_progress()
	progress_changed.emit()


func debug_use_save_path(path: String, reset: bool = true) -> void:
	save_path = path if path != "" else SAVE_PATH
	if reset:
		reset_progress()
	else:
		load_progress()
		progress_changed.emit()


# A clear is paid exactly once per course, in the same verified save as the wallet.
func next_beacon_route() -> int:
	for i in 3:
		if (beacon_routes & (1 << i)) == 0:
			return i
	return int(abs(GameManager.current_run_seed) % 3)


func complete_relay_trial(stage: String, branch: int, kills: int, seconds: float) -> bool:
	if not STAGES.RELAY_TRIALS.has(stage) or relay_trials.has(stage) or branch not in [0,1]:
		return false
	var spec: Array = STAGES.RELAY_TRIALS[stage]
	if (spec[1] != -1 and branch != spec[1]) or kills < spec[2] or seconds < 0 or seconds > spec[3]:
		return false
	relay_trials.append(stage)
	summon_tickets += 1
	if not save_progress():
		relay_trials.erase(stage)
		summon_tickets -= 1
		return false
	progress_changed.emit()
	return true


func complete_beacon_route(route: int) -> int:
	if route < 0 or route >= 3:
		return -1
	var bit := 1 << route
	if (beacon_routes & bit) != 0:
		return 0
	beacon_routes |= bit
	shards += 18
	lifetime_shards += 18
	if not save_progress():
		beacon_routes &= ~bit
		shards -= 18
		lifetime_shards -= 18
		return -1
	progress_changed.emit()
	return 18


func award_run(summary: Dictionary) -> int:
	var amount := calculate_run_shards(summary)
	if amount <= 0:
		return 0
	var cb := get_active_campfire_buff_def()
	var camp_shard := float(cb.get("shard_mult", 1.0)) if not cb.is_empty() else 1.0
	if camp_shard > 1.0:
		amount = int(round(float(amount) * camp_shard))
	shards += amount
	lifetime_shards += amount
	if not save_progress():
		shards -= amount
		lifetime_shards -= amount
		return 0
	if has_unlock("contract_slot") and AchievementProgress != null and AchievementProgress.has_method("record_contract_slot_unlock"):
		AchievementProgress.record_contract_slot_unlock()
	progress_changed.emit()
	return amount


func calculate_run_shards(summary: Dictionary) -> int:
	return ECHO_SHARDS.total(summary)


func calculate_run_shard_breakdown(summary: Dictionary) -> Dictionary:
	return ECHO_SHARDS.calculate(summary)


func buy_upgrade(track_id: String) -> bool:
	var track := _track_definition(track_id)
	if track.is_empty():
		return false
	var level := get_upgrade_level(track_id)
	if level >= int(track.get("max_level", 1)):
		return false
	var cost := get_upgrade_cost(track_id)
	if shards < cost:
		return false
	shards -= cost
	upgrades[track_id] = level + 1
	if not save_progress():
		shards += cost
		upgrades[track_id]=level
		return false
	progress_changed.emit()
	return true


func get_upgrade_cost(track_id: String) -> int:
	var track := _track_definition(track_id)
	if track.is_empty():
		return 999999
	return int(track.get("base_cost", 10)) + get_upgrade_level(track_id) * int(track.get("cost_step", 10))


func get_upgrade_level(track_id: String) -> int:
	return int(upgrades.get(track_id, 0))


func get_track_definitions() -> Array[Dictionary]:
	return TRACKS.duplicate(true)


func get_unlock_definitions() -> Array[Dictionary]:
	return UNLOCKS.duplicate(true)


func has_unlock(unlock_id: String) -> bool:
	for unlock in UNLOCKS:
		if str(unlock.get("id", "")) == unlock_id:
			return lifetime_shards >= int(unlock.get("required_lifetime_shards", 0))
	return false


func get_contract_choice_bonus() -> int:
	return 1 if has_unlock("contract_slot") else 0


func get_starting_upgrade_choice_bonus(run_level: int) -> int:
	return 1 if has_unlock("opening_choice") and run_level <= 2 else 0


func get_max_hp_multiplier() -> float:
	var relic := get_relic_bonuses()
	var camp_hp := 1.0
	var cb := get_active_campfire_buff_def()
	if not cb.is_empty():
		camp_hp = float(cb.get("hp_mult", 1.0))
	return minf(4.0, (1.0 + float(get_upgrade_level("echo_vitality")) * 0.02) * (1.0 + float(relic.get("max_hp", 0.0))) * camp_hp)


func get_pickup_radius_bonus() -> float:
	var relic := get_relic_bonuses()
	return minf(260.0, float(get_upgrade_level("echo_magnetism")) * 6.0 + float(relic.get("pickup", 0.0)))


func get_damage_multiplier() -> float:
	var relic := get_relic_bonuses()
	var raw := (1.0 + float(get_upgrade_level("echo_focus")) * 0.015) * (1.0 + get_tactical_damage_bonus()) * (1.0 + float(relic.get("damage", 0.0)))
	return _apply_damage_soft_decay(raw)


func _apply_damage_soft_decay(raw: float) -> float:
	if raw <= 4.5:
		return raw
	return 4.5 + 5.0 * (1.0 - exp(-(raw - 4.5) / 5.0))


func get_all_equipped_gacha_ids() -> Array[String]:
	var all_ids: Array[String] = []
	for arr in [relic_equipped, gacha_followers_equipped, gacha_skills_equipped, gacha_gear_equipped]:
		for item_id in arr:
			if not PET_PARTY.is_card(str(item_id)):all_ids.append(str(item_id))
	return all_ids


func is_gacha_item_equipped(item_id: String) -> bool:
	if PET_PARTY.is_card(item_id):return item_id in pet_teams.get(captain_path,[])
	return relic_equipped.has(item_id) or gacha_followers_equipped.has(item_id) or gacha_skills_equipped.has(item_id) or gacha_gear_equipped.has(item_id)


func get_equipped_gacha_hero_ids() -> Array[String]:
	var out: Array[String] = []
	for fid in gacha_followers_equipped:
		if PET_PARTY.is_card(fid):continue
		var def := GACHA.relic(fid)
		var hid := str(def.get("hero_id", ""))
		if hid != "" and not out.has(hid):
			out.append(hid)
	for fid in pet_teams.get(captain_path,[]):
		if out.size()>=GACHA.MAX_EQUIPPED_FOLLOWERS:break
		if not str(fid).begins_with("ad_pet_"):continue
		var hid:=str(PET_PARTY.pet(fid).get("hero_id",""))
		if hid!="" and hid not in out:out.append(hid)
	return out


func get_equipped_gacha_skill_ids() -> Array[String]:
	var out: Array[String] = []
	for sid in gacha_skills_equipped:
		var def := GACHA.relic(sid)
		var skid := str(def.get("skill_id", ""))
		if skid != "" and not out.has(skid):
			out.append(skid)
	return out


func gear_loadout_locked() -> bool:
	return GameManager.game_running or has_saved_run()


func gear_levels_for_run(snapshot: Dictionary) -> Dictionary:
	# Duplicate draws still upgrade the collection immediately. The current
	# run (including a resume) keeps the gear strength it started with.
	var levels := {}
	var saved: Variant = snapshot.get("gear_levels")
	var worn:=gacha_gear_equipped.duplicate()
	for id in pet_teams.get(captain_path,[]):
		if PET_PARTY.is_card(id):worn.append(id)
	for id in worn:
		var owned := int(relic_levels.get(id, 0))
		if owned > 0:
			var rank := str(saved.get(id,owned)).to_int() if saved is Dictionary else owned
			levels[id] = clampi(rank,1,owned)
	return levels


func _active_item_level(id: String) -> int:
	if GameManager.game_running and GameManager.run_gear_levels.has(id):
		return int(GameManager.run_gear_levels[id])
	return int(relic_levels.get(id,0))


func get_relic_bonuses() -> Dictionary:
	var equipped_all := get_all_equipped_gacha_ids()
	var levels := relic_levels
	if GameManager.game_running and not GameManager.run_gear_levels.is_empty():
		levels = {}
		for id in equipped_all:
			levels[id] = _active_item_level(id)
	var total := GACHA.aggregate_bonuses(equipped_all, levels)
	# Passive support pets apply only while assigned. Their star level is
	# frozen in the same run snapshot as equipment until the next sortie.
	for pet_id in pet_teams.get(captain_path,[]):
		if not PET_PARTY.is_card(pet_id):continue
		var stars:=_active_item_level(pet_id)
		if stars<=0:continue
		var data:=PET_PARTY.pet(pet_id)
		for stat in total:
			if data.has(stat):total[stat]=float(total[stat])+float(data[stat])*GACHA.star_scale(stars)
		var extra:Variant=relic_affixes.get(pet_id,{})
		if extra is Dictionary and total.has(extra.get("stat","")):
			total[extra.stat]=float(total[extra.stat])+float(extra.get("value",0.0))
	for rid in equipped_all:
		var af: Variant = relic_affixes.get(str(rid), {})
		if af is Dictionary and af.has("stat"):
			var stat_key := str(af.stat)
			if total.has(stat_key):
				total[stat_key] = float(total[stat_key]) + float(af.get("value", 0.0))
	var bt := BREAKTHROUGH.bonuses_for_rank(breakthrough_rank)
	for k in bt.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(bt[k])
	var asc := ASCENSION.bonuses_for(ascension_rank)
	for k in asc.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(asc[k])
	var sdrop := SPECIAL_DROP.aggregate_bonuses(special_drop_levels)
	for k in sdrop.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(sdrop[k])
	var set_eval := RELIC_SETS.evaluate(relic_equipped)
	var set_b: Dictionary = set_eval.bonuses
	for k in set_b.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(set_b[k])
	var tot_b := ELEMENTAL_TOTEM.aggregate_bonuses(elemental_totem_levels)
	for k in tot_b.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(tot_b[k])
	var tdef := TITLE_CATALOG.title_by_id(equipped_title_id)
	for k in tdef.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(tdef[k])
	total["damage"] = float(total["damage"]) + minf(0.50, float(pet_fusions_done) * PET_FUSION_AFK.FUSE_POWER_PER_FUSION) + spire_board_buff
	var evo_b := LUCKY_WHEEL_EVO.aggregate_bonuses(unlocked_evolutions)
	for k in evo_b.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(evo_b[k])
	if active_god_blessing_id != "":
		var gb := GOD_BLESSING.blessing_by_id(active_god_blessing_id)
		for k in gb.keys():
			if total.has(k):
				total[k] = float(total[k]) + float(gb[k])
	var ws_b := WAVE_SHOP.aggregate_bonuses(wave_shop_owned)
	for k in ws_b.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(ws_b[k])
	var tal_b := TALENT_TREE.aggregate_bonuses(talent_levels)
	for k in tal_b.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(tal_b[k])
	# R94C：金幣強化走和天賦同一條路：加進同一張總表，由生命倍率、傷害倍率、拾取加成套到隊伍。
	var gold_b := GOLD_UPGRADES.aggregate_bonuses(gold_upgrade_levels)
	for k in gold_b.keys():
		if total.has(k):
			total[k] = float(total[k]) + float(gold_b[k])
	var recon := VILLAGE_STORY.current_reconstruction_tier(story_chapters_cleared)
	for rk in ["damage", "max_hp"]:
		if total.has(rk):
			total[rk] = float(total[rk]) + float(recon.get(rk, 0.0))
	if float(recon.get("crit", 0.0)) > 0.0 and total.has("crit"):
		total["crit"] = float(total["crit"]) + float(recon.get("crit", 0.0))
	return total


func get_active_relic_sets() -> Array:
	return RELIC_SETS.evaluate(relic_equipped).active


func get_crit_rate_bonus() -> float:
	return minf(0.75, float(get_relic_bonuses().get("crit", 0.0)))


func get_move_speed_multiplier() -> float:
	return minf(1.65, 1.0 + float(get_relic_bonuses().get("move_speed", 0.0)))


func get_seal_speed_multiplier() -> float:
	return 1.0 + float(get_relic_bonuses().get("seal_speed", 0.0))


func get_shard_bonus_multiplier() -> float:
	var cb := get_active_campfire_buff_def()
	var camp_mult := float(cb.get("shard_mult", 1.0)) if not cb.is_empty() else 1.0
	return (1.0 + float(get_relic_bonuses().get("shard_bonus", 0.0))) * maxf(1.0, camp_mult)


func get_talent_cleave_cd_reduction() -> float:
	return clampf(float(TALENT_TREE.aggregate_bonuses(talent_levels).get("cleave_cd", 0.0)), 0.0, 0.30)


func get_talent_skill_cd_reduction() -> float:
	return clampf(float(TALENT_TREE.aggregate_bonuses(talent_levels).get("skill_cd", 0.0)), 0.0, 0.25)


func get_talent_dodge_shield_bonus() -> float:
	return clampf(float(TALENT_TREE.aggregate_bonuses(talent_levels).get("dodge_shield", 0.0)), 0.0, 40.0)


func get_talent_dodge_invuln_bonus() -> float:
	return clampf(float(TALENT_TREE.aggregate_bonuses(talent_levels).get("dodge_invuln", 0.0)), 0.0, 0.25)


func get_talent_formation_cd_reduction() -> float:
	return clampf(float(TALENT_TREE.aggregate_bonuses(talent_levels).get("formation_cd", 0.0)), 0.0, 0.35)


func award_tactical_medal(stage_id: String, medal_id: String) -> int:
	var definition := TACTICAL.medal(medal_id)
	if definition.is_empty() or TACTICAL.STAGES.get_stage(stage_id).is_empty():
		return -1
	var before := int(tactical_medals.get(stage_id, 0))
	if before & int(definition.bit):
		return 0
	var reward := int(definition.reward)
	tactical_medals[stage_id] = before | int(definition.bit)
	shards += reward
	lifetime_shards += reward
	if not save_progress():
		tactical_medals[stage_id] = before
		shards -= reward
		lifetime_shards -= reward
		return -1
	progress_changed.emit()
	return reward


func award_formation_seal(stage_id: String) -> int:
	if TACTICAL.STAGES.get_stage(stage_id).is_empty():
		return -1
	if bool(formation_seals.get(stage_id, false)):
		return 0
	formation_seals[stage_id] = true
	shards += 4
	lifetime_shards += 4
	if not save_progress():
		formation_seals[stage_id] = false
		shards -= 4
		lifetime_shards -= 4
		return -1
	progress_changed.emit()
	return 4


func get_tactical_medal_count(stage_id: String = "") -> int:
	if stage_id.is_empty():
		var total := 0
		for stage in TACTICAL.STAGES.get_stages():
			total += get_tactical_medal_count(str(stage.id))
		return total
	var mask := int(tactical_medals.get(stage_id, 0))
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)


func get_tactical_damage_bonus() -> float:
	var mastered := 0
	for stage in TACTICAL.STAGES.get_stages():
		if int(tactical_medals.get(str(stage.id), 0)) == 7:
			mastered += 1
	return float(mini(5, mastered)) * 0.01


func get_progress_summary() -> Dictionary:
	return {
		"shards": shards,
		"lifetime_shards": lifetime_shards,
		"vitality_level": get_upgrade_level("echo_vitality"),
		"magnetism_level": get_upgrade_level("echo_magnetism"),
		"focus_level": get_upgrade_level("echo_focus"),
		"contract_slot_unlocked": has_unlock("contract_slot"),
		"opening_choice_unlocked": has_unlock("opening_choice"),
		"next_goal": get_next_progress_goal()
	}


func get_next_progress_goal() -> Dictionary:
	for unlock in UNLOCKS:
		var required:=int(unlock.get("required_lifetime_shards",0))
		if lifetime_shards<required:
			return {"kind":"lifetime","name":str(unlock.get("name","下一解鎖")),"current":lifetime_shards,"target":required,"remaining":required-lifetime_shards}
	for track in TRACKS:
		var id:=str(track.get("id",""))
		if get_upgrade_level(id)<int(track.get("max_level",1)):
			var cost:=get_upgrade_cost(id)
			return {"kind":"spendable","name":str(track.get("name","下一強化")),"current":shards,"target":cost,"remaining":maxi(0,cost-shards)}
	return {"kind":"complete","name":"目前殘響強化已滿級","current":shards,"target":0,"remaining":0}


func record_expedition_run(run_id: String, summary: Dictionary, eligible: bool) -> Dictionary:
	var outcome := {"status":"ineligible", "completed":[], "reward":0, "bonus_cores":0}
	if not eligible or run_id.strip_edges().is_empty() or str(summary.get("starting_mode", "")) != "campaign":
		return outcome
	var reason := str(summary.get("settlement_reason", ""))
	var settled := (reason == "defeat" and EXPEDITIONS._flag(summary, "captain_dead")) or (reason == "victory" and EXPEDITIONS._flag(summary, "campaign_clear"))
	if not settled or EXPEDITIONS.STAGES.get_stage(str(summary.get("stage_id", ""))).is_empty():
		return outcome
	if not starting_ready:
		outcome.status = "save_failed"
		return outcome
	var before_progress := expedition_progress.duplicate(true)
	var before_claimed := expedition_claimed.duplicate(true)
	var before_shards := shards
	var before_lifetime := lifetime_shards
	var before_cores := forge_cores
	var completed: Array[String] = []
	var reward := 0
	var bonus_cores := 0
	var changed := false
	for mission in EXPEDITIONS.MISSIONS:
		var id := str(mission.id)
		if bool(expedition_claimed.get(id, false)) or str(mission.stage_id) != str(summary.get("stage_id", "")):
			continue
		var previous := int(expedition_progress.get(id, 0))
		var progress := maxi(previous, EXPEDITIONS.value_for(mission, summary))
		if progress > previous:
			expedition_progress[id] = progress
			changed = true
		if progress >= int(mission.target):
			expedition_claimed[id] = true
			completed.append(id)
			reward += int(mission.reward)
			bonus_cores += int(mission.get("bonus_cores", 0))
			changed = true
	if not changed:
		outcome.status = "unchanged"
		return outcome
	shards += reward
	lifetime_shards += reward
	forge_cores += bonus_cores
	if not save_progress():
		expedition_progress = before_progress
		expedition_claimed = before_claimed
		shards = before_shards
		lifetime_shards = before_lifetime
		forge_cores = before_cores
		outcome.status = "save_failed"
		return outcome
	outcome.status = "recorded"
	outcome.completed = completed
	outcome.reward = reward
	outcome.bonus_cores = bonus_cores
	if has_unlock("contract_slot") and AchievementProgress != null and AchievementProgress.has_method("record_contract_slot_unlock"):
		AchievementProgress.record_contract_slot_unlock()
	progress_changed.emit()
	return outcome


func get_expedition_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for mission in EXPEDITIONS.definitions():
		var id := str(mission.id)
		var stage := EXPEDITIONS.STAGES.get_stage(str(mission.stage_id))
		mission["stage_name"] = str(stage.get("name", mission.stage_id))
		mission["progress"] = clampi(int(expedition_progress.get(id, 0)), 0, int(mission.target))
		mission["status"] = "completed" if bool(expedition_claimed.get(id, false)) else "active"
		mission["requirement"] = "正式封隙出擊結算時紀錄；採單局最佳，不跨局累加。"
		mission["prerequisite"] = ""
		rows.append(mission)
	return rows


## 限定池改版前就擁有的那幾件，能力照舊。
func _set_first_edition(ids: Array) -> void:
	PET_JUNK_AD.first_edition.clear()
	for id in ids:
		PET_JUNK_AD.first_edition[str(id)] = true
	PET_PARTY.catalog.clear()


func _reset_runtime_defaults() -> void:
	armory.reset()
	shards = 0
	lifetime_shards = 0
	beacon_routes = 0
	relay_trials.clear()
	upgrades.clear()
	tactical_medals.clear()
	formation_seals.clear()
	seal_lesson_seen = false
	captain_path = "captain"
	mastery = MASTERY.clean({})
	wardrobe = OATH.clean({})
	pet_teams={"captain":[],"necromancer":[],"storm":[]}
	pet_party_note=""
	expedition_progress.clear()
	expedition_claimed.clear()
	starting_owned.clear()
	starting_equipped=""
	starting_team="legacy"
	starting_vouchers=1
	starting_settlements.clear()
	starting_second_granted=false
	starting_ready=true
	summon_tickets = 3
	_series_serial += 1
	series_busy = false
	_limited_serial += 1
	limited_ad_busy=false
	_limited_earned=false
	_limited_retry_seed=null
	_limited_result={}
	_series_earned = false
	series_unsaved = false
	series_notice = ""
	series_step = 0
	series_claimed = ""
	series_last = []
	gacha_pity_sr = 0
	shard_pity_sr = 0
	gacha_pity_ssr = 0
	gacha_total_pulls = 0
	relic_levels.clear()
	_set_first_edition([])
	relic_equipped.clear()
	dungeon_best_floor = 0
	dungeon_clears = 0
	bonus_clears = 0
	bounty_progress.clear()
	bounty_claimed.clear()
	bounty_cycle = 1
	forge_cores = 2
	daily_streak = 0
	last_checkin_date = ""
	total_checkins = 0
	world_boss_clears = 0
	world_boss_best_score.clear()
	world_boss_best_rank.clear()
	relic_affixes.clear()
	breakthrough_rank = 0
	spire_best_floor = 0
	spire_clears = 0
	skins_owned = ["skin_default"]
	skin_equipped = "skin_default"
	season_xp = 0
	season_claimed_tiers.clear()
	ad_rewards_claimed = 0
	ad_rewards_by_id.clear()
	ad_rewards_today_date = ""
	ad_rewards_today_count = 0
	ad_channel_today_counts.clear()
	ad_supply_today_ids.clear()
	ad_watch_today_total = 0
	ad_milestones_claimed_today.clear()
	stage_first_clears_rewarded.clear()
	daily_pvp_instant_count = 0
	daily_abyss_dispatch_count = 0
	daily_guild_strike_count = 0
	daily_god_door_count = 0
	daily_bounty_refresh_count = 0
	spire_board_credits = 2
	ad_summon_tokens = 0
	ad_limited_pity_ssr = 0
	elemental_clears.clear()
	boss_rush_clears.clear()
	elemental_totem_levels.clear()
	unlocked_titles.clear()
	unlocked_titles.append("title_vanguard_rookie")
	equipped_title_id = "title_vanguard_rookie"
	pet_fusions_done = 0
	afk_last_claim_unix = int(Time.get_unix_time_from_system()) - 1800
	boss_wheel_keys = 2
	unlocked_evolutions.clear()
	active_god_blessing_id = ""
	god_door_seed = 1
	wave_shop_owned.clear()
	wave_shop_shelf.assign(["shop_berserk_band", "shop_crit_coil", "shop_swift_boots"])
	wave_shop_locked.clear()
	spire_board_floor = 1
	spire_board_buff = 0.0
	spire_board_clears = 0
	story_chapters_cleared.clear()
	story_chapter_rewards_claimed.clear()
	talent_levels.clear()
	village_npc_talked.clear()
	village_npc_quests_claimed.clear()
	active_campfire_buff = ""
	story_side_quests_claimed.clear()
	saved_run_snapshot.clear()
	perfect_dodges_total = 0
	best_combo_streak = 0
	elite_bounties_claimed.clear()
	persistent_hero_level = 1
	persistent_hero_xp = 0
	persistent_hero_xp_required = 24
	gacha_followers_equipped.clear()
	gacha_skills_equipped.clear()
	gacha_gear_equipped.clear()
	newbie_pack_claimed = false
	gold_upgrade_levels.clear()
	login_gift_days = 0
	login_gift_last_day = -1
	relic_reforge_total = 0
	campaign_quests_claimed.clear()
	player_callsign = "先鋒隊長"
	total_lifetime_kills = 0
	best_run_kills = 0
	pvp_rating = 1000
	pvp_wins = 0
	pvp_losses = 0
	pvp_streak = 0
	leaderboard_rewards_claimed.clear()
	codex_milestones_claimed.clear()
	expedition_clears = 0
	expedition_clears_by_id.clear()
	daily_rift_clears = 0
	daily_rift_cleared_ids.clear()
	ascension_rank = 0
	guild_raid_damage = 0
	guild_raid_strikes = 0
	guild_raid_claimed.clear()
	special_drop_levels.clear()
	special_trial_clears.clear()
	achievement_rewards_claimed.clear()
	abyss_max_unlocked_tier = 1
	abyss_selected_tier = 1
	research = {}
	for b in BOUNTY.BOUNTIES:
		bounty_progress[str(b.id)] = 0
		bounty_claimed[str(b.id)] = false
	for track in TRACKS:
		upgrades[str(track.get("id", ""))] = 0


func _track_definition(track_id: String) -> Dictionary:
	for track in TRACKS:
		if str(track.get("id", "")) == track_id:
			return track
	return {}


func _queue_load_failure_toast() -> void:
	if GameManager != null and GameManager.has_method("announce"):
		GameManager.announce("這台的存檔壞掉了，讀不回來，只能從頭開始。")

func purchase_starting_node(id: String) -> bool:
	if not starting_ready: return false
	var row := STARTING.node(id)
	if row.is_empty() or starting_owned.has(id): return false
	var before := _starting_snapshot()
	if starting_vouchers>0: starting_vouchers-=1
	elif shards>=int(row.cost): shards-=int(row.cost)
	else: return false
	starting_owned.append(id)
	return _commit_starting(before)

func equip_starting_node(id: String) -> bool:
	if not starting_ready: return false
	if id!="" and not starting_owned.has(id): return false
	if id==starting_equipped: return true
	var before := _starting_snapshot()
	starting_equipped=id
	return _commit_starting(before)

func select_starting_team(id: String) -> bool:
	if not starting_ready: return false
	if not STARTING.TEAMS.has(id): return false
	if id==starting_team: return true
	var before := _starting_snapshot()
	starting_team=id
	return _commit_starting(before)

func record_starting_settlement(id: String, summary: Dictionary, formal: bool) -> bool:
	if starting_settlement_status(id,summary,formal)!="eligible": return false
	var before := _starting_snapshot()
	starting_settlements.append(id)
	if starting_settlements.size()>=4 and not starting_second_granted:
		starting_vouchers+=1
		starting_second_granted=true
	return _commit_starting(before)

func starting_settlement_status(id: String, summary: Dictionary, formal: bool) -> String:
	if not formal or id.is_empty(): return "ineligible"
	if starting_settlements.has(id): return "recorded"
	var reason:=str(summary.get("settlement_reason",""))
	var true_defeat:=reason=="defeat" and bool(summary.get("captain_dead",false))
	var true_victory:=reason=="victory" and bool(summary.get("campaign_clear",false))
	if not true_defeat and not true_victory: return "ineligible"
	return "eligible" if starting_ready else "save_failed"

func _starting_snapshot() -> Dictionary:
	return {"shards":shards,"starting_owned":starting_owned.duplicate(),"starting_equipped":starting_equipped,"starting_team":starting_team,"starting_vouchers":starting_vouchers,"starting_settlements":starting_settlements.duplicate(),"starting_second_granted":starting_second_granted}

func _commit_starting(before: Dictionary) -> bool:
	if not save_progress():
		for key in before: set(key,before[key])
		return false
	progress_changed.emit()
	return true

func _digest(bytes: PackedByteArray) -> String:
	var context:=HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty(): context.update(bytes)
	return context.finish().hex_encode()

func _write_verified(path: String, bytes: PackedByteArray) -> bool:
	var stream:=FileAccess.open(path,FileAccess.WRITE)
	if stream==null:return false
	stream.store_buffer(bytes)
	stream.flush()
	var error:=stream.get_error()
	stream.close()
	return error==OK and FileAccess.get_file_as_bytes(path)==bytes

func _queue_save_failure() -> void:
	GameManager.announce("進度還沒存起來。手機空間可能不夠，清出一些再繼續玩。")

func _remove_owned(path: String) -> void:
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)

func _clear_transaction() -> void:
	_remove_owned(save_path+".r3-journal")
	_remove_owned(save_path+".r3-backup")
	var directory:=DirAccess.open(save_path.get_base_dir())
	if directory!=null:
		for name in directory.get_files():
			if name.begins_with(save_path.get_file()+".r3-temp-"):
				_remove_owned(save_path.get_base_dir().path_join(name))

func _recover_transaction() -> bool:
	var journal_path:=save_path+".r3-journal"
	var backup_path:=save_path+".r3-backup"
	if not FileAccess.file_exists(journal_path):
		# A crash during temp/backup preparation cannot have removed the target.
		if FileAccess.file_exists(backup_path) and not FileAccess.file_exists(save_path): return false
		_clear_transaction()
		return true
	var parser:=JSON.new()
	var parsed:=parser.parse(FileAccess.get_file_as_string(journal_path))
	var record: Variant=parser.data if parsed==OK else null
	if not record is Dictionary:
		if not FileAccess.file_exists(save_path) and not FileAccess.file_exists(backup_path):
			_clear_transaction()
			return true # Interrupted first journal write; no prior target existed.
		if FileAccess.file_exists(save_path) and FileAccess.file_exists(backup_path) and FileAccess.get_file_as_bytes(save_path)==FileAccess.get_file_as_bytes(backup_path):
			_clear_transaction()
			return true
		return false
	var current: String=_digest(FileAccess.get_file_as_bytes(save_path)) if FileAccess.file_exists(save_path) else ""
	if current!="" and (current==str(record.get("new","")) or current==str(record.get("old",""))):
		_clear_transaction()
		return true
	if str(record.get("old",""))=="" and not FileAccess.file_exists(save_path):
		_clear_transaction()
		return true # Interrupted first save; the free choice remains unspent.
	if FileAccess.file_exists(backup_path):
		var bytes:=FileAccess.get_file_as_bytes(backup_path)
		if OS.is_debug_build() and preload("res://scripts/services/qa_bridge.gd").qa_active() and debug_save_fault=="recovery_failure":return false
		if _digest(bytes)==str(record.get("old","")) and _write_verified(save_path,bytes):
			_clear_transaction()
			return true
	return false # Keep the verified recovery data and block further transactions.

func _save_verified_transaction(config: ConfigFile) -> bool:
	var expected:=config.encode_to_text().to_utf8_buffer()
	var temporary:=save_path+".r3-temp-%d" % Time.get_ticks_usec()
	var backup:=save_path+".r3-backup"
	var journal:=save_path+".r3-journal"
	var fault:=debug_save_fault if OS.is_debug_build() and preload("res://scripts/services/qa_bridge.gd").qa_active() else ""
	if debug_save_fault_remaining>0:
		debug_save_fault_remaining-=1
		if debug_save_fault_remaining==0: debug_save_fault=""
	var written:=expected
	if fault=="valid_prefix":
		# A legal ConfigFile prefix still lacks the complete intended payload.
		written="[echo]\nshards=1\n".to_utf8_buffer()
	if not _write_verified(temporary,written) or FileAccess.get_file_as_bytes(temporary)!=expected:
		_remove_owned(temporary)
		_queue_save_failure()
		return false
	var check:=ConfigFile.new()
	if check.parse(FileAccess.get_file_as_string(temporary))!=OK:
		_remove_owned(temporary)
		_queue_save_failure()
		return false
	var existed:=FileAccess.file_exists(save_path)
	var original:=FileAccess.get_file_as_bytes(save_path) if existed else PackedByteArray()
	if existed and not _write_verified(backup,original):
		_remove_owned(temporary)
		_remove_owned(backup)
		_queue_save_failure()
		return false
	var record:={"old":_digest(original) if existed else "","new":_digest(expected)}
	if fault=="interrupt_during_journal":
		_write_verified(journal,"{".to_utf8_buffer())
		starting_ready=false
		return false
	if not _write_verified(journal,JSON.stringify(record).to_utf8_buffer()):
		_clear_transaction()
		_queue_save_failure()
		return false
	if fault=="interrupt_before_replace":
		starting_ready=false
		return false # Deliberately retain journal/temp only in the controlled QA case.
	var result:=OK
	if fault in ["replace_after_remove","interrupt_after_remove"]:
		_remove_owned(save_path)
		result=ERR_CANT_CREATE
		if fault=="interrupt_after_remove":
			starting_ready=false
			return false
	else:
		# Godot Windows rename removes an existing destination before moving.
		# The verified journal/old bytes make that failure window recoverable.
		result=DirAccess.rename_absolute(temporary,save_path)
	if result==OK and FileAccess.get_file_as_bytes(save_path)==expected:
		if fault!="interrupt_after_install": _clear_transaction()
		_mirror_web_storage_write(config.encode_to_text())
		return true
	var restored:=not existed and not FileAccess.file_exists(save_path)
	if existed:
		restored=(FileAccess.file_exists(save_path) and FileAccess.get_file_as_bytes(save_path)==original) or _write_verified(save_path,original)
	_remove_owned(temporary)
	if restored: _clear_transaction()
	else: starting_ready=false
	_queue_save_failure()
	return false


func gacha_quote(count: int, pool_filter: String = "all") -> Dictionary:
	var quote := {"ok":false, "tickets":0, "shards":0, "label":"請選擇卡池"}
	if count not in [1,10]:
		return quote
	if pool_filter == "ad_limited":
		quote.label = "看廣告或用限定券"
		return quote
	if pool_filter not in ["all","relic","gear","skill","follower","pet_junk","abyss","celestial"]:
		return quote
	if pool_filter in ["abyss","celestial"]:
		quote.tickets = count
		quote.label = "契約券 ×%d（限券）" % count
		quote.ok = summon_tickets >= count
		return quote
	var tickets := clampi(summon_tickets,0,count)
	# In a mixed ten-pull each remaining slot gets the same ten-pull discount.
	var unit := int(GACHA.TEN_SHARD_COST / 10.0) if count == 10 else GACHA.SINGLE_SHARD_COST
	var cost := (count-tickets)*unit
	quote.tickets = tickets
	quote.shards = cost
	quote.ok = shards >= cost
	quote.label = "契約券 ×%d" % tickets if cost == 0 else ("券×%d＋殘響 %d" % [tickets,cost] if tickets else "殘響 %d" % cost)
	return quote


func can_pull_gacha(count: int, pool_filter: String = "all") -> bool:
	return bool(gacha_quote(count,pool_filter).ok)


func gacha_cost_text(count: int, pool_filter: String = "all") -> String:
	return str(gacha_quote(count,pool_filter).label)


func pull_gacha(count: int, rng: RandomNumberGenerator = null, pool_filter: String = "all") -> Dictionary:
	return _roll_standard(count, rng, pool_filter, false)


func series_done_today() -> bool:
	_sync_ad_daily_window()
	return not series_claimed.is_empty() and series_claimed >= ad_rewards_today_date


func watch_series_ad() -> void:
	if series_busy or series_step >= SERIES_ADS or series_done_today():
		return
	if series_unsaved:
		retry_series_save()
		return
	if not AD_REWARDS.may_watch(get_tree(), "series_ten"):
		series_notice = AD_REWARDS.FIRST_BATTLE
		series_updated.emit()
		return
	var ads := get_node_or_null("/root/AdMobService")
	if ads == null or not ads.is_native_mobile_enabled():
		series_notice = "請在手機 App 觀看獎勵廣告。"
		series_updated.emit()
		return
	var ticket := _begin_series_ad()
	if ticket == 0:
		return
	# Native callbacks belong to this autoload, not the transient summon UI.
	# A Web countdown or an ad dismissal cannot issue this reward.
	if not ads.show_rewarded("series_ten", _earn_series.bind(ticket), _close_series.bind(ticket)):
		_close_series(ticket)


func _begin_series_ad() -> int:
	if series_busy or series_unsaved or series_step >= SERIES_ADS or series_done_today():
		return 0
	_series_serial += 1
	_series_earned = false
	series_busy = true
	series_notice = "正在準備廣告…"
	series_updated.emit()
	return _series_serial


func _earn_series(offer: String, ticket: int) -> void:
	if offer != "series_ten" or not series_busy or ticket != _series_serial or _series_earned:
		return
	_series_earned = true
	_sync_ad_daily_window()
	series_step += 1
	ad_watch_today_total += 1
	ad_rewards_claimed += 1
	series_unsaved = true
	retry_series_save()


func retry_series_save() -> void:
	if not series_unsaved:
		return
	series_unsaved = not save_progress()
	if series_unsaved:
		series_notice = "尚未存好，請重試儲存。這支不用重看。"
	else:
		series_notice = "已完成 %d / %d 支。" % [series_step, SERIES_ADS]
		progress_changed.emit()
	series_updated.emit()


func _close_series(ticket: int) -> void:
	if ticket != _series_serial or not series_busy:
		return
	series_busy = false
	if not _series_earned:
		series_notice = "未收到觀看完成通知，進度不變。可以稍後再試。"
	series_updated.emit()


func claim_series(rng: RandomNumberGenerator = null) -> Dictionary:
	return _roll_standard(10 * SERIES_BATCHES, rng, "all", true)


func limited_ad_pending() -> bool:
	return _limited_retry_seed!=null

func request_limited_summon(done:Callable) -> void:
	if limited_ad_busy:return
	if limited_ad_pending():
		var retried:=_credit_limited_summon()
		if done.is_valid():done.call(retried)
		return
	var token:=_begin_limited_summon()
	if token==0:
		if done.is_valid():done.call({"ok":false,"reason":"unavailable"})
		return
	AD_REWARDS.request_rewarded_ad(get_tree(),"ad_limited_pull",_earn_limited_summon.bind(token),_close_limited_summon.bind(token,done))

func _begin_limited_summon() -> int:
	if limited_ad_busy or limited_ad_pending() or armory.blocked or armory.busy or remaining_ad_quota("gacha_limited")<=0:
		return 0
	_limited_serial+=1
	limited_ad_busy=true
	_limited_earned=false
	_limited_result={}
	return _limited_serial

func _earn_limited_summon(offer:String,token:int) -> void:
	if offer!="ad_limited_pull" or token!=_limited_serial or not limited_ad_busy or _limited_earned:return
	_limited_earned=true
	var random:=RandomNumberGenerator.new()
	random.randomize()
	_limited_retry_seed=random.seed
	_limited_result=_credit_limited_summon()

func _credit_limited_summon() -> Dictionary:
	if not limited_ad_pending():return {"ok":false,"reason":"not_earned"}
	var rng:=RandomNumberGenerator.new()
	var earned_seed:int=_limited_retry_seed
	rng.seed=earned_seed
	# Clear the pending token before a successful write emits progress_changed.
	_limited_retry_seed=null
	var result:=pull_ad_limited_gacha(1,rng,true)
	if not result.ok:_limited_retry_seed=earned_seed
	return result

func _close_limited_summon(token:int,done:Callable) -> void:
	if token!=_limited_serial or not limited_ad_busy:return
	limited_ad_busy=false
	var result:=_limited_result if _limited_earned else {"ok":false,"reason":"not_earned"}
	_limited_result={}
	if done.is_valid():done.call(result)

func _save_summon_batch(results:Array,source:String,roll_state:int,series:bool=false) -> bool:
	# All gear receipts, bags, pity counters and costs share the same commit.
	var previous:Dictionary=armory.state
	var staged:=SUMMON_PRIZES.stage(armory,results,source,gacha_total_pulls,roll_state)
	if not staged.ok:return false
	if not staged.draft.is_empty():armory.state=staged.draft
	if series:series_last=results.duplicate(true)
	if save_progress():return true
	armory.state=previous
	return false

func _roll_standard(count: int, rng: RandomNumberGenerator, pool_filter: String, series: bool) -> Dictionary:
	var out := {"ok": false, "results": [], "refund_shards": 0, "tickets_used": 0, "shards_used": 0}
	if series and (count != 10 * SERIES_BATCHES or pool_filter != "all" or series_step != SERIES_ADS or series_busy or series_unsaved or series_done_today()):
		out["reason"] = "series_not_ready"
		return out
	if pool_filter == "ad_limited":
		out["reason"] = "ad_only"
		return out
	if pool_filter in ["abyss", "celestial"] and summon_tickets < count:
		out["reason"] = "tickets_only"
		return out
	if not series and not can_pull_gacha(count, pool_filter):
		return out
	var quote := {"tickets":0,"shards":0} if series else gacha_quote(count,pool_filter)
	var tickets_used := int(quote.tickets)
	var shards_used := int(quote.shards)
	var gen := rng
	if gen == null:
		gen = RandomNumberGenerator.new()
		gen.randomize()
	var before := {
		"shard_pity_sr":shard_pity_sr, "bounty_progress":bounty_progress.duplicate(true),
		"series_step": series_step, "series_claimed": series_claimed, "series_last": series_last,
		"shards": shards, "lifetime_shards": lifetime_shards, "summon_tickets": summon_tickets,
		"gacha_pity_sr": gacha_pity_sr, "gacha_pity_ssr": gacha_pity_ssr, "gacha_total_pulls": gacha_total_pulls,
		"relic_levels": relic_levels.duplicate(true), "relic_equipped": relic_equipped.duplicate(),
		"gacha_followers_equipped": gacha_followers_equipped.duplicate(),
		"gacha_skills_equipped": gacha_skills_equipped.duplicate(),
		"gacha_gear_equipped": gacha_gear_equipped.duplicate(),
	}
	summon_tickets -= tickets_used
	shards -= shards_used
	var roll_state:=gen.state
	var results: Array[Dictionary] = []
	var refund := 0
	for _i in range(count):
		var is_abyss := pool_filter == "abyss"
		var is_celestial := pool_filter == "celestial"
		var pull_by_shards := (_i >= tickets_used) and shards_used > 0
		var rarity := ""
		if is_celestial:
			if gen.randi_range(1, 100) <= ELEMENTAL_SSS.SSS_RATE_IN_SPECIAL_POOL:
				rarity = "SSS"
			else:
				rarity = CELESTIAL_GACHA.roll_rarity(gacha_pity_sr, gacha_pity_ssr, gen)
		elif is_abyss:
			if gen.randi_range(1, 100) <= ELEMENTAL_SSS.SSS_RATE_IN_SPECIAL_POOL:
				rarity = "SSS"
			else:
				rarity = ABYSS_GACHA.roll_rarity(gacha_pity_sr, gacha_pity_ssr, gen)
		elif pull_by_shards:
			rarity = GACHA.roll_shard_rarity(shard_pity_sr, 0, gen)
		else:
			rarity = GACHA.roll_rarity(gacha_pity_sr, gacha_pity_ssr, gen)
		if pull_by_shards:
			shard_pity_sr = 0 if rarity in ["SSR","SR"] else shard_pity_sr + 1
		elif rarity in ["SSS","SSR"]:
			gacha_pity_sr = 0
			gacha_pity_ssr = 0
		else:
			gacha_pity_sr = 0 if rarity == "SR" else gacha_pity_sr+1
			gacha_pity_ssr += 1
		var effective_filter := "relic" if (pool_filter == "all" and gacha_total_pulls == 0) else pool_filter
		gacha_total_pulls += 1
		var raw_pool: Array[Dictionary] = []
		if rarity == "SSS" and is_celestial:
			raw_pool = ELEMENTAL_SSS.all_light_sss()
		elif rarity == "SSS" and is_abyss:
			raw_pool = ELEMENTAL_SSS.all_dark_sss()
		else:
			raw_pool = CELESTIAL_GACHA.by_rarity(rarity) if is_celestial else (ABYSS_GACHA.by_rarity(rarity) if is_abyss else GACHA.standard_pool_by_rarity(rarity))
		var pool: Array[Dictionary] = []
		if not is_abyss and not is_celestial and effective_filter != "all":
			for cand in raw_pool:
				if str(cand.get("category", "relic")) == effective_filter or (effective_filter == "pet_junk" and str(cand.get("sub_category","")) == "pet_junk"):
					pool.append(cand)
		if pool.is_empty():
			pool = raw_pool
		# Preserve the rarity roll while avoiding a max-star copy when a usable card exists.
		var usable: Array[Dictionary] = []
		for item in pool:
			if int(relic_levels.get(str(item.id),0)) < GACHA.MAX_STAR:
				usable.append(item)
		if not usable.is_empty():
			pool = usable
		if pool.is_empty():
			for key in before:
				set(key,before[key])
			out["reason"] = "empty_pool"
			return out
		var picked: Dictionary = pool[gen.randi_range(0, pool.size() - 1)]
		var rid := str(picked.id)
		var cat := str(picked.get("category", "relic"))
		var old_lv := int(relic_levels.get(rid, 0))
		var is_new := old_lv == 0
		var new_lv := mini(GACHA.MAX_STAR, old_lv + 1)
		relic_levels[rid] = new_lv
		var dup_refund := 0
		if not is_new:
			dup_refund = int(GACHA.DUPLICATE_REFUND.get(rarity, 8))
			refund += dup_refund
		elif cat != "trash" and cat != "pet_junk":
			_equip_new_draw_if_free(picked, cat)
		var cat_lbl := "小廢物寵物" if str(picked.get("sub_category", "")) == "pet_junk" else GACHA.category_label(cat)
		results.append({
			"id": rid,
			"category": cat,
			"sub_category": str(picked.get("sub_category", "")),
			"category_label": cat_lbl,
			"name": str(picked.name),
			"rarity": rarity,
			"is_new": is_new,
			"level": new_lv,
			"refund": dup_refund,
			"desc": str(picked.desc),
		})
	shards += refund
	lifetime_shards += refund
	_add_bounty_progress_raw("gacha_pulls", count)
	if series:
		# Save all rewards, duplicate refunds, pity and the claim in one write.
		series_step = 0
		series_claimed = ad_rewards_today_date
	if not _save_summon_batch(results,"series" if series else pool_filter,roll_state,series):
		for k in before:
			set(k, before[k])
		gen.state=roll_state
		out["reason"]="save_failed"
		if series:
			series_notice = "儲存失敗。三支進度保留，請重新領取。"
			series_updated.emit()
		return out
	progress_changed.emit()
	if series:
		series_notice = "已收下全部獎勵。"
		series_updated.emit()
	out["ok"] = true
	out["results"] = results
	out["refund_shards"] = refund
	out["tickets_used"] = tickets_used
	out["shards_used"] = shards_used
	return out


func pull_ad_limited_gacha(count: int = 1, rng: RandomNumberGenerator = null, grant_via_ad: bool = false) -> Dictionary:
	var out := {"ok": false, "results": [], "refund_shards": 0, "ad_tokens_left": ad_summon_tokens}
	if count < 1 or count > 10 or (grant_via_ad and count != 1):
		return out
	_sync_ad_daily_window()
	if grant_via_ad:
		if remaining_ad_quota("gacha_limited") < count:
			out["reason"] = "daily_cap"
			return out
	else:
		if ad_summon_tokens < count:
			out["reason"] = "need_ad_token"
			return out
	var gen := rng
	if gen == null:
		gen = RandomNumberGenerator.new()
		gen.randomize()
	var before := {
		"shard_pity_sr":shard_pity_sr, "bounty_progress":bounty_progress.duplicate(true),
		"shards": shards, "lifetime_shards": lifetime_shards,
		"ad_summon_tokens": ad_summon_tokens, "ad_limited_pity_ssr": ad_limited_pity_ssr,
		"ad_rewards_claimed": ad_rewards_claimed, "ad_rewards_today_count": ad_rewards_today_count,
		"ad_channel_today_counts": ad_channel_today_counts.duplicate(true),
		"ad_watch_today_total": ad_watch_today_total,
		"gacha_total_pulls": gacha_total_pulls,
		"relic_levels": relic_levels.duplicate(true), "relic_equipped": relic_equipped.duplicate(),
		"gacha_followers_equipped": gacha_followers_equipped.duplicate(),
		"gacha_skills_equipped": gacha_skills_equipped.duplicate(),
		"gacha_gear_equipped": gacha_gear_equipped.duplicate(),
	}
	if grant_via_ad:
		ad_rewards_claimed += count
		ad_channel_today_counts["gacha_limited"] = int(ad_channel_today_counts.get("gacha_limited", 0)) + count
		ad_watch_today_total += count
	else:
		ad_summon_tokens -= count
	var roll_state:=gen.state
	var results: Array[Dictionary] = []
	var refund := 0
	var exclusive_pool := PET_JUNK_AD.all_ad_exclusive()
	var sr_pool := GACHA.by_rarity("SR")
	var r_pet_pool := PET_JUNK_AD.junk_pets_by_rarity("R")
	for _i in range(count):
		var rarity := PET_JUNK_AD.roll_ad_limited_rarity(ad_limited_pity_ssr, gen)
		if rarity == "SSR":
			ad_limited_pity_ssr = 0
		else:
			ad_limited_pity_ssr += 1
		gacha_total_pulls += 1
		var pool: Array[Dictionary] = exclusive_pool if rarity == "SSR" else (sr_pool if rarity == "SR" else r_pet_pool)
		if pool.is_empty():
			pool = exclusive_pool
		# Preserve the rarity roll while avoiding a max-star copy when a usable card exists.
		var usable: Array[Dictionary] = []
		for item in pool:
			if int(relic_levels.get(str(item.id),0)) < GACHA.MAX_STAR:
				usable.append(item)
		if not usable.is_empty():
			pool = usable
		if pool.is_empty():
			for key in before:
				set(key,before[key])
			out["reason"] = "empty_pool"
			return out
		var picked: Dictionary = pool[gen.randi_range(0, pool.size() - 1)]
		var rid := str(picked.id)
		var cat := str(picked.get("category", "relic"))
		var old_lv := int(relic_levels.get(rid, 0))
		var is_new := old_lv == 0
		var new_lv := mini(GACHA.MAX_STAR, old_lv + 1)
		relic_levels[rid] = new_lv
		var dup_refund := 0
		if not is_new:
			dup_refund = int(GACHA.DUPLICATE_REFUND.get(rarity, 16))
			refund += dup_refund
		elif cat != "trash" and cat != "pet_junk":
			_equip_new_draw_if_free(picked, cat)
		results.append({
			"id": rid,
			"category": cat,
			"category_label": GACHA.category_label(cat),
			"name": str(picked.name),
			"rarity": rarity,
			"is_new": is_new,
			"level": new_lv,
			"refund": dup_refund,
			"desc": str(picked.desc),
			"ad_exclusive": bool(picked.get("ad_exclusive", false)),
		})
	shards += refund
	lifetime_shards += refund
	_add_bounty_progress_raw("gacha_pulls", count)
	if not _save_summon_batch(results,"rewarded" if grant_via_ad else "limited",roll_state):
		for k in before:
			set(k, before[k])
		gen.state=roll_state
		out["reason"]="save_failed"
		return out
	progress_changed.emit()
	out["ok"] = true
	out["results"] = results
	out["refund_shards"] = refund
	out["ad_tokens_left"] = ad_summon_tokens
	out["remaining_today"] = remaining_ad_quota("gacha_limited")
	out["ad_watch_today_total"] = ad_watch_today_total
	return out


func get_pet_junk_and_ad_summary() -> Dictionary:
	var junk_owned := 0
	var junk_all := PET_JUNK_AD.all_junk_pets()
	for it in junk_all:
		if int(relic_levels.get(str(it.id), 0)) > 0:
			junk_owned += 1
	var ad_owned := 0
	var ad_all := PET_JUNK_AD.all_ad_exclusive()
	for it in ad_all:
		if int(relic_levels.get(str(it.id), 0)) > 0:
			ad_owned += 1
	var grand_owned := 0
	var grand_all := GACHA.all_338_codex_items()
	for it in grand_all:
		if int(relic_levels.get(str(it.id), 0)) > 0:
			grand_owned += 1
	return {
		"junk_pets_owned": junk_owned,
		"junk_pets_total": junk_all.size(),
		"ad_limited_owned": ad_owned,
		"ad_limited_total": ad_all.size(),
		"grand_owned": grand_owned,
		"grand_total": grand_all.size(),
	}


func get_elemental_sss_summary() -> Dictionary:
	var dark_owned := 0
	for it in ELEMENTAL_SSS.all_dark_sss():
		if int(relic_levels.get(str(it.id), 0)) > 0:
			dark_owned += 1
	var light_owned := 0
	for it in ELEMENTAL_SSS.all_light_sss():
		if int(relic_levels.get(str(it.id), 0)) > 0:
			light_owned += 1
	return {
		"dark_owned": dark_owned,
		"dark_total": ELEMENTAL_SSS.DARK_SSS.size(),
		"light_owned": light_owned,
		"light_total": ELEMENTAL_SSS.LIGHT_SSS.size(),
		"total_owned": dark_owned + light_owned,
		"total": ELEMENTAL_SSS.DARK_SSS.size() + ELEMENTAL_SSS.LIGHT_SSS.size(),
	}


func get_equipped_sss_extra_skills() -> Array[Dictionary]:
	var skills: Array[Dictionary] = []
	for arr in [relic_equipped, gacha_followers_equipped, gacha_skills_equipped, gacha_gear_equipped]:
		for rid_v in arr:
			var rid := str(rid_v)
			var def := ELEMENTAL_SSS.item_by_id(rid)
			if not def.is_empty() and str(def.get("extra_skill_id", "")) != "":
				skills.append({
					"id": str(def.extra_skill_id),
					"name": str(def.extra_skill_name),
					"element": str(def.element),
					"cd": float(def.get("extra_skill_cd", 5.5)),
					"radius": float(def.get("extra_skill_radius", 250.0)),
					"dmg": float(def.get("extra_skill_dmg", 130.0)) * GACHA.star_scale(_active_item_level(rid)),
					"heal": float(def.get("extra_skill_heal", 0.0)),
				})
	return skills


func record_elemental_stage_clear(elem_id: String, kills: int = 0) -> Dictionary:
	var edef := ELEMENTAL_STAGE.stage_by_id(elem_id)
	var eid := str(edef.id)
	var prev := int(elemental_clears.get(eid, 0))
	var first_clear := prev == 0
	var sr := int(edef.shards) + (150 if first_clear else 0)
	var tr := int(edef.tickets) + (2 if first_clear else 0)
	var cr := int(edef.cores) + (1 if first_clear else 0)
	var xp := int(edef.season_xp)
	elemental_clears[eid] = prev + 1
	if not unlocked_titles.has("title_elemental_walker"):
		unlocked_titles.append("title_elemental_walker")
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += xp
	if not save_progress():
		elemental_clears[eid] = prev
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		season_xp -= xp
		return {"ok": false}
	progress_changed.emit()
	return {
		"ok": true,
		"id": eid,
		"name": str(edef.name),
		"first_clear": first_clear,
		"clears": prev + 1,
		"kills": kills,
		"shards": sr,
		"tickets": tr,
		"cores": cr,
		"season_xp": xp,
	}


func record_boss_rush_clear(tier_id: String, kills: int = 0) -> Dictionary:
	var tdef := BOSS_RUSH.tier_by_id(tier_id)
	var tid := str(tdef.id)
	var prev := int(boss_rush_clears.get(tid, 0))
	var first_clear := prev == 0
	var sr := int(tdef.shards) + (250 if first_clear else 0)
	var tr := int(tdef.tickets) + (2 if first_clear else 0)
	var cr := int(tdef.cores) + (2 if first_clear else 0)
	var xp := int(tdef.season_xp)
	var utitle := str(tdef.get("unlock_title", ""))
	var newly_unlocked_title := utitle != "" and not unlocked_titles.has(utitle)
	boss_rush_clears[tid] = prev + 1
	if newly_unlocked_title:
		unlocked_titles.append(utitle)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += xp
	if not save_progress():
		boss_rush_clears[tid] = prev
		if newly_unlocked_title:
			unlocked_titles.erase(utitle)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		season_xp -= xp
		return {"ok": false}
	progress_changed.emit()
	return {
		"ok": true,
		"id": tid,
		"name": str(tdef.name),
		"first_clear": first_clear,
		"clears": prev + 1,
		"kills": kills,
		"shards": sr,
		"tickets": tr,
		"cores": cr,
		"season_xp": xp,
		"unlocked_title": utitle if newly_unlocked_title else "",
	}


func can_upgrade_elemental_totem(totem_id: String) -> bool:
	var tdef := ELEMENTAL_TOTEM.totem_by_id(totem_id)
	if tdef.is_empty():
		return false
	var lv := int(elemental_totem_levels.get(totem_id, 0))
	if lv >= ELEMENTAL_TOTEM.MAX_LEVEL:
		return false
	var cost := ELEMENTAL_TOTEM.upgrade_cost(lv)
	return shards >= int(cost.shards) and forge_cores >= int(cost.cores)


func upgrade_elemental_totem(totem_id: String) -> Dictionary:
	if not can_upgrade_elemental_totem(totem_id):
		return {"ok": false}
	var lv := int(elemental_totem_levels.get(totem_id, 0))
	var cost := ELEMENTAL_TOTEM.upgrade_cost(lv)
	var sc := int(cost.shards)
	var cc := int(cost.cores)
	shards -= sc
	forge_cores -= cc
	elemental_totem_levels[totem_id] = lv + 1
	if not save_progress():
		shards += sc
		forge_cores += cc
		elemental_totem_levels[totem_id] = lv
		return {"ok": false}
	progress_changed.emit()
	return {
		"ok": true,
		"id": totem_id,
		"level": lv + 1,
		"synergy_tier": ELEMENTAL_TOTEM.synergy_tier(elemental_totem_levels),
	}


func equip_title(title_id: String) -> bool:
	if title_id == "title_mythic_collector" and int(get_elemental_sss_summary().total_owned) > 0 and not unlocked_titles.has(title_id):
		unlocked_titles.append(title_id)
	if not unlocked_titles.has(title_id):
		return false
	equipped_title_id = title_id
	save_progress()
	progress_changed.emit()
	return true


# --- R77 (#1): Junk Pet Fusion Furnace (3-to-1) + Offline AFK Patrol ---
func count_fusable_junk_pets() -> int:
	var total := 0
	for it in PET_JUNK_AD.all_junk_pets():
		if _pet_reserved(it.id):continue
		total += int(relic_levels.get(str(it.id), 0))
	return total


func fuse_junk_pets() -> Dictionary:
	var candidates: Array[String] = []
	for it in PET_JUNK_AD.all_junk_pets():
		var iid := str(it.id)
		if _pet_reserved(iid):continue
		var lv := int(relic_levels.get(iid, 0))
		for _c in range(lv):
			candidates.append(iid)
			if candidates.size() >= PET_FUSION_AFK.FUSE_COST_PETS:
				break
		if candidates.size() >= PET_FUSION_AFK.FUSE_COST_PETS:
			break
	if candidates.size() < PET_FUSION_AFK.FUSE_COST_PETS:
		return {"ok": false, "reason": "not_enough_pets"}
	var prior_levels:=relic_levels.duplicate()
	var prior_fusions:=pet_fusions_done
	for cid in candidates:
		var cur := int(relic_levels.get(cid, 0))
		if cur <= 1:
			relic_levels.erase(cid)
		else:
			relic_levels[cid] = cur - 1
	pet_fusions_done = mini(PET_FUSION_AFK.MAX_FUSION_STACK, pet_fusions_done + 1)
	shards += PET_FUSION_AFK.FUSE_SHARDS_REWARD
	lifetime_shards += PET_FUSION_AFK.FUSE_SHARDS_REWARD
	summon_tickets += PET_FUSION_AFK.FUSE_TICKETS_REWARD
	if not save_progress():
		relic_levels=prior_levels
		pet_fusions_done=prior_fusions
		shards-=PET_FUSION_AFK.FUSE_SHARDS_REWARD
		lifetime_shards-=PET_FUSION_AFK.FUSE_SHARDS_REWARD
		summon_tickets-=PET_FUSION_AFK.FUSE_TICKETS_REWARD
		return {"ok":false,"reason":"save_failed"}
	progress_changed.emit()
	return {
		"ok": true,
		"shards": PET_FUSION_AFK.FUSE_SHARDS_REWARD,
		"tickets": PET_FUSION_AFK.FUSE_TICKETS_REWARD,
		"fusions_done": pet_fusions_done,
	}


func get_afk_patrol_preview() -> Dictionary:
	var now_u := int(Time.get_unix_time_from_system())
	if afk_last_claim_unix <= 0:
		afk_last_claim_unix = now_u - 1800
	var mins := maxi(0, int((now_u - afk_last_claim_unix) / 60))
	if mins <= 0:
		return {"minutes": 0, "shards": 0, "cores": 0, "season_xp": 0}
	var vlv := int(VILLAGE.compute_level(self).level)
	return PET_FUSION_AFK.afk_rewards_for_minutes(mins, vlv)


func claim_afk_patrol(double_via_ad: bool = false) -> Dictionary:
	var prev := get_afk_patrol_preview()
	var mult := 2 if double_via_ad else 1
	var sr := int(prev.shards) * mult
	var cr := int(prev.cores) * mult
	var xp := int(prev.season_xp) * mult
	if sr <= 0:
		return {"ok": false, "reason": "no_time"}
	if double_via_ad:
		if remaining_ad_quota("afk_2x") <= 0:
			return {"ok": false, "reason": "daily_cap"}
		_count_ad("afk_2x")
	afk_last_claim_unix = int(Time.get_unix_time_from_system())
	shards += sr
	lifetime_shards += sr
	forge_cores += cr
	season_xp += xp
	var saved := save_or_retry()
	progress_changed.emit()
	return {"ok": true, "shards": sr, "cores": cr, "season_xp": xp, "doubled": double_via_ad, "unsaved": not saved}


# --- R77 (#2): Boss Lucky Wheel + Super-Weapon Evolutions ---
func spin_boss_wheel(rng: RandomNumberGenerator = null) -> Dictionary:
	if boss_wheel_keys < 1:
		return {"ok": false, "reason": "no_keys"}
	var gen := rng
	if gen == null:
		gen = RandomNumberGenerator.new()
		gen.randomize()
	boss_wheel_keys -= 1
	var res := LUCKY_WHEEL_EVO.roll_wheel(gen)
	shards += int(res.shards)
	lifetime_shards += int(res.shards)
	summon_tickets += int(res.tickets)
	forge_cores += int(res.cores)
	ad_summon_tokens += int(res.ad_tokens)
	res["unsaved"] = not save_or_retry()
	progress_changed.emit()
	res["ok"] = true
	res["keys_left"] = boss_wheel_keys
	return res


func unlock_evolution(evo_id: String) -> Dictionary:
	var edef := LUCKY_WHEEL_EVO.evo_by_id(evo_id)
	if edef.is_empty() or unlocked_evolutions.has(evo_id):
		return {"ok": false}
	var sc := int(edef.cost_shards)
	var cc := int(edef.cost_cores)
	if shards < sc or forge_cores < cc:
		return {"ok": false, "reason": "insufficient"}
	shards -= sc
	forge_cores -= cc
	unlocked_evolutions.append(evo_id)
	save_progress()
	progress_changed.emit()
	return {"ok": true, "id": evo_id, "name": str(edef.name)}


# --- R77 (#3): Dual Rift Door God Blessings ---
func get_god_door_choices() -> Array[Dictionary]:
	return GOD_BLESSING.pick_two_doors(god_door_seed)


func choose_god_door(blessing_id: String, from_dungeon: bool = false) -> Dictionary:
	_sync_ad_daily_window()
	var bdef := GOD_BLESSING.blessing_by_id(blessing_id)
	if bdef.is_empty():
		return {"ok": false}
	if not from_dungeon and daily_god_door_count >= 1:
		return {"ok": false, "reason": "今日神門祝福已領，請進入深淵地城取得更多賜福"}
	active_god_blessing_id = blessing_id
	god_door_seed += 1
	if not from_dungeon:
		daily_god_door_count += 1
	var sr := int(bdef.get("instant_shards", 0)) if from_dungeon else 0
	var cr := int(bdef.get("instant_cores", 0)) if from_dungeon else 0
	shards += sr
	lifetime_shards += sr
	forge_cores += cr
	save_progress()
	progress_changed.emit()
	return {"ok": true, "id": blessing_id, "name": str(bdef.name), "shards": sr, "cores": cr}


# --- R77 (#4): Brotato Wave Tactical Shop ---
func buy_wave_shop_item(item_id: String) -> Dictionary:
	var def := WAVE_SHOP.item_by_id(item_id)
	if def.is_empty() or not wave_shop_shelf.has(item_id):
		return {"ok": false}
	var cur := int(wave_shop_owned.get(item_id, 0))
	if cur >= WAVE_SHOP.MAX_STACK or shards < int(def.cost):
		return {"ok": false}
	shards -= int(def.cost)
	wave_shop_owned[item_id] = cur + 1
	if not save_progress():
		shards += int(def.cost)
		if cur>0: wave_shop_owned[item_id]=cur
		else: wave_shop_owned.erase(item_id)
		return {"ok":false,"reason":"save"}
	progress_changed.emit()
	return {"ok": true, "id": item_id, "name": str(def.name), "stack": cur + 1}


func toggle_lock_wave_shop_item(item_id: String) -> void:
	if not wave_shop_shelf.has(item_id):return
	var previous := wave_shop_locked.duplicate()
	if wave_shop_locked.has(item_id):
		wave_shop_locked.erase(item_id)
	else:
		wave_shop_locked.append(item_id)
	if not save_progress():
		wave_shop_locked.assign(previous)
		return
	progress_changed.emit()


func reroll_wave_shop(free_via_ad: bool = false, rng: RandomNumberGenerator = null) -> Dictionary:
	if not free_via_ad and shards < WAVE_SHOP.REROLL_SHARD_COST:
		return {"ok": false}
	if not free_via_ad:
		shards -= WAVE_SHOP.REROLL_SHARD_COST
	var gen := rng
	if gen == null:
		gen = RandomNumberGenerator.new()
		gen.randomize()
	var previous := wave_shop_shelf
	wave_shop_shelf = WAVE_SHOP.roll_shelf(gen, wave_shop_locked)
	if not save_progress():
		wave_shop_shelf=previous
		if not free_via_ad:
			shards+=WAVE_SHOP.REROLL_SHARD_COST
		return {"ok":false,"reason":"save"}
	progress_changed.emit()
	return {"ok": true, "shelf": wave_shop_shelf.duplicate()}


# --- R77 (#5): Slay the Spire 10-Floor Branching Board ---
func grant_spire_board_credit(count: int = 1) -> void:
	if count <= 0:
		return
	spire_board_credits = mini(30, spire_board_credits + count)
	save_progress()
	progress_changed.emit()


func grant_boss_wheel_key(count: int = 1) -> void:
	if count <= 0:
		return
	boss_wheel_keys = mini(99, boss_wheel_keys + count)
	save_progress()
	progress_changed.emit()


func advance_spire_board(branch: String) -> Dictionary:
	if spire_board_credits <= 0:
		return {"ok": false, "reason": "需通關主線或深淵地城獲得推進令"}
	var choices := SPIRE_BOARD.floor_choices(spire_board_floor)
	var picked: Dictionary = {}
	for c in choices:
		if str(c.branch) == branch:
			picked = c
			break
	if picked.is_empty():
		picked = choices[0]
	var sr := int(picked.shards)
	var tr := int(picked.tickets)
	var cr := int(picked.cores)
	var bf := float(picked.buff)
	spire_board_credits -= 1
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	var cleared_boss := spire_board_floor >= SPIRE_BOARD.MAX_FLOOR
	if cleared_boss:
		spire_board_clears += 1
		spire_board_floor = 1
		spire_board_buff = 0.0
		boss_wheel_keys += 1
	else:
		spire_board_floor += 1
		spire_board_buff = minf(0.8, spire_board_buff + bf)
	save_progress()
	progress_changed.emit()
	return {
		"ok": true,
		"label": str(picked.label),
		"shards": sr,
		"tickets": tr,
		"cores": cr,
		"next_floor": spire_board_floor,
		"cleared_boss": cleared_boss,
		"credits_left": spire_board_credits,
	}


# --- R79: Main Story Campaign & Vanguard Talent Tree ---
func record_story_chapter_clear(chapter_id: String, kills: int = 0) -> Dictionary:
	var ch := STORY_CAMPAIGN.chapter_by_id(chapter_id)
	var cid := str(ch.id)
	var first_clear := not story_chapter_rewards_claimed.has(cid)
	var sr := int(ch.shards) if first_clear else int(ch.shards / 3)
	var tr := int(ch.tickets) if first_clear else 1
	var cr := int(ch.cores) if first_clear else 1
	var at := int(ch.get("ad_tokens", 0)) if first_clear else 0
	if first_clear:
		story_chapter_rewards_claimed.append(cid)
	if not story_chapters_cleared.has(cid):
		story_chapters_cleared.append(cid)
	var linked_stage := STAGES.stage_id_for_chapter(cid)
	var stage_reward: Dictionary = {}
	if linked_stage != "":
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("mark_stage_cleared_from_story"):
			gm.mark_stage_cleared_from_story(cid)
		# Story clear also grants the linked stage first-clear reward (merged route, no reward eating).
		stage_reward = grant_stage_first_clear_reward(linked_stage)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	ad_summon_tokens += at
	save_progress()
	progress_changed.emit()
	return {
		"ok": true,
		"id": cid,
		"name": str(ch.name),
		"first_clear": first_clear,
		"kills": kills,
		"shards": sr,
		"tickets": tr,
		"cores": cr,
		"ad_tokens": at,
		"stage_reward": stage_reward,
	}


func can_upgrade_talent(talent_id: String) -> bool:
	var tdef := TALENT_TREE.talent_by_id(talent_id)
	if tdef.is_empty():
		return false
	var lv := int(talent_levels.get(talent_id, 0))
	if lv >= TALENT_TREE.MAX_LEVEL:
		return false
	return shards >= TALENT_TREE.upgrade_cost(talent_id, lv)


func upgrade_talent(talent_id: String) -> Dictionary:
	if not can_upgrade_talent(talent_id):
		return {"ok": false}
	var lv := int(talent_levels.get(talent_id, 0))
	var cost := TALENT_TREE.upgrade_cost(talent_id, lv)
	shards -= cost
	talent_levels[talent_id] = lv + 1
	save_progress()
	progress_changed.emit()
	return {"ok": true, "id": talent_id, "level": lv + 1, "cost": cost}


func upgrade_all_affordable_talents() -> Dictionary:
	var upgraded := 0
	var spent := 0
	for _step in range(60):
		var best_id := ""
		var best_cost := 999999999
		for tal in TALENT_TREE.all_talents():
			var tid := str(tal.id)
			if can_upgrade_talent(tid):
				var lv := int(talent_levels.get(tid, 0))
				var c := TALENT_TREE.upgrade_cost(tid, lv)
				if c < best_cost:
					best_cost = c
					best_id = tid
		if best_id == "":
			break
		var cur_lv := int(talent_levels.get(best_id, 0))
		shards -= best_cost
		talent_levels[best_id] = cur_lv + 1
		upgraded += 1
		spent += best_cost
	if upgraded > 0:
		save_progress()
		progress_changed.emit()
	return {"ok": upgraded > 0, "upgraded": upgraded, "shards_spent": spent}


func get_next_story_chapter() -> Dictionary:
	for ch in STORY_CAMPAIGN.all_chapters():
		var cid := str(ch.id)
		if STORY_CAMPAIGN.is_chapter_unlocked(cid, story_chapters_cleared) and not story_chapters_cleared.has(cid):
			return ch
	return {}


# --- R83: Side-Scrolling Outpost Village NPC Quests ---
func mark_village_npc_talked(npc_id: String) -> void:
	if npc_id == "" or village_npc_talked.has(npc_id):
		return
	village_npc_talked.append(npc_id)
	save_progress()


func is_village_npc_quest_ready(quest_id: String) -> bool:
	if village_npc_quests_claimed.has(quest_id):
		return false
	var q := VILLAGE_NPC.quest_by_id(quest_id)
	if q.is_empty():
		return false
	match str(q.get("condition", "")):
		"talk_chief":
			return village_npc_talked.has("npc_chief")
		"pulls_1":
			return gacha_total_pulls >= 1
		"talent_1":
			var tot_lv := 0
			for v in talent_levels.values():
				tot_lv += int(v)
			return tot_lv >= 1
		"runs_or_story_1":
			return total_lifetime_kills >= 1 or not story_chapters_cleared.is_empty()
		"kills_20":
			return total_lifetime_kills >= 20
		_:
			return false


func claim_village_npc_quest(quest_id: String) -> Dictionary:
	if not is_village_npc_quest_ready(quest_id):
		return {"ok": false}
	var q := VILLAGE_NPC.quest_by_id(quest_id)
	var sr := int(q.get("shards", 0))
	var tr := int(q.get("tickets", 0))
	var cr := int(q.get("cores", 0))
	village_npc_quests_claimed.append(quest_id)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	save_progress()
	progress_changed.emit()
	return {"ok": true, "id": quest_id, "shards": sr, "tickets": tr, "cores": cr}


# --- R87: Story-Linked Village Campfire Buffs & Story Side-Quests ---
func select_campfire_buff(buff_id: String) -> Dictionary:
	if not VILLAGE_STORY.is_campfire_buff_unlocked(buff_id, story_chapters_cleared):
		return {"ok": false, "reason": "locked"}
	active_campfire_buff = buff_id
	save_progress()
	progress_changed.emit()
	return {"ok": true, "buff": VILLAGE_STORY.campfire_buff_by_id(buff_id)}


func get_active_campfire_buff_def() -> Dictionary:
	if active_campfire_buff == "":
		return {}
	if not VILLAGE_STORY.is_campfire_buff_unlocked(active_campfire_buff, story_chapters_cleared):
		return {}
	return VILLAGE_STORY.campfire_buff_by_id(active_campfire_buff)


func is_story_side_quest_ready(sq_id: String) -> bool:
	if story_side_quests_claimed.has(sq_id):
		return false
	var sq := VILLAGE_STORY.side_quest_by_id(sq_id)
	if sq.is_empty():
		return false
	var req := str(sq.get("req_chapter", ""))
	return req == "" or story_chapters_cleared.has(req)


func claim_story_side_quest(sq_id: String) -> Dictionary:
	if not is_story_side_quest_ready(sq_id):
		return {"ok": false}
	var sq := VILLAGE_STORY.side_quest_by_id(sq_id)
	var sr := int(sq.get("shards", 0))
	var tr := int(sq.get("tickets", 0))
	var cr := int(sq.get("cores", 0))
	story_side_quests_claimed.append(sq_id)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	save_progress()
	progress_changed.emit()
	return {"ok": true, "id": sq_id, "shards": sr, "tickets": tr, "cores": cr}


# --- R88: Mid-Run Auto-Save & Resume Snapshot ---
func save_run_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	saved_run_snapshot = snap.duplicate(true)
	save_progress()


func has_saved_run() -> bool:
	return not saved_run_snapshot.is_empty() and int(saved_run_snapshot.get("level", 0)) >= 1 and str(saved_run_snapshot.get("stage_id", "")) != ""


func clear_run_snapshot() -> void:
	if saved_run_snapshot.is_empty():
		return
	saved_run_snapshot.clear()
	save_progress()


# --- R89: Elite Combat Challenge Bounties ---
# 只記數，跟著每 30 秒的自動存檔、暫停與切到背景時一起存。以前每次極限閃避都當場寫一次完整存檔，戰鬥會頓一下。
func record_perfect_dodge() -> void:
	perfect_dodges_total += 1


func record_combo_streak(streak: int) -> void:
	if streak > best_combo_streak:
		best_combo_streak = streak


func get_elite_bounty_progress(bid: String) -> int:
	var b := ELITE_BOUNTY.bounty_by_id(bid)
	if b.is_empty():
		return 0
	match str(b.get("metric", "")):
		"kills":
			return total_lifetime_kills
		"best_combo":
			return best_combo_streak
		"perfect_dodges":
			return perfect_dodges_total
		"story_clears":
			return story_chapters_cleared.size()
		"talent_total":
			var tot := 0
			for v in talent_levels.values():
				tot += int(v)
			return tot
		"npc_quests":
			return village_npc_quests_claimed.size() + story_side_quests_claimed.size()
		_:
			return 0


func is_elite_bounty_ready(bid: String) -> bool:
	if elite_bounties_claimed.has(bid):
		return false
	var b := ELITE_BOUNTY.bounty_by_id(bid)
	if b.is_empty():
		return false
	return get_elite_bounty_progress(bid) >= int(b.get("target", 1))


func claim_elite_bounty(bid: String) -> Dictionary:
	if not is_elite_bounty_ready(bid):
		return {"ok": false}
	var b := ELITE_BOUNTY.bounty_by_id(bid)
	var sr := int(b.get("shards", 0))
	var tr := int(b.get("tickets", 0))
	var cr := int(b.get("cores", 0))
	elite_bounties_claimed.append(bid)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	save_progress()
	progress_changed.emit()
	return {"ok": true, "id": bid, "shards": sr, "tickets": tr, "cores": cr}


# --- R90: Persistent Hero Level & XP Across Stage Transitions ---
func sync_hero_level(lv: int, cur_xp: int, req_xp: int) -> void:
	var next_lv := maxi(persistent_hero_level, maxi(1, lv))
	var changed := next_lv != persistent_hero_level or cur_xp != persistent_hero_xp or req_xp != persistent_hero_xp_required
	persistent_hero_level = next_lv
	persistent_hero_xp = maxi(0, cur_xp)
	persistent_hero_xp_required = maxi(24, req_xp)
	if changed:
		save_progress()


func _equip_array_for_category(cat: String) -> Array[String]:
	match cat:
		"follower":
			return gacha_followers_equipped
		"skill":
			return gacha_skills_equipped
		"gear":
			return gacha_gear_equipped
		_:
			return relic_equipped


func get_collection_summary() -> Dictionary:
	var all_items := GACHA.all_pool_items()
	var owned := 0
	var trash_owned := 0
	for item in all_items:
		var iid := str(item.id)
		if int(relic_levels.get(iid, 0)) > 0:
			owned += 1
			if str(item.get("category", "relic")) == "trash":
				trash_owned += 1
	return {"owned": owned, "total": all_items.size(), "trash_owned": trash_owned}


func _equip_new_draw_if_free(item: Dictionary, category: String) -> void:
	if PET_PARTY.is_card(str(item.id)):return
	var target := _equip_array_for_category(category)
	if target.size() >= GACHA.max_equipped_for(category) or target.has(item.id):
		return
	if category == "gear":
		if gear_loadout_locked() or armory.occupies(str(item.get("slot",""))):
			return
		for id in target:
			if GACHA.relic(id).get("slot") == item.get("slot"):
				return
	target.append(str(item.id))


func toggle_equip_relic(relic_id: String) -> bool:
	if PET_PARTY.is_card(relic_id):
		if pet_lineup().has(relic_id):return deploy_pet("",relic_id)
		return deploy_pet(relic_id)
	if int(relic_levels.get(relic_id, 0)) <= 0:
		return false
	var cat := GACHA.category_of(relic_id)
	if cat == "gear" and gear_loadout_locked():
		return false
	if cat == "trash" or cat == "pet_junk":
		return false
	var target := _equip_array_for_category(cat)
	var max_slots := GACHA.max_equipped_for(cat)
	var before := target.duplicate()
	var old_armory := armory.state
	if target.has(relic_id):
		target.erase(relic_id)
	else:
		if cat == "gear":
			var new_slot := str(GACHA.relic(relic_id).get("slot", ""))
			if new_slot != "":
				armory.release_slot(new_slot)
				for existing_id in target.duplicate():
					if str(GACHA.relic(str(existing_id)).get("slot", "")) == new_slot:
						target.erase(existing_id)
		if target.size() >= max_slots:
			target.remove_at(0)
		target.append(relic_id)
	if not save_progress():
		target.assign(before)
		armory.state=old_armory
		return false
	progress_changed.emit()
	return true


func _add_bounty_progress_raw(event_kind: String, delta: int) -> bool:
	if delta <= 0:
		return false
	var changed := false
	for b in BOUNTY.BOUNTIES:
		if str(b.event) != event_kind:
			continue
		var bid := str(b.id)
		if bool(bounty_claimed.get(bid, false)):
			continue
		var prev := int(bounty_progress.get(bid, 0))
		var next_val := mini(int(b.target), prev + delta)
		if next_val > prev:
			bounty_progress[bid] = next_val
			changed = true
	return changed


func record_bounty_event(event_kind: String, delta: int) -> bool:
	if not _add_bounty_progress_raw(event_kind, delta):
		return false
	save_progress()
	progress_changed.emit()
	return true


func get_bounty_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for b in BOUNTY.all_bounties():
		var bid := str(b.id)
		var prog := clampi(int(bounty_progress.get(bid, 0)), 0, int(b.target))
		var claimed := bool(bounty_claimed.get(bid, false))
		b["progress"] = prog
		b["claimed"] = claimed
		b["claimable"] = (not claimed) and prog >= int(b.target)
		rows.append(b)
	return rows


func claim_bounty(bounty_id: String) -> Dictionary:
	var b := BOUNTY.bounty(bounty_id)
	if b.is_empty() or bool(bounty_claimed.get(bounty_id, false)):
		return {"ok": false}
	if int(bounty_progress.get(bounty_id, 0)) < int(b.target):
		return {"ok": false}
	var sr := int(b.shard_reward)
	var tr := int(b.ticket_reward)
	bounty_claimed[bounty_id] = true
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	if not save_progress():
		bounty_claimed[bounty_id] = false
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		return {"ok": false}
	progress_changed.emit()
	return {"ok": true, "shards": sr, "tickets": tr}


func refresh_bounties() -> bool:
	_sync_ad_daily_window()
	if daily_bounty_refresh_count >= 1:
		return false
	var before := [daily_bounty_refresh_count, bounty_cycle, bounty_progress.duplicate(), bounty_claimed.duplicate()]
	daily_bounty_refresh_count += 1
	bounty_cycle += 1
	for b in BOUNTY.BOUNTIES:
		bounty_progress[str(b.id)] = 0
		bounty_claimed[str(b.id)] = false
	if not save_progress():
		daily_bounty_refresh_count = before[0]
		bounty_cycle = before[1]
		bounty_progress = before[2]
		bounty_claimed = before[3]
		return false
	progress_changed.emit()
	return true


func record_dungeon_floor_clear(floor_num: int, blessing_ids: Array = []) -> Dictionary:
	var fdef := DUNGEON.floor_def(floor_num)
	var bl := DUNGEON.aggregate_blessings(blessing_ids)
	var mult := get_shard_bonus_multiplier() + float(bl.get("shard_bonus", 0.0))
	var sr := int(round(float(int(fdef.shard_reward)) * mult))
	var tr := int(fdef.ticket_reward) + (int(bl.get("extra_ticket", 0)) if floor_num >= DUNGEON.MAX_FLOOR else 0)
	dungeon_best_floor = maxi(dungeon_best_floor, clampi(floor_num, 1, DUNGEON.MAX_FLOOR))
	if floor_num >= DUNGEON.MAX_FLOOR:
		dungeon_clears += 1
	var drop_info := _grant_special_drop_raw("dungeon_f3", 1) if floor_num >= DUNGEON.MAX_FLOOR else {}
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	_add_bounty_progress_raw("dungeon_floors", 1)
	save_progress()
	progress_changed.emit()
	return {"floor": floor_num, "shards": sr, "tickets": tr, "dropped_item": drop_info}


func record_bonus_stage_clear(kills: int) -> Dictionary:
	var sr := BONUS_STAGE.calculate_shards(kills, get_shard_bonus_multiplier())
	var tr := BONUS_STAGE.TICKET_REWARD
	bonus_clears += 1
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	_add_bounty_progress_raw("bonus_clears", 1)
	save_progress()
	progress_changed.emit()
	return {"shards": sr, "tickets": tr}


## R94.3B：新手 7 天登入禮還沒領完時，村莊每日簽到先停，每天只有登入禮一個領獎入口；
## 7 天領完後村莊簽到才開始（從第 1 日）。舊存檔已領的簽到天數照留，不扣回。
func daily_checkin_paused_for_newbie() -> bool:
	if not login_gift_complete():
		return true
	# 領第 7 天登入禮的那一天也只有登入禮一個入口，村莊簽到從隔天開始（一次領過 100 抽的舊存檔不受影響）。
	return not newbie_pack_claimed and login_gift_last_day >= 0 and login_gift_today() <= login_gift_last_day


func can_claim_daily_checkin(today: String = "") -> bool:
	if daily_checkin_paused_for_newbie():
		return false
	var day_str := today if today != "" else Time.get_date_string_from_system()
	return day_str > last_checkin_date


func claim_daily_checkin(today: String = "") -> Dictionary:
	if daily_checkin_paused_for_newbie():
		return {"ok": false, "reason": "newbie_gift"}
	var day_str := today if today != "" else Time.get_date_string_from_system()
	# 只有比上次晚的日子才能領。以前只比「是不是同一天」，把手機日期往回調再調回來就能一直領。
	if day_str <= last_checkin_date:
		return {"ok": false}
	var day_idx := DAILY_CHECKIN.next_day_index(daily_streak)
	var reward := DAILY_CHECKIN.day_reward(day_idx)
	var sr := int(reward.shards)
	var tr := int(reward.tickets)
	var cr := int(reward.cores)
	var prev_date := last_checkin_date
	var prev_streak := daily_streak
	var prev_total := total_checkins
	last_checkin_date = day_str
	daily_streak = day_idx
	total_checkins += 1
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	if not save_progress():
		last_checkin_date = prev_date
		daily_streak = prev_streak
		total_checkins = prev_total
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		return {"ok": false}
	progress_changed.emit()
	return {"ok": true, "day": day_idx, "name": str(reward.name), "shards": sr, "tickets": tr, "cores": cr}


func can_reforge_relic(relic_id: String) -> bool:
	if gear_loadout_locked() and (gacha_gear_equipped.has(relic_id) or pet_lineup().has(relic_id)):
		return false
	if int(relic_levels.get(relic_id, 0)) <= 0:
		return false
	return forge_cores >= RELIC_REFORGE.CORE_COST or shards >= RELIC_REFORGE.SHARD_COST


func reforge_relic(relic_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	if not can_reforge_relic(relic_id):
		return {"ok": false}
	var used_core := forge_cores >= RELIC_REFORGE.CORE_COST
	var prev_cores := forge_cores
	var prev_shards := shards
	var prev_affixes := relic_affixes.duplicate(true)
	if used_core:
		forge_cores -= RELIC_REFORGE.CORE_COST
	else:
		shards -= RELIC_REFORGE.SHARD_COST
	var rolled := RELIC_REFORGE.roll_affix(rng)
	relic_affixes[relic_id] = rolled
	relic_reforge_total += 1
	_add_bounty_progress_raw("relic_reforges", 1)
	if not save_progress():
		forge_cores = prev_cores
		shards = prev_shards
		relic_affixes = prev_affixes
		return {"ok": false}
	progress_changed.emit()
	return {"ok": true, "affix": rolled, "used_core": used_core}


func can_breakthrough() -> bool:
	var nxt := BREAKTHROUGH.next_tier(breakthrough_rank)
	if nxt.is_empty():
		return false
	return shards >= int(nxt.shard_cost) and forge_cores >= int(nxt.core_cost)


func perform_breakthrough() -> Dictionary:
	var nxt := BREAKTHROUGH.next_tier(breakthrough_rank)
	if nxt.is_empty() or not can_breakthrough():
		return {"ok": false}
	var sc := int(nxt.shard_cost)
	var cc := int(nxt.core_cost)
	shards -= sc
	forge_cores -= cc
	breakthrough_rank += 1
	if not save_progress():
		shards += sc
		forge_cores += cc
		breakthrough_rank -= 1
		return {"ok": false}
	progress_changed.emit()
	return {"ok": true, "rank": breakthrough_rank, "title": BREAKTHROUGH.current_title(breakthrough_rank)}


func record_world_boss_clear(boss_id: String, kills: int, elites: int) -> Dictionary:
	var res := WORLD_BOSS.evaluate_raid(boss_id, kills, elites, get_shard_bonus_multiplier())
	var bid := str(res.boss_id)
	var sr := int(res.shards)
	var tr := int(res.tickets)
	var cr := int(res.cores)
	var sc := int(res.score)
	world_boss_clears += 1
	if sc > int(world_boss_best_score.get(bid, 0)):
		world_boss_best_score[bid] = sc
		world_boss_best_rank[bid] = str(res.rank)
	var drop_lv := 2 if str(res.rank) == "S" else 1
	var drop_info := _grant_special_drop_raw(bid, drop_lv)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += 70
	_add_bounty_progress_raw("world_boss_clears", 1)
	save_progress()
	progress_changed.emit()
	res["dropped_item"] = drop_info
	return res


func record_spire_floor_clear(floor_num: int) -> Dictionary:
	var fdef := SPIRE_TOWER.floor_def(floor_num)
	var f := int(fdef.floor)
	var sr := int(round(float(int(fdef.shards)) * get_shard_bonus_multiplier()))
	var tr := int(fdef.tickets)
	var cr := int(fdef.cores)
	spire_best_floor = maxi(spire_best_floor, f)
	spire_clears += 1
	var drop_info := {}
	if f >= 30:
		drop_info = _grant_special_drop_raw("spire_f30", 1)
	elif f >= 15:
		drop_info = _grant_special_drop_raw("spire_f15", 1)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += 60
	save_progress()
	progress_changed.emit()
	return {"floor": f, "shards": sr, "tickets": tr, "cores": cr, "dropped_item": drop_info}


func get_equipped_skin() -> Dictionary:
	return SKINS.skin_def(skin_equipped)


func unlock_or_equip_skin(skin_id: String) -> Dictionary:
	var sdef := SKINS.skin_def(skin_id)
	var sid := str(sdef.id)
	if skins_owned.has(sid):
		skin_equipped = sid
		save_progress()
		progress_changed.emit()
		return {"ok": true, "action": "equipped", "skin": sdef}
	var cost := int(sdef.cost_shards)
	if shards < cost:
		return {"ok": false}
	shards -= cost
	skins_owned.append(sid)
	skin_equipped = sid
	if not save_progress():
		shards += cost
		skins_owned.erase(sid)
		skin_equipped = "skin_default"
		return {"ok": false}
	progress_changed.emit()
	return {"ok": true, "action": "unlocked", "skin": sdef}


func add_season_xp(amount: int) -> void:
	if amount <= 0:
		return
	season_xp += amount
	save_progress()
	progress_changed.emit()


func claim_season_tier(tier_num: int) -> Dictionary:
	var tdef := SEASON_TRIAL.tier_def(tier_num)
	if tdef.is_empty() or season_claimed_tiers.has(tier_num) or season_xp < int(tdef.xp):
		return {"ok": false}
	var sr := int(tdef.shards)
	var tr := int(tdef.tickets)
	var cr := int(tdef.cores)
	season_claimed_tiers.append(tier_num)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	if not save_progress():
		season_claimed_tiers.erase(tier_num)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		return {"ok": false}
	progress_changed.emit()
	return {"ok": true, "tier": tier_num, "shards": sr, "tickets": tr, "cores": cr}


func _sync_ad_daily_window() -> void:
	var today := Time.get_date_string_from_system()
	if ad_rewards_today_date == "" or today > ad_rewards_today_date:
		ad_rewards_today_date = today
		ad_rewards_today_count = 0
		ad_channel_today_counts.clear()
		ad_supply_today_ids.clear()
		ad_watch_today_total = 0
		ad_milestones_claimed_today.clear()
		daily_pvp_instant_count = 0
		daily_abyss_dispatch_count = 0
		daily_guild_strike_count = 0
		daily_god_door_count = 0
		daily_bounty_refresh_count = 0


func _campaign_clear_count() -> int:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.get("campaign_clears") is Array:
		return (gm.get("campaign_clears") as Array).size()
	return 0


func remaining_ad_quota(channel: String) -> int:
	_sync_ad_daily_window()
	return maxi(0, AD_REWARDS.channel_cap(channel) - int(ad_channel_today_counts.get(channel, 0)))


func remaining_supply_boxes_today() -> int:
	return remaining_ad_quota("supply_box")


func is_supply_box_claimed_today(offer_id: String) -> bool:
	_sync_ad_daily_window()
	return ad_supply_today_ids.has(AD_REWARDS.resolve_offer_id(offer_id))


func consume_ad_channel(channel: String) -> bool:
	if not AD_REWARDS.CHANNEL_CAPS.has(channel):
		return false
	_sync_ad_daily_window()
	if remaining_ad_quota(channel) <= 0:
		return false
	_count_ad(channel)
	save_or_retry()
	progress_changed.emit()
	return true


func _count_ad(channel: String) -> void:
	ad_channel_today_counts[channel] = int(ad_channel_today_counts.get(channel, 0)) + 1
	ad_watch_today_total += 1
	ad_rewards_claimed += 1
	if channel == "supply_box":
		ad_rewards_today_count += 1


func remaining_ad_rewards_today() -> int:
	_sync_ad_daily_window()
	return remaining_ad_quota("supply_box")


func consume_ad_quota() -> bool:
	return consume_ad_channel("supply_box")


func can_claim_daily_ad_milestone(target: int) -> bool:
	_sync_ad_daily_window()
	if ad_milestones_claimed_today.has(target):
		return false
	if AD_REWARDS.milestone_def(target).is_empty():
		return false
	return ad_watch_today_total >= target


func ready_ad_milestone_count() -> int:
	_sync_ad_daily_window()
	var n := 0
	for m in AD_REWARDS.DAILY_MILESTONES:
		if can_claim_daily_ad_milestone(int(m.target)):
			n += 1
	return n


func _grant_wallet_gold(amount: int) -> void:
	if amount <= 0:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.wallet_gold = maxi(0, int(gm.wallet_gold) + amount)
		gm.gold = maxi(int(gm.gold), int(gm.wallet_gold))
		if gm.has_method("save_campaign_progress"):
			gm.save_campaign_progress()


func claim_daily_ad_milestone(target: int) -> Dictionary:
	if not can_claim_daily_ad_milestone(target):
		return {"ok": false}
	var m := AD_REWARDS.milestone_def(target)
	var gd := int(m.get("gold", 0))
	var sr := int(m.get("shards", 0))
	var tr := int(m.get("tickets", 0))
	var cr := int(m.get("cores", 0))
	var at := int(m.get("ad_tokens", 0))
	ad_milestones_claimed_today.append(target)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	ad_summon_tokens += at
	if not save_progress():
		ad_milestones_claimed_today.erase(target)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		ad_summon_tokens -= at
		return {"ok": false}
	_grant_wallet_gold(gd)
	progress_changed.emit()
	return {"ok": true, "target": target, "gold": gd, "shards": sr, "tickets": tr, "cores": cr, "ad_tokens": at}


func grant_stage_first_clear_reward(stage_id: String) -> Dictionary:
	var st := STAGES.get_stage(stage_id)
	if st.is_empty() or stage_first_clears_rewarded.has(stage_id):
		return {"ok": false, "already_claimed": stage_first_clears_rewarded.has(stage_id)}
	var gd := int(st.get("first_clear_gold", 0))
	var sr := int(st.get("first_clear_shards", 0))
	var tr := int(st.get("first_clear_tickets", 0))
	var cr := int(st.get("first_clear_cores", 0))
	var at := int(st.get("first_clear_ad_tokens", 0))
	var cid := str(st.get("chapter_id", ""))
	var added_chapter := false
	var story_sr := 0
	var story_tr := 0
	var story_cr := 0
	var story_at := 0
	stage_first_clears_rewarded.append(stage_id)
	if cid != "" and not story_chapters_cleared.has(cid):
		story_chapters_cleared.append(cid)
		added_chapter = true
	var story_granted := false
	if cid != "" and not story_chapter_rewards_claimed.has(cid):
		# Campaign first clear also grants the linked story chapter reward (merged route, no reward eating).
		var ch := STORY_CAMPAIGN.chapter_by_id(cid)
		if not ch.is_empty():
			story_sr = int(ch.shards)
			story_tr = int(ch.tickets)
			story_cr = int(ch.cores)
			story_at = int(ch.get("ad_tokens", 0))
			story_chapter_rewards_claimed.append(cid)
			story_granted = true
	sr += story_sr
	tr += story_tr
	cr += story_cr
	at += story_at
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	ad_summon_tokens += at
	if not save_progress():
		stage_first_clears_rewarded.erase(stage_id)
		if story_granted:
			story_chapter_rewards_claimed.erase(cid)
		if added_chapter:
			story_chapters_cleared.erase(cid)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		ad_summon_tokens -= at
		return {"ok": false}
	_grant_wallet_gold(gd)
	progress_changed.emit()
	return {
		"ok": true,
		"stage_id": stage_id,
		"gold": gd,
		"shards": sr,
		"tickets": tr,
		"cores": cr,
		"ad_tokens": at,
		"chapter_id": cid,
		"story_shards": story_sr,
		"story_tickets": story_tr,
		"unlock_feature_label": str(st.get("unlock_feature_label", "")),
	}


func claim_ad_reward(offer_id: String) -> Dictionary:
	var offer := AD_REWARDS.dynamic_offer(offer_id, _campaign_clear_count())
	if offer.is_empty():
		return {"ok": false}
	_sync_ad_daily_window()
	var oid := str(offer.id)
	if ad_supply_today_ids.has(oid):
		return {"ok": false, "reason": "claimed_today", "remaining_today": remaining_ad_quota("supply_box")}
	if remaining_ad_quota("supply_box") <= 0:
		return {"ok": false, "reason": "daily_cap", "remaining_today": 0}
	var gd := int(offer.get("gold", 0))
	var sr := int(offer.get("shards", 0))
	var tr := int(offer.get("tickets", 0))
	var cr := int(offer.get("cores", 0))
	var xp := int(offer.get("season_xp", 0))
	var prev_count := int(ad_rewards_by_id.get(oid, 0))
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += xp
	_count_ad("supply_box")
	ad_supply_today_ids.append(oid)
	ad_summon_tokens += 1
	ad_rewards_by_id[oid] = prev_count + 1
	var saved := save_or_retry()
	_grant_wallet_gold(gd)
	progress_changed.emit()
	return {
		"ok": true,
		"id": oid,
		"name": str(offer.name),
		"gold": gd,
		"shards": sr,
		"tickets": tr,
		"cores": cr,
		"season_xp": xp,
		"multiplier": float(offer.get("multiplier", 1.0)),
		"claimed_count": prev_count + 1,
		"unsaved": not saved,
		"remaining_today": remaining_ad_quota("supply_box"),
		"ad_watch_today_total": ad_watch_today_total,
	}


## R94C：舊的一次領 100 抽。介面已不再呼叫（改成 7 天登入禮），只留給舊測試當前置；
## 開始領登入禮之後一律拒絕，不會兩邊都拿。
func claim_newbie_100_pack() -> Dictionary:
	if newbie_pack_claimed or login_gift_days > 0:
		return {"ok": false}
	var pack := QUEST_CAMPAIGN.NEWBIE_PACK
	var tr := int(pack.tickets)
	var sr := int(pack.shards)
	var cr := int(pack.cores)
	newbie_pack_claimed = true
	summon_tickets += tr
	shards += sr
	lifetime_shards += sr
	forge_cores += cr
	if not save_progress():
		newbie_pack_claimed = false
		summon_tickets -= tr
		shards -= sr
		lifetime_shards -= sr
		forge_cores -= cr
		return {"ok": false}
	progress_changed.emit()
	return {"ok": true, "tickets": tr, "shards": sr, "cores": cr}


# --- R94C：新手 7 天登入禮 ---

## 新手禮開始領了沒（領過第 1 天，或舊存檔一次領過 100 抽）。新手教學 1、冒險等級、村莊下一步都看這個。
func newbie_gift_started() -> bool:
	return newbie_pack_claimed or login_gift_days >= 1


## 新手禮全部領完了沒（舊存檔一次領過 100 抽的直接算完成，不再發也不扣）。
func login_gift_complete() -> bool:
	return newbie_pack_claimed or login_gift_days >= LOGIN_GIFT.DAYS


func login_gift_today() -> int:
	return debug_login_today if debug_login_today >= 0 else LOGIN_GIFT.today_number()


## 今天能不能領、領第幾天。只有「今天」比上次領的那天晚才能領：把手機日期往回調，今天會比上次領的那天早，
## 不能領（rolled_back）。累積領 7 天，不用連續。
func login_gift_status(today: int = -1) -> Dictionary:
	var day := today if today >= 0 else login_gift_today()
	var complete := login_gift_complete()
	var next_day := mini(login_gift_days + 1, LOGIN_GIFT.DAYS)
	var rolled_back := login_gift_last_day >= 0 and day < login_gift_last_day
	var claimed_today := login_gift_last_day >= 0 and day == login_gift_last_day
	var claimable := not complete and (login_gift_last_day < 0 or day > login_gift_last_day)
	var reason := "ready"
	if complete:
		reason = "complete"
	elif rolled_back:
		reason = "rolled_back"
	elif claimed_today:
		reason = "claimed_today"
	return {
		"complete": complete,
		"legacy": newbie_pack_claimed,
		"claimed_days": LOGIN_GIFT.DAYS if newbie_pack_claimed else login_gift_days,
		"next_day": next_day,
		"claimable": claimable,
		"reason": reason,
		"today": day,
		"reward": LOGIN_GIFT.reward(next_day),
	}


func claim_login_gift(today: int = -1) -> Dictionary:
	var status := login_gift_status(today)
	if not bool(status.claimable):
		return {"ok": false, "reason": str(status.reason)}
	var day_index := int(status.next_day)
	var reward := LOGIN_GIFT.reward(day_index)
	var tr := int(reward.tickets)
	var sr := int(reward.shards)
	var cr := int(reward.cores)
	var prev_days := login_gift_days
	var prev_last := login_gift_last_day
	login_gift_days = day_index
	login_gift_last_day = int(status.today)
	summon_tickets += tr
	shards += sr
	lifetime_shards += sr
	forge_cores += cr
	if not save_progress():
		login_gift_days = prev_days
		login_gift_last_day = prev_last
		summon_tickets -= tr
		shards -= sr
		lifetime_shards -= sr
		forge_cores -= cr
		return {"ok": false, "reason": "save"}
	progress_changed.emit()
	return {"ok": true, "day": day_index, "tickets": tr, "shards": sr, "cores": cr, "complete": login_gift_complete()}


# --- R94C：金幣強化（局外用金幣強化隊伍） ---

func gold_upgrade_level(track_id: String) -> int:
	return clampi(int(gold_upgrade_levels.get(track_id, 0)), 0, GOLD_UPGRADES.MAX_LEVEL)


func gold_wallet() -> int:
	var gm := get_node_or_null("/root/GameManager")
	return int(gm.wallet_gold) if gm != null else 0


func gold_upgrade_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var wallet := gold_wallet()
	for t in GOLD_UPGRADES.all_tracks():
		var tid := str(t.id)
		var lv := gold_upgrade_level(tid)
		var maxed := lv >= GOLD_UPGRADES.MAX_LEVEL
		var cost := GOLD_UPGRADES.cost(tid, lv)
		t["level"] = lv
		t["max_level"] = GOLD_UPGRADES.MAX_LEVEL
		t["maxed"] = maxed
		t["cost"] = cost
		t["affordable"] = not maxed and wallet >= cost
		t["short"] = 0 if maxed else maxi(0, cost - wallet)
		t["now_text"] = GOLD_UPGRADES.effect_text(tid, lv)
		t["next_text"] = GOLD_UPGRADES.effect_text(tid, lv + 1) if not maxed else ""
		t["cap_text"] = GOLD_UPGRADES.effect_text(tid, GOLD_UPGRADES.MAX_LEVEL)
		rows.append(t)
	return rows


## 只在局外（主選單）能買。先把等級寫進存檔，再用 GameManager.spend_gold() 扣錢包並存檔；
## 扣錢失敗就退回等級，不會扣了錢沒升級、也不會升級沒扣錢。
func buy_gold_upgrade(track_id: String) -> Dictionary:
	if GOLD_UPGRADES.track(track_id).is_empty():
		return {"ok": false, "reason": "unknown"}
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return {"ok": false, "reason": "no_wallet"}
	if bool(gm.game_running):
		return {"ok": false, "reason": "in_run"}
	var lv := gold_upgrade_level(track_id)
	if lv >= GOLD_UPGRADES.MAX_LEVEL:
		return {"ok": false, "reason": "max"}
	var cost := GOLD_UPGRADES.cost(track_id, lv)
	var wallet := int(gm.wallet_gold)
	if wallet < cost:
		return {"ok": false, "reason": "gold", "short": cost - wallet}
	# 「繼續上次戰鬥」的存檔也記著當時的金幣；恢復時會把金幣蓋回去。一起扣掉，花掉的錢不會回來。
	var prev_snapshot := saved_run_snapshot.duplicate(true)
	gold_upgrade_levels[track_id] = lv + 1
	if saved_run_snapshot.has("gold"):
		saved_run_snapshot["gold"] = maxi(0, int(saved_run_snapshot.get("gold", 0)) - cost)
	if not save_progress():
		_restore_gold_upgrade(track_id, lv, prev_snapshot)
		return {"ok": false, "reason": "save"}
	gm.gold = wallet
	if not gm.spend_gold(cost):
		_restore_gold_upgrade(track_id, lv, prev_snapshot)
		save_progress()
		return {"ok": false, "reason": "wallet_save"}
	progress_changed.emit()
	return {"ok": true, "track": track_id, "level": lv + 1, "cost": cost, "wallet": int(gm.wallet_gold)}


func _restore_gold_upgrade(track_id: String, level: int, snapshot: Dictionary) -> void:
	if level > 0:
		gold_upgrade_levels[track_id] = level
	else:
		gold_upgrade_levels.erase(track_id)
	saved_run_snapshot = snapshot


func get_campaign_quest_progress(quest: Dictionary) -> int:
	var m := str(quest.get("metric", ""))
	var target := int(quest.get("target", 1))
	var val := 0
	match m:
		"newbie_pack":
			# R94C：新手教學 1 改成「領第 1 天登入禮」；舊存檔一次領過 100 抽的照樣算完成。
			val = 1 if newbie_gift_started() else 0
		"gacha_pulls":
			val = gacha_total_pulls
		"relic_reforges":
			val = relic_reforge_total
		"dungeon_or_tower":
			val = maxi(dungeon_best_floor, spire_best_floor)
		"world_boss_clears":
			val = world_boss_clears
		"spire_best_floor":
			val = spire_best_floor
		"breakthrough_rank":
			val = breakthrough_rank
	return clampi(val, 0, target)


func get_campaign_quest_rows(kind_filter: String = "") -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for q in QUEST_CAMPAIGN.all_quests():
		if kind_filter != "" and str(q.get("kind", "")) != kind_filter:
			continue
		var qid := str(q.id)
		var prog := get_campaign_quest_progress(q)
		var claimed := campaign_quests_claimed.has(qid)
		q["progress"] = prog
		q["claimed"] = claimed
		q["claimable"] = (not claimed) and prog >= int(q.target)
		rows.append(q)
	return rows


func claim_campaign_quest(quest_id: String) -> Dictionary:
	var q := QUEST_CAMPAIGN.quest_def(quest_id)
	if q.is_empty() or campaign_quests_claimed.has(quest_id):
		return {"ok": false}
	if get_campaign_quest_progress(q) < int(q.target):
		return {"ok": false}
	var sr := int(q.shards)
	var tr := int(q.tickets)
	var cr := int(q.cores)
	campaign_quests_claimed.append(quest_id)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += 80
	if not save_progress():
		campaign_quests_claimed.erase(quest_id)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		season_xp -= 80
		return {"ok": false}
	progress_changed.emit()
	return {"ok": true, "id": quest_id, "name": str(q.name), "shards": sr, "tickets": tr, "cores": cr}


func get_squad_combat_power() -> int:
	return PVP_ARENA.compute_power(
		get_damage_multiplier(),
		get_max_hp_multiplier(),
		get_crit_rate_bonus(),
		get_move_speed_multiplier(),
		breakthrough_rank
	)


func record_leaderboard_run(run_kills: int, already_recorded: int = 0) -> void:
	if run_kills <= 0:
		return
	total_lifetime_kills += run_kills - clampi(already_recorded, 0, run_kills)
	best_run_kills = maxi(best_run_kills, run_kills)
	save_progress()
	progress_changed.emit()


func get_leaderboard_data(board_id: String = "total") -> Dictionary:
	return LEADERBOARD.build_board(board_id, player_callsign, total_lifetime_kills, best_run_kills, pvp_rating)


func claim_leaderboard_reward(reward_id: String) -> Dictionary:
	var rdef := LEADERBOARD.reward_def(reward_id)
	if rdef.is_empty() or leaderboard_rewards_claimed.has(reward_id):
		return {"ok": false}
	var board := get_leaderboard_data("total")
	if int(board.player_rank) > int(rdef.max_rank):
		return {"ok": false}
	var sr := int(rdef.shards)
	var tr := int(rdef.tickets)
	var cr := int(rdef.cores)
	leaderboard_rewards_claimed.append(reward_id)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	if not save_progress():
		leaderboard_rewards_claimed.erase(reward_id)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		return {"ok": false}
	progress_changed.emit()
	return {"ok": true, "id": reward_id, "name": str(rdef.name), "shards": sr, "tickets": tr, "cores": cr}


func run_pvp_instant_duel(opp_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	_sync_ad_daily_window()
	if daily_pvp_instant_count >= 3:
		return {"ok": false, "won": false, "reason": "今日對決次數已滿（請改打實戰試煉）"}
	var power := get_squad_combat_power()
	var opp := PVP_ARENA.opponent_by_id(opp_id, power, pvp_rating)
	var res := PVP_ARENA.resolve_instant_duel(power, opp, rng)
	daily_pvp_instant_count += 1
	res["ok"] = true
	res["remaining_today"] = maxi(0, 3 - daily_pvp_instant_count)
	var won := bool(res.won)
	var delta := int(res.rating_delta)
	var sr := int(res.shards)
	var tr := int(res.tickets)
	var cr := int(res.cores)
	pvp_rating = maxi(600, pvp_rating + delta)
	if won:
		pvp_wins += 1
		pvp_streak += 1
		if pvp_streak >= 3:
			sr += 60
			res["shards"] = sr
	else:
		pvp_losses += 1
		pvp_streak = 0
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += 45 if won else 20
	save_progress()
	progress_changed.emit()
	res["pvp_rating"] = pvp_rating
	res["pvp_streak"] = pvp_streak
	return res


func record_pvp_arena_run(opp_id: String, run_kills: int) -> Dictionary:
	var power := get_squad_combat_power()
	var opp := PVP_ARENA.opponent_by_id(opp_id, power, pvp_rating)
	var won := run_kills >= int(opp.target_kills)
	var delta := (int(opp.win_rating) + 12) if won else -8
	var sr := int(opp.win_shards) * 2 if won else 80
	var tr := int(opp.win_tickets) + (1 if won else 0)
	var cr := int(opp.win_cores) if won else 1
	pvp_rating = maxi(600, pvp_rating + delta)
	if won:
		pvp_wins += 1
		pvp_streak += 1
	else:
		pvp_losses += 1
		pvp_streak = 0
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += 90 if won else 35
	save_progress()
	progress_changed.emit()
	return {"won": won, "kills": run_kills, "target_kills": int(opp.target_kills), "rating_delta": delta, "pvp_rating": pvp_rating, "shards": sr, "tickets": tr, "cores": cr}


func get_abyss_collection_summary() -> Dictionary:
	var abyss_items := ABYSS_GACHA.all_items()
	var owned := 0
	for item in abyss_items:
		if int(relic_levels.get(str(item.id), 0)) > 0:
			owned += 1
	return {"owned": owned, "total": abyss_items.size()}


func get_grand_collection_summary() -> Dictionary:
	var all_items := GACHA.grand_pool_items()
	var owned := 0
	for item in all_items:
		if int(relic_levels.get(str(item.id), 0)) > 0:
			owned += 1
	return {"owned": owned, "total": all_items.size()}


func claim_codex_milestone(milestone_id: String) -> Dictionary:
	var out := {"ok": false, "shards": 0, "tickets": 0}
	var mdef := ABYSS_GACHA.codex_milestone(milestone_id)
	if mdef.is_empty():
		for em in CELESTIAL_GACHA.extra_codex_milestones():
			if str(em.id) == milestone_id:
				mdef = em
				break
	if mdef.is_empty() or codex_milestones_claimed.has(milestone_id):
		return out
	var ult := get_ultimate_codex_summary()
	if int(ult.get("milestone_owned", ult.owned)) < int(mdef.target):
		return out
	var sr := int(mdef.shards)
	var tr := int(mdef.tickets)
	codex_milestones_claimed.append(milestone_id)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	if not save_progress():
		codex_milestones_claimed.erase(milestone_id)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		return out
	progress_changed.emit()
	out["ok"] = true
	out["shards"] = sr
	out["tickets"] = tr
	return out


func dispatch_abyss_expedition(route_id: String) -> Dictionary:
	_sync_ad_daily_window()
	var out := {"ok": false, "shards": 0, "tickets": 0, "cores": 0, "mult": 1.0, "reason": ""}
	if daily_abyss_dispatch_count >= 2:
		out["reason"] = "今日派遣次數已用完（每日 2 次）"
		return out
	var rdef := ABYSS_EXPEDITION.route_by_id(route_id)
	if rdef.is_empty():
		out["reason"] = "無效路線"
		return out
	var vlv := int(VILLAGE.compute_level(self).level)
	if vlv < int(rdef.req_level):
		out["reason"] = "需村莊冒險等級 Lv.%d" % int(rdef.req_level)
		return out
	var power := ABYSS_EXPEDITION.compute_squad_power(self)
	var mult := ABYSS_EXPEDITION.bonus_multiplier(power, int(rdef.req_power))
	var sr := int(round(float(rdef.shards) * mult))
	var tr := int(rdef.tickets)
	var cr := int(rdef.reforge_cores)
	daily_abyss_dispatch_count += 1
	expedition_clears += 1
	expedition_clears_by_id[route_id] = int(expedition_clears_by_id.get(route_id, 0)) + 1
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += 45
	if not save_progress():
		daily_abyss_dispatch_count = maxi(0, daily_abyss_dispatch_count - 1)
		expedition_clears -= 1
		expedition_clears_by_id[route_id] = maxi(0, int(expedition_clears_by_id.get(route_id, 1)) - 1)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		season_xp -= 45
		out["reason"] = "存檔失敗"
		return out
	progress_changed.emit()
	out["ok"] = true
	out["shards"] = sr
	out["tickets"] = tr
	out["cores"] = cr
	out["mult"] = mult
	out["remaining_today"] = maxi(0, 2 - daily_abyss_dispatch_count)
	return out


func record_daily_rift_clear(rift_id: String, kills_count: int) -> Dictionary:
	var rdef := DAILY_RIFT.rift_by_id(rift_id)
	var first_clear := not daily_rift_cleared_ids.has(str(rdef.id))
	var bonus_mult := 1.5 if first_clear else 1.0
	var sr := int(round(float(rdef.shards) * bonus_mult)) + maxi(0, kills_count) * 2
	var tr := int(rdef.tickets) + (2 if first_clear else 0)
	var cr := int(rdef.reforge_cores)
	daily_rift_clears += 1
	if first_clear:
		daily_rift_cleared_ids.append(str(rdef.id))
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += 85 if first_clear else 45
	save_progress()
	progress_changed.emit()
	return {"ok": true, "first_clear": first_clear, "rift_name": str(rdef.name), "shards": sr, "tickets": tr, "cores": cr}


func get_celestial_collection_summary() -> Dictionary:
	var cel_items := CELESTIAL_GACHA.all_items()
	var owned := 0
	for item in cel_items:
		if int(relic_levels.get(str(item.id), 0)) > 0:
			owned += 1
	return {"owned": owned, "total": cel_items.size()}


func get_ultimate_codex_summary() -> Dictionary:
	var all_items := GACHA.all_338_codex_items()
	var owned := 0
	var milestone_owned := 0
	for item in all_items:
		var iid := str(item.id)
		if int(relic_levels.get(iid, 0)) > 0:
			owned += 1
			if str(item.get("sub_category", "")) != "pet_junk" and str(item.get("category", "")) != "pet_junk":
				milestone_owned += 1
	return {"owned": owned, "milestone_owned": milestone_owned, "total": all_items.size()}


func can_ascend() -> bool:
	var nxt := ASCENSION.next_cost(ascension_rank)
	if nxt.is_empty():
		return false
	return shards >= int(nxt.shards) and forge_cores >= int(nxt.cores)


func perform_ascension() -> Dictionary:
	var out := {"ok": false, "rank": ascension_rank, "title": ASCENSION.title_for(ascension_rank), "tickets": 0}
	if not can_ascend():
		return out
	var nxt := ASCENSION.next_cost(ascension_rank)
	var sc := int(nxt.shards)
	var cc := int(nxt.cores)
	var tk := int(nxt.reward_tickets)
	shards -= sc
	forge_cores -= cc
	ascension_rank = int(nxt.rank)
	summon_tickets += tk
	season_xp += 120
	if not save_progress():
		shards += sc
		forge_cores += cc
		ascension_rank -= 1
		summon_tickets -= tk
		season_xp -= 120
		return out
	progress_changed.emit()
	out["ok"] = true
	out["rank"] = ascension_rank
	out["title"] = str(nxt.title)
	out["tickets"] = tk
	return out


func record_real_combat_raid_damage(raw_damage: int) -> int:
	if raw_damage <= 0:
		return 0
	var contribution := clampi(int(round(float(raw_damage) * 0.25)), 150, 4500)
	guild_raid_damage += contribution
	guild_raid_strikes += 1
	save_progress()
	progress_changed.emit()
	return contribution


func strike_guild_raid() -> Dictionary:
	_sync_ad_daily_window()
	if daily_guild_strike_count >= 1:
		return {"ok": false, "damage": 0, "total_damage": guild_raid_damage, "shards": 0, "reason": "今日助戰已領，請透過實戰累積討伐傷害"}
	var dmg := GUILD_RAID.strike_damage(self)
	var sr := 140
	daily_guild_strike_count += 1
	guild_raid_damage += dmg
	guild_raid_strikes += 1
	shards += sr
	lifetime_shards += sr
	season_xp += 40
	save_progress()
	progress_changed.emit()
	return {"ok": true, "damage": dmg, "total_damage": guild_raid_damage, "shards": sr}


func claim_guild_raid_stage(stage_id: String) -> Dictionary:
	var out := {"ok": false, "shards": 0, "tickets": 0, "cores": 0}
	var sdef := GUILD_RAID.stage_by_id(stage_id)
	if sdef.is_empty() or guild_raid_claimed.has(stage_id) or guild_raid_damage < int(sdef.target_damage):
		return out
	var sr := int(sdef.shards)
	var tr := int(sdef.tickets)
	var cr := int(sdef.cores)
	guild_raid_claimed.append(stage_id)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	if not save_progress():
		guild_raid_claimed.erase(stage_id)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		forge_cores -= cr
		return out
	progress_changed.emit()
	out["ok"] = true
	out["shards"] = sr
	out["tickets"] = tr
	out["cores"] = cr
	return out


func has_better_loadout_upgrade() -> bool:
	var rank_map := {"SSS": 5, "SSR": 4, "SR": 3, "R": 2, "N": 1}
	var buckets := {"follower": [], "skill": [], "gear": [], "relic": []}
	for item in GACHA.all_338_codex_items():
		var iid := str(item.id)
		if PET_PARTY.is_card(iid):continue
		var lv := int(relic_levels.get(iid, 0))
		if lv <= 0:
			continue
		var cat := str(item.get("category", "relic"))
		if not buckets.has(cat):
			continue
		var ex_bonus := 50 if PET_JUNK_AD.first_edition.has(iid) else 0
		var score := int(rank_map.get(str(item.rarity), 1)) * 100 + ex_bonus + lv * 10
		buckets[cat].append({"id": iid, "score": score, "slot": str(item.get("slot", ""))})
	for cat in buckets.keys():
		var arr: Array = buckets[cat]
		arr.sort_custom(func(a, b): return int(a.score) > int(b.score))
		var target := _equip_array_for_category(cat)
		var cap := GACHA.max_equipped_for(cat)
		var best_ids: Array[String] = []
		var used_slots: Array[String] = []
		for row in arr:
			if best_ids.size() >= cap:
				break
			var sl := str(row.get("slot", ""))
			if cat == "gear" and sl != "":
				if used_slots.has(sl):
					continue
				used_slots.append(sl)
			best_ids.append(str(row.id))
		if best_ids.size() != target.size():
			return true
		for bid in best_ids:
			if not target.has(bid):
				return true
	return false


func auto_equip_best_loadout() -> Dictionary:
	if gear_loadout_locked():
		return {"ok":false, "reason":"run_locked"}
	var rank_map := {"SSS": 5, "SSR": 4, "SR": 3, "R": 2, "N": 1}
	var buckets := {"follower": [], "skill": [], "gear": [], "relic": []}
	var before := {}
	for item in GACHA.all_338_codex_items():
		var iid := str(item.id)
		if PET_PARTY.is_card(iid):continue
		var lv := int(relic_levels.get(iid, 0))
		if lv <= 0:
			continue
		var cat := str(item.get("category", "relic"))
		if not buckets.has(cat):
			continue
		var ex_bonus := 50 if PET_JUNK_AD.first_edition.has(iid) else 0
		var score := int(rank_map.get(str(item.rarity), 1)) * 100 + ex_bonus + lv * 10
		buckets[cat].append({"id": iid, "score": score, "slot": str(item.get("slot", ""))})
	for cat in buckets.keys():
		var arr: Array = buckets[cat]
		arr.sort_custom(func(a, b): return int(a.score) > int(b.score))
		var target := _equip_array_for_category(cat)
		before[cat] = target.duplicate()
		target.clear()
		var cap := GACHA.max_equipped_for(cat)
		var used_slots: Array[String] = []
		for row in arr:
			if target.size() >= cap:
				break
			var sl := str(row.get("slot", ""))
			if cat == "gear" and sl != "":
				if used_slots.has(sl):
					continue
				used_slots.append(sl)
			target.append(str(row.id))
	if not save_progress():
		for cat in before:
			_equip_array_for_category(cat).assign(before[cat])
		return {"ok":false, "reason":"save_failed"}
	progress_changed.emit()
	return {
		"ok": true,
		"followers": gacha_followers_equipped.size(),
		"skills": gacha_skills_equipped.size(),
		"gear": gacha_gear_equipped.size(),
		"relics": relic_equipped.size(),
	}


func get_village_badges() -> Dictionary:
	var v_cnt := 0
	if can_claim_daily_checkin():
		v_cnt += 1
	for grp in ["tutorial", "long"]:
		for q in get_campaign_quest_rows(grp):
			if bool(q.claimable):
				v_cnt += 1
	for b in get_bounty_rows():
		if bool(b.claimable):
			v_cnt += 1
	for n in VILLAGE_NPC.all_npcs():
		var nq: Dictionary = n.get("quest", {})
		if is_village_npc_quest_ready(str(nq.get("id", ""))):
			v_cnt += 1
	for sq in VILLAGE_STORY.STORY_SIDE_QUESTS:
		if is_story_side_quest_ready(str(sq.get("id", ""))):
			v_cnt += 1
	var afk_prev := get_afk_patrol_preview()
	if int(afk_prev.get("shards", 0)) > 0:
		v_cnt += 1
	for eb in ELITE_BOUNTY.all_bounties():
		if is_elite_bounty_ready(str(eb.id)):
			v_cnt += 1

	var a_cnt := 0
	if bool(login_gift_status().get("claimable", false)):
		a_cnt += 1
	var ult := get_ultimate_codex_summary()
	var all_ms := ABYSS_GACHA.all_codex_milestones()
	all_ms.append_array(CELESTIAL_GACHA.extra_codex_milestones())
	for m in all_ms:
		var mid := str(m.id)
		if not codex_milestones_claimed.has(mid) and int(ult.get("milestone_owned", ult.owned)) >= int(m.target):
			a_cnt += 1
	if can_breakthrough():
		a_cnt += 1
	if can_ascend():
		a_cnt += 1

	var h_cnt := 0
	for s in GUILD_RAID.all_stages():
		var sid := str(s.id)
		if not guild_raid_claimed.has(sid) and guild_raid_damage >= int(s.target_damage):
			h_cnt += 1
	for t in SEASON_TRIAL.all_tiers():
		var tid := int(t.tier)
		if not season_claimed_tiers.has(tid) and season_xp >= int(t.xp):
			h_cnt += 1
	var my_rank := int(get_leaderboard_data("total").player_rank)
	for rw in LEADERBOARD.RANK_REWARDS:
		var rid := str(rw.id)
		if not leaderboard_rewards_claimed.has(rid) and my_rank <= int(rw.max_rank):
			h_cnt += 1
	h_cnt += ready_ad_milestone_count()

	var p_cnt := 1 if daily_rift_cleared_ids.is_empty() else 0
	for ch in STORY_CAMPAIGN.all_chapters():
		var cid := str(ch.id)
		if STORY_CAMPAIGN.is_chapter_unlocked(cid, story_chapters_cleared) and not story_chapters_cleared.has(cid):
			p_cnt += 1
			break
	return {
		"village": v_cnt,
		"portal": p_cnt,
		"altar": a_cnt,
		"honor": h_cnt,
		"total_claimable": v_cnt + a_cnt + h_cnt,
	}


## R94.3B：一鍵全領按下去真的會領到的項目數（村莊「一鍵全領(N)」的 N）。
## 村莊徽章的總數另外算了登入禮、突破、升階，這三個要到各自的頁面領，一鍵全領不會領。
func claim_all_ready_count() -> int:
	var badges := get_village_badges()
	var n := int(badges.get("total_claimable", 0))
	if bool(login_gift_status().get("claimable", false)):
		n -= 1
	if can_breakthrough():
		n -= 1
	if can_ascend():
		n -= 1
	return maxi(0, n)


func claim_all_ready_rewards() -> Dictionary:
	var out := {"claimed": 0, "shards": 0, "tickets": 0, "cores": 0, "sources": []}
	if can_claim_daily_checkin():
		_claim_all_add(out, "checkin", "daily", "村莊每日簽到", claim_daily_checkin())
	for grp in ["tutorial", "long"]:
		for q in get_campaign_quest_rows(grp):
			if bool(q.claimable):
				_claim_all_add(out, "quest", str(q.id), str(q.name), claim_campaign_quest(str(q.id)))
	for b in get_bounty_rows():
		if bool(b.claimable):
			_claim_all_add(out, "bounty", str(b.id), "懸賞：" + str(b.name), claim_bounty(str(b.id)))
	for n in VILLAGE_NPC.all_npcs():
		var nq: Dictionary = n.get("quest", {})
		var nqid := str(nq.get("id", ""))
		if nqid != "" and is_village_npc_quest_ready(nqid):
			_claim_all_add(out, "npc_quest", nqid, str(nq.get("name", nqid)), claim_village_npc_quest(nqid))
	for sq in VILLAGE_STORY.STORY_SIDE_QUESTS:
		var sqid := str(sq.get("id", ""))
		if sqid != "" and is_story_side_quest_ready(sqid):
			_claim_all_add(out, "story_side", sqid, str(sq.get("title", sqid)), claim_story_side_quest(sqid))
	var all_ms := ABYSS_GACHA.all_codex_milestones()
	all_ms.append_array(CELESTIAL_GACHA.extra_codex_milestones())
	for m in all_ms:
		_claim_all_add(out, "collection", str(m.id), str(m.name), claim_codex_milestone(str(m.id)))
	for s in GUILD_RAID.all_stages():
		_claim_all_add(out, "guild", str(s.id), str(s.name), claim_guild_raid_stage(str(s.id)))
	# R94.3B：掛機寶箱和任務會加賽季經驗，先領它們再看賽季階級，按一次就把剛升上的階級一起領完
	# （原本賽季排在掛機前面，按完數字還留著 1）。
	if int(get_afk_patrol_preview().get("shards", 0)) > 0:
		_claim_all_add(out, "afk", "afk", "掛機巡邏寶箱", claim_afk_patrol(false))
	for t in SEASON_TRIAL.all_tiers():
		_claim_all_add(out, "season", str(t.tier), "賽季：" + str(t.name), claim_season_tier(int(t.tier)))
	for rw in LEADERBOARD.RANK_REWARDS:
		_claim_all_add(out, "rank", str(rw.id), str(rw.name), claim_leaderboard_reward(str(rw.id)))
	for eb in ELITE_BOUNTY.all_bounties():
		if is_elite_bounty_ready(str(eb.id)):
			_claim_all_add(out, "elite", str(eb.id), str(eb.title), claim_elite_bounty(str(eb.id)))
	for m in AD_REWARDS.DAILY_MILESTONES:
		var mt := int(m.target)
		if can_claim_daily_ad_milestone(mt):
			_claim_all_add(out, "ad_milestone", "ad_ms_%d" % mt, "每日廣告累積 %d 次" % mt, claim_daily_ad_milestone(mt))
	out["ok"] = int(out.claimed) > 0
	return out


## 一鍵全領：記下這一項領到多少（失敗的不算）。
func _claim_all_add(out: Dictionary, kind: String, id: String, label: String, r: Dictionary) -> void:
	if not bool(r.get("ok", false)):
		return
	var row := {"kind": kind, "id": id, "name": label, "shards": int(r.get("shards", 0)), "tickets": int(r.get("tickets", 0)), "cores": int(r.get("cores", 0))}
	out["claimed"] = int(out.claimed) + 1
	out["shards"] = int(out.shards) + int(row.shards)
	out["tickets"] = int(out.tickets) + int(row.tickets)
	out["cores"] = int(out.cores) + int(row.cores)
	(out.sources as Array).append(row)


func _grant_special_drop_raw(source_id: String, levels_add: int = 1) -> Dictionary:
	var d := SPECIAL_DROP.drop_for_source(source_id)
	if d.is_empty():
		return {}
	var did := str(d.id)
	var old_lv := int(special_drop_levels.get(did, 0))
	var new_lv := mini(SPECIAL_DROP.MAX_LEVEL, old_lv + maxi(1, levels_add))
	special_drop_levels[did] = new_lv
	return {
		"id": did,
		"name": str(d.name),
		"level": new_lv,
		"is_new": old_lv == 0,
		"source_label": str(d.source_label),
	}


func record_special_trial_clear(trial_id: String, kills_count: int, contract_mult: float = 1.0) -> Dictionary:
	var tdef := SPECIAL_TRIAL.trial_by_id(trial_id)
	var tid := str(tdef.id)
	var prev_clears := int(special_trial_clears.get(tid, 0))
	var first_clear := prev_clears == 0
	var mult := (1.4 if first_clear else 1.0) * maxf(1.0, contract_mult)
	var sr := int(round(float(tdef.shards) * mult)) + maxi(0, kills_count) * 2
	var tr := int(tdef.tickets) + (2 if first_clear else 0)
	var cr := int(tdef.cores)
	special_trial_clears[tid] = prev_clears + 1
	var drop_info := _grant_special_drop_raw(tid, 1)
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	forge_cores += cr
	season_xp += 95 if first_clear else 55
	save_progress()
	progress_changed.emit()
	return {
		"ok": true,
		"trial_id": tid,
		"trial_name": str(tdef.name),
		"first_clear": first_clear,
		"contract_mult": maxf(1.0, contract_mult),
		"shards": sr,
		"tickets": tr,
		"cores": cr,
		"dropped_item": drop_info,
	}


func get_special_drop_summary() -> Dictionary:
	var all_d := SPECIAL_DROP.all_drops()
	var owned := 0
	for d in all_d:
		if int(special_drop_levels.get(str(d.id), 0)) > 0:
			owned += 1
	return {"owned": owned, "total": all_d.size()}


# --- R96 A3: Achievement Currency Rewards (manual claim, excluded from Day-1 claim-all cap) ---
func is_achievement_reward_claimed(achievement_id: String) -> bool:
	return bool(achievement_rewards_claimed.get(achievement_id, false))


func get_unclaimed_achievement_ids() -> Array[String]:
	var out: Array[String] = []
	if AchievementProgress == null or not AchievementProgress.has_method("get_achievement_definitions"):
		return out
	for def in AchievementProgress.get_achievement_definitions():
		var aid := str(def.get("id", ""))
		if aid != "" and AchievementProgress.is_unlocked(aid) and not is_achievement_reward_claimed(aid):
			out.append(aid)
	return out


func claim_achievement_reward(achievement_id: String) -> Dictionary:
	var empty := {"ok": false, "id": achievement_id, "shards": 0, "tickets": 0}
	if achievement_id == "" or is_achievement_reward_claimed(achievement_id):
		return empty
	if AchievementProgress == null or not AchievementProgress.has_method("is_unlocked") or not AchievementProgress.is_unlocked(achievement_id):
		return empty
	var rw: Dictionary = AchievementProgress.get_reward(achievement_id) if AchievementProgress.has_method("get_reward") else {}
	if rw.is_empty():
		return empty
	var sr := int(rw.get("shards", 0))
	var tr := int(rw.get("tickets", 0))
	achievement_rewards_claimed[achievement_id] = true
	shards += sr
	lifetime_shards += sr
	summon_tickets += tr
	if not save_progress():
		achievement_rewards_claimed.erase(achievement_id)
		shards -= sr
		lifetime_shards -= sr
		summon_tickets -= tr
		return empty
	progress_changed.emit()
	return {"ok": true, "id": achievement_id, "shards": sr, "tickets": tr}


func claim_all_achievement_rewards() -> Dictionary:
	var out := {"ok": false, "claimed": 0, "ids": [], "shards": 0, "tickets": 0}
	for aid in get_unclaimed_achievement_ids():
		var res := claim_achievement_reward(aid)
		if bool(res.get("ok", false)):
			out["claimed"] = int(out["claimed"]) + 1
			(out["ids"] as Array).append(aid)
			out["shards"] = int(out["shards"]) + int(res.get("shards", 0))
			out["tickets"] = int(out["tickets"]) + int(res.get("tickets", 0))
	out["ok"] = int(out["claimed"]) > 0
	return out


# --- R96 A4b: Abyss Dungeon Difficulty Tiers (1..10) ---
func select_abyss_tier(tier: int) -> bool:
	if tier < 1 or tier > abyss_max_unlocked_tier:
		return false
	if abyss_selected_tier == tier:
		return true
	var prev := abyss_selected_tier
	abyss_selected_tier = tier
	if not save_progress():
		abyss_selected_tier = prev
		return false
	progress_changed.emit()
	return true


func unlock_next_abyss_tier(cleared_tier: int) -> int:
	if cleared_tier >= abyss_max_unlocked_tier and abyss_max_unlocked_tier < 10:
		var prev := abyss_max_unlocked_tier
		abyss_max_unlocked_tier = mini(10, abyss_max_unlocked_tier + 1)
		if not save_progress():
			abyss_max_unlocked_tier = prev
			return abyss_max_unlocked_tier
		progress_changed.emit()
	return abyss_max_unlocked_tier
