extends RefCounted

# R94（使用者 12/10 決定）：每關有時間上限，時間到就出「最終頭目」，打倒就過關。
# 封隙改成加分：每道封隙回血、給金幣，並讓最終頭目變弱。
# R94.3：原本「三道封隙＋打倒頭目」就提早過關（1 分 54 秒到 3 分 36 秒，最終頭目幾乎沒機會出現），改成
# 三道封隙完成時提早叫出最終頭目（照封隙削弱），打倒它才過關；沒封完就照時間上限出現。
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
# R94.1（體驗試玩手 089→090、平 024→025：最終頭目 8～17 秒就倒）：血量照隊伍實際強度＝出現前 60 秒隊伍
# （隊長＋隊員）每秒打出的傷害 × FINAL_DPS_SECONDS（等級、隊員數、傷害倍率、裝備都已經算在這個數字裡），
# 目標打 45～90 秒（模擬量測見 docs/OPTIM_PLAN_R94_1.md）。最少是該關頭目血量 × FINAL_HP_MIN_MULT、
# 最多 × FINAL_HP_MAX_MULT；量不到（出現前不到 10 秒、沒有傷害紀錄）時照 R94 的 × FINAL_HP_MULT。封隙削弱照舊。
const FINAL_DPS_SECONDS := 60.0
# 第一次打中頭目後在 FINAL_RECAL_POINTS 各校正一次：出現前量的是對整群敵人的傷害，範圍攻擊多的隊伍打單一頭目會慢一截
# （模擬量到打頭目的每秒傷害是打整群的 0.55～1.25 倍），所以照開打以來真的打在頭目身上的平均速度，把剩下的血量
# 調成大約在 FINAL_TARGET_SECONDS × 封隙保留比例打完（血條百分比不變，倍率限 FINAL_RECAL_MIN～MAX）。
# 第二次只往上調（第一次之後打得比預期快才補血；只量到一段追跑、打得慢的時候不再縮）。
const FINAL_RECAL_POINTS: Array[float] = [15.0, 30.0]
const FINAL_RECAL_AT := 15.0
const FINAL_TARGET_SECONDS := 55.0
const FINAL_RECAL_MIN := 0.5
const FINAL_RECAL_MAX := 1.6
const FINAL_HP_MIN_MULT := 1.5
const FINAL_HP_MAX_MULT := 40.0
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


# 最終頭目的血量（已含封隙削弱）。squad_dps：出現前隊伍每秒打出的傷害，<= 0 表示量不到。
static func final_boss_hp(stage_id: String, seals: int, squad_dps: float = -1.0) -> float:
	var base := float(STAGE_CATALOG.get_boss_config(stage_id).get("max_hp", 1800.0))
	var hp := base * FINAL_HP_MULT
	if squad_dps > 0.0:
		hp = clampf(squad_dps * FINAL_DPS_SECONDS, base * FINAL_HP_MIN_MULT, base * FINAL_HP_MAX_MULT)
	return hp * (1.0 - weaken_ratio(seals))


# 開打後校正的倍率：span 秒內打掉 dealt（遊戲用開打以來的總量），開打 age 秒、現在剩 remaining；照這個速度要在剩下的目標時間打完。
# 半血或最後 12% 的關卡把血量卡住時（gated），量到的速度偏低，只往上調。
static func final_boss_recal_factor(dealt: float, span: float, age: float, remaining: float, seals: int, gated: bool = false) -> float:
	if dealt <= 0.0 or span <= 0.0 or remaining <= 0.0:
		return 1.0
	var target := FINAL_TARGET_SECONDS * (1.0 - weaken_ratio(seals))
	var left := maxf(5.0, target - age)
	var factor := clampf(dealt / span * left / remaining, FINAL_RECAL_MIN, FINAL_RECAL_MAX)
	return maxf(1.0, factor) if gated else factor


static func final_boss_config(stage_id: String, seals: int, squad_dps: float = -1.0) -> Dictionary:
	var config := STAGE_CATALOG.get_boss_config(stage_id)
	config["max_hp"] = final_boss_hp(stage_id, seals, squad_dps)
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
# R94.3：封隙封滿就提早叫出最終頭目；gate_boss：封滿時場上還有關卡頭目（最終頭目等它倒下才出現），寫它的名字。
static func objective_line(seconds_left: float, seals: int, final_up: bool, seals_done: bool, compact: bool = false, gate_boss: String = "") -> String:
	if final_up:
		var weak := roundi(weaken_ratio(seals) * 100.0)
		return "打倒最終頭目就過關" + (("・已削弱 %d%%" if compact else "・封隙已削弱 %d%%") % weak if weak > 0 else "")
	if seals_done:
		if gate_boss != "":
			return ("封隙 3/3・打倒%s後出最終頭目" if compact else "封隙 3/3・打倒%s後，最終頭目提早出現") % gate_boss
		return "封隙 3/3・最終頭目提早出現"
	if compact:
		return "最終頭目 %s 後・封隙 %d/3" % [clock_text(seconds_left), clampi(seals, 0, 3)]
	return "最終頭目 %s 後・封隙 %d/3，封滿提早叫出" % [clock_text(seconds_left), clampi(seals, 0, 3)]


static func route_text(route: String) -> String:
	match route:
		ROUTE_FINAL:
			return "打倒最終頭目過關"
		ROUTE_SEALS:
			return "三道封隙・提早叫出最終頭目"
	return ""
