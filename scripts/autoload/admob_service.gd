extends Node

# R92: Production Google AdMob Rewarded Ad Service (Poing Godot AdMob v5.1.0 for iOS + Android).
# Automatically runs UMP consent + MobileAds.initialize() + continuous RewardedAd preloading on mobile.

const AD_REWARDS := preload("res://scripts/services/ad_reward_catalog.gd")

var _initialized: bool = false
var _loading_rewarded: bool = false
var _rewarded_ad: RewardedAd = null
var _reward_listener: OnUserEarnedRewardListener = null
var _load_callback: RewardedAdLoadCallback = null
var _content_callback: FullScreenContentCallback = null

var _pending_offer_id: String = ""
var _pending_on_earned: Callable = Callable()
var _pending_on_closed: Callable = Callable()
var _waiting_to_show_on_load: bool = false
var _earned_this_show: bool = false
var _loading_overlay: CanvasLayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_native_mobile_enabled():
		return
	_setup_callbacks()
	call_deferred("_start_consent_and_init")


func is_native_mobile_enabled() -> bool:
	var os_name := OS.get_name()
	if os_name != "iOS" and os_name != "Android":
		return false
	if DisplayServer.get_name() == "headless":
		return false
	return Engine.has_singleton("PoingGodotAdMob") or Engine.has_singleton("PoingGodotAdMobAds") or OS.has_feature("ios") or OS.has_feature("android")


func has_loaded_rewarded() -> bool:
	return _rewarded_ad != null


func _setup_callbacks() -> void:
	_reward_listener = OnUserEarnedRewardListener.new()
	_reward_listener.on_user_earned_reward = _on_user_earned_reward

	_load_callback = RewardedAdLoadCallback.new()
	_load_callback.on_ad_loaded = _on_ad_loaded
	_load_callback.on_ad_failed_to_load = _on_ad_failed_to_load

	_content_callback = FullScreenContentCallback.new()
	_content_callback.on_ad_dismissed_full_screen_content = _on_ad_dismissed
	_content_callback.on_ad_failed_to_show_full_screen_content = _on_ad_failed_to_show
	_content_callback.on_ad_showed_full_screen_content = func() -> void:
		_hide_loading_overlay()


func _start_consent_and_init() -> void:
	var params := ConsentRequestParameters.new()
	UserMessagingPlatform.consent_information.update(
		params,
		_on_consent_update_success,
		_on_consent_update_failure
	)


func _on_consent_update_success() -> void:
	if UserMessagingPlatform.consent_information.get_is_consent_form_available():
		UserMessagingPlatform.load_consent_form(_on_consent_form_loaded, _on_consent_form_failed)
	else:
		_initialize_mobile_ads()


func _on_consent_update_failure(_err: FormError) -> void:
	_initialize_mobile_ads()


func _on_consent_form_loaded(form: ConsentForm) -> void:
	var status := UserMessagingPlatform.consent_information.get_consent_status()
	if status == UserMessagingPlatform.consent_information.ConsentStatus.REQUIRED:
		form.show(_on_consent_form_dismissed)
	else:
		_initialize_mobile_ads()


func _on_consent_form_failed(_err: FormError) -> void:
	_initialize_mobile_ads()


func _on_consent_form_dismissed(_err: FormError) -> void:
	_initialize_mobile_ads()


func _initialize_mobile_ads() -> void:
	if _initialized:
		return
	var on_init := OnInitializationCompleteListener.new()
	on_init.on_initialization_complete = func(_status: InitializationStatus) -> void:
		_initialized = true
		preload_rewarded_ad()
	var req_cfg := RequestConfiguration.new()
	MobileAds.set_request_configuration(req_cfg)
	MobileAds.initialize(on_init)


func preload_rewarded_ad() -> void:
	if not is_native_mobile_enabled() or _loading_rewarded or _rewarded_ad != null:
		return
	_loading_rewarded = true
	var unit_id := AD_REWARDS.active_rewarded_unit_id(OS.is_debug_build())
	RewardedAdLoader.new().load(unit_id, AdRequest.new(), _load_callback)


