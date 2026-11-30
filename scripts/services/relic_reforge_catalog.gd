extends RefCounted

const CORE_COST := 1
const SHARD_COST := 35

const TIERS: Array[Dictionary] = [
	{"id": "N", "label": "普通", "weight": 52, "scale": 1.0, "color": "c9dce8"},
	{"id": "R", "label": "精良", "weight": 30, "scale": 1.6, "color": "6fd4ff"},
	{"id": "SR", "label": "史詩", "weight": 14, "scale": 2.3, "color": "c98bff"},
	{"id": "SSR", "label": "傳說", "weight": 4, "scale": 3.2, "color": "ffcf5c"},
]

const AFFIXES: Array[Dictionary] = [
	{"id": "blade", "name": "鋒刃", "stat": "damage", "base": 0.03, "fmt": "傷害 +%d%%"},
	{"id": "bastion", "name": "堅壁", "stat": "max_hp", "base": 0.04, "fmt": "生命 +%d%%"},
	{"id": "gale", "name": "疾風", "stat": "move_speed", "base": 0.02, "fmt": "移速 +%d%%"},
	{"id": "keen", "name": "會心", "stat": "crit", "base": 0.02, "fmt": "爆擊 +%d%%"},
	{"id": "magnet", "name": "磁場", "stat": "pickup", "base": 12.0, "fmt": "拾取 +%d"},
	{"id": "wealth", "name": "聚財", "stat": "shard_bonus", "base": 0.04, "fmt": "殘響 +%d%%"},
]

static func roll_affix(rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var roll := r.randi_range(1, 100)
	var tier := TIERS[0]
	var acc := 0
	for t in TIERS:
		acc += int(t.weight)
		if roll <= acc:
			tier = t
			break
	var af := AFFIXES[r.randi_range(0, AFFIXES.size() - 1)]
	var val := float(af.base) * float(tier.scale)
	var disp_val := roundi(val) if str(af.stat) == "pickup" else roundi(val * 100.0)
	return {
		"tier": str(tier.id),
		"tier_label": str(tier.label),
		"color": str(tier.color),
		"affix_id": str(af.id),
		"name": str(af.name),
		"stat": str(af.stat),
		"value": val,
		"label": "[%s] %s：%s" % [str(tier.label), str(af.name), str(af.fmt) % disp_val],
	}
