extends Node
## 自選獎勵廣告使用測試單元。
## 規則：玩家第一次自己點廣告才問隱私同意，開遊戲不跳視窗；沒播成、沒看完都不扣次數；廣告蓋著時遊戲停住。
signal notice(text:String)
signal hold(on:bool)
signal mute(on:bool)
signal privacy_options_changed(required: bool)

## 兩種建置均使用測試編號。
const UNITS := {"iOS": {"live": "ca-app-pub-3940256099942544/1712485313", "test": "ca-app-pub-3940256099942544/1712485313"},
	"Android": {"live": "ca-app-pub-3940256099942544/5224354917", "test": "ca-app-pub-3940256099942544/5224354917"}}
## 主程式說現在能不能看（第一場打完以前不能）
var may_watch: Callable = func() -> bool: return true

static func unit_id(system: String, debug: bool) -> String:
	return str(UNITS.get(system, {}).get("test" if debug else "live", ""))

# 僅在行動裝置上載入原生廣告外掛。
const ADMOB_API := "res://addons/admob/gdscript/src/"
# 外掛的列舉值（ConsentInformation.ConsentStatus／PrivacyOptionsRequirementStatus），測試會核對兩邊一致。
const CONSENT_NOT_REQUIRED := 1
const CONSENT_STATUS_REQUIRED := 2
const CONSENT_OBTAINED := 3
const PRIVACY_OPTIONS_UNKNOWN := 0
const PRIVACY_OPTIONS_NOT_REQUIRED := 1
const PRIVACY_OPTIONS_REQUIRED := 2

const CONSENT_IDLE := 0
const CONSENT_WAITING := 1
const CONSENT_RUNNING := 2
const CONSENT_DONE := 3
## 問過的人：主畫面第一次畫完後再等這麼久才在背景更新，避開啟動瞬間。
const CONSENT_START_DELAY_SEC := 1.5
## 玩家點過廣告、走過一次同意流程後才有這個檔
const ASKED_PATH := "user://crackveil_ads_asked.cfg"

var _initialized: bool = false
var _initializing: bool = false
var _loading_rewarded: bool = false
var _rewarded_ad: Object = null
var _reward_listener: Object = null
var _load_callback: Object = null
var _content_callback: Object = null

var _pending_offer_id: String = ""
var _pending_on_earned: Callable = Callable()
var _pending_on_closed: Callable = Callable()
var _waiting_to_show_on_load: bool = false
var _earned_this_show: bool = false
var _showing := false
var _muted := false
var _request_serial := 0
var _wait_serial := 0
var _form_open := false
var _load_serial := 0
const MAX_WAIT := 16.0
## AdMob 的廣告載好一小時就失效。放太久的先丟掉重載，不然玩家按下去只會看到播放失敗。
const AD_MAX_AGE := 3300.0
var _loaded_at := 0.0
## 沒載到就越等越久（12 秒起、最長 5 分鐘），不要沒網路時每 12 秒一直要。
var _load_misses := 0
var _retry_serial := 0
## 廣告蓋上來多久之後，遊戲畫面還收得到手指，代表廣告其實已經不在了（關閉通知沒送到）。
const LOST_CLOSE_AFTER_MSEC := 8000
var _shown_at := 0

var _consent_state: int = CONSENT_IDLE
var _consent_delay_done: bool = false
var _app_active: bool = true

var _privacy_status: int = PRIVACY_OPTIONS_UNKNOWN
var _privacy_form_open: bool = false
# 只給自動測試：-1 表示照實際平台；0／1 模擬「不是／是」手機原生環境。
var _privacy_platform_override: int = -1
var _privacy_form_presenter: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_native_mobile_enabled() or not FileAccess.file_exists(ASKED_PATH):
		return
	_wait_for_visible_menu_then_start_consent()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_app_active = false
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_app_active = true
			if _consent_state == CONSENT_WAITING and _consent_delay_done:
				call_deferred("_try_start_consent")


