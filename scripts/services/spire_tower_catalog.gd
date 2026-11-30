extends RefCounted

const MAX_FLOOR := 30
const STAGE_CYCLE: Array[String] = ["moon", "ember", "void"]

static func floor_def(floor_num: int) -> Dictionary:
	var f := clampi(floor_num, 1, MAX_FLOOR)
	var is_milestone := (f % 5) == 0
	var stage_id := STAGE_CYCLE[(f - 1) % STAGE_CYCLE.size()]
	var target_kills := 35 + f * 6 + (15 if is_milestone else 0)
	var time_limit := 75.0 + float(mini(f, 15)) * 2.0
	var shards := 35 + f * 8 + (45 if is_milestone else 0)
	var tickets := 1 if (is_milestone or f == 1) else 0
	var cores := 2 if is_milestone else (1 if f % 2 == 0 else 0)
	var title := "第 %d 層・%s" % [f, "高塔守門王" if is_milestone else "裂隙階梯"]
	return {
		"floor": f,
		"name": title,
		"stage_id": stage_id,
		"is_milestone": is_milestone,
		"target_kills": target_kills,
		"time_limit": time_limit,
		"shards": shards,
		"tickets": tickets,
		"cores": cores,
		"desc": "里程碑頭目樓層，首通必得契約券與鍛造核心！" if is_milestone else "擊殺達標即通關並解鎖下一層裂隙高塔。",
	}
