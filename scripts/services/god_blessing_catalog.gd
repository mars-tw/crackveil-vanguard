extends RefCounted

# R77 (#3 Hades / Archero): Dual Rift Door Choices & God Blessing Archetypes

const BLESSINGS: Array[Dictionary] = [
	{
		"id": "god_shadow_war",
		"name": "暗影戰神之門",
		"damage": 0.25,
		"crit": 0.10,
		"instant_shards": 0,
		"instant_cores": 0,
		"desc": "神明祝福：傷害 +25%、爆擊 +10%",
	},
	{
		"id": "god_light_guard",
		"name": "聖光守護之門",
		"max_hp": 0.35,
		"move_speed": 0.08,
		"instant_shards": 0,
		"instant_cores": 0,
		"desc": "神明祝福：生命 +35%、移速 +8%",
	},
	{
		"id": "god_forge_smith",
		"name": "秘境鐵匠之門",
		"damage": 0.12,
		"instant_shards": 100,
		"instant_cores": 2,
		"desc": "立刻獲鍛造核心 ×2、殘響 +100，並附傷害 +12%",
	},
	{
		"id": "god_greed_altar",
		"name": "財富祭壇之門",
		"shard_bonus": 0.35,
		"damage": 0.18,
		"instant_shards": 250,
		"instant_cores": 0,
		"desc": "高風險高回報：立刻獲殘響 +250、結算殘響 +35%、傷害 +18%",
	},
]

static func all_blessings() -> Array[Dictionary]:
	return BLESSINGS.duplicate(true)

static func blessing_by_id(bid: String) -> Dictionary:
	for b in BLESSINGS:
		if str(b.id) == bid:
			return b.duplicate(true)
	return {}

static func pick_two_doors(seed_val: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = maxi(1, seed_val)
	var pool := BLESSINGS.duplicate(true)
	var first_idx := rng.randi_range(0, pool.size() - 1)
	var a: Dictionary = pool[first_idx]
	pool.remove_at(first_idx)
	var b: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	return [a, b]