func is_native_mobile_enabled() -> bool:
	var os_name := OS.get_name()
	if os_name != "iOS" and os_name != "Android":
		return false
	if DisplayServer.get_name() == "headless":
		return false
	return Engine.has_singleton("PoingGodotAdMob") or Engine.has_singleton("PoingGodotAdMobAds") or OS.has_feature("ios") or OS.has_feature("android")


func get_consent_state() -> int:
	return _consent_state


func _admob(relative: String) -> Script:
	return load(ADMOB_API + relative + ".gd") as Script


func _ump() -> Variant:
	return _admob("ump/api/UserMessagingPlatform")


func _wait_for_visible_menu_then_start_consent() -> void:
	_consent_state = CONSENT_WAITING
	# 等兩個畫面真的送上螢幕（主選單已可見），再多等一下才開始，避免一開 App 就跳系統視窗。
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_inside_tree():
		await get_tree().create_timer(CONSENT_START_DELAY_SEC, true).timeout
	_consent_delay_done = true
	_try_start_consent()


func _try_start_consent() -> void:
	# App 在背景時不開始；回到前景（FOCUS_IN／RESUMED）會再呼叫一次。
	if _consent_state != CONSENT_WAITING or not _consent_delay_done or not _app_active:
		return
	_consent_state = CONSENT_RUNNING
	var params: Object = _admob("ump/core/ConsentRequestParameters").new()
	_ump().consent_information.update(
		params,
		_on_consent_update_success,
		_on_consent_update_failure
	)


func _on_consent_update_success() -> void:
	_refresh_privacy_options()
	# 同意視窗只在玩家正在等廣告時出現，背景更新時不跳。
	if _waiting_to_show_on_load and _ump().consent_information.get_is_consent_form_available():
		_ump().load_consent_form(_on_consent_form_loaded, _on_consent_form_failed)
	else:
		_finish_consent()


func _on_consent_update_failure(_err) -> void:
	_finish_consent()


func _on_consent_form_loaded(form) -> void:
	var status := int(_ump().consent_information.get_consent_status())
	if status == CONSENT_STATUS_REQUIRED and _waiting_to_show_on_load:
		_form_open = true
		# 這裡會依後台設定顯示 GDPR 表單及／或 IDFA 說明；IDFA 說明關掉後 UMP 接著跳系統 ATT 詢問。
		form.show(_on_consent_form_dismissed)
	else:
		_finish_consent()


func _on_consent_form_failed(_err) -> void:
	_finish_consent()


func _on_consent_form_dismissed(_err) -> void:
	_form_open = false
	_finish_consent()


static func allows_ads(status: int) -> bool:
	return status in [CONSENT_NOT_REQUIRED, CONSENT_OBTAINED]


func _can_request() -> bool:
	if not is_native_mobile_enabled():
		return false
	var info: Object = _ump().consent_information
	if info.has_method("can_request_ads"):
		return bool(info.call("can_request_ads"))
	# The bundled Poing bridge exposes get_consent_status, not canRequestAds.
	return allows_ads(int(info.get_consent_status()))


func _finish_consent() -> void:
	if _consent_state == CONSENT_DONE:
		return
	_refresh_privacy_options()
	if _waiting_to_show_on_load:
		# 看同意視窗花掉的時間不算在等廣告的時間裡
		_start_wait_timer()
	if not _can_request():
		_consent_state = CONSENT_IDLE
		if _waiting_to_show_on_load:
			_cancel_wait()
			_show_notice("廣告隱私選項還沒準備好。這次不扣次數，可以繼續遊戲。")
		return
	_consent_state = CONSENT_DONE
	if _initialized:
		preload_rewarded_ad()
	else:
		_initialize_mobile_ads()


