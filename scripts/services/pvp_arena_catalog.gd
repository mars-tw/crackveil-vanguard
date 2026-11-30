extends RefCounted

const DUEL_TIME_LIMIT := 60.0

const TIERS: Array[Dictionary] = [
	{"min_rating": 2500, "name": "裂隙王者", "color": "ffcf5c"},
	{"min_rating": 2000, "name": "傳說先鋒", "color": "c98bff"},
	{"min_rating": 1600, "name": "星輝統領", "color": "6fd4ff"},
	{"min_rating": 1300, "name": "破界戰將", "color": "8ae0b2"},
	{"min_rating": 1100, "name": "淬鋒守望", "color": "d4e9f7"},
	{"min_rating": 0, "name": "見習先鋒", "color": "9cb6c9"},
]

static func tier_for_rating(rating: int) -> Dictionary:
	for t in TIERS:
		if rating >= int(t.min_rating):
			return t.duplicate(true)
	return TIERS[TIERS.size() - 1].duplicate(true)

static func compute_power(dmg_mult: float, hp_mult: float, crit_bonus: float, speed_mult: float, bt_rank: int) -> int:
	var score := (dmg_mult * 420.0) + (hp_mult * 260.0) + (crit_bonus * 800.0) + (speed_mult * 180.0) + float(bt_rank) * 140.0
	return maxi(500, int(round(score)))

static func match_opponents(player_power: int, player_rating: int) -> Array[Dictionary]:
	return [
		{
			"id": "pvp_low",
			"name": "前哨先鋒小隊",
			"tag": "穩勝",
			"power": maxi(480, int(round(float(player_power) * 0.82))),
			"rating": maxi(950, player_rating - 60),
			"target_kills": 45,
			"stage_id": "moon",
			"win_rating": 22,
			"win_shards": 140,
			"win_tickets": 1,
			"win_cores": 2,
		},
		{
			"id": "pvp_even",
			"name": "裂隙精銳小隊",
			"tag": "均勢",
			"power": maxi(560, int(round(float(player_power) * 1.02))),
			"rating": player_rating + 20,
			"target_kills": 75,
			"stage_id": "ember",
			"win_rating": 34,
			"win_shards": 240,
			"win_tickets": 2,
			"win_cores": 3,
		},
		{
			"id": "pvp_high",
			"name": "深層王者小隊",
			"tag": "越級",
			"power": maxi(700, int(round(float(player_power) * 1.24))),
			"rating": player_rating + 140,
			"target_kills": 110,
			"stage_id": "void",
			"win_rating": 52,
			"win_shards": 420,
			"win_tickets": 3,
			"win_cores": 5,
		},
	]

static func opponent_by_id(opp_id: String, player_power: int, player_rating: int) -> Dictionary:
	for opp in match_opponents(player_power, player_rating):
		if str(opp.id) == opp_id:
			return opp
	return match_opponents(player_power, player_rating)[0]

static func resolve_instant_duel(player_power: int, opp: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var gen := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		gen.randomize()
	var p_roll := float(player_power) * gen.randf_range(0.92, 1.16)
	var o_roll := float(int(opp.power)) * gen.randf_range(0.90, 1.12)
	var won := p_roll >= o_roll
	var delta := int(opp.win_rating) if won else -10
	return {
		"won": won,
		"player_score": int(round(p_roll)),
		"opp_score": int(round(o_roll)),
		"rating_delta": delta,
		"shards": int(opp.win_shards) if won else 45,
		"tickets": int(opp.win_tickets) if won else 0,
		"cores": int(opp.win_cores) if won else 1,
		"opp_name": str(opp.name),
	}
