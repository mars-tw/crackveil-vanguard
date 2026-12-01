extends RefCounted

const MAX_LEVEL := 5

const DROPS: Array[Dictionary] = [
	# --- 世界王專屬掉落 (5) ---
	{"id": "drop_wb_abyss_fang", "source": "wb_abyss_wyrm", "source_label": "世界王・深淵蝕龍", "name": "深淵蝕龍牙", "damage": 0.10, "crit": 0.04, "desc": "【世界王專屬掉落】傷害 +10%、爆擊 +4%（重複掉落自動升星）"},
	{"id": "drop_wb_magma_heart", "source": "wb_magma_colossus", "source_label": "世界王・熔核巨像", "name": "熔核巨像心", "max_hp": 0.16, "damage": 0.06, "desc": "【世界王專屬掉落】生命 +16%、傷害 +6%（重複掉落自動升星）"},
	{"id": "drop_wb_astral_scepter", "source": "wb_astral_sovereign", "source_label": "世界王・虛空星王", "name": "虛空星王杖", "damage": 0.12, "shard_bonus": 0.15, "desc": "【世界王專屬掉落】傷害 +12%、殘響 +15%（重複掉落自動升星）"},
	{"id": "drop_wb_storm_crown", "source": "wb_storm_emperor", "source_label": "世界王・雷霆龍皇", "name": "雷霆龍皇冠", "crit": 0.08, "move_speed": 0.06, "desc": "【世界王專屬掉落】爆擊 +8%、移速 +6%（重複掉落自動升星）"},
	{"id": "drop_wb_eclipse_blade", "source": "wb_eclipse_titan", "source_label": "世界王・終極星神", "name": "終極星神刃", "damage": 0.16, "crit": 0.06, "shard_bonus": 0.15, "desc": "【世界王專屬掉落】傷害 +16%、爆擊 +6%、殘響 +15%"},
	# --- 四大秘境試煉專屬掉落 (4) ---
	{"id": "drop_trial_sand_seal", "source": "trial_dunes", "source_label": "秘境・曜砂王陵", "name": "曜砂古印", "max_hp": 0.12, "move_speed": 0.06, "desc": "【秘境試煉掉落】生命 +12%、移速 +6%（永久被動生效）"},
	{"id": "drop_trial_tide_pearl", "source": "trial_tide", "source_label": "秘境・珊潮遺都", "name": "深潮靈珠", "pickup": 32.0, "shard_bonus": 0.12, "desc": "【秘境試煉掉落】拾取 +32、殘響 +12%（永久被動生效）"},
	{"id": "drop_trial_bloom_core", "source": "trial_bloom", "source_label": "秘境・月華靈森", "name": "萬花靈核", "max_hp": 0.18, "damage": 0.08, "desc": "【秘境試煉掉落】生命 +18%、傷害 +8%（永久被動生效）"},
	{"id": "drop_trial_clock_gear", "source": "trial_forge", "source_label": "秘境・時輪工坊", "name": "時輪聖齒", "damage": 0.14, "seal_speed": 0.18, "desc": "【秘境試煉掉落】傷害 +14%、封隙 +18%（永久被動生效）"},
	# --- 地宮／高塔里程碑專屬掉落 (3) ---
	{"id": "drop_dungeon_throne", "source": "dungeon_f3", "source_label": "地宮第 3 層", "name": "地宮王座徽記", "damage": 0.08, "shard_bonus": 0.10, "desc": "【地宮全通掉落】傷害 +8%、殘響 +10%（永久被動生效）"},
	{"id": "drop_spire_15", "source": "spire_f15", "source_label": "高塔第 15 層", "name": "高塔中層星印", "max_hp": 0.12, "crit": 0.05, "desc": "【高塔里程碑掉落】生命 +12%、爆擊 +5%（永久被動生效）"},
	{"id": "drop_spire_30", "source": "spire_f30", "source_label": "高塔第 30 層", "name": "高塔制霸王冠", "damage": 0.18, "crit": 0.08, "desc": "【高塔制霸掉落】傷害 +18%、爆擊 +8%（永久被動生效）"},
]

static func all_drops() -> Array[Dictionary]:
	return DROPS.duplicate(true)

static func drop_by_id(drop_id: String) -> Dictionary:
	for d in DROPS:
		if str(d.id) == drop_id:
			return d.duplicate(true)
	return {}

static func drop_for_source(source_id: String) -> Dictionary:
	for d in DROPS:
		if str(d.source) == source_id:
			return d.duplicate(true)
	return {}

static func level_scale(lv: int) -> float:
	return 1.0 + float(clampi(lv, 1, MAX_LEVEL) - 1) * 0.25

static func aggregate_bonuses(levels: Dictionary) -> Dictionary:
	var total := {
		"damage": 0.0,
		"max_hp": 0.0,
		"pickup": 0.0,
		"crit": 0.0,
		"move_speed": 0.0,
		"seal_speed": 0.0,
		"shard_bonus": 0.0,
	}
	for d in DROPS:
		var did := str(d.id)
		var lv := int(levels.get(did, 0))
		if lv <= 0:
			continue
		var mult := level_scale(lv)
		for k in total.keys():
			if d.has(k):
				total[k] = float(total[k]) + float(d[k]) * mult
	return total
