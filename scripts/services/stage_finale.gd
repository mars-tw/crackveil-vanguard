extends RefCounted

# R94（使用者 12/10 決定）：每關有時間上限，時間到就出「最終頭目」，打倒就過關。
# 封隙改成加分：每道封隙回血、給金幣，並讓最終頭目變弱。原本「三道封隙＋打倒頭目」的提早過關路線保留。
# 最終頭目沿用該關頭目的素材與招式（stage_catalog 的 boss 設定），只加血量、傷害與體型。
const STAGE_CATALOG := preload("res://scripts/services/stage_catalog.gd")

# 第 1 關 8 分鐘，之後每兩關多 30 秒，最多 10 分鐘。
const TIME_LIMITS := {
	"moon": 480.0, "garden": 510.0, "ember": 510.0, "storm": 540.0, "frost": 540.0,
	"veil": 570.0, "dunes": 570.0, "tide": 600.0, "bloom": 600.0, "forge": 600.0,
}
const DEFAULT_LIMIT := 480.0
const MAX_LIMIT := 600.0
# 最終頭目：該關頭目血量 ×3、傷害 ×1.2、體型 ×1.18。
const FINAL_HP_MULT := 3.0
const FINAL_DAMAGE_MULT := 1.2
const FINAL_SCALE_MULT := 1.18
# 每完成一道封隙：最終頭目血量 -15%（三道 -45%），金幣 +SEAL_GOLD。回血沿用封隙原本的回血量。
const SEAL_WEAKEN := 0.15
const SEAL_GOLD := 30
const ROUTE_FINAL := "final_boss"
const ROUTE_SEALS := "seals"


static func time_limit(stage_id: String) -> float:
	return minf(MAX_LIMIT, float(TIME_LIMITS.get(stage_id, DEFAULT_LIMIT)))


static func weaken_ratio(seals: int) -> float:
	return SEAL_WEAKEN * float(clampi(seals, 0, 3))


static func final_boss_name(stage_id: String) -> String:
	var stage := STAGE_CATALOG.get_stage(stage_id)
	return "最終頭目・%s" % str(stage.get("boss_name", "守關者"))


static func final_boss_config(stage_id: String, seals: int) -> Dictionary:
	var config := STAGE_CATALOG.get_boss_config(stage_id)
	var keep := 1.0 - weaken_ratio(seals)
	config["max_hp"] = float(config.get("max_hp", 1800.0)) * FINAL_HP_MULT * keep
	config["damage"] = float(config.get("damage", 15.0)) * FINAL_DAMAGE_MULT
	config["projectile_damage"] = float(config.get("projectile_damage", 5.0)) * FINAL_DAMAGE_MULT
	config["sprite_scale"] = float(config.get("sprite_scale", 2.08)) * FINAL_SCALE_MULT
	config["radius"] = float(config.get("radius", 34.0)) * FINAL_SCALE_MULT
	config["xp"] = int(config.get("xp", 30)) * 2
	config["gold"] = int(config.get("gold", 16)) * 3
	config["final_boss"] = true
	config["special_elite_name"] = final_boss_name(stage_id)
	return config


static func clock_text(seconds: float) -> String:
	var total := maxi(0, ceili(seconds))
	return "%d:%02d" % [total / 60, total % 60]


# 戰鬥上方的一行目標。
# compact：手機橫拿的任務列後面還要接「第 N 道・封隙上 N 人」，用短的寫法。
static func objective_line(seconds_left: float, seals: int, final_up: bool, seals_done: bool, compact: bool = false) -> String:
	if final_up:
		var weak := roundi(weaken_ratio(seals) * 100.0)
		return "打倒最終頭目就過關" + (("・已削弱 %d%%" if compact else "・封隙已削弱 %d%%") % weak if weak > 0 else "")
	if seals_done:
		if compact:
			return "封隙 3/3・打倒頭目提早過關"
		return "封隙 3/3・打倒頭目提早過關・最終頭目 %s 後出現" % clock_text(seconds_left)
	if compact:
		return "最終頭目 %s 後・封隙 %d/3" % [clock_text(seconds_left), clampi(seals, 0, 3)]
	return "最終頭目 %s 後出現・封隙 %d/3（加獎勵）" % [clock_text(seconds_left), clampi(seals, 0, 3)]


static func route_text(route: String) -> String:
	match route:
		ROUTE_FINAL:
			return "打倒最終頭目過關"
		ROUTE_SEALS:
			return "三道封隙＋打倒頭目，提早過關"
	return ""
