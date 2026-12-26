extends RefCounted

## R94C：新手 100 抽改成 7 天登入禮（原本一鍵就領完 100 抽，沒有任何提示）。
## 總數和原本的新手大禮包一樣：契約券 100、殘響 1,000、鍛造核心 10。
## 第 1 天 20 張：加上新帳號原本的 3 張，可以馬上十連兩次（也順便完成新手教學 2「抽 10 次」）。
## 第 2～6 天每天一次十連；第 7 天最大。累積 7 天即可，不用連續。

const DAYS := 7

const REWARDS: Array[Dictionary] = [
	{"day": 1, "tickets": 20, "shards": 300, "cores": 2},
	{"day": 2, "tickets": 10, "shards": 100, "cores": 1},
	{"day": 3, "tickets": 10, "shards": 100, "cores": 1},
	{"day": 4, "tickets": 10, "shards": 100, "cores": 1},
	{"day": 5, "tickets": 10, "shards": 100, "cores": 1},
	{"day": 6, "tickets": 10, "shards": 100, "cores": 1},
	{"day": 7, "tickets": 30, "shards": 200, "cores": 3},
]

const ICON_TICKET := "res://assets/art/r58/icon_gacha.webp"
const ICON_SHARD := "res://assets/art/icon_xp.png"
const ICON_CORE := "res://assets/art/r47/forge_core.png"
const ICON_GIFT := "res://assets/art/r111/icons/up_supply.webp"


static func reward(day: int) -> Dictionary:
	return REWARDS[clampi(day, 1, DAYS) - 1].duplicate(true)


static func totals() -> Dictionary:
	var out := {"tickets": 0, "shards": 0, "cores": 0}
	for r in REWARDS:
		for k in out.keys():
			out[k] = int(out[k]) + int(r[k])
	return out


## 本機日期換成「第幾天」的整數（1970-01-01 是第 0 天）。用年月日算，不受時區換算影響，
## 同一個日曆日一定得到同一個數字；日期往回調，數字就變小。
static func day_number(date: Dictionary) -> int:
	var unix := Time.get_unix_time_from_datetime_dict({
		"year": int(date.get("year", 1970)),
		"month": int(date.get("month", 1)),
		"day": int(date.get("day", 1)),
		"hour": 0, "minute": 0, "second": 0,
	})
	return int(floor(float(unix) / 86400.0))


static func today_number() -> int:
	return day_number(Time.get_date_dict_from_system(false))


## 揭曉演出要用的三張卡（契約券、殘響、核心）。
static func reveal_items(day: int) -> Array:
	var r := reward(day)
	var tag := "第 %d 天" % day
	return [
		{"id": "login_gift_tickets_%d" % day, "name": "裂隙契約券 ×%d" % int(r.tickets), "rarity": "SSR" if day == DAYS else "SR", "category_label": "契約券", "tag": tag, "icon_path": ICON_TICKET, "hide_rarity": true},
		{"id": "login_gift_shards_%d" % day, "name": "殘響 ×%d" % int(r.shards), "rarity": "R", "category_label": "殘響", "tag": tag, "icon_path": ICON_SHARD, "hide_rarity": true},
		{"id": "login_gift_cores_%d" % day, "name": "鍛造核心 ×%d" % int(r.cores), "rarity": "R", "category_label": "鍛造核心", "tag": tag, "icon_path": ICON_CORE, "hide_rarity": true},
	]


## 7 格進度：◆ 已領、◇ 還沒領。
static func progress_marks(claimed_days: int) -> String:
	var n := clampi(claimed_days, 0, DAYS)
	return "◆".repeat(n) + "◇".repeat(DAYS - n)