func _initialize_mobile_ads() -> void:
	if _initialized or _initializing:
		return
	_initializing = true
	var on_init: Object = _admob("api/listeners/OnInitializationCompleteListener").new()
	on_init.on_initialization_complete = func(_status) -> void:
		_initializing = false
		_initialized = true
		preload_rewarded_ad()
	var req_cfg: Object = _admob("api/core/RequestConfiguration").new()
	var mobile_ads := _admob("api/MobileAds")
	mobile_ads.set_request_configuration(req_cfg)
	mobile_ads.initialize(on_init)


func preload_rewarded_ad() -> void:
	# 同意流程跑完並初始化之後才載廣告。
	if not is_native_mobile_enabled() or _consent_state != CONSENT_DONE or _privacy_form_open or not _initialized or _loading_rewarded or _rewarded_ad != null or not _can_request():
		return
	_loading_rewarded = true
	_load_serial += 1
	_load_callback = _admob("api/listeners/RewardedAdLoadCallback").new()
	_load_callback.on_ad_loaded = _on_ad_loaded.bind(_load_serial)
	_load_callback.on_ad_failed_to_load = _on_ad_failed_to_load.bind(_load_serial)
	var unit_id := unit_id(OS.get_name(), OS.is_debug_build())
	_admob("api/RewardedAdLoader").new().load(unit_id, _admob("api/core/AdRequest").new(), _load_callback)


func show_rewarded(offer_id: String, on_earned: Callable, on_closed: Callable = Callable()) -> bool:
	if not is_native_mobile_enabled():
		return false
	# 最後一道：不管從哪裡叫，第一場打完以前都不跳同意視窗、不送廣告請求。
	if not may_watch.call():
		if on_closed.is_valid():
			on_closed.call_deferred()
		return true
	if _pending_offer_id != "" or _showing or _privacy_form_open or offer_id.is_empty() or not on_earned.is_valid():
		# Handled locally. Do not fall through to a different SDK or the offline overlay.
		if on_closed.is_valid():
			on_closed.call_deferred()
		return true
	if _consent_state == CONSENT_IDLE or (_consent_state == CONSENT_DONE and not _can_request()):
		_destroy_ad()
		_consent_state = CONSENT_WAITING
	_request_serial += 1
	_pending_offer_id = offer_id
	_pending_on_earned = on_earned
	_pending_on_closed = on_closed
	_earned_this_show = false
	if _rewarded_ad != null and absf(Time.get_unix_time_from_system() - _loaded_at) > AD_MAX_AGE:
		_destroy_ad()
	if _rewarded_ad != null:
		_present_loaded_ad()
		return true
	# Not preloaded yet: show brief loading modal and auto-show as soon as load succeeds
	_waiting_to_show_on_load = true
	_start_wait_timer()
	_show_loading_overlay("正在準備廣告，請等一下…")
	if _consent_state == CONSENT_WAITING:
		# 玩家主動點了廣告，畫面一定已經可見：現在就跑同意流程，跑完會初始化並自動播放。
		_consent_delay_done = true
		FileAccess.open(ASKED_PATH, FileAccess.WRITE)
		_try_start_consent()
	elif _consent_state == CONSENT_DONE and not _initialized:
		_initialize_mobile_ads()
	preload_rewarded_ad()
	return true


func _start_wait_timer() -> void:
	_wait_serial += 1
	get_tree().create_timer(MAX_WAIT, true, false, true).timeout.connect(_expire_wait.bind(_wait_serial))


func _expire_wait(serial: int) -> void:
	if serial != _wait_serial or not _waiting_to_show_on_load or _form_open:
		return
	_load_serial += 1
	_loading_rewarded = false
	_cancel_wait()
	_show_notice("網路有點慢，廣告還沒來，次數沒有扣。等一下再試。")


func _cancel_wait() -> void:
	if not _waiting_to_show_on_load:
		return
	_hide_loading_overlay()
	_end_request()


## Android 返回鍵用：正在等廣告載入就取消等待。
func cancel_waiting() -> bool:
	if not _waiting_to_show_on_load:
		return false
	_cancel_wait()
	return true


