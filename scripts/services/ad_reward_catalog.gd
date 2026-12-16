extends RefCounted

const DAILY_SUPPLY_CAP := 3
const DAILY_CAP := 3
const DAILY_MILESTONE_MAX := 10
const ADMOB_PUBLISHER_ID := "pub-7093461193478903"
const REWARD_ITEM_NAME := "補給"
const ADMOB_IOS_APP_ID := "ca-app-pub-7093461193478903~9609702526"
const ADMOB_IOS_REWARDED_UNIT := "ca-app-pub-7093461193478903/9802816209"
const ADMOB_ANDROID_APP_ID := "ca-app-pub-7093461193478903~3101676480"
const ADMOB_ANDROID_REWARDED_UNIT := "ca-app-pub-7093461193478903/4223186465"
const ADMOB_IOS_TEST_REWARDED_UNIT := "ca-app-pub-3940256099942544/1712485313"
const ADMOB_ANDROID_TEST_REWARDED_UNIT := "ca-app-pub-3940256099942544/5224354917"

# Independent daily quotas per commercial ad channel (no cross-channel cannibalization).
const CHANNEL_CAPS := {
	"revive": 5,
	"level_up_all": 5,
	"victory_2x": 5,
	"gacha_limited": 3,
	"afk_2x": 2,
	"supply_box": 3,
	"boss_wheel": 3,
}

const CHANNEL_ORDER: Array[String] = [
	"revive",
	"level_up_all",
	"victory_2x",
	"gacha_limited",
	"afk_2x",
	"supply_box",
	"boss_wheel",
]

const CHANNEL_LABELS := {
	"revive": "戰敗復活",
	"level_up_all": "升級全拿",
	"victory_2x": "結算雙倍",
	"gacha_limited": "限定召喚",
	"afk_2x": "巡邏雙倍",
	"supply_box": "每日補給箱",
	"boss_wheel": "首領轉盤",
}

const LEGACY_OFFER_ALIASES := {
	"ad_shards_100x": "ad_supply_shards",
	"ad_tickets_100x": "ad_supply_tickets",
	"ad_cores_100x": "ad_supply_shards",
	"ad_mega_bundle_100x": "ad_supply_tickets",
}

# Scheme A: Commercial dynamic tiered supply boxes scaled by cleared stages.
const OFFERS: Array[Dictionary] = [
	{
		"id": "ad_supply_gold",
		"name": "戰備金幣補給箱",
		"badge": "進度成長",
		"gold": 300,
		"shards": 0,
		"tickets": 0,
		"cores": 0,
		"season_xp": 60,
		"color": "ffcf5c",
		"desc": "依主線通關進度動態成長！立刻領取強化用戰備金幣＋1 張限定抽券。",
	},
	{
		"id": "ad_supply_shards",
		"name": "裂隙殘響補給箱",
		"badge": "戰力強化",
		"gold": 0,
		"shards": 200,
		"tickets": 0,
		"cores": 1,
		"season_xp": 60,
		"color": "6fd4ff",
		"desc": "依主線通關進度動態成長！補足天賦與突破所需的裂隙殘響與鍛造核心＋1 張限定抽券。",
	},
	{
		"id": "ad_supply_tickets",
		"name": "召喚契約補給箱",
		"badge": "補充契約券",
		"gold": 0,
		"shards": 0,
		"tickets": 2,
		"cores": 0,
		"season_xp": 80,
		"color": "c98bff",
		"desc": "依主線通關進度動態成長！穩定補充裂隙契約券與賽季經驗＋1 張限定抽券。",
	},
]

# Daily cumulative ad watch milestones (any ad channel increments today's total).
const DAILY_MILESTONES: Array[Dictionary] = [
	{"target": 2, "label": "觀看 2 次", "gold": 300, "shards": 0, "tickets": 2, "cores": 0, "ad_tokens": 0},
	{"target": 4, "label": "觀看 4 次", "gold": 0, "shards": 400, "tickets": 0, "cores": 3, "ad_tokens": 0},
	{"target": 6, "label": "觀看 6 次", "gold": 0, "shards": 0, "tickets": 3, "cores": 0, "ad_tokens": 1},
	{"target": 10, "label": "觀看 10 次", "gold": 0, "shards": 0, "tickets": 5, "cores": 5, "ad_tokens": 2},
]