func show_rewarded(offer_id: String, on_earned: Callable, on_closed: Callable = Callable()) -> bool:
	if not is_native_mobile_enabled():
		return false
	_pending_offer_id = offer_id
	_pending_on_earned = on_earned
	_pending_on_closed = on_closed
	_earned_this_show = false
	if _rewarded_ad != null:
		_present_loaded_ad()
		return true
	# Not preloaded yet: show brief loading modal and auto-show as soon as load succeeds
	_waiting_to_show_on_load = true
	_show_loading_overlay("正在載入激勵廣告，請稍候…")
	if not _initialized:
		_initialize_mobile_ads()
	preload_rewarded_ad()
	return true


func _present_loaded_ad() -> void:
	if _rewarded_ad == null:
		return
	_waiting_to_show_on_load = false
	_hide_loading_overlay()
	_set_audio_paused(true)
	_rewarded_ad.full_screen_content_callback = _content_callback
	_rewarded_ad.show(_reward_listener)


func _on_ad_loaded(ad: RewardedAd) -> void:
	_loading_rewarded = false
	_rewarded_ad = ad
	if _waiting_to_show_on_load:
		_present_loaded_ad()


func _on_ad_failed_to_load(_err: LoadAdError) -> void:
	_loading_rewarded = false
	if _waiting_to_show_on_load:
		_waiting_to_show_on_load = false
		_hide_loading_overlay()
		_set_audio_paused(false)
		_show_notice("目前暫無可用廣告，請確認網路連線後稍後再試。")
		if _pending_on_closed.is_valid():
			_pending_on_closed.call()
		_clear_pending()
	# Retry preload quietly in background after 12 seconds
	if is_inside_tree():
		get_tree().create_timer(12.0, true).timeout.connect(preload_rewarded_ad)


func _on_user_earned_reward(_item: RewardedItem) -> void:
	_earned_this_show = true
	var oid := _pending_offer_id
	var cb := _pending_on_earned
	if cb.is_valid():
		cb.call(oid)


func _on_ad_dismissed() -> void:
	_set_audio_paused(false)
	_destroy_ad()
	if _pending_on_closed.is_valid():
		_pending_on_closed.call()
	_clear_pending()
	preload_rewarded_ad()


func _on_ad_failed_to_show(_err: AdError) -> void:
	_set_audio_paused(false)
	_destroy_ad()
	_show_notice("廣告播放失敗，正在重新載入，請稍後再試。")
	if _pending_on_closed.is_valid():
		_pending_on_closed.call()
	_clear_pending()
	preload_rewarded_ad()


func _destroy_ad() -> void:
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null


func _clear_pending() -> void:
	_pending_offer_id = ""
	_pending_on_earned = Callable()
	_pending_on_closed = Callable()


func _set_audio_paused(paused: bool) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("set_ad_audio_paused"):
		am.call("set_ad_audio_paused", paused)


func _show_loading_overlay(msg: String) -> void:
	_hide_loading_overlay()
	if not is_inside_tree():
		return
	var ov := CanvasLayer.new()
	ov.name = "AdMobLoadingOverlay"
	ov.layer = 63
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.02, 0.05, 0.78)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(center)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.11, 0.20, 0.96)
	st.border_color = Color("ffcf5c")
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 20
	st.content_margin_right = 20
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color("ffe38a"))
	vb.add_child(lbl)
	var cancel_btn := Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(140.0, 42.0)
	cancel_btn.pressed.connect(func():
		_waiting_to_show_on_load = false
		_hide_loading_overlay()
		if _pending_on_closed.is_valid():
			_pending_on_closed.call()
		_clear_pending())
	vb.add_child(cancel_btn)
	get_tree().root.add_child(ov)
	_loading_overlay = ov


func _hide_loading_overlay() -> void:
	if _loading_overlay != null and is_instance_valid(_loading_overlay):
		_loading_overlay.queue_free()
	_loading_overlay = null


func _show_notice(msg: String) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("queue_toast"):
		gm.call("queue_toast", msg)
