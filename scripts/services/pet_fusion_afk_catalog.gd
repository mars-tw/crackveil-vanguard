extends RefCounted

# R77 (#1 AFK Arena / Legend of Mushroom): Junk Pet Fusion Furnace (3-to-1) + Offline AFK Patrol Chest

const FUSE_COST_PETS := 3
const FUSE_SHARDS_REWARD := 150
const FUSE_TICKETS_REWARD := 1
const FUSE_POWER_PER_FUSION := 0.01  # +1% permanent damage per fusion (up to +50%)
const MAX_FUSION_STACK := 50

const AFK_MAX_MINUTES := 720  # 12 hours max accumulation

static func afk_rewards_for_minutes(minutes: int, village_level: int) -> Dictionary:
	var m := clampi(minutes, 0, AFK_MAX_MINUTES)
	var mult := 1.0 + float(maxi(0, village_level - 1)) * 0.15
	return {
		"minutes": m,
		"shards": int(round(float(m) * 2.5 * mult)),
		"cores": int(m / 90),
		"season_xp": int(round(float(m) * 0.6 * mult)),
	}
