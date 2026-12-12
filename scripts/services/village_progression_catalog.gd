extends RefCounted

const MAX_LEVEL := 30

const PORTAL_UNLOCKS := {
	"maps": 1,
	"dungeon": 1,
	"bonus": 1,
	"daily_rift": 1,
	"tower": 2,
	"boss": 2,
	"pvp": 3,
}

static func compute_level(meta: Node) -> Dictionary:
	var xp := 0
	if meta != null:
		xp += int(meta.total_lifetime_kills) / 2
		xp += int(meta.gacha_total_pulls) * 4
		xp += int(meta.dungeon_best_floor) * 60
		xp += int(meta.spire_best_floor) * 50
		xp += int(meta.world_boss_clears) * 90
		xp += int(meta.bonus_clears) * 40
		xp += int(meta.pvp_wins) * 50
		xp += int(meta.expedition_clears) * 35
		xp += int(meta.daily_rift_clears) * 75
		xp += int(meta.breakthrough_rank) * 120
		xp += int(meta.ascension_rank) * 150
		xp += int(meta.guild_raid_strikes) * 40
		for k in meta.special_trial_clears:
			xp += int(meta.special_trial_clears[k]) * 80
		# R94C：新手禮改成 7 天登入禮，領了第 1 天就算（舊存檔一次領過 100 抽的照樣算）。
		if bool(meta.newbie_pack_claimed) or int(meta.get("login_gift_days")) >= 1:
			xp += 120
	var lv := clampi(1 + int(floor(float(xp) / 120.0)), 1, MAX_LEVEL)
	var cur_in_lv := xp % 120 if lv < MAX_LEVEL else 120
	return {"level": lv, "xp": xp, "progress": cur_in_lv, "next_xp": 120}

static func is_portal_unlocked(portal_id: String, level: int) -> bool:
	return level >= int(PORTAL_UNLOCKS.get(portal_id, 1))

static func required_level(portal_id: String) -> int:
	return int(PORTAL_UNLOCKS.get(portal_id, 1))

static func next_objective(meta: Node) -> Dictionary:
	if meta == null:
		return {"text": "前往傳送出擊開始冒險！", "station": "portal"}
	if not bool(meta.newbie_pack_claimed) and int(meta.get("login_gift_days")) < 1:
		return {"text": "先領「新手登入禮」第 1 天：送 20 張契約券，可以十連兩次。", "station": "altar"}
	if int(meta.gacha_total_pulls) < 10:
		return {"text": "在祭壇進行 10 次祈願，並點「一鍵最強配裝」瞬間拉滿戰力！", "station": "altar"}
	if int(meta.expedition_clears) < 1:
		return {"text": "在村長佈告派遣第一支「深淵遠征隊」，免費賺取殘響與抽卡券！", "station": "village"}
	if int(meta.dungeon_best_floor) < 1 and int(meta.spire_best_floor) < 1 and int(meta.daily_rift_clears) < 1:
		return {"text": "前往傳送出擊挑戰主線、裂隙地宮或每日詞條突襲，提升冒險等級！", "station": "portal"}
	if int(meta.world_boss_clears) < 1:
		return {"text": "冒險等級達標！前往傳送出擊討伐世界王，取得鍛造核心！", "station": "portal"}
	if int(meta.guild_raid_strikes) < 1:
		return {"text": "前往榮譽補給參與「公會協作討伐」，領取階段大獎！", "station": "honor"}
	if int(meta.ascension_rank) < 1:
		return {"text": "資源充足時到祭壇進行「先鋒轉生」，永久覺醒戰力並領十連券！", "station": "altar"}
	return {"text": "持續破關爬塔、挑戰 PvP、衝刺刷怪榜第 1 名並制霸 200 張全圖鑑！", "station": "honor"}
