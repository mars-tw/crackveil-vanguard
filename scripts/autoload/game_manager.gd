extends Node

signal stats_changed(stats: Dictionary)
signal level_up_requested(options: Array)
signal game_over_requested(summary: Dictionary)
signal pause_changed(is_paused: bool)
signal shop_requested(options: Array)
signal stage_victory_requested(summary: Dictionary)
signal contract_requested(options: Array)
signal toast_requested(message: String)
signal battle_notice_requested(message: String, kind: String, urgent: bool)
signal guide_replay_requested
signal level_flash_requested
signal combo_pulse_requested(combo_count: int)
signal combo_milestone_requested(combo_count: int)
signal combo_break_requested(combo_count: int)
signal boss_intro_requested(boss_name: String)
signal boss_phase_transition_requested
signal boss_phase_two_hazard_requested(boss_name: String, stage_id: String, boss_pos: Vector2)
signal captain_ability_hit_flash_requested
signal captain_hurt_requested(from_direction: Vector2, hp_ratio: float)
signal dungeon_floor_blessing_requested(floor_cleared: int, options: Array, reward: Dictionary)

const SAFE_CONFIG := preload("res://scripts/services/safe_config.gd")
const SAVE_SHELF := preload("res://scripts/services/save_shelf.gd")
const SHOP_FIRST_TIME := 75.0
const SHOP_SECOND_TIME := 150.0
const SHOP_INTERVAL := 90.0
const SHOP_BOSS_TIME := 180.0
const SHOP_BOSS_WINDOW_BEFORE := 15.0
const SHOP_BOSS_WINDOW_AFTER := 25.0
const SHOP_BOSS_ACTIVE_RETRY := 5.0
const SHOP_POST_VICTORY_GRACE := 12.0
# R94：兩次商亭至少隔 60 秒（第 1 關頭目時段把第一次推到 115 秒，150 秒那次又照常開，只隔 35 秒）。
const SHOP_MIN_GAP := 60.0
# R94：開局升級放慢，新存檔前 60 秒的選卡不超過 EARLY_LEVEL_UPS_60S 次（原本 24 秒就升 7 級）。
# 1. 每級需要的經驗至少 60×等級+60（第 1 級 120、第 4 級 300…），到第 15 級原本的曲線比較高時就照原本的；
#    原本的曲線（24 起、每級 ×1.25+5）不變，所以不會在新手期結束時突然變快。
# 2. 開局 60 秒內拿到的經驗打 OPENING_XP_RATE 折，60～120 秒慢慢回到全額。
const EARLY_LEVEL_UPS_60S := 4
const OPENING_XP_RATE := 0.35
const OPENING_XP_FULL_AT := 120.0
# R94.1（體驗試玩手 034：2:36 已選 14 次卡，1 分鐘後約每 10 秒升一級）：1～3 分鐘的經驗也打折，
# 讓這段約每 20～25 秒升一級：60～180 秒從 0.35 慢慢升到 MID_XP_RATE，180～XP_FULL_AT 秒再慢慢回到全額
# （不會在 3 分鐘時突然變快）。前 60 秒照 R94（不超過 4 次）。
const MID_XP_RATE := 0.45
const MID_XP_UNTIL := 180.0
const XP_FULL_AT := 360.0
const STAGE_FINALE := preload("res://scripts/services/stage_finale.gd")
const FIRST_RUN_FLAGS := preload("res://scripts/services/first_run_flags.gd")
const COMBO_WINDOW := 1.15
const COMBO_MILESTONES: Array[int] = [25, 50, 100]
const COMBO_FIRE_RATE_BUFF_DURATION := 5.0
const STAGE_CATALOG := preload("res://scripts/services/stage_catalog.gd")
var selected_stage_id: String = "moon"
var _newly_cleared := ""
var special_mode: String = ""
var dungeon_floor: int = 1
var abyss_tier: int = 1
var dungeon_blessings: Array[String] = []
var world_boss_id: String = ""
var spire_floor: int = 1
var pvp_opponent_id: String = ""
var daily_rift_id: String = ""
var special_trial_id: String = ""
var elemental_stage_id: String = ""
var boss_rush_id: String = ""
var story_chapter_id: String = ""
var story_choice_buff: String = ""
var special_stage_settled: bool = false
var run_revive_used: bool = false
const DUNGEON_CATALOG := preload("res://scripts/services/dungeon_catalog.gd")
const BONUS_STAGE_CATALOG := preload("res://scripts/services/bonus_stage_catalog.gd")
const WORLD_BOSS_CATALOG := preload("res://scripts/services/world_boss_catalog.gd")
const SPIRE_TOWER_CATALOG := preload("res://scripts/services/spire_tower_catalog.gd")
const PVP_ARENA_CATALOG := preload("res://scripts/services/pvp_arena_catalog.gd")
const DAILY_RIFT_CATALOG := preload("res://scripts/services/daily_rift_catalog.gd")
const SPECIAL_TRIAL_CATALOG := preload("res://scripts/services/special_trial_catalog.gd")
const ELEMENTAL_STAGE_CATALOG := preload("res://scripts/services/elemental_stage_catalog.gd")
const BOSS_RUSH_CATALOG := preload("res://scripts/services/boss_rush_catalog.gd")
const STORY_CAMPAIGN_CATALOG := preload("res://scripts/services/story_campaign_catalog.gd")
var campaign_clears: Array[String] = []
var campaign_save_path: String = "user://campaign.cfg"
var run_mode: String = "campaign"
var endless_start_time: float = 0.0
var endless_start_kills: int = 0
var endless_best: Dictionary = {}
var endless_last_practice: Dictionary = {}
const ENDLESS_ROTATION := preload("res://scripts/services/endless_rotation.gd")
var endless_order: Array[String] = []
var endless_count_baseline: Dictionary = {}
var boss_kills_total: int = 0
var critical_strikes_enabled: bool = true
var critical_hits: int = 0
var peak_critical_damage: float = 0.0
var critical_feedback_timer: float = 0.0
var wallet_gold: int = 0
var wallet_dirty: bool = false
var wallet_timer: float = 0.0
# 自動挑升級卡：R94 起遊戲本身不再打開（自動戰鬥不替玩家選卡），只留給測試與試玩機器人模擬用。
var auto_upgrade_enabled: bool = false
# R94：自動戰鬥（自動旋斬，封隙開啟時隊長自己走去封隙）。手機第一局與完成第一次封隙前預設關。
var auto_battle_enabled: bool = false
var xp_fraction: float = 0.0
# R94：限時最終頭目與過關方式。
var final_boss_spawned: bool = false
var final_boss_killed: bool = false
var final_boss_seals: int = 0
var final_boss_spawn_time: float = -1.0
# R94.3：三道封隙完成就提早叫出最終頭目（還沒到時間上限）；打倒它才過關，結算寫「封隙提早叫出」。
var final_boss_early: bool = false
var clear_route: String = ""
var seal_bonus_gold: int = 0
var summon_director: Node = null
var summon_screen: Node = null
var paid_summon: Dictionary = {}
var tactical_director: Node = null

const CONTRACT_POOL: Array = [
	{
		"id": "contract_blood_tax",
		"name": "血稅",
		"flavor": "刀幫你磨利了。利息，從傷口收。",
		"description": "全隊傷害 +12%，受擊傷害 +10%。",
		"rule_change": false
	},
	{
		"id": "contract_golden_famine",
		"name": "金饑",
		"flavor": "金幣儘管撿。選擇，我先保管。",
		"description": "金幣掉落 +40%；90 秒前升級只給 2 張選項。",
		"rule_change": true
	},
	{
		"id": "contract_quiet_veil",
		"name": "靜幕",
		"flavor": "先借你一分鐘清靜。後面要還。",
		"description": "前 60 秒怪比較少；60 秒後會加快補回來。",
		"rule_change": true
	},
	{
		"id": "contract_elite_beacon",
		"name": "菁英信標",
		"flavor": "我替你點了盞燈。牠們看得到。",
		"description": "首隻菁英提前到 35 秒；每隻多 3 金幣。",
		"rule_change": true
	},
	{
		"id": "contract_glass_magnet",
		"name": "玻璃磁界",
		"flavor": "東西我幫你撿，骨頭我抽一點。",
		"description": "開局即啟用磁暴回收；全隊最大 HP -8%。",
		"rule_change": true
	},
	{
		"id": "contract_single_thread",
		"name": "單線協定",
		"flavor": "只寫隊長的名字。其他人？誰？",
		"description": "隊長傷害 +18%；隊員傷害 -10%。",
		"rule_change": true
	}
]

const SHOP_POOLS: Dictionary = {
	"recovery": [
		{"id": "heal_30", "name": "裂隙急救", "description": "回復全隊 30 HP。", "base_cost": 8, "weight": 3.0},
		{"id": "heal_55", "name": "深層急救", "description": "回復全隊 55 HP。", "base_cost": 14, "weight": 1.35},
		{"id": "temporary_shield", "name": "帷幕護盾", "description": "全隊獲得 30 點暫時護盾，持續 12 秒。", "base_cost": 12, "weight": 2.0}
	],
	"power": [
		{"id": "random_qualitative", "name": "偏壓改裝", "description": "隨機取得一張武器新效果。", "base_cost": 18, "weight": 2.0},
		{"id": "targeted_qualitative", "name": "定向改裝", "description": "指定一張目前可用的武器新效果。", "base_cost": 24, "weight": 1.4},
		{"id": "squad_damage_boost", "name": "裂隙過載", "description": "全隊傷害 +15%，持續 20 秒。", "base_cost": 10, "weight": 1.8}
	],
	"gamble": [
		{"id": "refresh_shop", "name": "重整庫存", "description": "刷新本店商品。", "base_cost": 4, "weight": 2.0},
		{"id": "elite_xp_lure", "name": "菁英餌標", "description": "下一隻菁英會多掉一大顆經驗。", "base_cost": 9, "weight": 1.6}
	]
}

# R94.3（第三次體驗試玩手 031、P2-7：身上 4002 到兩萬多金幣，商亭只賣 8～28 金幣）：金幣照舊跨局累積，
# 商亭多一層「高階商品」讓有錢的玩家有地方花；原本的三張便宜商品照舊留給新玩家。
# 開商亭（或重整庫存）時照身上的金幣決定：不到 500 只有原本三張；500～2999 多一張「高階」（300～500 金幣）；
# 3000 以上多一張「頂級」（1500～2500 金幣）。效果是一般商品的好幾倍，但都是一次性或限時的：
# 回血不加血量上限、傷害加成有時限且不疊加（買第二次只取較高的加成與較長的時間）、新效果就是升級卡那幾張。
# 價格固定、不隨時間漲（一般商品照舊隨時間漲）。數字與理由見 docs/OPTIM_PLAN_R94_3A.md。
const PREMIUM_SHOP_TIERS: Array[Dictionary] = [
	{"tier": 2, "min_gold": 3000},
	{"tier": 1, "min_gold": 500},
]
const PREMIUM_SHOP_POOL: Array[Dictionary] = [
	{"id": "premium_heal", "weight": 1.0, "tiers": {
		1: {"name": "高階急救包", "description": "回復全隊 120 HP，再給 40 點護盾 15 秒。", "cost": 300, "heal": 120.0, "shield": 40.0, "shield_seconds": 15.0},
		2: {"name": "頂級急救包", "description": "全隊回滿血，再給 100 點護盾 20 秒。", "cost": 1500, "heal": 100000.0, "shield": 100.0, "shield_seconds": 20.0}}},
	{"id": "premium_damage", "weight": 1.0, "tiers": {
		1: {"name": "高階強攻令", "description": "全隊傷害 +30%，持續 45 秒。", "cost": 400, "damage_bonus": 0.30, "seconds": 45.0},
		2: {"name": "頂級強攻令", "description": "全隊傷害 +50%，持續 60 秒。", "cost": 2000, "damage_bonus": 0.50, "seconds": 60.0}}},
	{"id": "premium_upgrade", "weight": 1.0, "tiers": {
		1: {"name": "高階改裝", "description": "隨機取得 2 張武器新效果。", "cost": 500, "upgrades": 2},
		2: {"name": "頂級改裝", "description": "隨機取得 3 張武器新效果。", "cost": 2500, "upgrades": 3}}},
]

const PLAYER_UPGRADE_POOL: Array = [
	{
		"id": "move_speed",
		"name": "疾步校準",
		"description": "+20 移動速度",
		"weight": 1,
		"max_level": 6
	},
	{
		"id": "max_hp",
		"name": "裂隙護甲",
		"description": "+20 最大 HP，並回復 20 HP",
		"weight": 1,
		"max_level": 5
	},
	{
		"id": "pickup_radius",
		"name": "回收磁場",
		"description": "+24 拾取範圍",
		"weight": 1,
		"max_level": 5
	}
]

const FALLBACK_UPGRADE_POOL: Array = [
	{
		"id": "fallback_heal",
		"name": "緊急回血",
		"description": "全隊回復 18 HP。能升的都升滿了才會出現。",
		"weight": 1,
		"upgrade_category": "fallback"
	},
	{
		"id": "fallback_gold",
		"name": "裂隙拾荒",
		"description": "立刻取得 8 金幣。能升的都升滿了才會出現。",
		"weight": 1,
		"upgrade_category": "fallback"
	},
	{
		"id": "fallback_damage",
		"name": "短路超載",
		"description": "全隊傷害 +15%，持續 12 秒。能升的都升滿了才會出現。",
		"weight": 1,
		"upgrade_category": "fallback"
	}
]

const AFFIX_TOASTS: Dictionary = {
	"affix_split": "裂殖菁英：打死會再分出兩隻，旁邊先清乾淨",
	"affix_field": "力場菁英：靠太近腳會變重，拉開再打",
	"affix_swift": "迅捷菁英：會突然衝過來，看牠一頓就往旁邊閃"
}

var arena: Node = null
var player: Node = null
var squad_manager: Node = null
var loot_director: Node = null

var game_running: bool = false
var is_game_over: bool = false
var waiting_for_upgrade: bool = false
var waiting_for_shop: bool = false
var waiting_for_contract: bool = false
var stage_victory_pending: bool = false
var manual_paused: bool = false
var system_pause_owners: Dictionary = {}

var elapsed_time: float = 0.0
var kills: int = 0
var gold: int = 0
var gold_earned: int = 0
var level: int = 1
var xp: int = 0
var xp_required: int = 24
# R94.2（第三次體驗試玩手 169、173：Lv.25 開局打第 2 關，2 分 49 秒一張升級卡都沒有，只有 3 人）：
# 原本升級要的經驗照「等級」算（Lv.25 一級要九千多），又疊上開局經驗打折，後面的局幾乎不升級。
# 改成照「本局已升了幾級」算：本局開局等級是 run_start_level，局內第 N 次升級要的經驗和新存檔第一局的
# 第 N 次一樣（required_xp_for_level(run_level_step())）。跨局等級帶來的血量成長（A2）照舊看 level。
var run_start_level: int = 1
# 帶等級開局的局，本局第一次升級至少先有 CARRY_HEAD_START 條經驗：新存檔第一局要約 30 秒才第一次升級，
# 帶等級進來的局不會比新存檔慢（目標 30 秒內第一次升級）。
const CARRY_HEAD_START := 0.25
var stats_timer: float = 0.0
var touch_move_vector: Vector2 = Vector2.ZERO
var upgrade_counts: Dictionary = {}
var elites_spawned: int = 0
var elites_killed: int = 0
var elite_spawn_times: Array[float] = []
var elite_kill_times: Array[float] = []
var boss_active: bool = false
var boss_spawned: bool = false
var boss_killed: bool = false
var boss_spawn_time: float = -1.0
var boss_kill_time: float = -1.0
var boss_phase_two_time: float = -1.0
var boss_phase_two_hazards_triggered: int = 0
var last_boss_phase_two_hazard_stage: String = ""
var next_shop_time: float = SHOP_FIRST_TIME
var shop_schedule_index: int = 0
var shop_refresh_count: int = 0
var _open_stock: Array = []
var _gear_milestone := 0
var _gear_retry := {}
var forced_run_seed: int = 0
const STARTING_BUILD := preload("res://scripts/services/starting_build_catalog.gd")
var pending_starting_formal := false
var pending_starting_team := "legacy"
var pending_starting_node := ""
var active_starting_formal := false
var active_starting_team := "legacy"
var active_starting_node := ""
var starting_run_id := ""
var pending_expedition_settlements: Dictionary = {}
var expedition_seeded := false
var starting_step_timer := 0.0
var starting_benefits: Dictionary = {}
var open_preparation_on_menu := false
var open_menu_route_on_return: Dictionary = {}
var boss_rush_target_bosses: int = 3
var boss_rush_defeated: int = 0
var world_boss_defeated_count: int = 0
var dungeon_floor_blessing_pending: bool = false
var pending_starting_settlements: Dictionary = {}
var current_run_seed: int = 0
var current_run_theme_id: String = ""
var current_run_theme_name: String = ""
var magnetic_reclaim_enabled: bool = false
var active_contract_id: String = ""
var active_contract_name: String = "無契約"
var contract_modifiers: Dictionary = {}
var temporary_squad_damage_timer: float = 0.0
# R94.3：高階商品「強攻令」的傷害加成（和一般商品的 +15% 分開算）。
var premium_damage_bonus: float = 0.0
var premium_damage_timer: float = 0.0
var combo_fire_rate_timer: float = 0.0
var next_elite_bonus_xp: int = 0
var echo_shards_awarded_this_run: int = 0
var echo_shard_eligible_totals: Dictionary={}
var _settled_counts: Dictionary = {}
var seen_affix_toasts: Dictionary = {}
var pending_toasts: Array[String] = []
var run_token: int = 0
var hit_stop_token: int = 0
var time_scale_owner_tokens: Dictionary = {}
var time_scale_owner_scales: Dictionary = {}
var time_scale_next_token: int = 1
var stats_emit_pending: bool = false
var camera_threat_zoom_timer: float = 0.0
var combo_count: int = 0
var combo_last_kill_time: float = -999.0
var last_combo_pulse_count: int = 0
var last_combo_milestone_count: int = 0
var upgrade_entry_token: int = 0
var contribution: Dictionary = {}
var bond_benefits := {"healing":0.0,"prevented":0.0,"triggers":0}
var combat_metrics_enabled: bool = false
var combat_damage_by_weapon: Dictionary = {}
var combat_damage_by_component: Dictionary = {}
var combat_damage_total: float = 0.0
# Debug-build capture aid. Runtime systems may read this flag only to raise
# presentation LOD; gameplay cadence and release builds must remain unchanged.
var screenshot_beauty_mode: bool = false
var tactical_launch: bool = false

const META_HP_APPLIED_KEY := "_cv_meta_hp_multiplier_applied"
const META_PICKUP_APPLIED_KEY := "_cv_meta_pickup_bonus_applied"


func _ready() -> void:
	if not preload("res://scripts/services/qa_bridge.gd").qa_active():
		if not preload("res://scripts/services/complete_save.gd").recover():
			push_error("Cloud restore recovery incomplete")
		# 先補救再留副本：存檔不見或壞掉時，用上次自動留的那份補回來。
		elif SAVE_SHELF.rescue():
			announce.call_deferred("存檔讀不出來，已經用手機自動留的那份補回來了。")
		else:
			SAVE_SHELF.stash()
	campaign_save_path=preload("res://scripts/services/qa_bridge.gd").save_path(campaign_save_path)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var second_tap: GDScript = preload("res://scripts/ui/second_tap.gd")
	second_tap.on = not preload("res://scripts/services/qa_bridge.gd").qa_active()
	add_child(second_tap.new())
	_load_campaign()


func _load_campaign() -> void:
	var campaign := ConfigFile.new()
	campaign_clears = []
	endless_best = {}
	endless_last_practice = {}
	wallet_gold = 0
	wallet_dirty = false
	wallet_timer = 0.0
	if SAFE_CONFIG.fetch(campaign, campaign_save_path) != OK:
		return
	var saved_clears: Variant = campaign.get_value("campaign", "clears", [])
	if saved_clears is Array or saved_clears is PackedStringArray:
		for value in saved_clears:
			if not STAGE_CATALOG.get_stage(str(value)).is_empty() and not campaign_clears.has(str(value)):
				campaign_clears.append(str(value))
	var saved_best: Variant = campaign.get_value("campaign", "endless_best", {})
	if saved_best is Dictionary:
		endless_best = saved_best.duplicate(true)
	var saved_practice: Variant = campaign.get_value("campaign", "endless_last_practice", {})
	if saved_practice is Dictionary:
		for stage_id in saved_practice:
			if stage_id is String and not STAGE_CATALOG.get_stage(stage_id).is_empty() and not ENDLESS_ROTATION.practice_text(saved_practice[stage_id]).is_empty():
				endless_last_practice[stage_id] = saved_practice[stage_id]
	var saved_gold: Variant = campaign.get_value("campaign", "wallet_gold", 0)
	if saved_gold is int or saved_gold is float or (saved_gold is String and saved_gold.is_valid_int()):
		wallet_gold = maxi(0, int(saved_gold))
	# 重新打開遊戲也從還沒打通的那一關開始，不會又回到第 1 關。
	selected_stage_id = get_frontier_stage_id()


func select_stage(stage_id: String) -> bool:
	if STAGE_CATALOG.get_stage(stage_id).is_empty():
		return false
	selected_stage_id = stage_id
	return true


func is_stage_unlocked(stage_id: String) -> bool:
	return STAGE_CATALOG.is_stage_unlocked(stage_id, campaign_clears)


func get_frontier_stage_id() -> String:
	return STAGE_CATALOG.frontier_stage_id(campaign_clears)


func ensure_unlocked_selected_stage() -> String:
	if not is_stage_unlocked(selected_stage_id):
		selected_stage_id = get_frontier_stage_id()
	return selected_stage_id


func mark_stage_cleared_from_story(chapter_id: String) -> void:
	var sid := STAGE_CATALOG.stage_id_for_chapter(chapter_id)
	if sid == "" or campaign_clears.has(sid):
		return
	campaign_clears.append(sid)
	_save_campaign()


var _pending_resume_snapshot: Dictionary = {}
var run_gear_levels: Dictionary = {}
const EXPEDITION_GROWTH := preload("res://scripts/services/expedition_growth.gd")
var carry_speed := 1.0
var dash_research := 1.0
var gear_effects := preload("res://scripts/services/gear_modifiers.gd").new()
var _pending_upgrade_keys: Array[String] = []
var _dungeon_floor_reward: Dictionary = {}


func start_selected_stage(mode: String = "campaign") -> bool:
	return _start_stage(selected_stage_id, mode)


func start_campaign_stage(stage_id: String = "") -> bool:
	var target := selected_stage_id if stage_id == "" else stage_id
	if not is_stage_unlocked(target):
		announce("尚未解鎖：%s" % STAGE_CATALOG.unlock_requirement_text(target))
		return false
	return _start_stage(target, "campaign")


func _start_stage(stage_id: String, mode: String, allow_locked: bool = false) -> bool:
	_retry_gear_rewards()
	if _pending_resume_snapshot.is_empty() and (not _gear_retry.is_empty() or not MetaProgress.armory.can_start()):
		announce("軍械庫滿了。先到軍械庫領取或分解裝備，再出擊。")
		return false
	if STAGE_CATALOG.get_stage(stage_id).is_empty():
		announce("這一關暫時打不開，請換一關試試。")
		push_warning("Cannot start unknown stage: %s" % stage_id)
		return false
	if mode == "campaign" and not allow_locked and not is_stage_unlocked(stage_id):
		announce("尚未解鎖：%s" % STAGE_CATALOG.unlock_requirement_text(stage_id))
		return false
	# The new Arena enters the tree at the end of this frame. Commit the
	# selection only after the scene request succeeds, before Arena._ready().
	var err := get_tree().change_scene_to_file("res://scenes/arena/Arena.tscn")
	if err != OK:
		push_error("Cannot open Arena for %s (%s): %s" % [stage_id, mode, error_string(err)])
		return false
	selected_stage_id = stage_id
	special_mode = ""
	story_chapter_id = ""
	story_choice_buff = ""
	dungeon_floor_blessing_pending = false
	_dungeon_floor_reward = {}
	abyss_tier = 1
	boss_phase_two_hazards_triggered = 0
	last_boss_phase_two_hazard_stage = ""
	special_stage_settled = false
	run_revive_used = false
	forced_run_seed = 0
	prepare_starting_build()
	run_mode = "endless" if mode == "endless" else "campaign"
	tactical_launch = false
	game_running = false
	manual_paused = false
	system_pause_owners.clear()
	clear_time_scale_owners()
	get_tree().paused = false
	return true


