extends RefCounted
## state.journey 存放離線進度。金幣與工坊共用 state.gold，不自行寫檔。

const Forge := preload("res://r15/forge.gd")
const DAY := 86400
const BASE_CAP := 150 # 與 scripts/run/points.gd 的 TOP 相同
var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://r15/journey.json"))
var forge := Forge.new()


## 讀取 points.dump()，保留 150 級後的 glow，外部舊資料也可直接傳未截斷的 level。
## 只採用更高的巔峰起點，重讀與重開均不重複發放。
func _read_points(j: Dictionary, points: Dictionary) -> void:
	if not points.is_empty():
		var raw_level := maxi(1, int(points.get("level", 1)))
		j.level = mini(BASE_CAP, raw_level)
		j.part = maxf(0.0, float(points.get("part", 0.0)))
		j.glow = maxi(maxi(0, raw_level - BASE_CAP), int(points.get("glow", 0)))
	var p: Dictionary = rules.peak
	if int(j.level) >= int(p.start_level):
		var ranks := int(j.level) - int(p.start_level) + 1 + int(j.glow)
		j.peak_xp = maxi(int(j.peak_xp), ranks * int(p.xp_per_rank))



func _advance_standalone(j: Dictionary, won: bool) -> void:
	j.part = float(j.part) + (1.0 if won else float(rules.loss.trip))
	while float(j.part) >= 0.35 + 0.016 * int(j.level):
		j.part -= 0.35 + 0.016 * int(j.level)
		if int(j.level) < BASE_CAP:
			j.level = int(j.level) + 1
		else:
			j.glow = int(j.glow) + 1
	_read_points(j, {})


func _peak(j: Dictionary) -> Dictionary:
	var p: Dictionary = rules.peak
	var xp := int(j.peak_xp)
	var cost := int(p.xp_per_rank)
	var rank := floori(float(xp) / cost)
	var curve := float(rank - 1) / (rank - 1 + float(p.half_ranks)) if rank > 0 else 0.0
	return {
		"level": int(j.level), "rank": rank, "xp": xp % cost, "xp_needed": cost,
		"attack": (float(p.attack_base) + curve * float(p.attack_span)) if rank else 0.0,
		"hp": (float(p.hp_base) + curve * float(p.hp_span)) if rank else 0.0,
	}


## 保留舊版 lv:base，改由 growth.put("r15:peak", j.mods(s)) 覆寫單一來源。
func mods(s: Dictionary) -> Dictionary:
	var bonus := _peak(s.journey)
	if int(bonus.rank) == 0:
		return {}
	var damage := 1.0 + float(bonus.attack) / 100.0
	return {"atk.power": ["x", damage], "skill.power": ["x", damage],
		"hp": ["x", 1.0 + float(bonus.hp) / 100.0]}


func tier(n: int) -> Dictionary:
	if n < 1 or n > rules.tiers.size():
		return {}
	return rules.tiers[n - 1].duplicate(true)


func _unlocked(merit: int) -> int:
	var result := 1
	for i in range(1, rules.tiers.size()):
		if merit < int(rules.tiers[i].need):
			break
		result = i + 1
	return result


func choose(s: Dictionary, n: int) -> bool:
	if n < 1 or n > _unlocked(int(s.journey.merit)):
		return false
	s.journey.tier = n
	return true