func is_showing() -> bool:
	return _showing


## 廣告在畫面上時整個遊戲停住。iPhone 播全螢幕廣告不會讓 App 進背景，遊戲會在廣告後面繼續跑：
## 復活獎勵在廣告播完那一刻就生效，玩家還沒關掉廣告，隊長的 3 秒無敵已經用完又被打倒。
func _hold_game(on: bool) -> void:
	hold.emit(on)


func _input(event: InputEvent) -> void:
	if _showing and event is InputEventScreenTouch and event.pressed and Time.get_ticks_msec() - _shown_at > LOST_CLOSE_AFTER_MSEC:
		_on_ad_dismissed(_request_serial)


func _end_request() -> void:
	var closed := _pending_on_closed
	_clear_pending()
	if closed.is_valid():
		closed.call()


func _present_loaded_ad() -> void:
	if _rewarded_ad == null or _showing or _pending_offer_id.is_empty():
		return
	if not _app_active or not _pending_on_earned.is_valid() or not _can_request():
		_hide_loading_overlay()
		_end_request()
		return
	_showing = true
	_reward_listener = _admob("api/listeners/OnUserEarnedRewardListener").new()
	_reward_listener.on_user_earned_reward = _on_user_earned_reward.bind(_request_serial)
	_content_callback = _admob("api/listeners/FullScreenContentCallback").new()
	_content_callback.on_ad_dismissed_full_screen_content = _on_ad_dismissed.bind(_request_serial)
	_content_callback.on_ad_failed_to_show_full_screen_content = _on_ad_failed_to_show.bind(_request_serial)
	_content_callback.on_ad_showed_full_screen_content = _hide_loading_overlay
	_waiting_to_show_on_load = false
	_hide_loading_overlay()
	_shown_at = Time.get_ticks_msec()
	_hold_game(true)
	_set_audio_paused(true)
	_rewarded_ad.full_screen_content_callback = _content_callback
	_rewarded_ad.show(_reward_listener)


func _on_ad_loaded(ad, serial: int = -1) -> void:
	if serial != _load_serial:
		if is_instance_valid(ad) and ad.has_method("destroy"):
			ad.destroy()
		return
	_loading_rewarded = false
	_rewarded_ad = ad
	_loaded_at = Time.get_unix_time_from_system()
	_load_misses = 0
	if _waiting_to_show_on_load:
		_present_loaded_ad()


func _on_ad_failed_to_load(_err, serial: int = -1) -> void:
	if serial != _load_serial:
		return
	_loading_rewarded = false
	if _waiting_to_show_on_load:
		_waiting_to_show_on_load = false
		_hide_loading_overlay()
		_set_audio_paused(false)
		_show_notice("現在沒有廣告可以播，次數沒有扣。看看網路，等一下再試。")
		_end_request()
	# Retry quietly in the background; only the newest timer may fire a request.
	_load_misses += 1
	_retry_serial += 1
	if is_inside_tree():
		get_tree().create_timer(minf(300.0, 12.0 * pow(2.0, _load_misses - 1)), true).timeout.connect(_retry_preload.bind(_retry_serial))


func _retry_preload(serial: int) -> void:
	if serial == _retry_serial:
		preload_rewarded_ad()


func _on_user_earned_reward(_item, serial: int = -1) -> void:
	if serial != _request_serial or not _showing or _earned_this_show or _pending_offer_id.is_empty():
		return
	_earned_this_show = true
	var oid := _pending_offer_id
	var cb := _pending_on_earned
	if cb.is_valid():
		cb.call(oid)


func _on_ad_dismissed(serial: int = -1) -> void:
	if serial != _request_serial or not _showing:
		return
	_set_audio_paused(false)
	_destroy_ad()
	var watched := _earned_this_show
	_end_request()
	_hold_game(false)
	if not watched:
		_show_notice("廣告沒看完，這次沒有獎勵，次數也沒有扣。")
	preload_rewarded_ad()


