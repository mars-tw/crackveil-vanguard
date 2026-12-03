extends RefCounted

# R79: Main Story Campaign — 6 Sequential Story Chapters with Dialogue, Choices, and Progression Rewards.

const CHAPTERS: Array[Dictionary] = [
	{
		"id": "ch1_moon_alert",
		"index": 1,
		"name": "第一章・裂隙初開",
		"stage_id": "moon",
		"target_kills": 25,
		"enemy_hp_mult": 1.0,
		"shards": 300,
		"tickets": 3,
		"cores": 2,
		"ad_tokens": 0,
		"lines": [
			{"speaker": "先鋒隊長", "text": "蒼月高掛的夜晚，天空突然裂開第一道虛空裂隙！"},
			{"speaker": "回聲歌者", "text": "偵測到大量暗影魔潮湧出，村莊防線快撐不住了！"},
			{"speaker": "先鋒隊長", "text": "全員拔劍！選擇我們的迎敵戰術，立刻出擊！"},
		],
		"choice_a": {"label": "猛攻突襲（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "穩健固守（本局生命 +25%）", "buff": "hp"},
	},
	{
		"id": "ch2_bloom_mist",
		"index": 2,
		"name": "第二章・花海迷霧",
		"stage_id": "bloom",
		"target_kills": 35,
		"enemy_hp_mult": 1.18,
		"shards": 400,
		"tickets": 4,
		"cores": 3,
		"ad_tokens": 0,
		"lines": [
			{"speaker": "裂隙牧者", "text": "昔日寧靜的花海已被暗影迷霧籠罩，敵軍正源源不絕集結。"},
			{"speaker": "先鋒隊長", "text": "淨化這片花海，找出操控裂隙的真正幕後黑手！"},
		],
		"choice_a": {"label": "劍氣破霧（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "聖光護陣（本局生命 +25%）", "buff": "hp"},
	},
	{
		"id": "ch3_forge_oath",
		"index": 3,
		"name": "第三章・熔岩誓約",
		"stage_id": "forge",
		"target_kills": 45,
		"enemy_hp_mult": 1.35,
		"shards": 550,
		"tickets": 5,
		"cores": 4,
		"ad_tokens": 0,
		"lines": [
			{"speaker": "燼脈爆破手", "text": "古代熔岩鍛爐就在前方，只要奪回核心就能鑄造破界神裝！"},
			{"speaker": "先鋒隊長", "text": "衝破烈焰敵潮，守住先鋒的鋼鐵誓約！"},
		],
		"choice_a": {"label": "烈焰斬擊（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "重甲推進（本局生命 +25%）", "buff": "hp"},
	},
	{
		"id": "ch4_storm_tower",
		"index": 4,
		"name": "第四章・雷暴高塔",
		"stage_id": "storm",
		"target_kills": 55,
		"enemy_hp_mult": 1.55,
		"shards": 700,
		"tickets": 6,
		"cores": 5,
		"ad_tokens": 1,
		"lines": [
			{"speaker": "星穹狙擊手", "text": "雷雲之上高立著虛空高塔，每一道雷鳴都在強化魔物。"},
			{"speaker": "先鋒隊長", "text": "迎著狂風雷電殺上去，切斷高塔的能量供給！"},
		],
		"choice_a": {"label": "雷霆強攻（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "風暴結界（本局生命 +25%）", "buff": "hp"},
	},
	{
		"id": "ch5_frost_light",
		"index": 5,
		"name": "第五章・極寒聖光",
		"stage_id": "frost",
		"target_kills": 65,
		"enemy_hp_mult": 1.75,
		"shards": 900,
		"tickets": 8,
		"cores": 6,
		"ad_tokens": 1,
		"lines": [
			{"speaker": "虛空織者", "text": "穿越這片永凍冰原，前方就是終極裂隙的入口。"},
			{"speaker": "先鋒隊長", "text": "凝聚光與暗的共鳴，沒有任何寒霜能阻擋我們！"},
		],
		"choice_a": {"label": "破冰閃擊（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "永恆守護（本局生命 +25%）", "buff": "hp"},
	},
	{
		"id": "ch6_final_dawn",
		"index": 6,
		"name": "第六章・破曉決戰",
		"stage_id": "moon",
		"target_kills": 80,
		"enemy_hp_mult": 2.0,
		"shards": 1500,
		"tickets": 12,
		"cores": 10,
		"ad_tokens": 2,
		"lines": [
			{"speaker": "先鋒隊長", "text": "終極裂隙已全面展開，這是守護世界最後的決戰！"},
			{"speaker": "回聲歌者", "text": "全隊戰力已達巔峰，讓我們一起迎來真正的破曉！"},
		],
		"choice_a": {"label": "終極猛攻（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "不滅聖盾（本局生命 +25%）", "buff": "hp"},
	},
]

static func all_chapters() -> Array[Dictionary]:
	return CHAPTERS.duplicate(true)

static func chapter_by_id(cid: String) -> Dictionary:
	for c in CHAPTERS:
		if str(c.id) == cid:
			return c.duplicate(true)
	return CHAPTERS[0].duplicate(true)

static func is_chapter_unlocked(cid: String, cleared: Array) -> bool:
	var ch := chapter_by_id(cid)
	var idx := int(ch.get("index", 1))
	if idx <= 1:
		return true
	for prev in CHAPTERS:
		if int(prev.index) == idx - 1:
			return cleared.has(str(prev.id))
	return false

static func next_chapter_id(cid: String) -> String:
	var ch := chapter_by_id(cid)
	var idx := int(ch.get("index", 1))
	for nxt in CHAPTERS:
		if int(nxt.index) == idx + 1:
			return str(nxt.id)
	return ""