## 小怪在 room 覆寫後、套用 scale_hp 前使用。每隻只套一次，不能寫回共用的 FOE.book。
func enemy(n: int, base: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	if n < 1 or n > rules.tiers.size() or not base.has("speed"):
		return out
	for i in range(n):
		var rule: Dictionary = rules.tiers[i]
		var key: String = rule.field
		if key == "front_guard":
			if not out.has("far"):
				out.block = true
				out.back = maxf(float(out.get("back", 1.0)), float(rule.back))
		elif out.has(key):
			var value := float(out[key]) * float(rule.get("mul", 1.0)) + float(rule.get("add", 0))
			out[key] = maxf(float(rule.get("min", 0)), value)
	return out


func skins() -> Array[String]:
	var names: Array[String] = []
	for season: Dictionary in rules.seasons:
		names.append(str(season.skin))
	return names


func wear(s: Dictionary, skin: String) -> bool:
	if skin != "" and (not s.journey.owned.has(skin) or not skins().has(skin)):
		return false
	s.journey.worn = skin
	return true


func _season(j: Dictionary) -> Dictionary:
	return rules.seasons[int(j.cycle) % rules.seasons.size()]


## 以玩家第一次開啟養成的時間為起點。調慢時鐘不倒退；跨季保留收藏與穿著。
func sync(s: Dictionary, points: Dictionary = {}, now: int = -1) -> Dictionary:
	var stamp := int(Time.get_unix_time_from_system()) if now < 0 else now
	if not s.has("journey"):
		s.journey = {
			"origin": stamp, "clock": stamp, "cycle": 0,
			"level": 1, "part": 0.0, "glow": 0, "peak_xp": 0,
			"tier": 1, "merit": 0, "last": 0,
			"chapter": 0, "count": 0, "colors": [], "owned": [], "worn": "",
		}
	if not s.has("forge"):
		forge.init(s)
	if not s.has("gold"):
		s.gold = 0
	var j: Dictionary = s.journey
	_read_points(j, points)
	j.clock = maxi(int(j.clock), stamp)
	var cycle := floori(float(int(j.clock) - int(j.origin)) / (DAY * int(rules.days)))
	if cycle > int(j.cycle):
		j.cycle = cycle
		j.chapter = 0
		j.count = 0
		j.colors = []
	j.tier = clampi(int(j.tier), 1, _unlocked(int(j.merit)))
	return view(s)


func view(s: Dictionary) -> Dictionary:
	var j: Dictionary = s.journey
	var result := _peak(j)
	var active := _season(j)
	var elapsed := floori(float(int(j.clock) - int(j.origin)) / DAY) % int(rules.days)
	var current := int(j.chapter)
	var total: int = active.chapters.size()
	var complete := current >= total
	var row: Array = active.chapters[mini(current, total - 1)]
	var need := int(row[2])
	var label := "已取得%s披風" % active.skin if complete else "%s · %s" % [row[0], rules.objectives[row[1]]]
	var available := _unlocked(int(j.merit))
	var next_cost := int(rules.tiers[available].need) if available < rules.tiers.size() else 0
	result.merge({
		"tier": int(j.tier), "unlocked": available, "merit": int(j.merit), "next_cost": next_cost,
		"season": active.name, "cycle": int(j.cycle) + 1, "day": elapsed + 1, "left": int(rules.days) - elapsed,
		"skin": active.skin, "skin_index": int(j.cycle) % rules.seasons.size(), "tint": active.tint,
		"owned": j.owned.duplicate(), "worn": str(j.worn), "worn_index": skins().find(str(j.worn)),
		"step": mini(current + 1, total), "total": total, "quest": label, "complete": complete,
		"done": need if complete else int(j.count), "need": need, "bonus": 0 if complete else int(row[3]),
	})
	return result


## 每場只推進當下的一章。獎勵與章節進度屬同一次 state 變更，換裝不影響能力值。
func _quest(j: Dictionary, earned: Dictionary) -> Dictionary:
	var active := _season(j)
	var index := int(j.chapter)
	if index >= active.chapters.size():
		return {"bonus": 0, "reward": ""}
	var row: Array = active.chapters[index]
	var kind: String = row[1]
	if kind == "colors":
		var id := str(forge.gems[int(earned.kind)].id)
		if not j.colors.has(id):
			j.colors.append(id)
		j.count = j.colors.size()
	else:
		j.count = int(j.count) + int(earned[kind])
	if int(j.count) < int(row[2]):
		return {"bonus": 0, "reward": ""}
	j.chapter = index + 1
	j.count = 0
	j.colors = []
	var text := "%s完成（含獎金 %d）" % [row[0], int(row[3])]
	if int(j.chapter) == active.chapters.size() and not j.owned.has(active.skin):
		j.owned.append(active.skin)
		text += "，取得%s披風" % active.skin
	return {"bonus": int(row[3]), "reward": text}


func next_id(s: Dictionary) -> int:
	return int(s.get("journey", {}).get("last", 0)) + 1


## 出征時記住序號和難度，領獎時請傳回原序號。只有完成或合格的失敗可結算，離場不呼叫。
func settle(s: Dictionary, serial: int, won: bool, now: int = -1, points_after: Dictionary = {}) -> Dictionary:
	if serial != next_id(s):
		return {"ok": false, "gold": 0, "gem": "", "note": "場次已結算或順序不符"}
	sync(s, {}, now)
	var j: Dictionary = s.journey
	var n := int(j.tier)
	var source: Dictionary = rules.tiers[n - 1] if won else rules.loss
	var merit := int(rules.clear_merit) if won else int(rules.loss.merit)
	var kind := (serial - 1) % forge.gems.size()
	var rank := int(source.gem_rank)
	var amount := int(source.amount)
	var earned := {"trips": 1, "kind": kind, "gems": amount, "gold": int(source.gold),
		"tier_sum": n, "merit": merit}
	var quest := _quest(j, earned)
	var total := int(source.gold) + int(quest.bonus)
	if points_after.is_empty():
		_advance_standalone(j, won)
	else:
		_read_points(j, points_after)
	var peak_gain := int(source.xp) if int(j.level) >= int(rules.peak.start_level) else 0
	j.peak_xp = int(j.peak_xp) + peak_gain
	j.merit = int(j.merit) + merit
	j.last = serial
	s.gold = int(s.gold) + total
	forge.grant(s, kind, rank, amount)
	var gem := "%s %d 級 %d 顆" % [forge.gems[kind].name, rank, amount]
	var note := "金幣 +%d，%s" % [total, gem]
	if quest.reward != "":
		note += "。%s" % quest.reward
	return {"ok": true, "serial": serial, "tier": n, "won": won, "gold": total, "merit": merit,
		"xp": peak_gain, "gem": gem, "kind": kind, "gem_rank": rank, "amount": amount,
		"bonus": quest.bonus, "reward": quest.reward, "note": note}
