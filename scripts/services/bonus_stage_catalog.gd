extends RefCounted

const STAGE_ID := "moon"
const TIME_LIMIT := 60.0
const BASE_SHARD_REWARD := 90
const TICKET_REWARD := 1
const KILL_SHARD_STEP := 25
const KILL_SHARD_BONUS := 10
const MAX_KILL_BONUS := 120
const MOVE_SPEED_BONUS := 0.15

static func config() -> Dictionary:
	return {
		"name": "星輝金庫・限時狂刷",
		"stage_id": STAGE_ID,
		"time_limit": TIME_LIMIT,
		"base_shards": BASE_SHARD_REWARD,
		"ticket_reward": TICKET_REWARD,
		"desc": "60 秒限時高掉寶秘境，全隊移速 +15%，大量金幣與殘響掉落，通關必得 1 張裂隙契約券。",
	}

static func calculate_shards(kills: int, shard_bonus_mult: float = 1.0) -> int:
	var bonus := mini(MAX_KILL_BONUS, int(floor(float(maxi(0, kills)) / float(KILL_SHARD_STEP))) * KILL_SHARD_BONUS)
	return int(round(float(BASE_SHARD_REWARD + bonus) * maxf(1.0, shard_bonus_mult)))