func start_endless_stage(stage_id: String = "") -> bool:
	var target := selected_stage_id if stage_id == "" else stage_id
	return campaign_clears.has(target) and _start_stage(target, "endless")


func start_dungeon_run(floor_num: int = 1, keep_blessings: bool = false, tier: int = -1) -> bool:
	var resolved_tier := 1
	if keep_blessings and tier <= 0:
		resolved_tier = clampi(abyss_tier, 1, DUNGEON_CATALOG.MAX_TIER)
	elif tier > 0:
		resolved_tier = clampi(tier, 1, DUNGEON_CATALOG.MAX_TIER)
	else:
		var selected: Variant = MetaProgress.get("abyss_selected_tier") if MetaProgress != null else null
		resolved_tier = clampi(int(selected), 1, DUNGEON_CATALOG.MAX_TIER) if selected != null else 1
	var fdef := DUNGEON_CATALOG.floor_def(floor_num)
	var ok := _start_stage(str(fdef.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "dungeon"
	dungeon_floor = int(fdef.floor)
	abyss_tier = resolved_tier
	dungeon_floor_blessing_pending = false
	if not keep_blessings:
		dungeon_blessings.clear()
	special_stage_settled = false
	if abyss_tier > 1:
		var tdef := DUNGEON_CATALOG.tier_def(abyss_tier)
		queue_toast("進入裂隙地宮：%s・%s（目標 %d 擊殺）" % [str(tdef.name), str(fdef.name), int(fdef.target_kills)])
	else:
		queue_toast("進入裂隙地宮：%s（目標 %d 擊殺）" % [str(fdef.name), int(fdef.target_kills)])
	return true


func advance_dungeon_floor(blessing_id: String = "") -> bool:
	if blessing_id != "" and not dungeon_blessings.has(blessing_id):
		dungeon_blessings.append(blessing_id)
	if dungeon_floor >= DUNGEON_CATALOG.MAX_FLOOR:
		return false
	return start_dungeon_run(dungeon_floor + 1, true)


func start_bonus_stage_run() -> bool:
	var cfg := BONUS_STAGE_CATALOG.config()
	var ok := _start_stage(str(cfg.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "bonus"
	dungeon_blessings.clear()
	world_boss_id = ""
	special_stage_settled = false
	queue_toast("進入獎勵關卡：%s（限時 %d 秒）" % [str(cfg.name), int(cfg.time_limit)])
	return true


func start_world_boss_run(boss_id: String = "wb_abyss_wyrm") -> bool:
	var bdef := WORLD_BOSS_CATALOG.boss_def(boss_id)
	var ok := _start_stage(str(bdef.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "world_boss"
	world_boss_id = str(bdef.id)
	world_boss_defeated_count = 0
	dungeon_blessings.clear()
	special_stage_settled = false
	queue_toast("世界王討伐開始：%s（限時 %d 秒）" % [str(bdef.name), int(WORLD_BOSS_CATALOG.TIME_LIMIT)])
	return true


func start_spire_run(floor_num: int = 1) -> bool:
	var fdef := SPIRE_TOWER_CATALOG.floor_def(floor_num)
	var ok := _start_stage(str(fdef.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "spire"
	spire_floor = int(fdef.floor)
	dungeon_blessings.clear()
	world_boss_id = ""
	pvp_opponent_id = ""
	special_stage_settled = false
	queue_toast("進入裂隙高塔：%s（目標 %d 擊殺）" % [str(fdef.name), int(fdef.target_kills)])
	return true


func start_pvp_duel_run(opp_id: String = "pvp_even") -> bool:
	var power := MetaProgress.get_squad_combat_power() if MetaProgress != null and MetaProgress.has_method("get_squad_combat_power") else 1000
	var rating := int(MetaProgress.pvp_rating) if MetaProgress != null else 1000
	var opp := PVP_ARENA_CATALOG.opponent_by_id(opp_id, power, rating)
	var ok := _start_stage(str(opp.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "pvp"
	pvp_opponent_id = str(opp.id)
	dungeon_blessings.clear()
	world_boss_id = ""
	special_stage_settled = false
	queue_toast("60 秒打怪競速，對手 %s（目標 %d 擊殺）" % [str(opp.name), int(opp.target_kills)])
	return true


func start_daily_rift_run(rift_id: String = "") -> bool:
	var rdef := DAILY_RIFT_CATALOG.today_rift() if rift_id == "" else DAILY_RIFT_CATALOG.rift_by_id(rift_id)
	var ok := _start_stage(str(rdef.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "daily_rift"
	daily_rift_id = str(rdef.id)
	dungeon_blessings.clear()
	world_boss_id = ""
	special_stage_settled = false
	queue_toast("每日詞條突襲：%s（%s）" % [str(rdef.name), str(rdef.affix_desc)])
	return true


func start_special_trial_run(trial_id: String = "trial_dunes") -> bool:
	var tdef := SPECIAL_TRIAL_CATALOG.trial_by_id(trial_id)
	var ok := _start_stage(str(tdef.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "special_trial"
	special_trial_id = str(tdef.id)
	dungeon_blessings.clear()
	world_boss_id = ""
	special_stage_settled = false
	queue_toast("秘境試煉：%s（目標 %d 擊殺・必掉專屬秘寶！）" % [str(tdef.name), int(tdef.target_kills)])
	return true


func start_elemental_stage_run(elem_id: String = "elem_light") -> bool:
	var edef := ELEMENTAL_STAGE_CATALOG.stage_by_id(elem_id)
	var ok := _start_stage(str(edef.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "elemental"
	elemental_stage_id = str(edef.id)
	dungeon_blessings.clear()
	world_boss_id = ""
	special_stage_settled = false
	queue_toast("元素關卡：%s（目標 %d 擊殺）" % [str(edef.name), int(edef.target_kills)])
	return true


func start_boss_rush_run(tier_id: String = "rush_tier1") -> bool:
	var tdef := BOSS_RUSH_CATALOG.tier_by_id(tier_id)
	var ok := _start_stage(str(tdef.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "boss_rush"
	boss_rush_id = str(tdef.id)
	var tier_num := int(tdef.get("tier", 1))
	boss_rush_target_bosses = 3 if tier_num <= 1 else (5 if tier_num == 2 else 7)
	boss_rush_defeated = 0
	dungeon_blessings.clear()
	world_boss_id = ""
	special_stage_settled = false
	queue_toast("首領連戰：%s（連斬 %d 王・必掉鑰匙）" % [str(tdef.name), boss_rush_target_bosses])
	return true


func start_contract_trial_run(trial_id: String = "trial_dunes") -> bool:
	var ok := start_special_trial_run(trial_id)
	if ok:
		tactical_launch = true
	return ok


func start_campaign_with_story_choice(stage_id: String, choice_buff: String = "") -> bool:
	var ok := _start_stage(stage_id, "campaign", false)
	if not ok:
		return false
	story_choice_buff = choice_buff
	if choice_buff == "dmg":
		queue_toast("照你說的打：全隊傷害 +15%")
	elif choice_buff == "hp":
		queue_toast("照你說的打：最大生命 +25%・封隙 +20%")
	return true


func start_story_chapter_run(chapter_id: String = "ch1_moon_alert", choice_buff: String = "dmg") -> bool:
	var ch := STORY_CAMPAIGN_CATALOG.chapter_by_id(chapter_id)
	var ok := _start_stage(str(ch.stage_id), "campaign", true)
	if not ok:
		return false
	special_mode = "story"
	story_chapter_id = str(ch.id)
	story_choice_buff = choice_buff
	dungeon_blessings.clear()
	world_boss_id = ""
	special_stage_settled = false
	var buff_txt := "傷害 +15%" if choice_buff == "dmg" else "生命 +25%"
	queue_toast("主線劇情：%s（%s・目標 %d 擊殺）" % [str(ch.name), buff_txt, int(ch.target_kills)])
	return true


func revive_leader_in_place() -> bool:
	if run_revive_used:
		return false
	# R93: require live captain target before consuming revive quota.
	var leader := _revive_target()
	if leader == null or not leader.has_method("revive_in_place"):
		return false
	if MetaProgress != null and MetaProgress.has_method("consume_ad_channel"):
		MetaProgress.consume_ad_channel("revive")
	elif MetaProgress != null and MetaProgress.has_method("consume_ad_quota"):
		MetaProgress.consume_ad_quota()
	run_revive_used = true
	is_game_over = false
	game_running = true
	waiting_for_upgrade = false
	waiting_for_shop = false
	waiting_for_contract = false
	manual_paused = false
	system_pause_owners.erase("game_over")
	player = leader
	leader.revive_in_place()
	_sync_pause_state()
	emit_stats()
	announce("滿血原地復活！3 秒內不會受傷！")
	return true


func _revive_target() -> Node:
	if squad_manager != null and is_instance_valid(squad_manager):
		var captain: Variant = squad_manager.get("leader")
		if captain is Node and is_instance_valid(captain):
			return captain as Node
	if is_inside_tree():
		var tagged := get_tree().get_first_node_in_group("players")
		if tagged != null and is_instance_valid(tagged):
			return tagged
	return null


func get_special_mode_damage_multiplier() -> float:
	if special_mode == "dungeon":
		var bl := DUNGEON_CATALOG.aggregate_blessings(dungeon_blessings)
		return 1.0 + float(bl.get("damage", 0.0))
	if special_mode == "daily_rift":
		var rdef := DAILY_RIFT_CATALOG.rift_by_id(daily_rift_id)
		return float(rdef.get("player_dmg_mult", 1.0))
	if special_mode == "elemental":
		var edef := ELEMENTAL_STAGE_CATALOG.stage_by_id(elemental_stage_id)
		return float(edef.get("player_dmg_mult", 1.2))
	if story_choice_buff == "dmg":
		return 1.15
	return 1.0


func get_dungeon_seal_speed_multiplier() -> float:
	if special_mode != "dungeon":
		return 1.0
	var bl := DUNGEON_CATALOG.aggregate_blessings(dungeon_blessings)
	return 1.0 + float(bl.get("seal_speed", 0.0))


func get_special_mode_hp_multiplier() -> float:
	var mult := 1.0
	if special_mode == "dungeon":
		var bl := DUNGEON_CATALOG.aggregate_blessings(dungeon_blessings)
		mult *= 1.0 + float(bl.get("max_hp", 0.0))
	if story_choice_buff == "hp":
		mult *= 1.25
	return mult


func get_special_mode_enemy_hp_multiplier() -> float:
	match special_mode:
		"bonus":
			return 0.85
		"dungeon":
			var base_hp := 1.25 if dungeon_floor <= 1 else (1.85 if dungeon_floor == 2 else 2.60)
			var tdef := DUNGEON_CATALOG.tier_def(abyss_tier)
			return base_hp * float(tdef.get("hp_mult", 1.0))
		"spire":
			var f := clampi(spire_floor, 1, SPIRE_TOWER_CATALOG.MAX_FLOOR)
			var base_m := 1.15 + float(f - 1) * 0.14
			return base_m * (1.15 if (f % 5) == 0 else 1.0)
		"world_boss":
			var bdef := WORLD_BOSS_CATALOG.boss_def(world_boss_id)
			var tier := int(bdef.get("tier", 1))
			return 2.0 if tier <= 1 else (3.0 if tier == 2 else (4.2 if tier == 3 else (4.8 if tier == 4 else 5.5)))
		"daily_rift":
			var rdef := DAILY_RIFT_CATALOG.rift_by_id(daily_rift_id)
			return float(rdef.get("enemy_hp_mult", 1.25))
		"special_trial":
			var tdef := SPECIAL_TRIAL_CATALOG.trial_by_id(special_trial_id)
			return float(tdef.get("enemy_hp_mult", 1.5))
		"elemental":
			var edef := ELEMENTAL_STAGE_CATALOG.stage_by_id(elemental_stage_id)
			return float(edef.get("enemy_hp_mult", 1.5))
		"boss_rush":
			var bdef2 := BOSS_RUSH_CATALOG.tier_by_id(boss_rush_id)
			return float(bdef2.get("enemy_hp_mult", 2.0))
		"story":
			var sch := STORY_CAMPAIGN_CATALOG.chapter_by_id(story_chapter_id)
			return float(sch.get("enemy_hp_mult", 1.0))
		_:
			return 1.0


func get_special_mode_enemy_damage_multiplier() -> float:
	match special_mode:
		"bonus":
			return 0.75
		"dungeon":
			var base_dmg := 1.10 if dungeon_floor <= 1 else (1.30 if dungeon_floor == 2 else 1.55)
			var tdef := DUNGEON_CATALOG.tier_def(abyss_tier)
			return base_dmg * float(tdef.get("damage_mult", 1.0))
		"spire":
			var f := clampi(spire_floor, 1, SPIRE_TOWER_CATALOG.MAX_FLOOR)
			return 1.05 + float(f - 1) * 0.04
		"world_boss":
			var bdef := WORLD_BOSS_CATALOG.boss_def(world_boss_id)
			var tier := int(bdef.get("tier", 1))
			return 1.30 if tier <= 1 else (1.55 if tier == 2 else (1.80 if tier == 3 else (2.05 if tier == 4 else 2.30)))
		"daily_rift":
			var rdef := DAILY_RIFT_CATALOG.rift_by_id(daily_rift_id)
			return float(rdef.get("enemy_dmg_mult", 1.10))
		"special_trial":
			var tdef := SPECIAL_TRIAL_CATALOG.trial_by_id(special_trial_id)
			return float(tdef.get("enemy_dmg_mult", 1.20))
		"boss_rush":
			var brdef := BOSS_RUSH_CATALOG.tier_by_id(boss_rush_id)
			return float(brdef.get("enemy_dmg_mult", 1.25))
		_:
			return 1.0


func get_special_mode_banner_text() -> String:
	if special_mode == "dungeon":
		var tier_prefix := "深淵地宮 %d階 " % abyss_tier if abyss_tier > 1 else "深淵地宮 "
		if dungeon_floor >= DUNGEON_CATALOG.MAX_FLOOR:
			return "%s%d/%d 層・擊破守關頭目" % [tier_prefix, dungeon_floor, DUNGEON_CATALOG.MAX_FLOOR]
		var fdef := DUNGEON_CATALOG.floor_def(dungeon_floor)
		var rem := maxi(0, int(fdef.target_kills) - kills)
		return "%s%d/%d 層・剩 %d 擊殺" % [tier_prefix, dungeon_floor, DUNGEON_CATALOG.MAX_FLOOR, rem]
	if special_mode == "bonus":
		var cfg := BONUS_STAGE_CATALOG.config()
		var left := maxf(0.0, float(cfg.time_limit) - elapsed_time)
		return "星輝金庫・剩 %.0f 秒・金幣 +%d" % [left, gold_earned]
	if special_mode == "world_boss":
		var bdef := WORLD_BOSS_CATALOG.boss_def(world_boss_id)
		var left := maxf(0.0, WORLD_BOSS_CATALOG.TIME_LIMIT - elapsed_time)
		var score := kills * 10 + elites_killed * 45 + world_boss_defeated_count * 250
		return "世界王 %s・剩 %.0f 秒・評分 %d" % [str(bdef.name), left, score]
	if special_mode == "spire":
		var fdef := SPIRE_TOWER_CATALOG.floor_def(spire_floor)
		if bool(fdef.get("is_milestone", false)):
			return "高塔 %d/%d 層・擊破守門王" % [spire_floor, SPIRE_TOWER_CATALOG.MAX_FLOOR]
		var rem := maxi(0, int(fdef.target_kills) - kills)
		return "高塔 %d/%d 層・剩 %d 擊殺" % [spire_floor, SPIRE_TOWER_CATALOG.MAX_FLOOR, rem]
	if special_mode == "pvp":
		var left := maxf(0.0, PVP_ARENA_CATALOG.DUEL_TIME_LIMIT - elapsed_time)
		return "對決試煉・剩 %.0f 秒・擊殺 %d" % [left, kills]
	if special_mode == "daily_rift":
		var rdef := DAILY_RIFT_CATALOG.rift_by_id(daily_rift_id)
		var left := maxf(0.0, DAILY_RIFT_CATALOG.DURATION_SEC - elapsed_time)
		return "%s・剩 %.0f 秒・擊殺 %d" % [str(rdef.name), left, kills]
	if special_mode == "special_trial":
		var tdef := SPECIAL_TRIAL_CATALOG.trial_by_id(special_trial_id)
		var rem := maxi(0, int(tdef.target_kills) - kills)
		return "%s・剩 %d 擊殺" % [str(tdef.name), rem]
	if special_mode == "story":
		var sch := STORY_CAMPAIGN_CATALOG.chapter_by_id(story_chapter_id)
		var rem := maxi(0, int(sch.target_kills) - kills)
		return "%s・目標 %d/%d（剩 %d）" % [str(sch.name), mini(kills, int(sch.target_kills)), int(sch.target_kills), rem]
	if special_mode == "elemental":
		var edef := ELEMENTAL_STAGE_CATALOG.stage_by_id(elemental_stage_id)
		var rem := maxi(0, int(edef.target_kills) - kills)
		return "%s・剩 %d 擊殺" % [str(edef.name), rem]
	if special_mode == "boss_rush":
		return "首領連戰・已斬 %d/%d 王" % [boss_rush_defeated, boss_rush_target_bosses]
	return ""


func get_endless_wave() -> int:
	return 1 + int(maxf(0.0, elapsed_time - endless_start_time) / 30.0) if run_mode == "endless" else 0


func _start_endless_rotation() -> void:
	endless_order = ENDLESS_ROTATION.order(current_run_seed, selected_stage_id, ENDLESS_ROTATION.POOL.size())
	endless_count_baseline = ENDLESS_ROTATION.read_counts(self)


# A hazard cast before the victory choice can finish in endless mode. Its
# outcome belongs to the campaign just like its cast.
func exclude_campaign_hazard(hazard: Node, counter: StringName) -> void:
	if hazard.has_meta(&"campaign_hazard"):
		endless_count_baseline[counter] = int(endless_count_baseline.get(counter, 0)) + 1


func endless_rule(ahead: int = 0) -> String:
	var segment := ENDLESS_ROTATION.segment_of(get_endless_wave()) + ahead
	while endless_order.size() <= segment:
		var previous := "" if endless_order.is_empty() else str(endless_order.back())
		var cycle_index := endless_order.size() / ENDLESS_ROTATION.POOL.size()
		endless_order.append_array(ENDLESS_ROTATION.cycle(current_run_seed, cycle_index, ENDLESS_ROTATION.home_rule(selected_stage_id), previous))
	return endless_order[segment]


# Settlement screens and MetaProgress award wallet gold after recording the
# clear. Persist that final balance even if the player quits on the result.
func save_campaign_progress() -> bool:
	return _save_campaign()


func _save_campaign() -> bool:
	var campaign := ConfigFile.new()
	# 保留檔案裡不認得的欄位。主檔壞掉時先讓開，不然之後每一次都存不進去。
	if FileAccess.file_exists(campaign_save_path) and campaign.load(campaign_save_path)!=OK:
		SAFE_CONFIG.set_aside(campaign_save_path)
		campaign.clear()
	campaign.set_value("campaign", "clears", campaign_clears)
	campaign.set_value("campaign", "endless_best", endless_best)
	campaign.set_value("campaign", "endless_last_practice", endless_last_practice)
	campaign.set_value("campaign", "wallet_gold", wallet_gold)
	var saved := SAFE_CONFIG.store(campaign, campaign_save_path)
	wallet_dirty = not saved
	wallet_timer = 0.0
	return saved


func start_next_stage() -> void:
	if MetaProgress != null and MetaProgress.has_method("sync_hero_level"):
		MetaProgress.sync_hero_level(level, xp, xp_required)
	var next_id := STAGE_CATALOG.get_next_stage_id(selected_stage_id)
	if next_id == "":
		return_to_world_map()
		return
	_start_stage(next_id, "campaign")


## 剛打通一關，回到首頁或地圖時，出擊鈕直接指到下一關。
func _point_to_next_stage() -> void:
	if _newly_cleared != "" and _newly_cleared == selected_stage_id:
		selected_stage_id = get_frontier_stage_id()
	_newly_cleared = ""


func return_to_main_menu_route(panel: String = "", tab: String = "", sub: String = "") -> void:
	_point_to_next_stage()
	_pending_resume_snapshot.clear()
	if MetaProgress != null and MetaProgress.has_method("clear_run_snapshot"):
		MetaProgress.clear_run_snapshot()
	open_menu_route_on_return = {"panel": panel, "tab": tab, "sub": sub} if panel != "" else {}
	game_running = false
	stage_victory_pending = false
	manual_paused = false
	system_pause_owners.clear()
	clear_time_scale_owners()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func restart_current_run_mode() -> bool:
	match special_mode:
		"dungeon":
			return start_dungeon_run(1, false, abyss_tier)
		"bonus":
			return start_bonus_stage_run()
		"spire":
			return start_spire_run(spire_floor)
		"world_boss":
			return start_world_boss_run(world_boss_id)
		"pvp":
			return start_pvp_duel_run(pvp_opponent_id)
		"daily_rift":
			return start_daily_rift_run(daily_rift_id)
		"special_trial":
			return start_special_trial_run(special_trial_id)
		"elemental":
			return start_elemental_stage_run(elemental_stage_id)
		"boss_rush":
			return start_boss_rush_run(boss_rush_id)
		"story":
			return start_story_chapter_run(story_chapter_id, story_choice_buff)
		_:
			return _start_stage(selected_stage_id, run_mode, true)


func return_to_world_map() -> void:
	_point_to_next_stage()
	_pending_resume_snapshot.clear()
	if MetaProgress != null and MetaProgress.has_method("clear_run_snapshot"):
		MetaProgress.clear_run_snapshot()
	game_running = false
	stage_victory_pending = false
	manual_paused = false
	system_pause_owners.clear()
	clear_time_scale_owners()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/WorldMap.tscn")


func start_run(new_arena: Node, new_player: Node, new_squad_manager: Node = null, reset_player: bool = true) -> void:
	_open_stock.clear()
	_gear_milestone=0
	active_starting_formal = pending_starting_formal
	active_starting_team = pending_starting_team if pending_starting_formal else "legacy"
	active_starting_node = pending_starting_node if pending_starting_formal else ""
	pending_starting_formal=false
	pending_starting_node=""
	starting_run_id="%d-%d-%d" % [int(Time.get_unix_time_from_system()*1000000),Time.get_ticks_usec(),run_token+1]
	starting_step_timer=0
	starting_benefits={"healing":0.0,"shield_damage":0.0,"moving_hits":0,"counter_hits":0,"healing_forgone":0.0,"hymn_casts":0,"relay_blasts":0,"step_seconds":0.0}
	tactical_director = null
	clear_time_scale_owners()
	arena = new_arena
	player = new_player
	squad_manager = new_squad_manager
	loot_director = new_arena.get_node_or_null("LootDirector") if is_instance_valid(new_arena) else null
	run_gear_levels = MetaProgress.gear_levels_for_run(_pending_resume_snapshot)
	carry_speed = EXPEDITION_GROWTH.speed(MetaProgress.armory.equipped(),MetaProgress.captain_path)
	dash_research = 0.95 if EXPEDITION_GROWTH.known("joint") else 1.0
	game_running = true
	is_game_over = false
	# 每一局都從這裡開始（主選單、整備出擊、地圖關卡都會走到），廣告復活次數要在這裡歸零。
	run_revive_used = false
	waiting_for_upgrade = false
	waiting_for_shop = false
	waiting_for_contract = false
	stage_victory_pending = false
	boss_kills_total = 0
	endless_start_time = 0.0
	endless_start_kills = 0
	critical_hits = 0
	peak_critical_damage = 0.0
	critical_feedback_timer = 0.0
	manual_paused = false
	elapsed_time = 0.0
	kills = 0
	gold = wallet_gold
	gold_earned = 0
	level = maxi(1, int(MetaProgress.persistent_hero_level)) if MetaProgress != null else 1
	var carried_xp := maxi(0, int(MetaProgress.persistent_hero_xp)) if MetaProgress != null and level > 1 else 0
	var carried_required := maxi(24, int(MetaProgress.persistent_hero_xp_required)) if MetaProgress != null and level > 1 else 24
	# R94.2：等級照舊帶進來（血量跟著長），局內升級從本局第 1 次的經驗需求開始；上次經驗條的進度照比例換過來。
	run_start_level = level
	xp_required = required_xp_for_level(run_level_step())
	xp = carry_xp(carried_xp, carried_required, xp_required)
	if run_start_level > 1:
		xp = maxi(xp, int(ceil(float(xp_required) * CARRY_HEAD_START)))
	xp_fraction = 0.0
	stats_timer = 0.0
	touch_move_vector = Vector2.ZERO
	upgrade_counts.clear()
	_pending_upgrade_keys.clear()
	elites_spawned = 0
	elites_killed = 0
	elite_spawn_times.clear()
	elite_kill_times.clear()
	boss_active = false
	boss_spawned = false
	boss_killed = false
	boss_spawn_time = -1.0
	boss_kill_time = -1.0
	boss_phase_two_time = -1.0
	boss_phase_two_hazards_triggered = 0
	last_boss_phase_two_hazard_stage = ""
	if special_mode != "dungeon":
		abyss_tier = 1
	if is_instance_valid(new_arena) and new_arena.has_method("clear_phase_two_hazards"):
		new_arena.clear_phase_two_hazards()
	final_boss_spawned = false
	final_boss_killed = false
	final_boss_seals = 0
	final_boss_spawn_time = -1.0
	final_boss_early = false
	final_boss_node = null
	final_boss_recal_factor = 1.0
	clear_route = ""
	seal_bonus_gold = 0
	shop_schedule_index = 0
	next_shop_time = _shop_time_for_index(shop_schedule_index)
	shop_refresh_count = 0
	magnetic_reclaim_enabled = false
	bonus_magnet_until_elapsed = -1.0
	active_contract_id = ""
	active_contract_name = "無契約"
	contract_modifiers.clear()
	temporary_squad_damage_timer = 0.0
	premium_damage_bonus = 0.0
	premium_damage_timer = 0.0
	combo_fire_rate_timer = 0.0
	contribution.clear()
	captain_damage_total = 0.0
	member_damage_total = 0.0
	catch_up_peak = 1.0
	catch_up_damage = 0.0
	squad_damage_samples.clear()
	_squad_sample_at = -INF
	vine_snares_cast = 0
	vine_snare_hits = 0
	vine_snares_clean = 0
	ember_rings_cast = 0
	ember_ring_hits = 0
	ember_rings_clean = 0
	storm_pylons_cast = 0
	storm_pylons_grounded = 0
	storm_pylon_hits = 0
	frost_walls_cast = 0
	frost_walls_clean = 0
	frost_wall_hits = 0
	veil_lances_cast = 0
	veil_lances_blocked = 0
	veil_lance_hits = 0
	sand_glyphs_cast = 0
	sand_glyphs_solved = 0
	tide_sigils_cast = 0
	tide_sigils_matched = 0
	tide_wave_hits = 0
	moon_blooms_cast = 0
	moon_blooms_cut = 0
	moon_bloom_heals = 0
	moon_bloom_sprouts = 0
	forge_cores_cast = 0
	forge_cores_set = 0
	forge_cores_far = 0
	forge_core_hits = 0
	forge_core_lagged = 0
	forge_core_drops = 0
	forge_core_overloads = 0
	forge_boss_delays = 0
	sand_storm_hits = 0
	endless_order.clear()
	endless_count_baseline.clear()
	if run_mode == "endless":
		_start_endless_rotation()
	bond_benefits ={"healing":0.0,"prevented":0.0,"triggers":0}
	next_elite_bonus_xp = 0
	echo_shards_awarded_this_run = 0
	echo_shard_eligible_totals.clear()
	_settled_counts.clear()
	special_stage_settled = false
	seen_affix_toasts.clear()
	run_token += 1
	camera_threat_zoom_timer = 0.0
	combo_count = 0
	combo_last_kill_time = -999.0
	last_combo_pulse_count = 0
	last_combo_milestone_count = 0
	upgrade_entry_token += 1
	if AchievementProgress != null and AchievementProgress.has_method("start_run"):
		AchievementProgress.start_run()
	system_pause_owners.clear()
	_sync_pause_state()

	if reset_player and player != null and player.has_method("reset_for_run"):
		player.reset_for_run()
	gear_effects.setup(self,MetaProgress,_pending_resume_snapshot.get("armory_effects",{}))
	_apply_meta_progress_start_effects()
	_apply_gacha_loadout_to_run()
	var resume_choices: Array = []
	if not _pending_resume_snapshot.is_empty():
		var snap := _pending_resume_snapshot.duplicate(true)
		_pending_resume_snapshot.clear()
		# The relay is created by Arena after start_run has returned.
		if is_instance_valid(new_arena) and snap.get("seals") is Dictionary:
			new_arena.set_meta("saved_seals", snap.seals)
		# Reusing the random seed of an ordinary expedition doesn't make it a seeded trial.
		expedition_seeded = snap.get("expedition_seeded", false) == true
		level = maxi(1, int(snap.get("level", level)))
		xp = maxi(0, int(snap.get("xp", xp)))
		xp_required = maxi(10, int(snap.get("xp_required", xp_required)))
		# R94.2：存檔有本局開局等級就照存檔；舊存檔沒有，就當成從這一級開局，經驗條進度照比例換過來。
		if snap.has("run_start_level"):
			run_start_level = clampi(int(snap.get("run_start_level", level)), 1, level)
		else:
			run_start_level = level
			var old_required := xp_required
			xp_required = required_xp_for_level(run_level_step())
			xp = carry_xp(xp, old_required, xp_required)
		kills = maxi(0, int(snap.get("kills", 0)))
		# R94（C 線轉來）：局內金幣就是錢包。繼續上次戰鬥時以錢包為準，兩邊一致；
		# 撤退後在主選單花掉的金幣不會因為存檔裡的舊數字變回來。
		gold = wallet_gold
		gold_earned = maxi(0, int(snap.get("gold_earned", 0)))
		elapsed_time = maxf(0.0, float(snap.get("elapsed_time", 0.0)))
		_restore_run_settlement(snap)
		shop_schedule_index = maxi(0, int(snap.get("shop_schedule_index", 0)))
		next_shop_time = maxf(0.0, float(snap.get("next_shop_time", next_shop_time)))
		xp_fraction = clampf(float(snap.get("xp_fraction", 0.0)), 0.0, 0.999999)
		run_revive_used = snap.get("run_revive_used", false) == true
		elites_killed = maxi(0, int(snap.get("elites_killed", 0)))
		boss_kills_total = maxi(0, int(snap.get("boss_kills_total", 0)))
		if special_mode == "boss_rush":
			boss_rush_defeated = clampi(boss_kills_total, 0, boss_rush_target_bosses - 1)
		elif special_mode == "world_boss":
			world_boss_defeated_count = boss_kills_total
		elif special_mode == "dungeon" and dungeon_floor < DUNGEON_CATALOG.MAX_FLOOR and snap.get("dungeon_floor_reward") is Dictionary:
			dungeon_floor_blessing_pending = true
			_dungeon_floor_reward = snap.dungeon_floor_reward.duplicate(true)
		if tactical_launch:
			var contract := _contract_definition(str(snap.get("active_contract_id", "")))
			if not contract.is_empty():
				active_contract_id = str(contract.id)
				active_contract_name = str(contract.name)
				contract_modifiers = _contract_modifiers_for(active_contract_id)
				_apply_contract_start_effects()
		resume_choices = _restore_run_upgrades(snap)
		if is_instance_valid(loot_director) and snap.get("run_loot") is Dictionary:
			loot_director.restore_snapshot(snap.run_loot)
		if is_instance_valid(squad_manager) and squad_manager.has_method("restore_member_health") and snap.get("squad") is Dictionary:
			squad_manager.restore_member_health(snap.squad)
		var snap_hp := float(snap.get("hp", 0.0))
		if snap_hp > 0.0 and player != null and is_instance_valid(player):
			# R94 A2（A2 線加的最小一段）：上限也一起還原（含局內升級與等級血量），不再被重設後的上限夾掉。
			if player.has_method("restore_run_hp"):
				player.restore_run_hp(snap_hp, float(snap.get("max_hp", 0.0)))
			else:
				player.current_hp = clampf(snap_hp, 1.0, float(player.max_hp))
		if is_instance_valid(loot_director) and snap.get("battle_purchase") is Dictionary:
			loot_director.apply_paid_gear(snap.battle_purchase)
		queue_toast("已恢復存檔進度：Lv.%d・擊殺 %d" % [level, kills])
	_schedule_survival_achievement_timer(run_token)

	if dungeon_floor_blessing_pending and special_mode == "dungeon":
		_show_dungeon_blessings()
	elif not resume_choices.is_empty():
		waiting_for_upgrade = true
		_show_upgrade_choices(resume_choices)
	elif active_contract_id.is_empty() and _should_request_contract():
		_request_contract()
	else:
		emit_stats()
		_emit_pause_changed()


func _process(delta: float) -> void:
	if wallet_dirty:
		wallet_timer += delta
		if wallet_timer >= 2.0 or not game_running:
			_save_campaign()
	if game_running and not get_tree().paused:
		if active_starting_node=="spec_step" and starting_step_timer>0 and is_instance_valid(player) and player.velocity.length()>10: starting_benefits.step_seconds+=minf(delta,starting_step_timer)
		starting_step_timer=maxf(0,starting_step_timer-delta)
		elapsed_time += delta
		if gear_effects.enabled:
			gear_effects.tick(delta)
		critical_feedback_timer = maxf(0.0, critical_feedback_timer - delta)
		if temporary_squad_damage_timer > 0.0:
			temporary_squad_damage_timer = max(temporary_squad_damage_timer - delta, 0.0)
		if premium_damage_timer > 0.0:
			premium_damage_timer = maxf(premium_damage_timer - delta, 0.0)
			if premium_damage_timer <= 0.0:
				premium_damage_bonus = 0.0
		if combo_fire_rate_timer > 0.0:
			combo_fire_rate_timer = max(combo_fire_rate_timer - delta, 0.0)
		if camera_threat_zoom_timer > 0.0:
			camera_threat_zoom_timer = max(camera_threat_zoom_timer - delta, 0.0)
		_tick_combo_break()
		_sample_squad_damage()
		_tick_final_boss_recal()
		stats_timer -= delta
		if stats_timer <= 0.0:
			stats_timer = 0.1
			_check_gear_milestones()
			emit_stats()
		if elapsed_time >= next_shop_time:
			if _request_shop("timed"):
				_schedule_next_shop_after(next_shop_time, elapsed_time)
		_tick_special_mode()


func _tick_special_mode() -> void:
	# A revived captain still needs a way to finish a timed or kill-based stage,
	# even if its one-time payout was already granted at defeat.
	if special_mode == "" or stage_victory_pending or is_game_over:
		return
	if special_mode == "bonus":
		if elapsed_time >= BONUS_STAGE_CATALOG.TIME_LIMIT:
			_complete_special_mode_victory()
		return
	if special_mode == "world_boss":
		if elapsed_time >= WORLD_BOSS_CATALOG.TIME_LIMIT:
			_complete_special_mode_victory()
		return
	if special_mode == "spire":
		var fdef := SPIRE_TOWER_CATALOG.floor_def(spire_floor)
		if not bool(fdef.get("is_milestone", false)) and kills >= int(fdef.target_kills):
			_complete_special_mode_victory()
		return
	if special_mode == "pvp":
		if elapsed_time >= PVP_ARENA_CATALOG.DUEL_TIME_LIMIT:
			_complete_special_mode_victory()
		return
	if special_mode == "daily_rift":
		if elapsed_time >= DAILY_RIFT_CATALOG.DURATION_SEC:
			_complete_special_mode_victory()
		return
	if special_mode == "special_trial":
		var tdef := SPECIAL_TRIAL_CATALOG.trial_by_id(special_trial_id)
		if kills >= int(tdef.target_kills):
			_complete_special_mode_victory()
		return
	if special_mode == "story":
		var sch := STORY_CAMPAIGN_CATALOG.chapter_by_id(story_chapter_id)
		if kills >= int(sch.target_kills):
			_complete_special_mode_victory()
		return
	if special_mode == "elemental":
		var edef := ELEMENTAL_STAGE_CATALOG.stage_by_id(elemental_stage_id)
		if kills >= int(edef.target_kills):
			_complete_special_mode_victory()
		return
	if special_mode == "boss_rush":
		if boss_rush_defeated >= boss_rush_target_bosses:
			_complete_special_mode_victory()
		return
	if special_mode == "dungeon":
		if dungeon_floor_blessing_pending:
			return
		var fdef := DUNGEON_CATALOG.floor_def(dungeon_floor)
		var floor_cleared := kills >= int(fdef.target_kills) or elapsed_time >= float(fdef.time_limit)
		if dungeon_floor >= DUNGEON_CATALOG.MAX_FLOOR and floor_cleared:
			_complete_special_mode_victory()
			return
		if dungeon_floor < DUNGEON_CATALOG.MAX_FLOOR and floor_cleared:
			dungeon_floor_blessing_pending = true
			_dungeon_floor_reward = _settle_dungeon_floor_reward(dungeon_floor)
			save_active_run_snapshot()
			_show_dungeon_blessings()


func _show_dungeon_blessings() -> void:
	# Restoring this prompt must never settle the same floor a second time.
	var rng := RandomNumberGenerator.new()
	rng.seed = current_run_seed + dungeon_floor * 7919
	var picks := DUNGEON_CATALOG.pick_blessings(dungeon_blessings, rng, 3)
	_request_system_pause("dungeon_blessing")
	dungeon_floor_blessing_requested.emit(dungeon_floor, picks, _dungeon_floor_reward)
	emit_stats()


func _complete_special_mode_victory() -> void:
	if stage_victory_pending or is_game_over:
		return
	waiting_for_upgrade = false
	waiting_for_shop = false
	waiting_for_contract = false
	system_pause_owners.clear()
	stage_victory_pending = true
	if MetaProgress != null and MetaProgress.has_method("clear_run_snapshot"):
		MetaProgress.clear_run_snapshot()
	_request_system_pause("stage_victory")
	emit_stats()
	var dungeon_title := ("裂隙地宮・%s" % str(DUNGEON_CATALOG.tier_def(abyss_tier).get("name", ""))) if abyss_tier > 1 else "裂隙地宮"
	var mode_title := dungeon_title if special_mode == "dungeon" else ("世界王討伐" if special_mode == "world_boss" else ("裂隙高塔第 %d 層" % spire_floor if special_mode == "spire" else "星輝金庫"))
	var next_story_id := ""
	if special_mode == "story":
		var sch := STORY_CAMPAIGN_CATALOG.chapter_by_id(story_chapter_id)
		mode_title = str(sch.name)
		next_story_id = STORY_CAMPAIGN_CATALOG.next_chapter_id(story_chapter_id)
	elif special_mode == "elemental":
		var edef := ELEMENTAL_STAGE_CATALOG.stage_by_id(elemental_stage_id)
		mode_title = str(edef.name)
	elif special_mode == "boss_rush":
		mode_title = "首領連戰"
	var summary := {
		"elapsed_time": elapsed_time,
		"kills": kills,
		"gold": gold,
		"gold_earned": gold_earned,
		"level": level,
		"elites_spawned": elites_spawned,
		"elites_killed": elites_killed,
		"boss_spawned": boss_spawned,
		"boss_active": false,
		"boss_phase_two_reached": boss_phase_two_time >= 0.0,
		"boss_killed": true,
		"contract_name": active_contract_name,
		"stage_id": selected_stage_id,
		"stage_name": mode_title,
		"boss_name": mode_title,
		"special_mode": special_mode,
		"abyss_tier": abyss_tier,
		"next_stage_id": "",
		"story_chapter_id": story_chapter_id if special_mode == "story" else "",
		"next_story_chapter_id": next_story_id,
	}
	summary["settlement_reason"] = "victory"
	stage_victory_requested.emit(_summary_with_echo(summary))


func _schedule_survival_achievement_timer(token: int) -> void:
	await get_tree().create_timer(300.0, false).timeout
	if token != run_token or not game_running or is_game_over:
		return
	if AchievementProgress != null and AchievementProgress.has_method("record_survival_time"):
		AchievementProgress.record_survival_time(elapsed_time)


func show_toast(message: String, kind: String = "general", urgent: bool = false) -> void:
	if message == "":
		return
	toast_requested.emit(message)
	battle_notice_requested.emit(message,kind,urgent)


# R51: a ground verdict (seal wave, tide, bloom, core, glyphs, wall, lance,
# pylons) also goes to the battle report (戰報) without a toast, so the last
# result can still be read after its plate on the ground fades.
var last_battle_verdict := ""
func record_battle_verdict(message: String) -> void:
	if message == "":
		return
	last_battle_verdict = message
	battle_notice_requested.emit(message, "verdict", false)


func request_captain_ability_hit_flash() -> void:
	captain_ability_hit_flash_requested.emit()

func notify_captain_hurt(from_direction: Vector2, hp_ratio: float) -> void:
	captain_hurt_requested.emit(from_direction, clampf(hp_ratio, 0.0, 1.0))


func acquire_time_scale(owner: String, scale: float) -> int:
	if owner == "":
		return 0
	var token := time_scale_next_token
	time_scale_next_token += 1
	time_scale_owner_tokens[owner] = token
	time_scale_owner_scales[owner] = clamp(scale, 0.05, 1.0)
	_sync_time_scale()
	return token


func release_time_scale(owner: String, token: int = 0) -> void:
	if owner == "":
		return
	if token > 0 and int(time_scale_owner_tokens.get(owner, 0)) != token:
		return
	time_scale_owner_tokens.erase(owner)
	time_scale_owner_scales.erase(owner)
	_sync_time_scale()


func clear_time_scale_owners() -> void:
	time_scale_owner_tokens.clear()
	time_scale_owner_scales.clear()
	Engine.time_scale = 1.0


func get_time_scale_owner_count() -> int:
	return time_scale_owner_scales.size()


func _sync_time_scale() -> void:
	if time_scale_owner_scales.is_empty():
		Engine.time_scale = 1.0
		return
	var scale := 1.0
	for owner in time_scale_owner_scales.keys():
		scale = min(scale, float(time_scale_owner_scales[owner]))
	Engine.time_scale = scale


func request_combat_impact(shake_strength: float = 4.0, hit_stop_duration: float = 0.04) -> void:
	if player != null and is_instance_valid(player) and player.has_method("request_screen_shake"):
		player.request_screen_shake(shake_strength, 0.16)
	if hit_stop_duration <= 0.0 or get_tree().paused:
		return
	hit_stop_token += 1
	var owner := "hit_stop:%d" % hit_stop_token
	var local_token := acquire_time_scale(owner, 0.18)
	await get_tree().create_timer(hit_stop_duration, true, false, true).timeout
	release_time_scale(owner, local_token)


func request_camera_threat_zoom(duration: float = 1.4) -> void:
	camera_threat_zoom_timer = max(camera_threat_zoom_timer, max(0.0, duration))


func is_camera_threat_zoom_requested() -> bool:
	return camera_threat_zoom_timer > 0.0


## 現在就要讓玩家看到的話：戰鬥中走戰鬥提示，其他畫面用蓋在最上面的提示。
## queue_toast 只會寫進下一場的戰報，拿來講「為什麼按了沒反應」玩家根本看不到。
var _announced: Dictionary = {}
func announce(message: String) -> void:
	if message == "" or not is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if now - int(_announced.get(message, -20000)) < 4000:
		return
	_announced[message] = now
	if game_running and not is_game_over and not stage_victory_pending:
		show_toast(message, "general", true)
	else:
		preload("res://scripts/ui/screen_notice.gd").present.call_deferred(get_tree(), message)


func queue_toast(message: String) -> void:
	if message == "":
		return
	pending_toasts.append(message)


func consume_pending_toasts() -> Array[String]:
	var result: Array[String] = pending_toasts.duplicate()
	pending_toasts.clear()
	return result


func request_guide_replay() -> void:
	guide_replay_requested.emit()


func seed_from_text(text: String) -> int:
	var source := text.strip_edges()
	var digits := ""
	var last_digits := ""
	for index in range(source.length()):
		var codepoint := source.unicode_at(index)
		if codepoint >= 48 and codepoint <= 57:
			digits += String.chr(codepoint)
		elif digits != "":
			last_digits = digits
			digits = ""
	if digits != "":
		last_digits = digits
	if last_digits == "":
		return 0
	var value := int(last_digits)
	return value if value > 0 else 0


func emit_stats() -> void:
	stats_changed.emit(get_stats())


func queue_stats_emit() -> void:
	if stats_emit_pending:
		return
	stats_emit_pending = true
	call_deferred("_flush_queued_stats_emit")


func _flush_queued_stats_emit() -> void:
	stats_emit_pending = false
	emit_stats()


func set_current_run_theme(theme_id: String, theme_name: String) -> void:
	current_run_theme_id = theme_id
	current_run_theme_name = theme_name


func get_stats() -> Dictionary:
	var hp_value := 0.0
	var max_hp_value := 0.0
	var active_bond_names := PackedStringArray()
	if player != null and is_instance_valid(player):
		if player.has_method("get_current_hp"):
			hp_value = player.get_current_hp()
		if player.has_method("get_max_hp"):
			max_hp_value = player.get_max_hp()
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("get_active_bond_names"):
		active_bond_names = squad_manager.get_active_bond_names()

	var stats := {
		"wallet_gold": wallet_gold,
		"auto_upgrade": auto_upgrade_enabled,
		"auto_battle": auto_battle_enabled,
		"time_limit": stage_time_limit(),
		"final_boss_spawned": final_boss_spawned,
		"clear_route": clear_route,
		"run_mode": run_mode,
		"abyss_tier": abyss_tier,
		"boss_phase_two_hazards_triggered": boss_phase_two_hazards_triggered,
		"endless_wave": get_endless_wave(),
		"endless_seconds": maxf(0.0, elapsed_time - endless_start_time) if run_mode == "endless" else 0.0,
		"endless_kills": maxi(0, kills - endless_start_kills) if run_mode == "endless" else 0,
		"boss_kills_total": boss_kills_total,
		"critical_hits": critical_hits,
		"peak_critical_damage": peak_critical_damage,
		"hp": hp_value,
		"max_hp": max_hp_value,
		"elapsed_time": elapsed_time,
		"kills": kills,
		"gold": gold,
		"gold_earned": gold_earned,
		"echo_shards": int(MetaProgress.get("shards")) if MetaProgress != null else 0,
		"level": level,
		"xp": xp,
		"xp_required": xp_required,
		"game_running": game_running,
		"manual_paused": manual_paused,
		"system_paused": _has_system_pause_owner(),
		"manual_pause_visible": _is_manual_pause_visible(),
		"waiting_for_upgrade": waiting_for_upgrade,
		"waiting_for_shop": waiting_for_shop,
		"waiting_for_contract": waiting_for_contract,
		"magnetic_reclaim_enabled": magnetic_reclaim_enabled,
		"active_contract_id": active_contract_id,
		"active_contract_name": active_contract_name,
		"run_seed": current_run_seed,
		"run_theme_id": current_run_theme_id,
		"run_theme_name": current_run_theme_name,
		"active_bond_names": active_bond_names,
		"active_bond_count": active_bond_names.size(),
		"temporary_squad_damage_timer": temporary_squad_damage_timer,
		"combo_fire_rate_timer": combo_fire_rate_timer,
		"is_game_over": is_game_over
	}
	stats["combo_count"] = combo_count
	stats["combo_remaining"] = maxf(0.0, COMBO_WINDOW + 0.2*gear_effects.v("u17") - (elapsed_time - combo_last_kill_time)) if combo_count > 0 else 0.0
	if is_instance_valid(loot_director):
		stats.merge(loot_director.get_stats(), true)
	return stats


func is_system_pause_active() -> bool:
	return _has_system_pause_owner()


func _request_system_pause(owner: String) -> void:
	if owner == "":
		return
	system_pause_owners[owner] = true
	_sync_pause_state()
	_emit_pause_changed()


func _release_system_pause(owner: String) -> void:
	if owner == "":
		return
	system_pause_owners.erase(owner)
	_sync_pause_state()
	_emit_pause_changed()


func _has_system_pause_owner() -> bool:
	return not system_pause_owners.is_empty()


func _is_manual_pause_visible() -> bool:
	if not manual_paused:
		return false
	# R110：新手提示卡也會讓戰鬥暫停，但它不是另一個視窗。以前這時按「選單」或「暫停」，
	# 提示卡會收起來、暫停選單又不出現，畫面就停在那裡什麼都按不了。
	for owner in system_pause_owners:
		if owner != "first_coach":
			return false
	return true


func _sync_pause_state() -> void:
	get_tree().paused = manual_paused or _has_system_pause_owner()


func _emit_pause_changed() -> void:
	pause_changed.emit(_is_manual_pause_visible())


func first_moon_sortie() -> bool:
	return run_mode=="campaign" and special_mode.is_empty() and selected_stage_id=="moon" and not campaign_clears.has("moon") and not MetaProgress.stage_first_clears_rewarded.has("moon")

func add_kill(amount: int = 1, credit_owner: String = "", trigger_gear := true) -> void:
	if not game_running:
		return
	kills += amount
	var credit := contribution_row("unattributed" if credit_owner=="" else credit_owner)
	credit.kills += amount
	if credit_owner=="":credit["name"]="其他來源"
	_record_combo_kill(amount,trigger_gear)
	# Fewer enemies mean fewer gems in the lesson. Only the first card
	# gets a kill stipend; the normal XP multiplier and pickup rules stay.
	if run_level_step()==1 and first_moon_sortie() and amount>0:
		add_xp(5*amount)
	if AchievementProgress != null and AchievementProgress.has_method("record_kills"):
		AchievementProgress.record_kills(kills)
	_tick_special_mode()
	queue_stats_emit()


func _record_combo_kill(amount: int, trigger_gear := true) -> void:
	if amount <= 0:
		return
	var before := 0
	if elapsed_time - combo_last_kill_time <= COMBO_WINDOW + 0.2*gear_effects.v("u17"):
		before = combo_count
		combo_count += amount
	else:
		combo_count = amount
		last_combo_pulse_count = 0
		last_combo_milestone_count = 0
	combo_last_kill_time = elapsed_time
	if trigger_gear and gear_effects.enabled:
		gear_effects.on_combo(before,combo_count)
	if combo_count >= 15 and MetaProgress != null and MetaProgress.has_method("record_combo_streak"):
		MetaProgress.record_combo_streak(combo_count)
	if combo_count < 3:
		return
	var combo_position := Vector2.ZERO
	if player != null and is_instance_valid(player):
		combo_position = player.global_position + Vector2(0.0, -72.0)
	# R33 keeps the count in the compact HUD. The action silhouette must remain
	# visible, rather than being covered by repeated COMBO labels.
	if combo_count >= 10 and combo_count % 10 == 0 and combo_count != last_combo_pulse_count:
		last_combo_pulse_count = combo_count
		_trigger_combo_pulse(combo_count, combo_position)
	_try_trigger_combo_milestone(combo_count, combo_position)


func _trigger_combo_pulse(pulse_count: int, world_position: Vector2) -> void:
	combo_pulse_requested.emit(pulse_count)
	EntityFactory.spawn_death_burst(world_position, Color(0.62, 1.0, 0.9), 1.75)
	request_combat_impact(2.8, 0.018)
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		var pitch: float = 0.92 + min(0.68, float(pulse_count / 10) * 0.08)
		AudioManager.play_sfx("combo", false, -3.0, pitch)


func _try_trigger_combo_milestone(current_combo: int, world_position: Vector2) -> void:
	for milestone in COMBO_MILESTONES:
		if current_combo >= milestone and last_combo_milestone_count < milestone:
			_trigger_combo_milestone(milestone, world_position)


func _trigger_combo_milestone(milestone: int, world_position: Vector2) -> void:
	last_combo_milestone_count = milestone
	combo_fire_rate_timer = max(combo_fire_rate_timer, COMBO_FIRE_RATE_BUFF_DURATION)
	combo_milestone_requested.emit(milestone)
	EntityFactory.spawn_death_burst(world_position, Color(1.0, 0.78, 0.24), 2.15, "gold_rain")
	request_combat_impact(4.2, 0.026)
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("combo_milestone", false, -2.0, 0.96 + min(0.24, float(milestone) / 420.0))


func _tick_combo_break() -> void:
	if combo_count < 3:
		return
	if elapsed_time - combo_last_kill_time <= COMBO_WINDOW + 0.2*gear_effects.v("u17"):
		return
	var broken_combo := combo_count
	combo_count = 0
	last_combo_pulse_count = 0
	last_combo_milestone_count = 0
	combo_break_requested.emit(broken_combo)


func add_gold(amount: int) -> void:
	if not game_running:
		return
	gold += amount
	wallet_gold = gold
	wallet_dirty = true
	gold_earned += max(0, amount)
	queue_stats_emit()


func spend_gold(amount: int) -> bool:
	if amount <= 0:
		return true
	if gold < amount:
		return false
	var before := gold
	gold -= amount
	wallet_gold = gold
	if not _save_campaign():
		gold = before
		wallet_gold = before
		show_toast("錢包存檔未完成，這次未扣金幣。")
		return false
	emit_stats()
	return true


func open_summon_shop() -> void:
	if not game_running or is_game_over or waiting_for_upgrade or waiting_for_shop or waiting_for_contract or stage_victory_pending:
		return
	if not is_instance_valid(summon_director) or not is_instance_valid(summon_screen):
		return
	_request_system_pause("summon")
	summon_screen.show_shop(summon_director)


func purchase_summon(kind: String) -> void:
	if not system_pause_owners.has("summon") or not is_instance_valid(summon_director) or not paid_summon.is_empty():
		return
	var cost: int = int(summon_director.preview_cost(kind))
	if gold < cost:
		show_toast("金幣不足，需要 %d 金幣。" % cost)
		return
	var result: Dictionary = summon_director.request_draw(kind)
	if not bool(result.get("ok", false)):
		show_toast(str(result.get("reason", "目前沒有可抽取的內容。")))
		return
	if not spend_gold(cost):
		summon_director.cancel_draw(str(result.get("draw_id", "")))
		return
	paid_summon = result.duplicate(true)
	paid_summon["paid_cost"] = cost
	if summon_director.has_method("mark_paid"):
		summon_director.mark_paid(str(result.get("draw_id", "")))
	if kind == "pet":
		complete_summon(str(result.get("draw_id", "")), 0)
	else:
		save_active_run_snapshot()
		summon_screen.show_result(result)


func complete_summon(draw_id: String, index: int) -> void:
	if paid_summon.is_empty() or str(paid_summon.get("draw_id", "")) != draw_id or not is_instance_valid(summon_director):
		return
	if str(paid_summon.get("kind", "")) == "skill":
		var choices: Array = paid_summon.get("choice_options", [])
		if index < 0 or index >= choices.size():
			show_toast("請選擇其中一張技能卡。")
			return
	var cost: int = int(paid_summon.get("paid_cost", 0))
	var result: Dictionary = summon_director.commit_draw(draw_id, index)
	paid_summon.clear()
	if not bool(result.get("ok", false)):
		gold += cost
		wallet_gold = gold
		_save_campaign()
		show_toast(str(result.get("reason", "召喚未完成，金幣已退還。")))
	else:
		var option: Dictionary = result.get("option", result.get("apply_option", {}))
		if not option.is_empty():
			apply_summon_option(option)
		show_toast(str(result.get("message", "召喚完成！")))
	save_active_run_snapshot()
	if is_instance_valid(summon_screen):
		summon_screen.show_shop(summon_director)
	emit_stats()


func apply_summon_option(option: Dictionary) -> void:
	if str(option.get("id", "")) == "summon_skill":
		summon_director.grant_skill(str(option.get("skill_id", "")))
	else:
		if not _is_upgrade_available(option):
			return
		_register_upgrade_pick(option)
		if is_instance_valid(squad_manager):
			squad_manager.apply_upgrade(option)
		elif is_instance_valid(player):
			player.apply_personal_upgrade(option)
	AudioManager.play_sfx("upgrade")


func close_summon_shop() -> void:
	if not paid_summon.is_empty():
		complete_summon(str(paid_summon.get("draw_id", "")), 0)
	if is_instance_valid(summon_screen):
		summon_screen.hide_shop()
	_release_system_pause("summon")
	emit_stats()


func get_summon_skill_pool() -> Array:
	var pool: Array = PLAYER_UPGRADE_POOL.duplicate(true)
	if is_instance_valid(squad_manager):
		pool = squad_manager.build_upgrade_pool(pool)
	return pool.filter(func(option: Dictionary) -> bool: return _is_upgrade_available(option))


func add_xp(amount: int) -> void:
	# 允許連續升級，但一次只開一個升級選單，避免 UI 與暫停狀態競態。
	if not game_running or is_game_over:
		return

	# R94：開局經驗打折，零頭留到下次。
	var scaled := float(amount) * opening_xp_rate(elapsed_time) + xp_fraction
	var whole := int(floor(scaled))
	xp_fraction = scaled - float(whole)
	xp += whole
	while _try_request_pending_level_up():
		pass

	queue_stats_emit()


func _request_level_up() -> void:
	if not _can_request_level_up():
		return
	waiting_for_upgrade = true
	upgrade_entry_token += 1
	var local_token := upgrade_entry_token
	var choices := _build_upgrade_choices()
	# R94：自動戰鬥不替玩家選卡；只有測試／試玩機器人打開 auto_upgrade_enabled 時才自動挑。
	if auto_upgrade_enabled and not choices.is_empty():
		var chosen: Dictionary = choices[0]
		for option in choices:
			if str(option.get("id", "")) == "recruit_hero" or str(option.get("upgrade_kind", "")) == "weapon_projectiles":
				chosen = option
				break
		show_toast("自動強化：%s" % str(chosen.get("name", "")))
		apply_upgrade(chosen)
		return
	_spawn_level_up_ritual()
	_show_upgrade_choices(choices)


func _show_upgrade_choices(choices: Array) -> void:
	_pending_upgrade_keys.clear()
	for option in choices:
		_pending_upgrade_keys.append(_upgrade_level_key(option))
	_request_system_pause("upgrade")
	emit_stats()
	level_up_requested.emit(choices)


func _spawn_level_up_ritual() -> void:
	if player == null or not is_instance_valid(player):
		return
	EntityFactory.spawn_death_burst(player.global_position, Color(0.68, 1.0, 0.88), 1.35, "level_column")


func _build_upgrade_choices() -> Array:
	var pool: Array = PLAYER_UPGRADE_POOL.duplicate(true)
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("build_upgrade_pool"):
		pool = squad_manager.build_upgrade_pool(pool)
	elif player != null and is_instance_valid(player) and player.has_method("build_upgrade_pool"):
		pool = player.build_upgrade_pool(pool)

	var filtered: Array = []
	for option in pool:
		if _is_upgrade_available(option):
			filtered.append(option)
	var choices := _pick_upgrade_choices(filtered, get_upgrade_choice_count())
	if choices.is_empty():
		return _build_fallback_upgrade_choices()
	return choices


func _apply_upgrade_effect_only(upgrade: Dictionary) -> void:
	_register_upgrade_pick(upgrade)
	var upgrade_id := str(upgrade.get("id", ""))
	var was_fallback := _apply_fallback_upgrade(upgrade_id)
	if was_fallback:
		pass
	elif squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("apply_upgrade"):
		squad_manager.apply_upgrade(upgrade)
	elif player != null and is_instance_valid(player) and player.has_method("apply_upgrade"):
		player.apply_upgrade(upgrade)


func apply_upgrade(upgrade: Dictionary) -> void:
	if not waiting_for_upgrade or is_game_over:
		return
	upgrade_entry_token += 1
	clear_time_scale_owners()

	_apply_upgrade_effect_only(upgrade)
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("upgrade")

	waiting_for_upgrade = false

	if _try_request_pending_level_up():
		return
	else:
		_release_system_pause("upgrade")
		emit_stats()


func _is_upgrade_available(upgrade: Dictionary) -> bool:
	var max_level := int(upgrade.get("max_level", 0))
	if max_level <= 0:
		return true
	return int(upgrade_counts.get(_upgrade_level_key(upgrade), 0)) < max_level


func _register_upgrade_pick(upgrade: Dictionary) -> void:
	var max_level := int(upgrade.get("max_level", 0))
	if max_level <= 0:
		return
	var key := _upgrade_level_key(upgrade)
	upgrade_counts[key] = int(upgrade_counts.get(key, 0)) + 1


func _upgrade_level_key(upgrade: Dictionary) -> String:
	if upgrade.has("level_key"):
		return str(upgrade.get("level_key"))
	return "%s|%s|%s|%s" % [
		str(upgrade.get("id", "")),
		str(upgrade.get("hero_id", "")),
		str(upgrade.get("weapon_id", "")),
		str(upgrade.get("upgrade_kind", ""))
	]


func _pick_weighted_choices(pool: Array, count: int) -> Array:
	var candidates := pool.duplicate(true)
	var choices: Array = []
	while choices.size() < count and not candidates.is_empty():
		var total_weight := 0.0
		for option in candidates:
			total_weight += max(0.0, float(option.get("weight", 1.0)))
		if total_weight <= 0.0:
			break

		var roll := randf() * total_weight
		var cursor := 0.0
		var selected_index := 0
		for index in range(candidates.size()):
			cursor += max(0.0, float(candidates[index].get("weight", 1.0)))
			if roll <= cursor:
				selected_index = index
				break
		choices.append(candidates[selected_index])
		candidates.remove_at(selected_index)
	return choices


func _pick_upgrade_choices(pool: Array, count: int) -> Array:
	var choices := _pick_weighted_choices(pool, count)
	if count < 3 or choices.is_empty() or _has_non_leader_upgrade_choice(choices):
		return choices

	var selected_keys: Dictionary = {}
	for choice in choices:
		selected_keys[_upgrade_level_key(choice)] = true

	var non_leader_candidates: Array = []
	for option in pool:
		if _is_leader_upgrade_option(option):
			continue
		if selected_keys.has(_upgrade_level_key(option)):
			continue
		non_leader_candidates.append(option)
	if non_leader_candidates.is_empty():
		return choices

	var replacement := _pick_weighted_choices(non_leader_candidates, 1)
	if replacement.is_empty():
		return choices

	var replace_index := _leader_upgrade_replacement_index(choices)
	if replace_index >= 0:
		choices[replace_index] = replacement[0]
	return choices


func _has_non_leader_upgrade_choice(choices: Array) -> bool:
	for choice in choices:
		if not _is_leader_upgrade_option(choice):
			return true
	return false


func _leader_upgrade_replacement_index(choices: Array) -> int:
	for index in range(choices.size() - 1, -1, -1):
		if _is_leader_upgrade_option(choices[index]):
			return index
	return -1


func _is_leader_upgrade_option(option: Dictionary) -> bool:
	if str(option.get("id", "")) != "upgrade_hero_weapon":
		return false
	var hero_id := str(option.get("hero_id", ""))
	if hero_id == "":
		return false
	if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("get_member_by_id"):
		return false
	var member: Node = squad_manager.get_member_by_id(hero_id)
	return member != null and is_instance_valid(member) and bool(member.get("is_leader"))


func _build_fallback_upgrade_choices() -> Array:
	return FALLBACK_UPGRADE_POOL.duplicate(true)


func _apply_fallback_upgrade(upgrade_id: String) -> bool:
	match upgrade_id:
		"fallback_heal":
			if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("heal_members"):
				squad_manager.heal_members(18.0)
			elif player != null and is_instance_valid(player) and player.has_method("heal"):
				player.heal(18.0)
			return true
		"fallback_gold":
			add_gold(8)
			return true
		"fallback_damage":
			_apply_temporary_squad_damage(12.0)
			return true
	return false


func _can_request_level_up() -> bool:
	return (
		game_running
		and not is_game_over
		and not waiting_for_upgrade
		and not waiting_for_shop
		and not waiting_for_contract
		and not stage_victory_pending
	)


func _try_request_pending_level_up() -> bool:
	if xp < xp_required or not _can_request_level_up():
		return false
	xp -= xp_required
	level += 1
	xp_required = next_xp_required(run_level_step(), xp_required)
	if MetaProgress != null and MetaProgress.has_method("sync_hero_level"):
		MetaProgress.sync_hero_level(level, xp, xp_required)
	level_flash_requested.emit()
	_request_level_up()
	return true


# R94：第 level 級升下一級需要的經驗：原本的曲線（24 起、每級 ×1.25+5）和開局下限取大。
static func original_xp_required(target_level: int) -> int:
	var value := 24
	for i in range(1, maxi(1, target_level)):
		value = int(round(float(value) * 1.25 + 5.0))
	return value


# R94.3（第三次體驗試玩：1～3 分鐘約每 17 秒升一級，目標 20 秒左右）：本局第 5 級起每一級多要 MID_STEP_EXTRA 經驗，
# 最多加 MID_STEP_CAP 級份（第 10 級起固定多 300）。開局前 4 級不變（第一次升級的時間、帶等級開局的節奏照 R94.2），
# 經驗折扣（opening_xp_rate）也不變。照試玩實測校正過的收入模擬：1～3 分鐘平均 17.2 秒 → 19.8 秒，3～6 分鐘約 19 秒，
# 8 分鐘時的等級和原本一樣（docs/OPTIM_PLAN_R94_3A.md）。
const MID_STEP_FROM := 5
const MID_STEP_EXTRA := 60
const MID_STEP_CAP := 5


static func required_xp_for_level(target_level: int) -> int:
	var mid := MID_STEP_EXTRA * clampi(target_level - MID_STEP_FROM, 0, MID_STEP_CAP)
	return maxi(original_xp_required(target_level), 60 * maxi(1, target_level) + 60 + mid)


static func next_xp_required(new_level: int, _previous: int = 0) -> int:
	return required_xp_for_level(new_level)


# R94.2：本局第幾級（本局開局那一級是 1）。局內升級的經驗需求照這個數字算，不看跨局等級。
func run_level_step(at_level: int = -1) -> int:
	var value := level if at_level < 0 else at_level
	return maxi(1, value - run_start_level + 1)


# R94.2：上次經驗條的進度（cur／req）照比例換成新的需求，最多到新需求減 1（開局不會馬上升級）。
static func carry_xp(cur: int, req: int, new_required: int) -> int:
	if cur <= 0 or req <= 0 or new_required <= 1:
		return 0
	return clampi(int(floor(float(cur) / float(req) * float(new_required))), 0, new_required - 1)


# 開局 60 秒經驗打折；R94.1：60～180 秒 0.35→0.45，180～360 秒 0.45→全額（R94 是 60～120 秒就回到全額）。
static func opening_xp_rate(time_value: float) -> float:
	if time_value < 60.0:
		return OPENING_XP_RATE
	if time_value < MID_XP_UNTIL:
		return lerpf(OPENING_XP_RATE, MID_XP_RATE, (time_value - 60.0) / (MID_XP_UNTIL - 60.0))
	if time_value < XP_FULL_AT:
		return lerpf(MID_XP_RATE, 1.0, (time_value - MID_XP_UNTIL) / (XP_FULL_AT - MID_XP_UNTIL))
	return 1.0


func _request_shop(source: String = "timed") -> bool:
	if waiting_for_contract or waiting_for_upgrade or waiting_for_shop or stage_victory_pending or is_game_over or not game_running:
		return false
	if _should_delay_shop_for_boss():
		_delay_shop_for_boss(source)
		return false
	var options := _build_shop_options()
	if not _has_purchasable_shop_reward(options):
		# A stock refresh is not a useful purchase when the squad cannot buy a
		# reward. Retry later without stopping an underfunded run.
		next_shop_time = maxf(next_shop_time, elapsed_time + 12.0)
		return false
	waiting_for_shop = true
	shop_refresh_count = 0
	_open_stock=options.duplicate(true)
	_request_system_pause("shop")
	emit_stats()
	shop_requested.emit(options)
	return true


func battle_gear_options() -> Array:
	if not waiting_for_shop or not is_instance_valid(loot_director) or not loot_director.has_method("offered_gear"):
		return []
	var offered:=[]
	for offer in MetaProgress.armory.shop("battle"):
		var slot:String=offer.slot
		var piece:Dictionary=loot_director.offered_gear(slot,offer.rarity)
		if piece.is_empty():continue
		var current:Dictionary=loot_director.slots.get(slot,{})
		var better:=float(piece.power)>float(current.get("power",0.0))+0.001
		offered.append({"id":"battle_gear","sku":offer.key,"slot":slot,"rarity":offer.rarity,
			"mark":piece.mark,"level":piece.item_level,"cost":offer.gold,
			"name":str(piece.rarity_name)+" "+str(piece.slot_name),"description":str(piece.name)+"\n本局立即換上",
			"enabled":better,"disabled_reason":"已有同等或更強裝備" if not better else "",
			"run":starting_run_id,"shelf":shop_schedule_index})
	return offered


func _buy_battle_gear(option:Dictionary) -> void:
	if not game_running or option not in battle_gear_options() or not option.get("enabled",false):
		return
	var charge:=int(option.cost)
	if charge>gold or charge>wallet_gold:return
	# Move the payment and pending grant into the same verified transaction.
	# A subsequent normal save replaces the pending grant with the actual item.
	var snap:=_active_checkpoint()
	snap.next_shop_time=maxf(next_shop_time,elapsed_time+SHOP_MIN_GAP)
	snap["battle_purchase"]={"slot":option.slot,"rarity":option.rarity,"level":option.level,"mark":option.mark}
	if not MetaProgress.armory.battle_purchase(snap,charge,option.sku):
		announce("沒買成功，金幣沒有扣。請看看手機空間夠不夠。")
		emit_stats()
		return
	if not loot_director.apply_paid_gear(snap.battle_purchase):
		push_error("Validated purchase could not be equipped")
		return
	_close_shop()


func _has_purchasable_shop_reward(options: Array) -> bool:
	for option in options:
		if str(option.get("id", "")) == "refresh_shop":
			continue
		if bool(option.get("enabled", false)) and gold >= int(option.get("cost", 0)):
			return true
	return false


func _build_shop_options() -> Array:
	var options: Array = []
	for pool_name in ["recovery", "power", "gamble"]:
		var template := _pick_weighted_shop_template(SHOP_POOLS.get(pool_name, []))
		if template.is_empty():
			continue
		options.append(_shop_option(_materialize_shop_option(template)))
	var premium := premium_shop_option(gold)
	if not premium.is_empty():
		options.append(premium)
	return options


# R94.3：身上金幣對應的高階商品階級（0：不出現）。
static func premium_shop_tier(current_gold: int) -> int:
	for row in PREMIUM_SHOP_TIERS:
		if current_gold >= int(row.min_gold):
			return int(row.tier)
	return 0


# R94.3：一張高階商品（只從現在買了有用的幾種裡挑）；金幣不夠出現或都沒用時回傳空的。
func premium_shop_option(current_gold: int, item_id: String = "") -> Dictionary:
	var tier := premium_shop_tier(current_gold)
	if tier <= 0:
		return {}
	var pool: Array = []
	for item in PREMIUM_SHOP_POOL:
		if item_id != "" and str(item.id) != item_id:
			continue
		var option := _premium_option(item, tier)
		if _shop_option_disabled_reason(option) == "":
			option["weight"] = float(item.get("weight", 1.0))
			pool.append(option)
	var picked := _pick_weighted_shop_template(pool)
	if picked.is_empty():
		return {}
	picked.erase("weight")
	return _shop_option(picked)


static func _premium_option(item: Dictionary, tier: int) -> Dictionary:
	var row: Dictionary = (item.tiers as Dictionary).get(tier, {})
	var option := row.duplicate(true)
	option["id"] = str(item.id)
	option["premium_tier"] = tier
	return option


func _shop_option(option: Dictionary) -> Dictionary:
	var reason := _shop_option_disabled_reason(option)
	option["enabled"] = reason == ""
	option["disabled_reason"] = reason
	return option


func _shop_option_disabled_reason(option_or_id: Variant) -> String:
	var option: Dictionary = option_or_id if typeof(option_or_id) == TYPE_DICTIONARY else {"id": str(option_or_id)}
	var option_id := str(option.get("id", ""))
	match option_id:
		"heal_30", "heal_55":
			if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("can_heal_members") or not squad_manager.can_heal_members():
				return "全隊已滿血"
		"random_qualitative":
			if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("has_available_qualitative_upgrade") or not squad_manager.has_available_qualitative_upgrade():
				return "沒有可取得的新效果"
		"targeted_qualitative":
			if not _can_apply_targeted_qualitative(option):
				return "沒有可指定的新效果"
		"temporary_shield":
			if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("get_member_count") or squad_manager.get_member_count() <= 0:
				return "沒有存活隊員"
		"squad_damage_boost":
			if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("get_member_count") or squad_manager.get_member_count() <= 0:
				return "沒有存活隊員"
		"elite_xp_lure":
			if next_elite_bonus_xp > 0:
				return "下一隻菁英已標記"
		"premium_heal", "premium_damage":
			if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("get_member_count") or squad_manager.get_member_count() <= 0:
				return "沒有存活隊員"
		"premium_upgrade":
			if _available_qualitative_shop_options().size() < maxi(1, int(option.get("upgrades", 2))):
				return "可取得的新效果不夠"
	return ""


func _is_shop_option_meaningful(option: Dictionary) -> bool:
	return _shop_option_disabled_reason(option) == ""


func apply_shop_purchase(option: Dictionary) -> void:
	if not waiting_for_shop or is_game_over:
		return
	var option_id := str(option.get("id", ""))
	if option_id == "skip":
		_close_shop()
		return
	if option_id=="battle_gear":
		_buy_battle_gear(option)
		return
	if not _open_stock.is_empty() and option not in _open_stock:
		return

	if not _is_shop_option_meaningful(option):
		emit_stats()
		return

	var cost := int(option.get("cost", 0))
	if gold < cost or cost<=0:
		emit_stats()
		return
	if not spend_gold(cost):
		emit_stats()
		return

	var success := false
	match option_id:
		"heal_30":
			success = squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("heal_members") and squad_manager.heal_members(30.0)
		"heal_55":
			success = squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("heal_members") and squad_manager.heal_members(55.0)
		"random_qualitative":
			success = squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("apply_random_qualitative_upgrade") and squad_manager.apply_random_qualitative_upgrade()
		"targeted_qualitative":
			success = _apply_targeted_qualitative(option)
		"temporary_shield":
			success = squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("apply_temporary_shield") and squad_manager.apply_temporary_shield(30.0, 12.0)
		"squad_damage_boost":
			success = _apply_temporary_squad_damage(20.0)
		"elite_xp_lure":
			next_elite_bonus_xp += 20
			success = true
		"refresh_shop":
			success = true
		"premium_heal", "premium_damage", "premium_upgrade":
			success = _apply_premium_shop_item(option)

	if success:
		if option_id == "refresh_shop":
			shop_refresh_count += 1
			_open_stock=_build_shop_options()
			shop_requested.emit(_open_stock.duplicate(true))
			emit_stats()
		else:
			_close_shop()
	elif not success:
		gold+=cost
		wallet_gold=gold
		_save_campaign()
		emit_stats()


# R94.3：高階商品的效果（數字在 PREMIUM_SHOP_POOL）。
func _apply_premium_shop_item(option: Dictionary) -> bool:
	if squad_manager == null or not is_instance_valid(squad_manager):
		return false
	match str(option.get("id", "")):
		"premium_heal":
			var healed: bool = squad_manager.has_method("heal_members") and squad_manager.heal_members(float(option.get("heal", 0.0)))
			var shielded: bool = squad_manager.has_method("apply_temporary_shield") and squad_manager.apply_temporary_shield(float(option.get("shield", 0.0)), float(option.get("shield_seconds", 0.0)))
			return healed or shielded
		"premium_damage":
			if not squad_manager.has_method("get_member_count") or squad_manager.get_member_count() <= 0:
				return false
			# 不疊加：取較高的加成和較長的時間。
			premium_damage_bonus = maxf(premium_damage_bonus, float(option.get("damage_bonus", 0.0)))
			premium_damage_timer = maxf(premium_damage_timer, float(option.get("seconds", 0.0)))
			return true
		"premium_upgrade":
			var applied := 0
			for i in range(maxi(1, int(option.get("upgrades", 2)))):
				if squad_manager.has_method("apply_random_qualitative_upgrade") and squad_manager.apply_random_qualitative_upgrade():
					applied += 1
			return applied > 0
	return false


var bonus_magnet_until_elapsed: float = -1.0


func trigger_bonus_gold_magnet(duration: float = 5.0) -> void:
	bonus_magnet_until_elapsed = elapsed_time + maxf(0.5, duration)


func has_bonus_gold_magnet() -> bool:
	return special_mode == "bonus" and bonus_magnet_until_elapsed >= 0.0 and elapsed_time <= bonus_magnet_until_elapsed


func enable_magnetic_reclaim() -> void:
	magnetic_reclaim_enabled = true


func has_magnetic_reclaim() -> bool:
	return magnetic_reclaim_enabled


func apply_contract(contract: Dictionary) -> void:
	if is_game_over:
		return
	var contract_id := str(contract.get("id", ""))
	var definition := _contract_definition(contract_id)
	if definition.is_empty():
		return

	active_contract_id = contract_id
	active_contract_name = str(definition.get("name", "無契約"))
	contract_modifiers = _contract_modifiers_for(contract_id)
	waiting_for_contract = false
	_apply_contract_start_effects()
	_release_system_pause("contract")
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("contract")
	if _try_request_pending_level_up():
		return
	emit_stats()


func get_upgrade_choice_count() -> int:
	var count := 3
	if active_contract_id == "contract_golden_famine" and elapsed_time < float(contract_modifiers.get("upgrade_choice_until", 0.0)):
		count = int(contract_modifiers.get("upgrade_choice_count", 2))
	if MetaProgress.has_method("get_starting_upgrade_choice_bonus"):
		# R94.2：「開局多一張卡」照本局第幾級算（帶等級開局的局也是本局前兩次升級才有）。
		count += int(MetaProgress.get_starting_upgrade_choice_bonus(run_level_step()))
	return max(1, count)


const SQUAD_SHARE_MEMBER := 2.5
const SQUAD_SHARE_CAPTAIN := 0.75
# R26: squad catch-up. Captain upgrades can still snowball one run to 80%+ of
# the damage; while the captain's running share is above the target, members
# hit harder in proportion (capped), so the squad keeps a real part of the fight.
const SQUAD_TARGET_CAPTAIN_SHARE := 0.55
const SQUAD_CATCH_UP_MAX := 2.4
# R28: no catch-up before 1500 damage, full strength from 1500 + 8000.
const SQUAD_CATCH_UP_START := 1500.0
const SQUAD_CATCH_UP_RAMP := 8000.0
var captain_damage_total := 0.0
var member_damage_total := 0.0
# R27: the catch-up is shown to the player: its current value in the top bar,
# its peak and the damage it added on the result screen.
var catch_up_peak := 1.0
var catch_up_damage := 0.0
# R30: garden vine snares this run and how many hero ticks they landed.
var vine_snares_cast := 0
var vine_snares_clean := 0
var vine_snare_hits := 0
# R31: forge ember rings this run and how many heroes the bursts caught.
var ember_rings_cast := 0
var ember_ring_hits := 0
# R32: rings the whole squad dodged (no hero on the band at the burst).
var ember_rings_clean := 0
# R33: storm pylon pairs this run, pairs the squad grounded, heroes shocked.
var storm_pylons_cast := 0
var storm_pylons_grounded := 0
var storm_pylon_hits := 0
# R35: frost walls this run, walls the whole squad slipped through, heroes frozen.
var frost_walls_cast := 0
var frost_walls_clean := 0
var frost_wall_hits := 0
# R37: shadow lances this run, lances the captain blocked, members struck.
var veil_lances_cast := 0
var veil_lances_blocked := 0
var veil_lance_hits := 0
# R38: tomb glyph pairs this run, pairs the captain solved, heroes caught by the storm.
var sand_glyphs_cast := 0
var sand_glyphs_solved := 0
# R39: eighth-stage tide sigils cast, answered with the marked formation, and heroes hit.
var tide_sigils_cast := 0
var tide_sigils_matched := 0
var tide_wave_hits := 0
# R40: ninth-stage moon blooms planted, cut by the captain's spin, and enemies healed.
var moon_blooms_cast := 0
var moon_blooms_cut := 0
var moon_bloom_heals := 0
var moon_bloom_sprouts := 0
# R47: tenth-stage gear cores dropped, set in a socket (and how many in the far
# one), heroes hit by an overload, and enemies lagged by a set core.
var forge_cores_cast := 0
var forge_cores_set := 0
var forge_cores_far := 0
var forge_core_hits := 0
var forge_core_lagged := 0
# R48: carried cores knocked loose by a hit, cores that overloaded, and far
# sockets that pushed the reaper's next volley back.
var forge_core_drops := 0
var forge_core_overloads := 0
var forge_boss_delays := 0
var sand_storm_hits := 0

func current_catch_up() -> float:
	return squad_catch_up(captain_damage_total, member_damage_total)

static func squad_catch_up(captain_total: float, member_total: float) -> float:
	var total := captain_total + member_total
	if total < SQUAD_CATCH_UP_START:
		return 1.0
	var share := captain_total / total
	if share <= SQUAD_TARGET_CAPTAIN_SHARE:
		return 1.0
	var ratio := share / SQUAD_TARGET_CAPTAIN_SHARE
	var full := clampf(ratio * ratio, 1.0, SQUAD_CATCH_UP_MAX)
	# R28: the catch-up grows in over the run's first damage instead of opening
	# at the cap, so its value tracks how lopsided the fight really is.
	var ramp := clampf((total - SQUAD_CATCH_UP_START) / SQUAD_CATCH_UP_RAMP, 0.0, 1.0)
	return 1.0 + (full - 1.0) * ramp

func get_outgoing_damage_multiplier(source: Node = null, include_armory := true) -> float:
	var multiplier := float(contract_modifiers.get("damage_multiplier", 1.0))
	if game_running:
		multiplier *= EXPEDITION_GROWTH.starter_power(run_level_step(),first_moon_sortie())
	if is_instance_valid(loot_director):
		multiplier *= loot_director.get_outgoing_damage_multiplier()
	if MetaProgress.has_method("get_damage_multiplier"):
		multiplier *= float(MetaProgress.get_damage_multiplier())
	if temporary_squad_damage_timer > 0.0:
		multiplier *= 1.15
	if premium_damage_timer > 0.0:
		multiplier *= 1.0 + premium_damage_bonus
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("get_formation_damage_multiplier"):
		multiplier *= float(squad_manager.get_formation_damage_multiplier())
	if active_contract_id == "contract_single_thread" and source != null and is_instance_valid(source):
		if bool(source.get("is_leader")):
			multiplier *= float(contract_modifiers.get("leader_damage_multiplier", 1.0))
		else:
			multiplier *= float(contract_modifiers.get("member_damage_multiplier", 1.0))
	# R22: squad share. Members carry a larger part of the fight and the captain
	# a smaller one, so the squad (not the captain alone) wins the run.
	if source != null and is_instance_valid(source) and source.get("hero_id") != null:
		if source.get("is_leader") == true:
			multiplier *= SQUAD_SHARE_CAPTAIN
		elif source.get("is_leader") == false:
			multiplier *= SQUAD_SHARE_MEMBER * squad_catch_up(captain_damage_total, member_damage_total)
	# R20: formation synergy. Members, not the captain, hit harder while the
	# held formation answers the current wave (see formation_relay.gd).
	if source != null and is_instance_valid(source) and source.get("hero_id") != null and source.get("is_leader") == false and is_instance_valid(tactical_director) and is_instance_valid(tactical_director.relay) and bool(tactical_director.relay.synergy_active):
		multiplier *= float(tactical_director.relay.FORMATION_SYNERGY_MEMBER)
	if active_starting_node=="crew_singer": multiplier*=0.9
	if active_starting_node=="bond_rail" and is_instance_valid(squad_manager) and squad_manager.has_active_bond("bond_void_rail"):
		multiplier*=1.12 if is_instance_valid(player) and player.velocity.length()>10 else 0.85
	multiplier *= get_combo_fever_damage_mult()
	if MetaProgress != null and MetaProgress.has_method("get_active_campfire_buff_def"):
		var cb := MetaProgress.get_active_campfire_buff_def()
		if not cb.is_empty():
			multiplier *= float(cb.get("dmg_mult", 1.0))
	multiplier *= get_special_mode_damage_multiplier()
	if include_armory and gear_effects.enabled:
		multiplier *= 1.0+0.01*gear_effects.party_bonus(is_instance_valid(source) and source.get("is_leader")==false)
	return multiplier

func get_combo_fever_tier() -> int:
	if combo_count >= 60:
		return 3
	if combo_count >= 30:
		return 2
	if combo_count >= 15:
		return 1
	return 0

func get_combo_fever_damage_mult() -> float:
	match get_combo_fever_tier():
		3:
			return 1.25
		2:
			return 1.15
		1:
			return 1.08
		_:
			return 1.0

func get_melee_damage_multiplier(source: Node, include_armory := true) -> float:
	var multiplier := get_outgoing_damage_multiplier(source,include_armory)
	if active_starting_node=="spec_collect" and is_instance_valid(source) and source.get("hero_id")=="rift_captain": multiplier*=0.8
	return multiplier


func get_fire_rate_multiplier(_source: Node = null) -> float:
	var multiplier := 1.1 if combo_fire_rate_timer > 0.0 else 1.0
	if is_instance_valid(loot_director):
		multiplier *= loot_director.get_fire_rate_multiplier()
	if gear_effects.enabled:
		multiplier *= gear_effects.attack_rate(is_instance_valid(_source) and _source.get("is_leader")==false)
	return multiplier


func get_kill_thump_pitch(base_pitch: float) -> float:
	var combo_value: float = max(0.0, float(combo_count))
	var lift: float = min(0.16, log(combo_value + 1.0) / log(101.0) * 0.16)
	return clamp(base_pitch + lift, 0.55, 1.28)


const DAMAGE_TAKEN_SOFT_CAP_MIN := 0.85


func get_incoming_damage_multiplier(target: Node = null, include_guard_bond: bool = true) -> float:
	var reduction_multiplier := 1.0
	if is_instance_valid(squad_manager) and squad_manager.has_method("get_spatial_cover_multiplier"):
		reduction_multiplier *= squad_manager.get_spatial_cover_multiplier(target)
	if is_instance_valid(loot_director):
		reduction_multiplier *= loot_director.get_incoming_damage_multiplier()
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("has_active_bond"):
		if include_guard_bond and squad_manager.has_active_bond("bond_guard_echo"):
			reduction_multiplier *= 0.95
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("get_formation_incoming_multiplier"):
		reduction_multiplier *= float(squad_manager.get_formation_incoming_multiplier())
	if target != null and is_instance_valid(target) and str(target.get("passive_id")) == "shepherd":
		var construct_count := mini(4, EntityFactory.get_rift_construct_count_for_owner(target))
		reduction_multiplier *= 1.0 - float(construct_count) * 0.02
	var all_sources_multiplier := float(contract_modifiers.get("incoming_damage_multiplier", 1.0)) * reduction_multiplier
	if active_starting_node=="crew_scout": all_sources_multiplier*=1.1
	if active_starting_node=="spec_shield" and run_mode=="campaign" and is_instance_valid(tactical_director) and is_instance_valid(tactical_director.relay):
		var pressure: Node=tactical_director.relay.pressure
		if is_instance_valid(pressure) and pressure.kind=="pincer" and pressure.enabled and pressure.started and pressure.phase in ["warning","active"]: all_sources_multiplier*=1.2
	return apply_damage_taken_soft_cap(all_sources_multiplier)


func apply_damage_taken_soft_cap(multiplier: float) -> float:
	# DESIGN_hero10 §4.3: clamp after every incoming-damage source has
	# participated, so later bonds/contracts cannot bypass the global -15% cap.
	return max(DAMAGE_TAKEN_SOFT_CAP_MIN, multiplier)


func reset_combat_metrics(enabled: bool = true) -> void:
	combat_metrics_enabled = enabled
	combat_damage_by_weapon.clear()
	combat_damage_by_component.clear()
	combat_damage_total = 0.0


func record_weapon_damage(source: Node, weapon_id: String, amount: float, component_id: String = "", target: Node = null) -> void:
	if game_running and amount>0:
		if active_starting_node=="bond_rail" and is_instance_valid(player) and player.velocity.length()>10: starting_benefits.moving_hits+=1
		if active_starting_node=="spec_prepare" and is_instance_valid(tactical_director) and tactical_director.relay.counter_timer>5: starting_benefits.counter_hits+=1
	if game_running and amount > 0 and is_instance_valid(source) and source.get("hero_id") != null:
		var row := contribution_row(str(source.get("hero_id")))
		var source_name: Variant=source.get("display_name")
		if source_name==null and source.get("data") is Dictionary:
			source_name=source.get("data").get("name",source.get("hero_id"))
		row["name"] = str(source.get("hero_id")) if source_name==null else str(source_name)
		row.damage += amount
		# R26: running captain / member totals drive the squad catch-up.
		if source.get("is_leader") == true:
			captain_damage_total += amount
		elif source.get("is_leader") == false:
			member_damage_total += amount
			var catch_up := current_catch_up()
			if catch_up > 1.0:
				catch_up_damage += amount * (1.0 - 1.0 / catch_up)
				catch_up_peak = maxf(catch_up_peak, catch_up)
		# R23: the role of the hero behind this row (captain / member).
		if source.get("is_leader") != null:
			row["role"] = "captain" if source.get("is_leader") == true else "member"
		# R21: the share of a member hit that the formation synergy added.
		if source.get("is_leader") == false and is_instance_valid(tactical_director) and is_instance_valid(tactical_director.relay) and bool(tactical_director.relay.synergy_active):
			tactical_director.relay.synergy_damage += amount * (1.0 - 1.0 / float(tactical_director.relay.FORMATION_SYNERGY_MEMBER))
		if is_instance_valid(target) and target.get("unattributed_damage_pending") != null:
			var transfer := minf(amount,float(target.unattributed_damage_pending))
			target.unattributed_damage_pending -= transfer
			contribution_row("unattributed").damage=maxf(0,contribution_row("unattributed").damage-transfer)
		if is_instance_valid(target) and (target.get("is_dying")==true or target.get("kill_credit_finalized")==true) and str(target.get("kill_credit_owner"))=="":
			target.kill_credit_owner=str(source.get("hero_id"))
			if target.kill_credit_finalized:
				# Rare immediate-death paths can finalize before the caller records
				# damage. Transfer that one credit; never award an additional kill.
				contribution_row("unattributed").kills -= 1
				row.kills += 1
	if not combat_metrics_enabled or amount <= 0.0:
		return
	var hero_id := "unknown"
	if source != null and is_instance_valid(source):
		hero_id = str(source.get("hero_id"))
	if weapon_id == "":
		weapon_id = "unknown"
	var key := hero_id + ":" + weapon_id
	combat_damage_by_weapon[key] = float(combat_damage_by_weapon.get(key, 0.0)) + amount
	if component_id != "":
		var component_key := key + ":" + component_id
		combat_damage_by_component[component_key] = float(combat_damage_by_component.get(component_key, 0.0)) + amount
	combat_damage_total += amount


func contribution_row(id: String) -> Dictionary:
	if not contribution.has(id):
		contribution[id] = {"damage":0.0,"taken":0.0,"kills":0,"healing":0.0,"prevented":0.0,"name":id}
	return contribution[id]

func record_enemy_hp_damage(amount: float) -> void:
	if not game_running or amount<=0:return
	var row:=contribution_row("unattributed")
	row.damage+=amount
	row["name"]="其他來源"

func contribution_text() -> String:
	var lines: Array[String] = ["隊員貢獻｜傷害／擊殺／承傷"]
	lines.append("羈絆收益｜回復 %d・減傷 %d・觸發 %d" % [int(bond_benefits.healing),int(bond_benefits.prevented),int(bond_benefits.triggers)])
	if is_instance_valid(squad_manager):
		for member in squad_manager.get_members():
			var row := contribution_row(member.hero_id)
			row["name"] = member.display_name
	for id in contribution:
		var row: Dictionary=contribution[id]
		if id=="unattributed" and row.kills==0 and row.damage<0.001:continue
		lines.append("%s　%d／%d／%d" % [row.name,int(row.damage),int(row.kills),int(row.taken)])
		if float(row.get("healing",0))>0 or float(row.get("prevented",0))>0:
			lines[-1]+="　回復%d・減傷%d" % [int(row.get("healing",0)),int(row.get("prevented",0))]
	return "\n".join(lines)

func combo_status_text() -> String:
	if combo_fire_rate_timer > 0:
		return "已啟動 +10%%・剩 %.1f 秒" % combo_fire_rate_timer
	for milestone in COMBO_MILESTONES:
		if last_combo_milestone_count < milestone:
			return "下次 %d 連斬・還差 %d" % [milestone,maxi(0,milestone-combo_count)]
	# R52: plain words (was 本段已用完・斷連後重啟).
	return "加速已拿滿・連斬斷了再重算"

func get_combat_metrics() -> Dictionary:
	return {
		"enabled": combat_metrics_enabled,
		"total_damage": combat_damage_total,
		"damage_by_weapon": combat_damage_by_weapon.duplicate(true),
		"damage_by_component": combat_damage_by_component.duplicate(true)
	}


func get_gold_drop_multiplier() -> float:
	return float(contract_modifiers.get("gold_drop_multiplier", 1.0))


func get_gold_drop_amount(base_amount: int) -> int:
	if base_amount <= 0:
		return 0
	var scaled := float(base_amount) * get_gold_drop_multiplier()
	var amount := int(floor(scaled))
	var fractional := scaled - float(amount)
	if randf() < fractional:
		amount += 1
	return max(1, amount)


func get_spawn_timer_multiplier() -> float:
	if active_contract_id != "contract_quiet_veil":
		return 1.0
	if elapsed_time < float(contract_modifiers.get("spawn_timer_switch", 60.0)):
		return float(contract_modifiers.get("spawn_timer_before", 1.25))
	return float(contract_modifiers.get("spawn_timer_after", 0.9))


func get_first_elite_time(fallback: float) -> float:
	return float(contract_modifiers.get("first_elite_time", fallback))


func get_elite_bonus_gold() -> int:
	return int(contract_modifiers.get("elite_bonus_gold", 0))


func consume_next_elite_bonus_xp() -> int:
	var amount := next_elite_bonus_xp
	next_elite_bonus_xp = 0
	return amount


func _request_contract() -> void:
	waiting_for_contract = true
	_request_system_pause("contract")
	emit_stats()
	contract_requested.emit(_build_contract_choices())


func _build_contract_choices() -> Array:
	var count := 3
	if MetaProgress.has_method("get_contract_choice_bonus"):
		count += int(MetaProgress.get_contract_choice_bonus())
	return _pick_weighted_choices(CONTRACT_POOL.duplicate(true), count)


func get_active_contract_reward_multiplier() -> float:
	# Contract trial: harder contracts pay more at settlement.
	match active_contract_id:
		"contract_blood_tax":
			return 1.15
		"contract_golden_famine":
			return 1.15
		"contract_quiet_veil":
			return 1.20
		"contract_elite_beacon":
			return 1.25
		"contract_glass_magnet":
			return 1.20
		"contract_single_thread":
			return 1.15
		_:
			return 1.0


func _contract_definition(contract_id: String) -> Dictionary:
	for definition in CONTRACT_POOL:
		if str(definition.get("id", "")) == contract_id:
			return definition
	return {}


func _contract_modifiers_for(contract_id: String) -> Dictionary:
	match contract_id:
		"contract_blood_tax":
			return {"damage_multiplier": 1.12, "incoming_damage_multiplier": 1.10}
		"contract_golden_famine":
			return {"gold_drop_multiplier": 1.40, "upgrade_choice_count": 2, "upgrade_choice_until": 90.0}
		"contract_quiet_veil":
			return {"spawn_timer_before": 1.25, "spawn_timer_after": 0.9, "spawn_timer_switch": 60.0}
		"contract_elite_beacon":
			return {"first_elite_time": 35.0, "elite_bonus_gold": 3}
		"contract_glass_magnet":
			return {"start_magnetic_reclaim": true, "max_hp_multiplier": 0.92}
		"contract_single_thread":
			return {"leader_damage_multiplier": 1.18, "member_damage_multiplier": 0.90}
		_:
			return {}


func _apply_contract_start_effects() -> void:
	if bool(contract_modifiers.get("start_magnetic_reclaim", false)):
		enable_magnetic_reclaim()

	var hp_multiplier: float = float(contract_modifiers.get("max_hp_multiplier", 1.0))
	if is_equal_approx(hp_multiplier, 1.0):
		return
	var members: Array = _get_squad_members()
	for member in members:
		if member == null or not is_instance_valid(member):
			continue
		var old_max_hp: float = max(1.0, float(member.get("max_hp")))
		var old_current_hp: float = float(member.get("current_hp"))
		var hp_ratio: float = clamp(old_current_hp / old_max_hp, 0.0, 1.0)
		var new_max_hp: float = max(1.0, old_max_hp * hp_multiplier)
		member.set("max_hp", new_max_hp)
		member.set("current_hp", min(new_max_hp, new_max_hp * hp_ratio))


func _should_request_contract() -> bool:
	if not tactical_launch:
		return false
	var current_scene := get_tree().current_scene
	if current_scene != null:
		var scene_path := str(current_scene.scene_file_path)
		if scene_path.begins_with("res://scenes/debug/"):
			return false
	return true


func _pick_weighted_shop_template(pool: Array) -> Dictionary:
	if pool.is_empty():
		return {}
	var total_weight := 0.0
	for option in pool:
		total_weight += max(0.0, float(option.get("weight", 1.0)))
	if total_weight <= 0.0:
		return pool[0].duplicate(true)
	var roll := randf() * total_weight
	var cursor := 0.0
	for option in pool:
		cursor += max(0.0, float(option.get("weight", 1.0)))
		if roll <= cursor:
			return option.duplicate(true)
	return pool[pool.size() - 1].duplicate(true)


func _materialize_shop_option(template: Dictionary) -> Dictionary:
	var option := template.duplicate(true)
	var option_id := str(option.get("id", ""))
	var base_cost := int(option.get("base_cost", option.get("cost", 0)))
	var cost := _shop_price(base_cost)
	if option_id == "refresh_shop":
		cost = base_cost + shop_refresh_count
	option["cost"] = cost
	option.erase("base_cost")

	if option_id == "targeted_qualitative":
		var qualitative_options := _available_qualitative_shop_options()
		if not qualitative_options.is_empty():
			var upgrade: Dictionary = qualitative_options[randi() % qualitative_options.size()]
			option["hero_id"] = str(upgrade.get("hero_id", ""))
			option["weapon_id"] = str(upgrade.get("weapon_id", ""))
			option["upgrade_kind"] = str(upgrade.get("upgrade_kind", ""))
			option["name"] = "定向改裝：" + str(upgrade.get("name", "新效果"))
			option["description"] = "直接取得這張武器新效果。"
	return option


func _shop_price(base_cost: int) -> int:
	var stage_steps: int = int(floor(max(0.0, elapsed_time) / 180.0))
	var multiplier: float = 1.0 + min(0.6, float(stage_steps) * 0.15)
	return max(1, int(ceil(float(base_cost) * multiplier)))


func _available_qualitative_shop_options() -> Array:
	if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("get_available_qualitative_shop_options"):
		return []
	return squad_manager.get_available_qualitative_shop_options()


func _can_apply_targeted_qualitative(option: Dictionary) -> bool:
	if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("can_apply_qualitative_upgrade"):
		return false
	return squad_manager.can_apply_qualitative_upgrade(
		str(option.get("hero_id", "")),
		str(option.get("weapon_id", "")),
		str(option.get("upgrade_kind", ""))
	)


func _apply_targeted_qualitative(option: Dictionary) -> bool:
	if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("apply_qualitative_upgrade"):
		return false
	return squad_manager.apply_qualitative_upgrade(
		str(option.get("hero_id", "")),
		str(option.get("weapon_id", "")),
		str(option.get("upgrade_kind", ""))
	)


# R47: a gear core set in the far socket rallies the squad (the same +15%
# squad damage window the summon reward uses).
func grant_forge_rally(duration: float) -> bool:
	return _apply_temporary_squad_damage(duration)


func _apply_temporary_squad_damage(duration: float) -> bool:
	if squad_manager == null or not is_instance_valid(squad_manager) or not squad_manager.has_method("get_member_count") or squad_manager.get_member_count() <= 0:
		return false
	temporary_squad_damage_timer = max(temporary_squad_damage_timer, duration)
	return true


func _should_delay_shop_for_boss() -> bool:
	return bool(boss_active) or _is_in_boss_shop_window(elapsed_time)


func _delay_shop_for_boss(_source: String) -> void:
	if _is_in_boss_shop_window(elapsed_time):
		next_shop_time = _boss_window_end()
	elif bool(boss_active):
		next_shop_time = max(next_shop_time, elapsed_time + SHOP_BOSS_ACTIVE_RETRY)


func _is_in_boss_shop_window(time_value: float) -> bool:
	var stage_boss_time := float(STAGE_CATALOG.get_stage(selected_stage_id).get("boss_time", SHOP_BOSS_TIME))
	return time_value >= stage_boss_time - SHOP_BOSS_WINDOW_BEFORE and time_value <= stage_boss_time + SHOP_BOSS_WINDOW_AFTER


func _boss_window_end() -> float:
	return float(STAGE_CATALOG.get_stage(selected_stage_id).get("boss_time", SHOP_BOSS_TIME)) + SHOP_BOSS_WINDOW_AFTER


func _schedule_next_shop_after(reference_time: float, opened_at: float = -1.0) -> void:
	while _shop_time_for_index(shop_schedule_index) <= reference_time + 0.001:
		shop_schedule_index += 1
	next_shop_time = _avoid_boss_window(_shop_time_for_index(shop_schedule_index))
	# R94：下一次至少在這次「實際開啟」後 SHOP_MIN_GAP 秒。
	var opened := maxf(reference_time, opened_at)
	if next_shop_time < opened + SHOP_MIN_GAP:
		next_shop_time = _avoid_boss_window(opened + SHOP_MIN_GAP)


func _avoid_boss_window(time_value: float) -> float:
	if _is_in_boss_shop_window(time_value):
		return _boss_window_end()
	return time_value


func _shop_time_for_index(index: int) -> float:
	if index <= 0:
		return SHOP_FIRST_TIME
	if index == 1:
		return SHOP_SECOND_TIME
	return SHOP_SECOND_TIME + SHOP_INTERVAL * float(index - 1)


func _get_squad_members() -> Array:
	if squad_manager != null and is_instance_valid(squad_manager) and squad_manager.has_method("get_members"):
		return squad_manager.get_members()
	if player != null and is_instance_valid(player):
		return [player]
	return []


func apply_current_meta_progress_to_squad() -> void:
	_apply_meta_progress_to_members(_get_squad_members())


func apply_current_meta_progress_to_member(member: Node) -> void:
	_apply_meta_progress_to_members([member])
	if is_instance_valid(loot_director):
		loot_director.apply_member_bonuses(member)


func _apply_meta_progress_start_effects() -> void:
	apply_current_meta_progress_to_squad()


func _apply_gacha_loadout_to_run() -> void:
	if MetaProgress == null:
		return
	if MetaProgress.has_method("get_equipped_gacha_hero_ids") and is_instance_valid(squad_manager) and squad_manager.has_method("recruit_hero"):
		for hero_id in MetaProgress.get_equipped_gacha_hero_ids():
			if squad_manager.has_method("get_member_by_id") and squad_manager.get_member_by_id(hero_id) != null:
				continue
			squad_manager.recruit_hero(hero_id)
	if MetaProgress.has_method("get_equipped_gacha_skill_ids"):
		for skill_id in MetaProgress.get_equipped_gacha_skill_ids():
			_apply_upgrade_effect_only({"id": "summon_skill", "skill_id": skill_id})
	apply_current_meta_progress_to_squad()


func _apply_meta_progress_to_members(members: Array) -> void:
	if not MetaProgress.has_method("get_max_hp_multiplier"):
		return
	var hp_multiplier: float = float(MetaProgress.get_max_hp_multiplier()) * get_special_mode_hp_multiplier()
	var pickup_bonus: float = float(MetaProgress.get_pickup_radius_bonus()) if MetaProgress.has_method("get_pickup_radius_bonus") else 0.0
	for member in members:
		if member == null or not is_instance_valid(member):
			continue
		var previous_hp_multiplier: float = _as_float(member.get_meta(META_HP_APPLIED_KEY, 1.0), 1.0)
		if previous_hp_multiplier <= 0.0:
			previous_hp_multiplier = 1.0
		var old_max_hp: float = max(1.0, _as_float(member.get("max_hp"), 1.0))
		var old_current_hp: float = _as_float(member.get("current_hp"), old_max_hp)
		var hp_ratio: float = clamp(old_current_hp / old_max_hp, 0.0, 1.0)
		var equipment_stats: Dictionary = member.get_meta("run_equipment_bonuses", {})
		var equipment_hp: float = float(equipment_stats.get("max_hp", 0.0))
		var flat := gear_effects.flat_hp() if gear_effects.enabled and member==player else 0.0
		if member==player and EXPEDITION_GROWTH.known("grip"):
			flat += 4.0
		var mult := hp_multiplier * (1.0-0.10*gear_effects.v("uniq_03") if member==player else 1.0)
		var previous_flat := float(member.get_meta("armory_hp_flat",0.0))
		var base_max_hp: float = max(1.0, (old_max_hp - equipment_hp - previous_flat) / previous_hp_multiplier)
		var new_max_hp: float = max(1.0, base_max_hp * mult + flat + equipment_hp)
		member.set_meta("armory_hp_flat",flat)
		member.set("max_hp", new_max_hp)
		member.set("current_hp", min(new_max_hp, new_max_hp * hp_ratio))
		member.set_meta(META_HP_APPLIED_KEY, mult)

		var previous_pickup_bonus: float = _as_float(member.get_meta(META_PICKUP_APPLIED_KEY, 0.0), 0.0)
		var base_pickup_radius: float = max(0.0, _as_float(member.get("pickup_radius"), 80.0) - previous_pickup_bonus)
		var total_pickup := pickup_bonus + (18.0 if member==player and EXPEDITION_GROWTH.known("magnet") else 0.0)
		member.set("pickup_radius", base_pickup_radius + total_pickup)
		member.set_meta(META_PICKUP_APPLIED_KEY, total_pickup)


func _as_float(value: Variant, fallback: float = 0.0) -> float:
	match typeof(value):
		TYPE_FLOAT, TYPE_INT:
			return float(value)
		_:
			return fallback


func _retry_gear_rewards() -> void:
	for key in _gear_retry.keys():
		var result:Dictionary=MetaProgress.armory.settle_event(_gear_retry[key])
		if result.ok:_gear_retry.erase(key)


func _gear_progress(finished:bool=false) -> Dictionary:
	var kind:=special_mode if not special_mode.is_empty() else run_mode
	var source:=selected_stage_id
	var wave:=maxi(0,get_endless_wave()-1)
	var grade:=""
	if kind=="world_boss":
		var raid:=WORLD_BOSS_CATALOG.evaluate_raid(world_boss_id,kills+world_boss_defeated_count*25,elites_killed+world_boss_defeated_count*2)
		grade=raid.rank
		source=str(WORLD_BOSS_CATALOG.boss_def(world_boss_id).stage_id)
	elif kind=="boss_rush":
		var maps:Array=preload("res://scripts/enemies/enemy_spawner.gd").BOSS_RUSH_HAZARD_STAGES
		source=maps[clampi(boss_rush_defeated-1,0,maps.size()-1)]
	return {"mode":kind,"run":starting_run_id,"stage":source,
		"kills":maxi(0,kills-elites_killed-boss_kills_total),"elites":elites_killed,"seals":seals_completed(),
		"bosses":maxi(0,boss_kills_total-int(final_boss_killed)),"final":final_boss_killed,
		"win":finished,"floor":spire_floor if kind=="spire" else dungeon_floor,
		"wave":wave,"grade":grade,"difficulty":boss_rush_id,"element":elemental_stage_id}


func _post_gear_event(event:Dictionary) -> Dictionary:
	var result:Dictionary=MetaProgress.armory.settle_event(event)
	var key:=str(event.run)+"/"+str(event.mode)
	if not result.ok:
		_gear_retry[key]=event
		return {"message":"裝備袋未能儲存，回到大廳後重試。","ok":false}
	_gear_retry.erase(key)
	return result


func _check_gear_milestones() -> void:
	if starting_run_id=="" or not special_mode.is_empty() or not game_running or is_game_over or stage_victory_pending:
		return
	var key:int
	if run_mode=="endless":
		key=100+clampi((get_endless_wave()-1)/5,0,2)
	elif run_mode=="campaign":
		key=clampi((kills-elites_killed-boss_kills_total)/300,0,2)+3*clampi(elites_killed/3,0,2)
		if seals_completed()==3:key+=9
		if boss_kills_total>int(final_boss_killed):key+=18
	else:
		return
	if key==_gear_milestone:return
	_gear_milestone=key
	var result:=_post_gear_event(_gear_progress())
	if result.get("added",0)>0:
		queue_toast(result.message)


func _gear_settlement(summary:Dictionary) -> String:
	if starting_run_id=="":return ""
	var won:=str(summary.get("settlement_reason",""))=="victory"
	var event:=_gear_progress(won)
	if event.mode not in ["campaign","endless","dungeon","spire","world_boss","boss_rush","daily_rift","special_trial","elemental"]:
		return ""
	var result:=_post_gear_event(event)
	if not result.ok:return str(result.message)
	if event.mode in ["campaign","endless"]:
		var count:=MetaProgress.armory.earned_bags(starting_run_id,event.mode)
		return "本局裝備袋 ×%d，回大廳開啟"%count if count>0 else ""
	return result.message if result.changed else ""


func _summary_with_echo(summary: Dictionary) -> Dictionary:
	var enriched := summary.duplicate(true)
	if active_starting_formal:
		enriched["campaign_clear"] = stage_victory_pending and (final_boss_killed or (is_instance_valid(tactical_director) and tactical_director.relay.completed))
		enriched["starting_progress_status"]=_record_starting_settlement(starting_run_id,enriched)
	var run_total_dmg := int(round(captain_damage_total + member_damage_total))
	var new_damage := _uncredited_count("raid_damage", run_total_dmg)
	if new_damage > 0 and MetaProgress != null and MetaProgress.has_method("record_real_combat_raid_damage"):
		MetaProgress.record_real_combat_raid_damage(new_damage)
	if is_instance_valid(loot_director):
		enriched.merge(loot_director.get_stats(), true)
	var total_eligible: int = 0
	if MetaProgress.has_method("calculate_run_shards"):
		total_eligible = int(MetaProgress.calculate_run_shards(enriched))
	var delta: int = max(0, total_eligible - echo_shards_awarded_this_run)
	var awarded: int = 0
	var echo_breakdown: Dictionary={}
	if delta > 0 and MetaProgress.has_method("award_run"):
		awarded = int(MetaProgress.award_run(_summary_for_echo_delta(enriched, delta)))
		if MetaProgress.has_method("calculate_run_shard_breakdown"):
			echo_breakdown=_new_echo_source_awards(MetaProgress.calculate_run_shard_breakdown(enriched),awarded)
		echo_shards_awarded_this_run += awarded
	if delta==0 and MetaProgress.has_method("calculate_run_shard_breakdown"):
		echo_shard_eligible_totals=MetaProgress.calculate_run_shard_breakdown(enriched).duplicate(true)
	enriched["echo_shard_sources"]=echo_breakdown
	enriched["echo_shards_earned"] = awarded
	enriched["echo_shards_run_total"] = echo_shards_awarded_this_run
	if MetaProgress.has_method("get_progress_summary"):
		enriched["echo_progress"] = MetaProgress.get_progress_summary()
	enriched["run_seed"] = current_run_seed
	enriched["starting_mode"]=run_mode
	if run_mode == "endless":
		endless_rule(1)
		enriched["endless_rotation"] = ENDLESS_ROTATION.summary(endless_order, get_endless_wave(), endless_count_baseline, ENDLESS_ROTATION.read_counts(self))
		# R51: the wave reached and the endless part of the kills (the number
		# endless_best keeps), for the result's 到達第 N 波 and 關卡段／無盡段 lines.
		enriched["endless_wave"] = get_endless_wave()
		enriched["endless_kills"] = maxi(0, kills - endless_start_kills)
	if is_instance_valid(squad_manager):
		# recruited_once contains only real party heroes, including the initial
		# three and fallen recruits. Constructs never enter this dictionary.
		for id in squad_manager.recruited_once:
			var row:=contribution_row(id)
			# R24: every recruited hero carries its role, including one that never
			# landed a hit, so the result's member head count is the full squad.
			if not row.has("role"):
				row["role"] = "captain" if is_instance_valid(player) and str(player.get("hero_id")) == str(id) else "member"
			var data: Resource=squad_manager.squad_data.get_hero_data(id)
			if data!=null:row["name"]=str(data.get("display_name"))
	enriched["contribution_text"] = contribution_text()
	enriched["contribution_rows"] = []
	for id in contribution:
		var row: Dictionary=contribution[id].duplicate(true)
		if id=="unattributed" and float(row.damage)<0.001 and int(row.kills)==0:continue
		row["id"]=id
		enriched.contribution_rows.append(row)
	enriched["bond_benefits"]=bond_benefits.duplicate(true)
	enriched["squad_alive"]=0
	enriched["squad_total"]=0
	if is_instance_valid(squad_manager):
		enriched.squad_total=squad_manager.recruited_once.size()
		for member in squad_manager.get_members():
			if member.is_alive:enriched.squad_alive+=1
	# Real seal state at the end of the run, for the defeat advice line.
	var director: Node = tactical_director if is_instance_valid(tactical_director) else null
	var relay_node: Node = director.relay if director != null and is_instance_valid(director.relay) else null
	if relay_node != null:
		enriched["seal_state"] = {"step": int(relay_node.step), "completed": bool(relay_node.completed), "wrong": int(relay_node.pressure.waves_resolved - relay_node.pressure.waves_answered), "pressure_seconds": float(relay_node.pressure_seconds), "matched_seconds": float(relay_node.matched_seconds), "synergy_damage": float(relay_node.synergy_damage), "catch_up_peak": catch_up_peak, "catch_up_damage": catch_up_damage, "vine_snares": vine_snares_cast, "vine_hits": vine_snare_hits, "ember_rings": ember_rings_cast, "ember_hits": ember_ring_hits, "ember_clean": ember_rings_clean, "storm_pylons": storm_pylons_cast, "storm_grounded": storm_pylons_grounded, "storm_hits": storm_pylon_hits, "frost_walls": frost_walls_cast, "frost_clean": frost_walls_clean, "frost_hits": frost_wall_hits, "veil_lances": veil_lances_cast, "veil_blocked": veil_lances_blocked, "veil_hits": veil_lance_hits, "sand_glyphs": sand_glyphs_cast, "sand_solved": sand_glyphs_solved, "sand_hits": sand_storm_hits, "tide_sigils": tide_sigils_cast, "tide_matched": tide_sigils_matched, "tide_hits": tide_wave_hits, "moon_blooms": moon_blooms_cast, "bloom_cut": moon_blooms_cut, "bloom_heals": moon_bloom_heals, "bloom_sprouts": moon_bloom_sprouts, "formation": squad_manager.get_formation_id() if is_instance_valid(squad_manager) else ""}
	if relay_node != null: enriched["seal_state"]["vine_clean"] = vine_snares_clean
	# R47: the forge's gear cores, carried to the result like the other stage rules.
	if relay_node != null: enriched["seal_state"].merge({"forge_cores": forge_cores_cast, "forge_set": forge_cores_set, "forge_far": forge_cores_far, "forge_hits": forge_core_hits, "forge_lagged": forge_core_lagged, "forge_near": forge_cores_set - forge_cores_far, "forge_drops": forge_core_drops, "forge_overloads": forge_core_overloads, "forge_boss_delays": forge_boss_delays}, true)
	# R51: seal waves resolved and answered, for the endless result's 關卡段 line.
	if relay_node != null and is_instance_valid(relay_node.pressure): enriched["seal_state"].merge({"waves": int(relay_node.pressure.waves_resolved), "waves_ok": int(relay_node.pressure.waves_answered)}, true)
	enriched["starting_build_text"] = starting_build_text()
	enriched["starting_build"] = {"team":active_starting_team,"node":active_starting_node,"benefits":starting_benefits.duplicate(true),"run_id":starting_run_id,"valid_settlements":MetaProgress.starting_settlements.size(),"vouchers":MetaProgress.starting_vouchers}
	if AchievementProgress != null and AchievementProgress.has_method("get_run_unlocked_definitions"):
		enriched["achievement_unlocks"] = AchievementProgress.get_run_unlocked_definitions()
	enriched["stage_id"] = selected_stage_id
	var expedition_eligible := active_starting_formal and run_mode == "campaign" and not expedition_seeded and not tactical_launch
	enriched["expedition_result"] = _record_expedition_settlement(starting_run_id, enriched, expedition_eligible)
	var new_kills := _uncredited_count("kills", kills)
	if MetaProgress.has_method("record_bounty_event"):
		MetaProgress.record_bounty_event("kills", new_kills)
		MetaProgress.record_bounty_event("elites", _uncredited_count("elites", elites_killed + boss_kills_total))
		var seal_st: Dictionary = enriched.get("seal_state", {})
		var seals_done := int(seal_st.get("step", 0))
		if seals_done > 0:
			MetaProgress.record_bounty_event("seals", _uncredited_count("seals", seals_done))
	if MetaProgress != null and MetaProgress.has_method("record_leaderboard_run") and new_kills > 0:
		MetaProgress.record_leaderboard_run(kills, kills - new_kills)
	if special_mode != "" and not special_stage_settled:
		enriched["special_mode"] = special_mode
		if special_mode == "dungeon":
			var fdef := DUNGEON_CATALOG.floor_def(dungeon_floor)
			if kills >= int(fdef.target_kills) or stage_victory_pending:
				enriched["special_reward"] = _settle_dungeon_floor_reward(dungeon_floor)
				if dungeon_floor >= DUNGEON_CATALOG.MAX_FLOOR:
					if MetaProgress.has_method("grant_spire_board_credit"):
						MetaProgress.grant_spire_board_credit(1)
					if MetaProgress.has_method("grant_boss_wheel_key"):
						MetaProgress.grant_boss_wheel_key(1)
						enriched["special_reward"]["wheel_keys"] = 1
		elif special_mode == "bonus":
			var bonus_res: Dictionary = MetaProgress.record_bonus_stage_clear(kills)
			var bonus_gold := 150 + maxi(0, kills) * 4
			wallet_gold = maxi(0, wallet_gold + bonus_gold)
			gold = maxi(gold, wallet_gold)
			_save_campaign()
			bonus_res["gold"] = bonus_gold
			enriched["special_reward"] = bonus_res
		elif special_mode == "world_boss":
			enriched["special_reward"] = MetaProgress.record_world_boss_clear(world_boss_id, kills + world_boss_defeated_count * 25, elites_killed + world_boss_defeated_count * 2)
			if world_boss_defeated_count > 0:
				enriched["special_reward"]["wheel_keys"] = world_boss_defeated_count
		elif special_mode == "spire":
			var sf := SPIRE_TOWER_CATALOG.floor_def(spire_floor)
			if kills >= int(sf.target_kills) or stage_victory_pending:
				enriched["special_reward"] = MetaProgress.record_spire_floor_clear(spire_floor)
		elif special_mode == "pvp":
			enriched["special_reward"] = MetaProgress.record_pvp_arena_run(pvp_opponent_id, kills)
		elif special_mode == "daily_rift":
			enriched["special_reward"] = MetaProgress.record_daily_rift_clear(daily_rift_id, kills)
		elif special_mode == "special_trial":
			var tdef := SPECIAL_TRIAL_CATALOG.trial_by_id(special_trial_id)
			if kills >= int(tdef.target_kills) or stage_victory_pending:
				enriched["special_reward"] = MetaProgress.record_special_trial_clear(special_trial_id, kills, get_active_contract_reward_multiplier() if tactical_launch else 1.0)
		elif special_mode == "elemental":
			var edef := ELEMENTAL_STAGE_CATALOG.stage_by_id(elemental_stage_id)
			if kills >= int(edef.target_kills) or stage_victory_pending:
				enriched["special_reward"] = MetaProgress.record_elemental_stage_clear(elemental_stage_id, kills)
		elif special_mode == "boss_rush":
			var brdef := BOSS_RUSH_CATALOG.tier_by_id(boss_rush_id)
			if boss_rush_defeated >= boss_rush_target_bosses or kills >= int(brdef.target_kills) or stage_victory_pending:
				var br_res: Dictionary = MetaProgress.record_boss_rush_clear(boss_rush_id, kills)
				br_res["wheel_keys"] = maxi(1, boss_rush_defeated)
				enriched["special_reward"] = br_res
		elif special_mode == "story":
			var sch := STORY_CAMPAIGN_CATALOG.chapter_by_id(story_chapter_id)
			if kills >= int(sch.target_kills) or stage_victory_pending:
				enriched["special_reward"] = MetaProgress.record_story_chapter_clear(story_chapter_id, kills)
		special_stage_settled = enriched.has("special_reward")
	enriched["armory_reward"]=_gear_settlement(summary)
	# Mission rewards use the same saved echo wallet; report the balance after both awards.
	enriched["echo_progress"] = MetaProgress.get_progress_summary()
	return enriched


func _uncredited_count(key: String, total: int) -> int:
	var previous := int(_settled_counts.get(key, 0))
	_settled_counts[key] = maxi(total, previous)
	return maxi(total - previous, 0)


func _record_expedition_settlement(id: String, summary: Dictionary, eligible: bool) -> Dictionary:
	var result: Dictionary = MetaProgress.record_expedition_run(id, summary, eligible)
	if result.get("status") == "save_failed":
		pending_expedition_settlements[id] = summary.duplicate(true)
	elif result.get("status") in ["recorded", "unchanged"]:
		pending_expedition_settlements.erase(id)
	return result


func retry_expedition_settlements() -> bool:
	var had_pending := not pending_expedition_settlements.is_empty()
	if not MetaProgress.starting_ready: MetaProgress.load_progress()
	for id in pending_expedition_settlements.keys():
		_record_expedition_settlement(str(id), pending_expedition_settlements[id], true)
	if had_pending: MetaProgress.progress_changed.emit()
	return pending_expedition_settlements.is_empty()


func _new_echo_source_awards(current: Dictionary, awarded: int) -> Dictionary:
	var remaining:=maxi(0,awarded)
	var result: Dictionary={}
	var order: Array[String]=["金幣","擊殺","等級","菁英","Boss","出擊保底","先前收益"]
	for key in order:
		var eligible:=int(current.get(key,0))
		var previous:=int(echo_shard_eligible_totals.get(key,0))
		var new_eligible:=maxi(0,eligible-previous)
		var earned:=mini(remaining,new_eligible)
		if earned>0:result[key]=earned
		remaining-=earned
	if remaining>0:result["其他已保存收益"]=remaining
	if awarded>0:echo_shard_eligible_totals=current.duplicate(true)
	return result

func prepare_starting_build() -> void:
	pending_starting_formal=true
	pending_starting_team=MetaProgress.starting_team
	pending_starting_node=MetaProgress.starting_equipped if MetaProgress.starting_owned.has(MetaProgress.starting_equipped) else ""

func _record_starting_settlement(id: String, summary: Dictionary) -> String:
	var state: String=MetaProgress.starting_settlement_status(id,summary,true)
	if state=="eligible": state="recorded" if MetaProgress.record_starting_settlement(id,summary,true) else "save_failed"
	if state=="save_failed": pending_starting_settlements[id]=summary.duplicate(true)
	elif state=="recorded": pending_starting_settlements.erase(id)
	return state

func retry_starting_settlements() -> bool:
	if not MetaProgress.starting_ready: MetaProgress.load_progress()
	for id in pending_starting_settlements.keys():
		_record_starting_settlement(str(id),pending_starting_settlements[id])
	return pending_starting_settlements.is_empty()

func record_support(id: String, healing: float, prevented: float) -> void:
	if not game_running or not is_instance_valid(squad_manager): return
	for member in squad_manager.get_members():
		if member.hero_id==id and member.is_alive:
			var row := contribution_row(id)
			row["name"]=member.display_name
			row.healing+=maxf(0,healing)
			row.prevented+=maxf(0,prevented)
			return

func starting_build_text() -> String:
	if not active_starting_formal: return ""
	var row := STARTING_BUILD.node(active_starting_node)
	var text := "%s｜%s" % [STARTING_BUILD.TEAMS.get(active_starting_team,STARTING_BUILD.TEAMS.legacy).name,row.get("name","沒帶開局加成")]
	if MetaProgress.starting_vouchers>0: text+="\n免費選擇 %d 次，下局整備可換新打法" % MetaProgress.starting_vouchers
	if not pending_starting_settlements.is_empty(): text+="\n選擇進度尚未保存，回出擊整備可重試"
	if bool(row.get("campaign_only",false)) and run_mode=="endless": text+="\n無盡模式沒有封印石，這項加成不會生效"
	if not starting_benefits.is_empty():
		match active_starting_node:
			"crew_singer": text+="\n療唱施放 %d 次；歌者實際回復 %d" % [starting_benefits.hymn_casts,int(contribution_row("echo_singer").healing)]
			"bond_harmony": text+="\n隊長身邊額外回復 %d" % int(starting_benefits.healing)
			"spec_shield": text+="\n實際破盾增傷 %d" % int(starting_benefits.shield_damage)
			"spec_step": text+="\n借步實際移動 %.1f 秒" % float(starting_benefits.step_seconds)
			"spec_prepare": text+="\n延長反擊命中 %d；放棄治療 %d" % [int(starting_benefits.counter_hits),int(starting_benefits.healing_forgone)]
			"bond_rail": text+="\n機動命中 %d 次" % int(starting_benefits.moving_hits)
			"bond_relay": text+="\n延後範圍爆炸 %d 次" % int(starting_benefits.relay_blasts)
			_: text+="\n隊員實際收益見下列傷害／回復／減傷"
	return text

func get_starting_target_multiplier(target: Node) -> float:
	if active_starting_node=="spec_shield" and run_mode=="campaign" and is_instance_valid(target) and bool(target.get_meta("seal_guard",false)) and is_instance_valid(squad_manager) and squad_manager.get_formation_id()=="wedge" and is_instance_valid(tactical_director) and is_instance_valid(tactical_director.relay):
		var pressure: Node=tactical_director.relay.pressure
		if is_instance_valid(pressure) and pressure.enabled and pressure.started and pressure.kind=="front": return 1.25
	return 1.0


func _summary_for_echo_delta(summary: Dictionary, desired_delta: int) -> Dictionary:
	var delta_summary := summary.duplicate(true)
	delta_summary["gold"] = 0
	delta_summary["gold_earned"] = 0
	delta_summary["kills"] = 0
	delta_summary["level"] = 0
	delta_summary["elites_killed"] = 0
	delta_summary["boss_killed"] = false
	delta_summary["elapsed_time"] = 0.0
	delta_summary["_fixed_echo_delta"] = desired_delta
	return delta_summary


func _close_shop() -> void:
	_open_stock.clear()
	waiting_for_shop = false
	_release_system_pause("shop")
	if _try_request_pending_level_up():
		return
	emit_stats()


func toggle_pause() -> void:
	if waiting_for_contract or waiting_for_upgrade or waiting_for_shop or stage_victory_pending or is_game_over or not game_running:
		return
	set_manual_pause(not manual_paused)


func set_manual_pause(value: bool) -> void:
	if waiting_for_contract or waiting_for_upgrade or waiting_for_shop or stage_victory_pending or is_game_over or not game_running:
		return
	if value:
		save_active_run_snapshot()
	manual_paused = value
	_sync_pause_state()
	_emit_pause_changed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		preload("res://scripts/services/back_key.gd").press.call_deferred(get_tree())
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_retry_gear_rewards()
		if game_running and not is_game_over and not stage_victory_pending:
			save_active_run_snapshot()


func save_active_run_snapshot() -> void:
	if not game_running or is_game_over or stage_victory_pending or MetaProgress == null or not MetaProgress.has_method("save_run_snapshot"):
		return
	_check_gear_milestones()
	MetaProgress.save_run_snapshot(_active_checkpoint())
	if wallet_dirty:
		_save_campaign()


func _active_checkpoint() -> Dictionary:
	var snap := {
		"stage_id": selected_stage_id,
		"run_mode": run_mode,
		"special_mode": special_mode,
		"run_seed": current_run_seed,
		"gear_levels": run_gear_levels.duplicate(),
		"armory_effects": gear_effects.snapshot(),
		"expedition_seeded": expedition_seeded,
		"starting_run_id": starting_run_id,
		"special_stage_settled": special_stage_settled,
		"settled_counts": _settled_counts,
		"captain_damage_total": captain_damage_total,
		"member_damage_total": member_damage_total,
		"echo_shards_awarded_this_run": echo_shards_awarded_this_run,
		"echo_shard_eligible_totals": echo_shard_eligible_totals,
		"shop_schedule_index": shop_schedule_index,
		"next_shop_time": elapsed_time if waiting_for_shop else next_shop_time,
		"boss_killed": boss_killed,
		"tactical_launch": tactical_launch,
		"active_contract_id": active_contract_id,
		"story_chapter_id": story_chapter_id,
		"story_choice_buff": story_choice_buff,
		"level": level,
		"xp": xp,
		"xp_fraction": xp_fraction,
		"run_revive_used": run_revive_used,
		"upgrade_counts": upgrade_counts.duplicate(),
		"xp_required": xp_required,
		"run_start_level": run_start_level,
		"kills": kills,
		"elites_killed": elites_killed,
		"boss_kills_total": boss_kills_total,
		"gold": gold,
		"gold_earned": gold_earned,
		"elapsed_time": elapsed_time,
		"hp": float(player.current_hp) if player != null and is_instance_valid(player) else 0.0,
		"max_hp": float(player.max_hp) if player != null and is_instance_valid(player) else 0.0,
	}
	if run_mode == "endless":
		snap["endless_start_time"] = endless_start_time
		snap["endless_start_kills"] = endless_start_kills
		var spawner := arena.get_node_or_null("EnemySpawner") if is_instance_valid(arena) else null
		if is_instance_valid(spawner):
			snap["endless_next_boss"] = elapsed_time if boss_active else spawner.next_endless_boss_time
	match special_mode:
		"bonus":
			snap["bonus_magnet_until_elapsed"] = bonus_magnet_until_elapsed
		"dungeon":
			snap["dungeon_floor"] = dungeon_floor
			snap["abyss_tier"] = abyss_tier
			snap["dungeon_blessings"] = dungeon_blessings
			if dungeon_floor_blessing_pending:
				snap["dungeon_floor_reward"] = _dungeon_floor_reward
		"spire": snap["spire_floor"] = spire_floor
		"world_boss": snap["target_id"] = world_boss_id
		"pvp": snap["target_id"] = pvp_opponent_id
		"daily_rift": snap["target_id"] = daily_rift_id
		"special_trial": snap["target_id"] = special_trial_id
		"elemental": snap["target_id"] = elemental_stage_id
		"boss_rush": snap["target_id"] = boss_rush_id
	if waiting_for_upgrade:
		snap["pending_upgrade"] = _pending_upgrade_keys
	if is_instance_valid(squad_manager) and squad_manager.has_method("squad_snapshot"):
		snap["squad"] = squad_manager.squad_snapshot(snap.upgrade_counts)
	if is_instance_valid(summon_director) and summon_director.has_method("snapshot"):
		snap["coin_summon"] = summon_director.snapshot()
	if is_instance_valid(loot_director) and loot_director.has_method("snapshot"):
		snap["run_loot"] = loot_director.snapshot()
	if is_instance_valid(tactical_director):
		var relay: Node = tactical_director.get("relay")
		if is_instance_valid(relay) and relay.has_method("seal_snapshot"):
			snap["seals"] = relay.seal_snapshot()
	return snap


func resume_saved_run() -> bool:
	if MetaProgress == null or not MetaProgress.has_method("has_saved_run") or not MetaProgress.has_saved_run():
		return false
	var snap: Dictionary = MetaProgress.saved_run_snapshot.duplicate(true)
	_pending_resume_snapshot = snap
	if not _start_saved_stage(snap):
		_pending_resume_snapshot.clear()
		return false
	forced_run_seed = int(snap.get("run_seed", 0))
	tactical_launch = snap.get("tactical_launch", false) == true
	story_choice_buff = str(snap.get("story_choice_buff", ""))
	return true


func _start_saved_stage(snap: Dictionary) -> bool:
	# Use each mode's own entry point. Special maps can be locked in campaign.
	var stage := str(snap.stage_id)
	match str(snap.get("special_mode", "")):
		"dungeon":
			var floor_num := int(snap.get("dungeon_floor", 0))
			if floor_num == 0:
				for floor_def in DUNGEON_CATALOG.FLOORS:
					if floor_def.stage_id == stage:
						floor_num = int(floor_def.floor)
			if not start_dungeon_run(floor_num, false, int(snap.get("abyss_tier", 1))):
				return false
			if snap.get("dungeon_blessings") is Array:
				for id in snap.dungeon_blessings:
					if not dungeon_blessings.has(id) and not DUNGEON_CATALOG.blessing_def(str(id)).is_empty():
						dungeon_blessings.append(str(id))
			return true
		"spire":
			var floor_num := int(snap.get("spire_floor", 0))
			if floor_num == 0:
				# Pre-R104 snapshots name the map but not the floor.
				floor_num = mini(MetaProgress.spire_best_floor + 1, SPIRE_TOWER_CATALOG.MAX_FLOOR)
				while floor_num > 1 and SPIRE_TOWER_CATALOG.floor_def(floor_num).stage_id != stage:
					floor_num -= 1
			return start_spire_run(floor_num)
		"bonus":
			return start_bonus_stage_run()
		"world_boss":
			return start_world_boss_run(_saved_target(snap, WORLD_BOSS_CATALOG.BOSSES))
		"pvp":
			return start_pvp_duel_run(_saved_target(snap, PVP_ARENA_CATALOG.match_opponents(1000, 1000)))
		"daily_rift":
			return start_daily_rift_run(_saved_target(snap, DAILY_RIFT_CATALOG.RIFTS))
		"special_trial":
			return start_special_trial_run(_saved_target(snap, SPECIAL_TRIAL_CATALOG.TRIALS))
		"elemental":
			return start_elemental_stage_run(_saved_target(snap, ELEMENTAL_STAGE_CATALOG.STAGES))
		"boss_rush":
			return start_boss_rush_run(_saved_target(snap, BOSS_RUSH_CATALOG.TIERS))
		"story":
			return start_story_chapter_run(str(snap.get("story_chapter_id", "ch1_moon_alert")), str(snap.get("story_choice_buff", "dmg")))
		_:
			return _start_stage(stage, str(snap.get("run_mode", "campaign")))


func _saved_target(snap: Dictionary, catalog: Array) -> String:
	# Before R104 some modes only saved their map. Prefer an exact target.
	var fallback := ""
	for entry in catalog:
		if entry.stage_id != snap.stage_id:
			continue
		if entry.id == snap.get("target_id"):
			return str(entry.id)
		if fallback.is_empty():
			fallback = str(entry.id)
	return fallback


func _restore_run_settlement(snap: Dictionary) -> void:
	if not str(snap.get("starting_run_id", "")).is_empty():
		starting_run_id = str(snap.starting_run_id)
	special_stage_settled = snap.get("special_stage_settled", false) == true
	echo_shards_awarded_this_run = maxi(0, int(snap.get("echo_shards_awarded_this_run", 0)))
	if snap.get("echo_shard_eligible_totals") is Dictionary:
		echo_shard_eligible_totals = snap.echo_shard_eligible_totals.duplicate()
	if snap.get("settled_counts") is Dictionary:
		_settled_counts = snap.settled_counts.duplicate()
	captain_damage_total = maxf(float(snap.get("captain_damage_total", 0)), 0.0)
	member_damage_total = maxf(float(snap.get("member_damage_total", 0)), 0.0)
	boss_killed = snap.get("boss_killed", false) == true
	if special_mode == "bonus":
		bonus_magnet_until_elapsed = float(snap.get("bonus_magnet_until_elapsed", -1.0))
	if run_mode == "endless":
		endless_start_time = clampf(float(snap.get("endless_start_time", 0)), 0.0, elapsed_time)
		endless_start_kills = clampi(int(snap.get("endless_start_kills", 0)), 0, kills)
		var spawner := arena.get_node_or_null("EnemySpawner") if is_instance_valid(arena) else null
		if is_instance_valid(spawner) and snap.has("endless_next_boss"):
			spawner.boss_time = float(snap.endless_next_boss)
			spawner.next_endless_boss_time = spawner.boss_time


func _restore_run_upgrades(snap: Dictionary) -> Array:
	# Only apply known upgrades, capped by the live catalog. Evolution becomes
	# available after restoring the weapon's numeric and qualitative modifiers.
	if snap.get("upgrade_counts") is Dictionary and not snap.upgrade_counts.is_empty():
		for evolution in [false, true]:
			for option in get_summon_skill_pool():
				if (option.get("upgrade_category", "") == "evolution") != evolution:
					continue
				var key := _upgrade_level_key(option)
				var count := clampi(str(snap.upgrade_counts.get(key, 0)).to_int(), 0, int(option.get("max_level", 0)))
				if count <= 0:
					continue
				# Skip one-shot rewards and achievement callbacks. HP is restored separately.
				upgrade_counts[key] = count
				if option.id == "upgrade_hero_weapon":
					var hero: Node = squad_manager.get_member_by_id(option.hero_id)
					for i in count:
						if hero.upgrade_weapon(option.weapon_id, option.upgrade_kind) and option.upgrade_kind == "magnetic_reclaim":
							enable_magnetic_reclaim()
				elif option.id in ["move_speed", "pickup_radius"] and is_instance_valid(player):
					for i in count:
						player.apply_personal_upgrade(option)
	if not snap.get("pending_upgrade") is Array or snap.pending_upgrade.is_empty():
		return []
	# XP was already charged when these cards first appeared.
	var available := {}
	for option in get_summon_skill_pool():
		available[_upgrade_level_key(option)] = option
	if available.is_empty():
		return _build_fallback_upgrade_choices()
	var choices := []
	for key in snap.pending_upgrade:
		if not available.has(key):
			return _build_upgrade_choices()
		choices.append(available[key])
		available.erase(key)
	return choices


func set_touch_move_vector(direction: Vector2) -> void:
	touch_move_vector = direction.limit_length(1.0)


func get_touch_move_vector() -> Vector2:
	if touch_move_vector.length() > 0.05:
		return touch_move_vector
	return auto_move_vector()


# 自動戰鬥時，封印石出現了就讓隊長自己走過去（玩家一動搖桿或鍵盤就交還）。
const AUTO_SEAL_STOP := 18.0

# 自動戰鬥現在要帶隊長去的封印石；玩家在操作、沒開自動戰鬥、石頭還沒出現時是 null。
func _auto_seal_relay() -> Node:
	if not auto_battle_enabled or not game_running or run_mode != "campaign" or not is_instance_valid(player) or not is_instance_valid(tactical_director):
		return null
	if InputMap.has_action("move_left") and Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.1:
		return null
	var relay: Node = tactical_director.get("relay")
	if not is_instance_valid(relay) or bool(relay.get("completed")) or not relay.has_method("is_open") or not bool(relay.is_open()):
		return null
	return relay

# 自動戰鬥時，隊長腳下的地要爆了就自己走出去（玩家一動搖桿或鍵盤就交還）。
func auto_dodge_vector() -> Vector2:
	if not auto_battle_enabled or not game_running or not is_instance_valid(player):
		return Vector2.ZERO
	if InputMap.has_action("move_left") and Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.1:
		return Vector2.ZERO
	for hazard in get_tree().get_nodes_in_group("auto_dodge"):
		var way: Vector2 = hazard.escape((player as Node2D).global_position)
		if way != Vector2.ZERO:
			return way
	return Vector2.ZERO

func auto_move_vector() -> Vector2:
	var dodge := auto_dodge_vector()
	if dodge != Vector2.ZERO:
		return dodge
	var relay := _auto_seal_relay()
	if relay == null:
		return Vector2.ZERO
	var anchor: Vector2 = relay.get("anchor")
	var at: Vector2 = (player as Node2D).global_position
	var offset: Vector2 = anchor - at
	if offset.length() <= AUTO_SEAL_STOP:
		return Vector2.ZERO
	return offset.normalized() * clampf(offset.length() / 90.0, 0.35, 1.0)

# R94.1：最終頭目的血量照隊伍實際強度。每 SQUAD_DPS_SAMPLE 秒記一次隊伍（隊長＋隊員）累計傷害，
# 留最近 SQUAD_DPS_WINDOW 秒；暫停中時間不走，也不會打出傷害。
const SQUAD_DPS_WINDOW := 60.0
const SQUAD_DPS_SAMPLE := 5.0
const SQUAD_DPS_MIN_SPAN := 10.0
var squad_damage_samples: Array[Vector2] = []
var _squad_sample_at := -INF

func _sample_squad_damage() -> void:
	if elapsed_time - _squad_sample_at < SQUAD_DPS_SAMPLE:
		return
	_squad_sample_at = elapsed_time
	squad_damage_samples.append(Vector2(elapsed_time, captain_damage_total + member_damage_total))
	while squad_damage_samples.size() > 2 and squad_damage_samples[1].x <= elapsed_time - SQUAD_DPS_WINDOW:
		squad_damage_samples.pop_front()

# 最近約 60 秒隊伍每秒打出的傷害；紀錄不到 10 秒時回傳 0（量不到）。
func recent_squad_dps() -> float:
	if squad_damage_samples.is_empty():
		return 0.0
	var first: Vector2 = squad_damage_samples[0]
	var span := elapsed_time - first.x
	if span < SQUAD_DPS_MIN_SPAN:
		return 0.0
	return maxf(0.0, (captain_damage_total + member_damage_total - first.y) / span)


func set_auto_battle(enabled: bool, remember: bool = true) -> void:
	auto_battle_enabled = enabled
	if is_instance_valid(player) and player.has_method("set_auto_channel_enabled"):
		player.set_auto_channel_enabled(enabled)
	if remember:
		FIRST_RUN_FLAGS.remember_auto_battle(enabled)
	queue_stats_emit()


func player_died() -> void:
	if is_game_over:
		return
	if MetaProgress != null and MetaProgress.has_method("clear_run_snapshot"):
		MetaProgress.clear_run_snapshot()

	var dead_player := player
	var captain_truly_dead: bool=is_instance_valid(dead_player) and dead_player.current_hp<=0 and not dead_player.is_alive
	is_game_over = true
	game_running = false
	upgrade_entry_token += 1
	clear_time_scale_owners()
	waiting_for_upgrade = false
	waiting_for_shop = false
	waiting_for_contract = false
	stage_victory_pending = false
	manual_paused = false
	system_pause_owners.clear()
	if dead_player != null and is_instance_valid(dead_player):
		dead_player.set_process(false)
		dead_player.set_physics_process(false)
	player = null
	_request_system_pause("game_over")
	if AchievementProgress != null and AchievementProgress.has_method("record_survival_time"):
		AchievementProgress.record_survival_time(elapsed_time)
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("death")
	emit_stats()
	var summary := {
		"elapsed_time": elapsed_time,
		"kills": kills,
		"gold": gold,
		"gold_earned": gold_earned,
		"level": level,
		"elites_spawned": elites_spawned,
		"elites_killed": elites_killed,
		"boss_spawned": boss_spawned,
		"boss_active": boss_active,
		"boss_phase_two_reached": boss_phase_two_time >= 0.0,
		"boss_killed": boss_killed,
		"contract_name": active_contract_name
	}
	summary["settlement_reason"]="defeat"
	summary["captain_dead"]=captain_truly_dead
	var result := _summary_with_echo(summary)
	if run_mode == "endless":
		var previous: Dictionary = endless_best.get(selected_stage_id, {})
		endless_best[selected_stage_id] = {"wave": maxi(int(previous.get("wave", 0)), get_endless_wave()), "kills": maxi(int(previous.get("kills", 0)), maxi(0, kills - endless_start_kills)), "seconds": maxf(float(previous.get("seconds", 0.0)), maxf(0.0, elapsed_time - endless_start_time))}
		endless_last_practice[selected_stage_id] = ENDLESS_ROTATION.practice_record(result.endless_rotation)
		_save_campaign()
	game_over_requested.emit(result)


func record_elite_spawn() -> void:
	elites_spawned += 1
	elite_spawn_times.append(elapsed_time)


func record_elite_kill(trigger_gear := true) -> void:
	elites_killed += 1
	if trigger_gear and gear_effects.enabled:
		gear_effects.on_elite()
	if is_instance_valid(tactical_director):
		tactical_director.check_objectives()
	elite_kill_times.append(elapsed_time)
	if AchievementProgress != null and AchievementProgress.has_method("record_elite_kill"):
		AchievementProgress.record_elite_kill()


func record_boss_spawn(boss_name: String = "裂隙守關者") -> void:
	boss_spawned = true
	boss_killed = false
	boss_phase_two_time = -1.0
	if run_mode == "endless":
		boss_name += "・無盡第 %d 波" % get_endless_wave()
	boss_spawn_time = elapsed_time
	boss_intro_requested.emit(boss_name)
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("boss_roar", false, -2.5, 0.92)


func set_boss_active(value: bool) -> void:
	boss_active = value


func record_critical_hit(position: Vector2, source: Vector2, amount: float) -> void:
	critical_hits += 1
	peak_critical_damage = maxf(peak_critical_damage, amount)
	var presentation := get_tree().get_first_node_in_group("combat_presentation")
	if presentation != null:
		presentation.play_effect("critical_impact", position, (position - source).normalized(), 0.50 + minf(0.40, amount / 250.0))
	if critical_feedback_timer <= 0.0:
		critical_feedback_timer = 0.24
		request_combat_impact(3.8, 0.026)
		AudioManager.play_sfx("critical_impact", false, -4.0, 1.0)


func record_boss_phase_two() -> void:
	if boss_phase_two_time < 0.0:
		boss_phase_two_time = elapsed_time
		boss_phase_transition_requested.emit()


func trigger_boss_phase_two_hazard(boss_name: String, stage_id: String, boss_pos: Vector2) -> Dictionary:
	boss_phase_two_hazards_triggered += 1
	last_boss_phase_two_hazard_stage = stage_id
	boss_phase_two_hazard_requested.emit(boss_name, stage_id, boss_pos)
	var label := boss_name if boss_name != "" else "頭目"
	show_toast("%s 發狂了！小心地上的機關！" % label, "battle", true)
	return {
		"boss_name": boss_name,
		"stage_id": stage_id,
		"count": boss_phase_two_hazards_triggered,
	}


func _settle_dungeon_floor_reward(floor_num: int) -> Dictionary:
	if MetaProgress == null or not MetaProgress.has_method("record_dungeon_floor_clear"):
		return {}
	var reward: Dictionary = MetaProgress.record_dungeon_floor_clear(floor_num, dungeon_blessings)
	var tdef := DUNGEON_CATALOG.tier_def(abyss_tier)
	var shard_mult := float(tdef.get("shard_mult", 1.0))
	var tier_already_applied := bool(reward.get("abyss_tier_applied", false)) or int(reward.get("abyss_tier", 0)) >= 2 or int(reward.get("tier", 0)) >= 2
	if not tier_already_applied and abyss_tier >= 2:
		var base_sr := int(reward.get("shards", 0))
		var scaled_sr := int(round(float(base_sr) * shard_mult))
		var extra_shards := maxi(0, scaled_sr - base_sr)
		var extra_cores := maxi(0, int(tdef.get("core_bonus", 0))) if floor_num >= DUNGEON_CATALOG.MAX_FLOOR else 0
		var extra_tickets := maxi(0, int(tdef.get("ticket_bonus", 0))) if floor_num >= DUNGEON_CATALOG.MAX_FLOOR else 0
		var mutated := false
		if extra_shards > 0 and MetaProgress.get("shards") != null:
			MetaProgress.set("shards", int(MetaProgress.get("shards")) + extra_shards)
			if MetaProgress.get("lifetime_shards") != null:
				MetaProgress.set("lifetime_shards", int(MetaProgress.get("lifetime_shards")) + extra_shards)
			reward["shards"] = base_sr + extra_shards
			mutated = true
		if extra_cores > 0 and MetaProgress.get("forge_cores") != null:
			MetaProgress.set("forge_cores", int(MetaProgress.get("forge_cores")) + extra_cores)
			reward["cores"] = int(reward.get("cores", 0)) + extra_cores
			mutated = true
		if extra_tickets > 0 and MetaProgress.get("summon_tickets") != null:
			MetaProgress.set("summon_tickets", int(MetaProgress.get("summon_tickets")) + extra_tickets)
			reward["tickets"] = int(reward.get("tickets", 0)) + extra_tickets
			mutated = true
		if mutated:
			if MetaProgress.has_method("save_progress"):
				MetaProgress.save_progress()
			if MetaProgress.has_signal("progress_changed"):
				MetaProgress.progress_changed.emit()
	reward["abyss_tier"] = abyss_tier
	reward["abyss_tier_name"] = str(tdef.get("name", ""))
	reward["shard_mult"] = shard_mult
	if floor_num >= DUNGEON_CATALOG.MAX_FLOOR and MetaProgress.has_method("unlock_next_abyss_tier"):
		var unlocked_tier: Variant = MetaProgress.unlock_next_abyss_tier(abyss_tier)
		reward["unlocked_abyss_tier"] = unlocked_tier
	return reward


func record_boss_kill() -> void:
	var multi_boss_mode := special_mode in ["boss_rush", "world_boss"] or run_mode == "endless"
	if boss_killed and not multi_boss_mode:
		return
	boss_killed = true
	if is_instance_valid(tactical_director):
		tactical_director.check_objectives()
	boss_active = false
	upgrade_entry_token += 1
	clear_time_scale_owners()
	boss_kill_time = elapsed_time
	boss_kills_total += 1
	if final_boss_spawned and run_mode == "campaign":
		final_boss_killed = true

	if AchievementProgress != null and AchievementProgress.has_method("record_boss_kill"):
		AchievementProgress.record_boss_kill()
	if AchievementProgress != null and AchievementProgress.has_method("record_survival_time"):
		AchievementProgress.record_survival_time(elapsed_time)
	if special_mode == "boss_rush":
		boss_rush_defeated += 1
		if MetaProgress != null and MetaProgress.has_method("grant_boss_wheel_key"):
			MetaProgress.grant_boss_wheel_key(1)
		if is_instance_valid(squad_manager) and squad_manager.has_method("heal_all"):
			squad_manager.heal_all(20)
		show_toast("首領連斬 %d/%d！鑰匙 +1" % [boss_rush_defeated, boss_rush_target_bosses], "verdict", true)
		emit_stats()
		if boss_rush_defeated >= boss_rush_target_bosses:
			_complete_special_mode_victory()
		return
	if special_mode == "world_boss":
		world_boss_defeated_count += 1
		if MetaProgress != null and MetaProgress.has_method("grant_boss_wheel_key"):
			MetaProgress.grant_boss_wheel_key(1)
		show_toast("世界王倒了！鑰匙 +1（牠還會站起來，而且更硬）", "verdict", true)
		emit_stats()
		return
	if special_mode == "dungeon" and dungeon_floor >= DUNGEON_CATALOG.MAX_FLOOR:
		_complete_special_mode_victory()
		return
	if special_mode == "spire" and (spire_floor % 5) == 0:
		_complete_special_mode_victory()
		return
	if run_mode == "endless":
		show_toast("守關者倒了！傳說裝備收好了，下一波馬上到。")
		emit_stats()
		return
	try_complete_campaign_victory()


func try_complete_campaign_victory() -> void:
	if not game_running or is_game_over or not boss_killed or stage_victory_pending or run_mode != "campaign":
		return
	var route: String = STAGE_FINALE.ROUTE_FINAL if final_boss_killed else STAGE_FINALE.ROUTE_SEALS
	# R94.3（第三次體驗試玩：三道封隙＋打倒頭目 1 分 54 秒到 3 分 36 秒就過關，最終頭目幾乎沒機會出現）：
	# 主線關卡只有打倒最終頭目才過關。三道封隙完成時改成提早叫出最終頭目（final_boss_due），
	# 封隙仍削弱它（每道 -15%）；這時結算寫「封隙提早叫出」。地宮、劇情這類特殊模式沒有時間上限，照原本的封隙路線；
	# 沒有封隙（沒有 tactical_director，只有測試的簡化戰場）時照原本打倒頭目就過關。
	if stage_time_limit() > 0.0 and is_instance_valid(tactical_director):
		if not final_boss_killed:
			return
		route = STAGE_FINALE.ROUTE_SEALS if final_boss_early else STAGE_FINALE.ROUTE_FINAL
	elif is_instance_valid(tactical_director) and route == STAGE_FINALE.ROUTE_SEALS:
		if not tactical_director.relay.completed:
			return
		if not tactical_director.guards_resolved():
			return
		tactical_director.check_objectives()
	clear_route = route
	waiting_for_upgrade = false
	waiting_for_shop = false
	waiting_for_contract = false
	system_pause_owners.clear()
	stage_victory_pending = true
	if MetaProgress != null and MetaProgress.has_method("clear_run_snapshot"):
		MetaProgress.clear_run_snapshot()
	var is_first_clear := not campaign_clears.has(selected_stage_id)
	if is_first_clear:
		_newly_cleared = selected_stage_id
		campaign_clears.append(selected_stage_id)
		_save_campaign()
	var first_clear_reward: Dictionary = {}
	if is_first_clear and MetaProgress != null and MetaProgress.has_method("grant_stage_first_clear_reward"):
		first_clear_reward = MetaProgress.grant_stage_first_clear_reward(selected_stage_id)
	if MetaProgress != null:
		if MetaProgress.has_method("grant_boss_wheel_key"):
			MetaProgress.grant_boss_wheel_key(1)
		if MetaProgress.has_method("grant_spire_board_credit"):
			MetaProgress.grant_spire_board_credit(1)
	var next_stage_id := STAGE_CATALOG.get_next_stage_id(selected_stage_id)
	var next_stage_name := str(STAGE_CATALOG.get_stage(next_stage_id).get("name", "")) if next_stage_id != "" else ""
	var cur_stage_def := STAGE_CATALOG.get_stage(selected_stage_id)
	var legend := MetaProgress.award_legend(selected_stage_id) if special_mode.is_empty() else ""
	if elapsed_time >= next_shop_time:
		next_shop_time = elapsed_time + SHOP_POST_VICTORY_GRACE
	_request_system_pause("stage_victory")
	emit_stats()
	var summary := {
		"elapsed_time": elapsed_time,
		"kills": kills,
		"gold": gold,
		"gold_earned": gold_earned,
		"level": level,
		"elites_spawned": elites_spawned,
		"elites_killed": elites_killed,
		"boss_spawned": boss_spawned,
		"boss_active": false,
		"boss_phase_two_reached": boss_phase_two_time >= 0.0,
		"boss_killed": true,
		"contract_name": active_contract_name,
		"stage_id": selected_stage_id,
		"stage_name": str(cur_stage_def.get("name", "")),
		"boss_name": str(cur_stage_def.get("boss_name", "")),
		"next_stage_id": next_stage_id,
		"next_stage_name": next_stage_name,
		"first_clear": is_first_clear,
		"first_clear_reward": first_clear_reward,
		"unlocked_feature_label": str(cur_stage_def.get("unlock_feature_label", "")) if is_first_clear else ""
	}
	summary["settlement_reason"]="victory"
	summary["legend"] = legend
	# R94：結算畫面顯示過關方式（r4_result_screen 由 C 線接）。
	summary["clear_route"] = route
	summary["clear_route_text"] = STAGE_FINALE.route_text(route)
	summary["seals_completed"] = seals_completed()
	summary["final_boss_weaken_pct"] = roundi(STAGE_FINALE.weaken_ratio(final_boss_seals) * 100.0) if final_boss_spawned else 0
	summary["time_limit"] = stage_time_limit()
	summary["seal_bonus_gold"] = seal_bonus_gold
	FIRST_RUN_FLAGS.mark_done(FIRST_RUN_FLAGS.NOVICE_HUD)
	stage_victory_requested.emit(_summary_with_echo(summary))


func continue_after_stage_victory() -> void:
	if not stage_victory_pending:
		return
	stage_victory_pending = false
	run_mode = "endless"
	if bool(STARTING_BUILD.node(active_starting_node).get("campaign_only",false)):
		show_toast("進入無盡：不再出現封印石，護送的減速也解除了")
	endless_start_time = elapsed_time
	endless_start_kills = kills
	_start_endless_rotation()
	for group in ENDLESS_ROTATION.GROUPS.values():
		for hazard in get_tree().get_nodes_in_group(group):
			hazard.set_meta(&"campaign_hazard", true)
	var spawner := arena.get_node_or_null("EnemySpawner") if is_instance_valid(arena) else null
	if spawner != null and spawner.has_method("begin_endless"):
		spawner.begin_endless()
	if elapsed_time >= next_shop_time:
		next_shop_time = elapsed_time + SHOP_POST_VICTORY_GRACE
	_release_system_pause("stage_victory")
	if _try_request_pending_level_up():
		return
	emit_stats()


# R94：限時最終頭目。只在主線關卡（campaign、不是地宮／世界王等特殊模式）有時間上限。
func stage_time_limit() -> float:
	return STAGE_FINALE.time_limit(selected_stage_id) if run_mode == "campaign" and special_mode == "" else -1.0


func final_boss_seconds_left() -> float:
	var limit := stage_time_limit()
	return maxf(0.0, limit - elapsed_time) if limit > 0.0 else -1.0


# R94.3：時間到，或三道封隙都完成（提早叫出），最終頭目就該出現（中頭目還在場時，生成那邊會等它倒下）。
func final_boss_due() -> bool:
	if run_mode != "campaign" or final_boss_spawned or stage_victory_pending or stage_time_limit() <= 0.0:
		return false
	return elapsed_time >= stage_time_limit() or seals_all_done()


func seals_all_done() -> bool:
	var relay: Node = tactical_director.get("relay") if is_instance_valid(tactical_director) else null
	return is_instance_valid(relay) and bool(relay.get("completed"))


func seals_completed() -> int:
	if not is_instance_valid(tactical_director):
		return 0
	var relay: Node = tactical_director.get("relay")
	if not is_instance_valid(relay):
		return 0
	return 3 if bool(relay.get("completed")) else clampi(int(relay.get("step")), 0, 3)


func record_final_boss_spawn(boss: Node = null) -> void:
	final_boss_spawned = true
	final_boss_killed = false
	final_boss_seals = seals_completed()
	final_boss_spawn_time = elapsed_time
	final_boss_early = stage_time_limit() > 0.0 and elapsed_time < stage_time_limit() and seals_all_done()
	final_boss_node = boss
	final_boss_recal_factor = 0.0
	final_boss_recal_index = 0
	_final_boss_dealt = 0.0
	_final_boss_engaged_at = -1.0
	_final_boss_mark_hp = float(boss.get("max_hp")) if is_instance_valid(boss) else 0.0
	_final_boss_mark_time = elapsed_time
	var weak := roundi(STAGE_FINALE.weaken_ratio(final_boss_seals) * 100.0)
	if final_boss_early:
		# 兩行各自不長，不會斷出行首的標點。
		show_toast("最終頭目提早出現！打倒牠就過關\n封印石讓牠變弱 %d%%" % weak, "battle", true)
		return
	show_toast("最終頭目出現！打倒牠就過關" + ("（已變弱 %d%%）" % weak if weak > 0 else ""), "battle", true)


# R94.1：最終頭目開打後在 STAGE_FINALE.FINAL_RECAL_POINTS 各校正一次血量（見 stage_finale.gd）。
# final_boss_recal_factor：還沒校正是 0；之後是到目前為止乘上的總倍率（給測試看）。
var final_boss_node: Node = null
var final_boss_recal_factor := 1.0
var final_boss_recal_index := 0
var _final_boss_mark_hp := 0.0
var _final_boss_mark_time := 0.0
var _final_boss_dealt := 0.0
var _final_boss_engaged_at := -1.0
func _tick_final_boss_recal() -> void:
	if not final_boss_spawned or final_boss_killed or final_boss_recal_index >= STAGE_FINALE.FINAL_RECAL_POINTS.size():
		return
	if not is_instance_valid(final_boss_node) or final_boss_node.get("is_active") != true:
		return
	# 從第一次打中頭目開始算（頭目從畫面外走過來的那幾秒不算，不然會把還沒開打量成打得很慢）。
	if _final_boss_engaged_at < 0.0:
		if float(final_boss_node.get("hp")) >= float(final_boss_node.get("max_hp")) - 0.01:
			return
		_final_boss_engaged_at = elapsed_time
	var age := elapsed_time - _final_boss_engaged_at
	if age < STAGE_FINALE.FINAL_RECAL_POINTS[final_boss_recal_index]:
		return
	var max_value := float(final_boss_node.get("max_hp"))
	var now := float(final_boss_node.get("hp"))
	var gated := now <= max_value * 0.52
	# 從開打到現在真的打在頭目身上的總傷害（每次校正前後分段加起來），用整段的平均速度，不被一小段追跑拉偏。
	_final_boss_dealt += maxf(0.0, _final_boss_mark_hp - now)
	var factor: float = STAGE_FINALE.final_boss_recal_factor(_final_boss_dealt, age, age, now, final_boss_seals, gated or final_boss_recal_index > 0)
	final_boss_recal_index += 1
	final_boss_recal_factor = (final_boss_recal_factor if final_boss_recal_factor > 0.0 else 1.0) * factor
	if not is_equal_approx(factor, 1.0) and now > 0.0:
		final_boss_node.set("max_hp", max_value * factor)
		final_boss_node.set("hp", now * factor)
	_final_boss_mark_hp = float(final_boss_node.get("hp"))
	_final_boss_mark_time = elapsed_time


# 戰鬥上方的一行目標（主線關卡）。
func objective_line(compact: bool = false) -> String:
	if run_mode != "campaign" or stage_time_limit() <= 0.0:
		return ""
	# R94.3：封隙封滿、但場上的關卡頭目還沒倒（最終頭目等它倒下才出現）時，目標寫「打倒它後最終頭目提早出現」。
	var gate_boss := seals_all_done() and not final_boss_spawned and boss_active
	return STAGE_FINALE.objective_line(final_boss_seconds_left(), seals_completed(), final_boss_spawned and not final_boss_killed, seals_all_done(), compact, str(STAGE_CATALOG.get_stage(selected_stage_id).get("boss_name", "")) if gate_boss else "")


# R94：每道封隙的額外獎勵（回血沿用封隙原本的回血）：金幣 +SEAL_GOLD，最終頭目出現時再變弱。
func award_seal_bonus(seal_number: int) -> int:
	if run_mode != "campaign" or not game_running or seal_number < 1 or seal_number > 3:
		return 0
	if seal_bonus_gold >= seal_number * STAGE_FINALE.SEAL_GOLD:
		return 0
	add_gold(STAGE_FINALE.SEAL_GOLD)
	seal_bonus_gold += STAGE_FINALE.SEAL_GOLD
	return STAGE_FINALE.SEAL_GOLD


func notify_affix_encounter(affix_id: String) -> void:
	if not AFFIX_TOASTS.has(affix_id) or seen_affix_toasts.has(affix_id):
		return
	seen_affix_toasts[affix_id] = true
	if AchievementProgress != null and AchievementProgress.has_method("record_affix_encounter"):
		AchievementProgress.record_affix_encounter(affix_id)
	show_toast(str(AFFIX_TOASTS.get(affix_id, "")))


func format_time(seconds_value: float) -> String:
	var total_seconds := int(floor(seconds_value))
	var minutes := int(total_seconds / 60)
	var seconds := total_seconds % 60
	return "%02d:%02d" % [minutes, seconds]
