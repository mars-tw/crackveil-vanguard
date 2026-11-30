extends RefCounted

const REWARD_MULTIPLIER := 100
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
	if Engine.has_singleton("PoingGodotAdMob") or Engine.has_singleton("AdMob"):
		return true
	if OS.has_feature("web"):
		var has_js: Variant = JavaScriptBridge.eval("typeof window !== 'undefined' && typeof window.CrackveilRewardedAds === 'object' && typeof window.CrackveilRewardedAds.showRewarded === 'function'", true)
		return bool(has_js)
	return false

static func active_rewarded_unit_id(use_test: bool = false) -> String:
	var os_name := OS.get_name()
	if os_name == "iOS":
		return ADMOB_IOS_TEST_REWARDED_UNIT if use_test else ADMOB_IOS_REWARDED_UNIT
	if os_name == "Android":
		return ADMOB_ANDROID_TEST_REWARDED_UNIT if use_test else ADMOB_ANDROID_REWARDED_UNIT
	return ADMOB_IOS_TEST_REWARDED_UNIT if use_test else ADMOB_IOS_REWARDED_UNIT


static func runtime_mode_label() -> String:
	if has_native_ad_sdk():
		return "原生激勵廣告已就緒（全選看・零強制彈窗）"
	return "爽玩百倍補給模式（原生 App 啟用 AdMob 激勵廣告，網頁版可直接體驗 ×100 禮包）"
