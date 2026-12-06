extends RefCounted

const REWARD_MULTIPLIER := 100
const DAILY_CAP := 10
const ADMOB_PUBLISHER_ID := "pub-7093461193478903"
const REWARD_ITEM_NAME := "補給"
const ADMOB_IOS_APP_ID := "ca-app-pub-7093461193478903~9609702526"
const ADMOB_IOS_REWARDED_UNIT := "ca-app-pub-7093461193478903/9802816209"
const ADMOB_ANDROID_APP_ID := "ca-app-pub-7093461193478903~3101676480"
const ADMOB_ANDROID_REWARDED_UNIT := "ca-app-pub-7093461193478903/4223186465"
const ADMOB_IOS_TEST_REWARDED_UNIT := "ca-app-pub-3940256099942544/1712485313"
const ADMOB_ANDROID_TEST_REWARDED_UNIT := "ca-app-pub-3940256099942544/5224354917"

const OFFERS: Array[Dictionary] = [
	{
		"id": "ad_shards_100x",
		"name": "百倍殘響狂潮箱 ×100",
		"badge": "×100 倍爽玩",
		"shards": 10000,
		"tickets": 0,
		"cores": 0,
		"season_xp": 150,
		"color": "ffcf5c",
		"desc": "觀看 1 次選看激勵廣告，立即獲得 10,000 殘響（相當於一般單局 100 倍！）與 150 賽季 XP。",
	},
	{
		"id": "ad_tickets_100x",
		"name": "百倍契約券抽爆包 ×100",
		"badge": "100 連抽",
		"shards": 0,
		"tickets": 100,
		"cores": 0,
		"season_xp": 150,
		"color": "c98bff",
		"desc": "觀看 1 次選看激勵廣告，立即獲得 100 張裂隙契約券，直接十連抽 10 次保底爽拿多件 SSR 聖物！",
	},
	{
		"id": "ad_cores_100x",
		"name": "百倍鍛造核心箱 ×100",
		"badge": "滿階突破",
		"shards": 0,
		"tickets": 0,
		"cores": 100,
		"season_xp": 150,
		"color": "6fd4ff",
		"desc": "觀看 1 次選看激勵廣告，立即獲得 100 顆鍛造核心，輕鬆衝滿 Lv.5 突破與洗出傳說聖物詞條！",
	},
	{
		"id": "ad_mega_bundle_100x",
		"name": "全能百倍爽玩大禮包 ×100",
		"badge": "全能神裝",
		"shards": 5000,
		"tickets": 50,
		"cores": 50,
		"season_xp": 500,
		"color": "8ae0b2",
		"desc": "觀看 1 次選看激勵廣告，一次帶走 5,000 殘響＋50 契約券＋50 鍛造核心＋500 賽季 XP！",
	},
]

static func all_offers() -> Array[Dictionary]:
	return OFFERS.duplicate(true)

static func offer_def(offer_id: String) -> Dictionary:
	for item in OFFERS:
		if str(item.id) == offer_id:
			return item.duplicate(true)
	return {}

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


static func offer_button_label(remaining_today: int) -> String:
	if remaining_today <= 0:
		return "今日百倍補給已領滿（%d/%d）" % [DAILY_CAP, DAILY_CAP]
	if has_native_ad_sdk():
		return "觀看廣告・領取 ×100 補給（剩 %d/%d 次）" % [remaining_today, DAILY_CAP]
	return "領取每日百倍體驗補給（剩 %d/%d 次）" % [remaining_today, DAILY_CAP]


static func request_rewarded_ad(tree: SceneTree, offer_id: String, on_earned: Callable, on_closed: Callable = Callable()) -> void:
	# R92: Route iOS & Android directly through Poing AdMob v5.1.0 native RewardedAd SDK
	if tree != null and tree.root != null:
		var admob_svc := tree.root.get_node_or_null("AdMobService")
		if admob_svc != null and admob_svc.has_method("is_native_mobile_enabled") and bool(admob_svc.call("is_native_mobile_enabled")):
			if bool(admob_svc.call("show_rewarded", offer_id, on_earned, on_closed)):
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
	# Mandatory countdown overlay when native AdMob SDK is not attached (no free instant bypass)
	if tree != null and tree.root != null:
		var watch_ov := preload("res://scripts/ui/ad_watch_overlay.gd")
		watch_ov.present(tree, offer_id, on_earned, on_closed)
		return
	if on_closed.is_valid():
		on_closed.call()


static func runtime_mode_label() -> String:
	if has_native_ad_sdk():
		return "原生激勵廣告已就緒（全選看・零強制彈窗・每日上限 %d 次）" % DAILY_CAP
	# R93.2：原本寫「原生 AdMob 版改為選看激勵廣告」，是開發說明，玩家看不懂；網頁版改寫實際做法。
	return "每日百倍體驗補給（每日上限 %d 次・看完倒數即可領取）" % DAILY_CAP
