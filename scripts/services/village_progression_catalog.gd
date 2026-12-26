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
		var has_meta_progress: bool = int(meta.lifetime_shards) > 0 or int(meta.total_lifetime_kills) > 0 or not (meta.story_chapters_cleared as Array).is_empty()
		var gm := meta.get_node_or_null("/root/GameManager")
		var campaign_cnt := (gm.get("campaign_clears") as Array).size() if (has_meta_progress and gm != null and gm.get("campaign_clears") is Array) else 0
		xp += maxi(campaign_cnt, (meta.story_chapters_cleared as Array).size()) * 120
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
		# R94C: 7-day login gift day 1 counts as newbie onboarding progress.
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
		return {"text": "先去冒險地圖，主線從那邊開始打。", "station": "portal", "sub": "maps"}
	if not bool(meta.newbie_pack_claimed) and int(meta.get("login_gift_days")) < 1:
		return {"text": "先去領「新手登入禮」第 1 天，有 20 張契約券，領完剛好去抽。", "station": "altar", "sub": "pull"}
	if int(meta.gacha_total_pulls) < 10:
		return {"text": "去抽卡召喚抽一次 10 連，抽完按「一鍵配裝」，好東西別放著生灰塵。", "station": "altar", "sub": "pull"}
	var gm := meta.get_node_or_null("/root/GameManager")
	var clears: int = (gm.get("campaign_clears") as Array).size() if (gm != null and gm.get("campaign_clears") is Array) else 0
	if clears < 1:
		return {"text": "去冒險地圖打第 1 關「蒼月空庭」，過了有首通賞，前哨村莊也會開。", "station": "portal", "sub": "maps"}
	if clears < 2:
		return {"text": "再來是第 2 關「翠晶花園」，過了就能下深淵三層地城。", "station": "portal", "sub": "maps"}
	if int(meta.dungeon_best_floor) < 1:
		return {"text": "深淵三層地城開了。三層長得都不一樣，路上的裂隙賜福記得挑。", "station": "portal", "sub": "dungeon"}
	if clears < 4:
		return {"text": "主線繼續打，過了第 4 關「雷霆浮島」，首領連戰和世界王就開了。", "station": "portal", "sub": "maps"}
	if int(meta.world_boss_clears) < 1 and (meta.boss_rush_clears as Dictionary).is_empty():
		return {"text": "去打首領連戰或世界王，贏了有首領轉盤鑰匙，還有核心。", "station": "portal", "sub": "tower"}
	if int(meta.ascension_rank) < 1:
		return {"text": "去抽卡的突破頁做一次「先鋒轉生」，人會變強，還有契約券領。", "station": "altar", "sub": "upgrade"}
	return {"text": "該講的都講完啦。10 關主線精通、無盡遠征、契約極限試煉，還有 338 張圖鑑，慢慢來，湯我溫著。", "station": "portal", "sub": "maps"}