static func channel_cap(channel: String) -> int:
	return int(CHANNEL_CAPS.get(channel, DAILY_SUPPLY_CAP))


static func channel_label(channel: String) -> String:
	return str(CHANNEL_LABELS.get(channel, channel))


static func progress_multiplier(clears_count: int) -> float:
	return 1.0 + float(clampi(clears_count, 0, 10)) * 0.25


static func resolve_offer_id(offer_id: String) -> String:
	if LEGACY_OFFER_ALIASES.has(offer_id):
		return str(LEGACY_OFFER_ALIASES[offer_id])
	return offer_id


static func all_offers() -> Array[Dictionary]:
	return OFFERS.duplicate(true)


static func offer_def(offer_id: String) -> Dictionary:
	var canonical := resolve_offer_id(offer_id)
	for item in OFFERS:
		if str(item.id) == canonical:
			return item.duplicate(true)
	return {}


static func dynamic_offer(offer_id: String, clears_count: int) -> Dictionary:
	var item := offer_def(offer_id)
	if item.is_empty():
		return {}
	var mult := progress_multiplier(clears_count)
	var base_gold := int(item.get("gold", 0))
	var base_shards := int(item.get("shards", 0))
	var base_tickets := int(item.get("tickets", 0))
	var base_cores := int(item.get("cores", 0))
	item["gold"] = int(round(float(base_gold) * mult)) if base_gold > 0 else 0
	item["shards"] = int(round(float(base_shards) * mult)) if base_shards > 0 else 0
	item["tickets"] = maxi(base_tickets, int(floor(float(base_tickets) * mult))) if base_tickets > 0 else 0
	item["cores"] = maxi(base_cores, int(floor(float(base_cores) * mult))) if base_cores > 0 else 0
	item["multiplier"] = mult
	return item


static func offer_reward_summary(offer: Dictionary) -> String:
	var parts: Array[String] = []
	if int(offer.get("gold", 0)) > 0:
		parts.append("金幣 +%d" % int(offer.gold))
	if int(offer.get("shards", 0)) > 0:
		parts.append("殘響 +%d" % int(offer.shards))
	if int(offer.get("tickets", 0)) > 0:
		parts.append("契約券 +%d" % int(offer.tickets))
	if int(offer.get("cores", 0)) > 0:
		parts.append("核心 +%d" % int(offer.cores))
	if int(offer.get("season_xp", 0)) > 0:
		parts.append("賽季XP +%d" % int(offer.season_xp))
	parts.append("限定券 +1")
	return "・".join(parts)


static func milestone_def(target: int) -> Dictionary:
	for m in DAILY_MILESTONES:
		if int(m.target) == target:
			return m.duplicate(true)
	return {}


static func milestone_reward_text(m: Dictionary) -> String:
	var parts: Array[String] = []
	if int(m.get("gold", 0)) > 0:
		parts.append("金幣+%d" % int(m.gold))
	if int(m.get("shards", 0)) > 0:
		parts.append("殘響+%d" % int(m.shards))
	if int(m.get("tickets", 0)) > 0:
		parts.append("券+%d" % int(m.tickets))
	if int(m.get("cores", 0)) > 0:
		parts.append("核心+%d" % int(m.cores))
	if int(m.get("ad_tokens", 0)) > 0:
		parts.append("限+%d" % int(m.ad_tokens))
	return " ".join(parts)


static func has_native_ad_sdk() -> bool:
	if OS.get_name() in ["iOS", "Android"] and DisplayServer.get_name() != "headless":
		return true
	if Engine.has_singleton("PoingGodotAdMob") or Engine.has_singleton("PoingGodotAdMobAds") or Engine.has_singleton("AdMob"):
		return true
	if OS.has_feature("web"):
		var has_js: Variant = JavaScriptBridge.eval("typeof window !== 'undefined' && typeof window.CrackveilRewardedAds === 'object' && typeof window.CrackveilRewardedAds.showRewarded === 'function'", true)
		return bool(has_js)
	return false


static func is_production_ad_mode() -> bool:
	return not OS.is_debug_build()


