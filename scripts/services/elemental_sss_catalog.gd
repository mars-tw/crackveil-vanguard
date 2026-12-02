extends RefCounted

# R74: Special Pool SSS-Tier Elemental Cards — 3 Dark (Abyss pool) + 3 Light (Celestial pool).
# All 6 SSS cards are >= 25% stronger than legacy SSRs and carry a real extra in-combat skill!

const SSS_RATE_IN_SPECIAL_POOL := 3  # 3% chance on Abyss (Dark) & Celestial (Light) ticket pulls

const DARK_SSS: Array[Dictionary] = [
	{
		"id": "sss_dark_emperor",
		"category": "follower",
		"hero_id": "void_weaver",
		"element": "dark",
		"element_label": "暗系",
		"name": "【暗系 SSS】永夜暗帝・虛空主宰",
		"rarity": "SSS",
		"damage": 0.30,
		"crit": 0.15,
		"seal_speed": 0.32,
		"shard_bonus": 0.25,
		"extra_skill_id": "dark_eclipse_nova",
		"extra_skill_name": "暗蝕黑洞爆",
		"extra_skill_cd": 5.5,
		"extra_skill_radius": 260.0,
		"extra_skill_dmg": 145.0,
		"extra_skill_heal": 0.0,
		"desc": "【深淵限定 SSS・比舊 SSR 強 25%】傷害 +30%、爆擊 +15%、封隙 +32%｜額外技能【暗蝕黑洞爆】：每 5.5 秒引爆暗影黑洞橫掃周圍敵軍！",
	},
	{
		"id": "sss_dark_reaper",
		"category": "gear",
		"slot": "core",
		"element": "dark",
		"element_label": "暗系",
		"name": "【暗系 SSS】幽冥死神・斷界刃",
		"rarity": "SSS",
		"damage": 0.32,
		"crit": 0.16,
		"move_speed": 0.12,
		"extra_skill_id": "dark_soul_siphon",
		"extra_skill_name": "噬魂暗刃",
		"extra_skill_cd": 6.0,
		"extra_skill_radius": 230.0,
		"extra_skill_dmg": 125.0,
		"extra_skill_heal": 12.0,
		"desc": "【深淵限定 SSS・比舊 SSR 強 25%】傷害 +32%、爆擊 +16%、移速 +12%｜額外技能【噬魂暗刃】：每 6 秒斬出暗影弧刃並吸取生命！",
	},
	{
		"id": "sss_dark_dragon",
		"category": "skill",
		"skill_id": "shadow_blades",
		"element": "dark",
		"element_label": "暗系",
		"name": "【暗系 SSS】暗影滅世龍・深淵",
		"rarity": "SSS",
		"damage": 0.28,
		"crit": 0.14,
		"max_hp": 0.28,
		"extra_skill_id": "dark_abyss_rift",
		"extra_skill_name": "深淵裂界斬",
		"extra_skill_cd": 5.0,
		"extra_skill_radius": 280.0,
		"extra_skill_dmg": 135.0,
		"extra_skill_heal": 0.0,
		"desc": "【深淵限定 SSS・比舊 SSR 強 25%】傷害 +28%、爆擊 +14%、生命 +28%｜額外技能【深淵裂界斬】：每 5 秒撕裂虛空造成大範圍暗系爆傷！",
	},
]

const LIGHT_SSS: Array[Dictionary] = [
	{
		"id": "sss_light_seraph",
		"category": "follower",
		"hero_id": "rift_sniper",
		"element": "light",
		"element_label": "光系",
		"name": "【光系 SSS】聖光熾天使・破曉",
		"rarity": "SSS",
		"damage": 0.30,
		"crit": 0.16,
		"move_speed": 0.12,
		"max_hp": 0.28,
		"extra_skill_id": "light_judgment_beam",
		"extra_skill_name": "聖光審判雨",
		"extra_skill_cd": 5.5,
		"extra_skill_radius": 270.0,
		"extra_skill_dmg": 150.0,
		"extra_skill_heal": 0.0,
		"desc": "【星界限定 SSS・比舊 SSR 強 25%】傷害 +30%、爆擊 +16%、生命 +28%｜額外技能【聖光審判雨】：每 5.5 秒降下聖光神罰轟擊周圍敵潮！",
	},
	{
		"id": "sss_light_paladin",
		"category": "gear",
		"slot": "guard",
		"element": "light",
		"element_label": "光系",
		"name": "【光系 SSS】耀陽聖騎・永恆盾",
		"rarity": "SSS",
		"max_hp": 0.38,
		"damage": 0.24,
		"move_speed": 0.12,
		"extra_skill_id": "light_aegis_pulse",
		"extra_skill_name": "聖盾淨化波",
		"extra_skill_cd": 6.0,
		"extra_skill_radius": 250.0,
		"extra_skill_dmg": 120.0,
		"extra_skill_heal": 16.0,
		"desc": "【星界限定 SSS・比舊 SSR 強 25%】生命 +38%、傷害 +24%、移速 +12%｜額外技能【聖盾淨化波】：每 6 秒釋放聖光衝擊波並回復全隊生命！",
	},
	{
		"id": "sss_light_phoenix",
		"category": "skill",
		"skill_id": "meteor_rain",
		"element": "light",
		"element_label": "光系",
		"name": "【光系 SSS】極光神鳳・天啟",
		"rarity": "SSS",
		"damage": 0.28,
		"crit": 0.15,
		"seal_speed": 0.28,
		"extra_skill_id": "light_solar_flare",
		"extra_skill_name": "極光耀斑",
		"extra_skill_cd": 5.0,
		"extra_skill_radius": 290.0,
		"extra_skill_dmg": 140.0,
		"extra_skill_heal": 0.0,
		"desc": "【星界限定 SSS・比舊 SSR 強 25%】傷害 +28%、爆擊 +15%、封隙 +28%｜額外技能【極光耀斑】：每 5 秒引爆聖焰耀斑焚盡敵軍！",
	},
]

static func all_dark_sss() -> Array[Dictionary]:
	return DARK_SSS.duplicate(true)

static func all_light_sss() -> Array[Dictionary]:
	return LIGHT_SSS.duplicate(true)

static func all_sss() -> Array[Dictionary]:
	var out := DARK_SSS.duplicate(true)
	out.append_array(LIGHT_SSS.duplicate(true))
	return out

static func by_element(elem: String) -> Array[Dictionary]:
	return all_dark_sss() if elem == "dark" else (all_light_sss() if elem == "light" else all_sss())

static func item_by_id(item_id: String) -> Dictionary:
	for item in DARK_SSS:
		if str(item.id) == item_id:
			return item.duplicate(true)
	for item in LIGHT_SSS:
		if str(item.id) == item_id:
			return item.duplicate(true)
	return {}