func _on_ad_failed_to_show(_err, serial: int = -1) -> void:
	if serial != _request_serial or not _showing:
		return
	_set_audio_paused(false)
	_destroy_ad()
	_end_request()
	_hold_game(false)
	_show_notice("這支廣告沒播出來，次數沒有扣，等一下再試。")
	preload_rewarded_ad()


func _destroy_ad() -> void:
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null


func _clear_pending() -> void:
	_waiting_to_show_on_load = false
	_showing = false
	_pending_offer_id = ""
	_pending_on_earned = Callable()
	_pending_on_closed = Callable()


# ---- 廣告隱私設定（UMP privacy options） ----

## 設定頁「廣告隱私設定」按鈕的顯示條件：只有手機原生版、且 UMP 回報 REQUIRED 才顯示。
static func should_show_privacy_options(native_mobile: bool, status: int) -> bool:
	return native_mobile and status == PRIVACY_OPTIONS_REQUIRED


func is_privacy_options_required() -> bool:
	return should_show_privacy_options(_privacy_platform_is_native(), _privacy_status)


## 開啟 UMP 的隱私選項表單；按鈕不該顯示的情況下回傳 false、什麼都不做。
func open_privacy_options(on_closed: Callable = Callable()) -> bool:
	if not is_privacy_options_required() or _privacy_form_open or not _pending_offer_id.is_empty():
		return false
	var presenter := _privacy_form_presenter
	if not presenter.is_valid():
		if not is_native_mobile_enabled():
			return false
		presenter = func(on_dismissed: Callable) -> void:
			_ump().show_privacy_options_form(on_dismissed)
	_privacy_form_open = true
	_load_serial += 1
	_loading_rewarded = false
	_destroy_ad()
	presenter.call(func(_err) -> void:
		_privacy_form_open = false
		_refresh_privacy_options()
		if is_native_mobile_enabled():
			_consent_state = CONSENT_RUNNING
			_finish_consent()
		if on_closed.is_valid():
			on_closed.call())
	return true


func _privacy_platform_is_native() -> bool:
	if _privacy_platform_override >= 0:
		return _privacy_platform_override == 1
	return is_native_mobile_enabled()


func _refresh_privacy_options() -> void:
	var status := _privacy_status
	if _privacy_platform_override < 0:
		status = PRIVACY_OPTIONS_UNKNOWN
		if is_native_mobile_enabled():
			status = int(_ump().consent_information.get_privacy_options_requirement_status())
	_apply_privacy_state(_privacy_platform_override, status)


func _apply_privacy_state(platform_override: int, status: int) -> void:
	var before := is_privacy_options_required()
	_privacy_platform_override = platform_override
	_privacy_status = status
	var after := is_privacy_options_required()
	if before != after:
		privacy_options_changed.emit(after)


## 只給自動測試：模擬平台與 UMP 回報值，presenter 代替真正的外掛表單（收到一個關閉回呼）。
func debug_simulate_privacy_options(native_mobile: bool, status: int, presenter: Callable = Callable()) -> void:
	_privacy_form_presenter = presenter
	_privacy_form_open = false
	_apply_privacy_state(1 if native_mobile else 0, status)


## 只給自動測試：還原成照實際平台判斷。
func debug_clear_privacy_simulation() -> void:
	_privacy_form_presenter = Callable()
	_privacy_form_open = false
	_apply_privacy_state(-1, PRIVACY_OPTIONS_UNKNOWN)


func _set_audio_paused(paused: bool) -> void:
	if paused == _muted:
		return
	_muted = paused
	mute.emit(paused)


signal waiting(on: bool, text: String)      # 介面自己畫等候畫面，按取消時叫 cancel_waiting()
func _show_loading_overlay(msg: String) -> void:
	waiting.emit(true, msg)


func _hide_loading_overlay() -> void:
	waiting.emit(false, "")


func _show_notice(msg: String) -> void:
	notice.emit(msg)