static func active_rewarded_unit_id(use_test: bool = OS.is_debug_build()) -> String:
	var os_name := OS.get_name()
	if os_name == "iOS":
		return ADMOB_IOS_TEST_REWARDED_UNIT if use_test else ADMOB_IOS_REWARDED_UNIT
	if os_name == "Android":
		return ADMOB_ANDROID_TEST_REWARDED_UNIT if use_test else ADMOB_ANDROID_REWARDED_UNIT
	return ADMOB_IOS_TEST_REWARDED_UNIT if use_test else ADMOB_IOS_REWARDED_UNIT


static func offer_button_label(remaining_today: int, claimed_this_box: bool = false) -> String:
	if claimed_this_box:
		return "✓ 今日已領取"
	if remaining_today <= 0:
		return "今日補給已領滿（%d/%d）" % [DAILY_SUPPLY_CAP, DAILY_SUPPLY_CAP]
	if has_native_ad_sdk():
		return "觀看廣告・領取補給（剩 %d/%d）" % [remaining_today, DAILY_SUPPLY_CAP]
	return "領取每日進度補給（剩 %d/%d）" % [remaining_today, DAILY_SUPPLY_CAP]


static func request_rewarded_ad(tree: SceneTree, offer_id: String, on_earned: Callable, on_closed: Callable = Callable()) -> void:
	# Route iOS & Android directly through Poing AdMob v5.1.0 native RewardedAd SDK.
	if tree != null and tree.root != null:
		var admob_svc := tree.root.get_node_or_null("AdMobService")
		if admob_svc != null and admob_svc.has_method("is_native_mobile_enabled") and bool(admob_svc.call("is_native_mobile_enabled")):
			if bool(admob_svc.call("show_rewarded", offer_id, on_earned, on_closed)):
				return
	if OS.get_name() in ["iOS","Android"] and not OS.is_debug_build():
		if on_closed.is_valid():
			on_closed.call()
		return
	var am: Node = tree.root.get_node_or_null("AudioManager") if tree != null and tree.root != null else null
	if Engine.has_singleton("PoingGodotAdMob") or Engine.has_singleton("AdMob"):
		var sdk_name := "PoingGodotAdMob" if Engine.has_singleton("PoingGodotAdMob") else "AdMob"
		var sdk: Object = Engine.get_singleton(sdk_name)
		if am != null and am.has_method("set_ad_audio_paused"):
			am.call("set_ad_audio_paused", true)
		var unit_id := active_rewarded_unit_id()
		if sdk != null and sdk.has_method("show_rewarded_ad"):
			var reward_cb := func(_args = null):
				if on_earned.is_valid():
					on_earned.call(offer_id)
			var close_cb := func(_args = null):
				if am != null and am.has_method("set_ad_audio_paused"):
					am.call("set_ad_audio_paused", false)
				if on_closed.is_valid():
					on_closed.call()
			if sdk.has_signal("rewarded_ad_earned_reward") and not sdk.is_connected("rewarded_ad_earned_reward", reward_cb):
				sdk.connect("rewarded_ad_earned_reward", reward_cb, Object.CONNECT_ONE_SHOT)
			if sdk.has_signal("rewarded_ad_closed") and not sdk.is_connected("rewarded_ad_closed", close_cb):
				sdk.connect("rewarded_ad_closed", close_cb, Object.CONNECT_ONE_SHOT)
			sdk.call("show_rewarded_ad", unit_id)
			return
		if am != null and am.has_method("set_ad_audio_paused"):
			am.call("set_ad_audio_paused", false)
	# Mandatory countdown overlay when native AdMob SDK is not attached (no free instant bypass).
	if tree != null and tree.root != null:
		var watch_ov := preload("res://scripts/ui/ad_watch_overlay.gd")
		watch_ov.present(tree, offer_id, on_earned, on_closed)
		return
	if on_closed.is_valid():
		on_closed.call()


static func runtime_mode_label() -> String:
	if has_native_ad_sdk():
		return "激勵廣告已就緒・全管道獨立配額・累積觀看再送額外大獎"
	return "每日進度補給（每日 %d 箱・全管道獨立配額・累積觀看再送好禮）" % DAILY_SUPPLY_CAP
