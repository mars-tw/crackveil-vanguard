extends SceneTree
const RELEASE_VERSION := preload("res://scripts/debug/release_version_contract.gd")

## R93：廣告隱私設定入口與同意流程時機。
## - 設定頁「廣告隱私設定」只有在手機原生版、且 UMP 回報 REQUIRED 時才顯示；網頁版與不需要時隱藏。
## - 按鈕高度 ≥ 44px，釘在設定面板底部：直向、橫向、小手機、桌機、矮筆電都在畫面內、不用捲動、不壓到其他元件。
## - 按下會呼叫外掛的 show privacy options form（測試用替身記錄呼叫），關閉後重新讀取狀態。
## - 同意流程（含 iOS ATT）不會在啟動瞬間開始：要等畫面畫出、延遲結束、App 在前景。

const MOBILE_TUNING := preload("res://scripts/services/mobile_tuning.gd")
# main_menu.gd 用到 autoload 名稱；--script 模式編譯時 autoload 還沒註冊，所以執行時才 load。
const MAIN_MENU_PATH := "res://scripts/ui/main_menu.gd"
const ADMOB_SERVICE := preload("res://scripts/autoload/admob_service.gd")
const STATUS_UNKNOWN := ConsentInformation.PrivacyOptionsRequirementStatus.UNKNOWN
const STATUS_NOT_REQUIRED := ConsentInformation.PrivacyOptionsRequirementStatus.NOT_REQUIRED
const STATUS_REQUIRED := ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED
const PHONE_HINTS := {"mobile_os": false, "ua_mobile": true, "ua_phone": true, "ua_tablet": false, "touch_available": true, "primary_coarse": true, "mouse_available": false}
const DESKTOP_HINTS := {"mobile_os": false, "ua_mobile": false, "ua_phone": false, "ua_tablet": false, "touch_available": false, "primary_coarse": false, "mouse_available": true}
const VIEWS := [
	{"name": "phone portrait 390x844", "size": Vector2(390.0, 844.0), "phone": true},
	{"name": "phone landscape 844x390", "size": Vector2(844.0, 390.0), "phone": true},
	{"name": "small phone 320x568", "size": Vector2(320.0, 568.0), "phone": true},
	{"name": "small phone landscape 568x320", "size": Vector2(568.0, 320.0), "phone": true},
	{"name": "desktop 1280x720", "size": Vector2(1280.0, 720.0), "phone": false},
	{"name": "short laptop 1366x600", "size": Vector2(1366.0, 600.0), "phone": false},
]

var checks := 0
var failures: Array[String] = []
var report: Array = []
var main_menu_script: GDScript


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(90.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _run() -> void:
	main_menu_script = load(MAIN_MENU_PATH)
	_check(main_menu_script != null and main_menu_script.can_instantiate(), "main menu script compiles")
	_check(RELEASE_VERSION.is_consistent(), RELEASE_VERSION.label())
	var ads: Node = root.get_node_or_null("AdMobService")
	_check(ads != null, "AdMobService autoload exists")
	if ads == null:
		_finish()
		return

	# 1. 顯示條件真值表
	_check(ADMOB_SERVICE.should_show_privacy_options(true, STATUS_REQUIRED), "native + REQUIRED shows the privacy button")
	_check(not ADMOB_SERVICE.should_show_privacy_options(true, STATUS_NOT_REQUIRED), "native + NOT_REQUIRED hides the privacy button")
	_check(not ADMOB_SERVICE.should_show_privacy_options(true, STATUS_UNKNOWN), "native + UNKNOWN (before UMP answers) hides the privacy button")
	_check(not ADMOB_SERVICE.should_show_privacy_options(false, STATUS_REQUIRED), "web/desktop never shows the privacy button, even if REQUIRED")
	_check(not ADMOB_SERVICE.should_show_privacy_options(false, STATUS_NOT_REQUIRED), "web/desktop + NOT_REQUIRED hides the privacy button")

	# 服務自己的列舉常數要和外掛一致（服務為了網頁版不載入外掛，不能直接引用外掛類別）
	_check(ADMOB_SERVICE.PRIVACY_OPTIONS_REQUIRED == STATUS_REQUIRED and ADMOB_SERVICE.PRIVACY_OPTIONS_NOT_REQUIRED == STATUS_NOT_REQUIRED and ADMOB_SERVICE.PRIVACY_OPTIONS_UNKNOWN == STATUS_UNKNOWN, "service privacy-option constants match the plugin enum")
	_check(ADMOB_SERVICE.CONSENT_STATUS_REQUIRED == ConsentInformation.ConsentStatus.REQUIRED, "service consent-status constant matches the plugin enum")
	var service_source := ""
	for line in FileAccess.get_file_as_string("res://scripts/autoload/admob_service.gd").split("
"):
		var code := line.get_slice("#", 0)
		service_source += code + "
"
	var bare_refs: Array[String] = []
	for name in ["UserMessagingPlatform.", "ConsentInformation.", "MobileAds.", ": RewardedAd", "RewardedAdLoader.new", ": FormError", "ConsentRequestParameters.new"]:
		if service_source.contains(name):
			bare_refs.append(name)
	_check(bare_refs.is_empty(), "the service never names AdMob plugin classes directly, so the Web build does not load the plugin " + str(bare_refs))
	# 外掛 API 改用 load() 取得後，靜態變數與靜態函式要照樣能呼叫（桌機上外掛單例不存在，呼叫是空操作）
	var ump: Script = ads._ump()
	_check(ump != null and ump.consent_information != null and ump.consent_information.has_method("update"), "UMP consent_information is reachable through the lazily loaded script")
	ump.load_consent_form(func(_form) -> void: pass, func(_err) -> void: pass)
	ump.show_privacy_options_form(func(_err) -> void: pass)
	_check(ads._admob("api/listeners/OnInitializationCompleteListener").new() != null and ads._admob("api/core/AdRequest").new() != null, "AdMob API scripts load on demand")

	# 2. 這台 headless 桌機不是原生手機：服務照實回報不需要，也不會去開表單
	ads.debug_clear_privacy_simulation()
	_check(not ads.is_native_mobile_enabled(), "headless desktop is not treated as native mobile")
	_check(not ads.is_privacy_options_required(), "real platform here (not native) reports no privacy options")
	_check(not ads.open_privacy_options(), "open_privacy_options refuses when the button would be hidden")

	# 3. 同意流程不會在啟動瞬間開始
	await _check_consent_timing(ads)

	# 4. 設定頁按鈕：各視口的顯示條件、尺寸與版面
	for view in VIEWS:
		await _check_menu(ads, view)

	ads.debug_clear_privacy_simulation()
	MOBILE_TUNING.set_device_hints_override_for_tests()
	_finish()


func _check_consent_timing(ads: Node) -> void:
	var source := FileAccess.get_file_as_string("res://scripts/autoload/admob_service.gd")
	var ready_body := source.get_slice("func _ready() -> void:", 1).get_slice("\nfunc ", 0)
	_check(not ready_body.contains("_try_start_consent") and not ready_body.contains("consent_information.update"), "_ready never starts UMP/ATT directly")
	_check(source.contains("await RenderingServer.frame_post_draw") and source.contains("CONSENT_START_DELAY_SEC"), "consent waits for drawn frames plus a delay")
	_check(float(ADMOB_SERVICE.CONSENT_START_DELAY_SEC) >= 1.0, "consent start delay is at least one second")
	var initialize_body := source.get_slice("func _initialize_mobile_ads() -> void:", 1).get_slice("\nfunc ", 0)
	_check(source.get_slice("func _finish_consent() -> void:", 1).get_slice("\nfunc ", 0).contains("_initialize_mobile_ads()"), "ads initialise only after the consent flow finishes")
	_check(not initialize_body.contains("consent"), "ads initialisation does not restart consent")
	_check(source.get_slice("func preload_rewarded_ad() -> void:", 1).get_slice("\nfunc ", 0).contains("not _initialized"), "rewarded ads are not requested before initialisation")
	# 拒絕或表單失敗都要照常初始化（照樣發獎勵）
	for callback in ["_on_consent_update_failure", "_on_consent_form_failed", "_on_consent_form_dismissed"]:
		_check(source.get_slice("func " + callback, 1).get_slice("\nfunc ", 0).contains("_finish_consent()"), callback + " still finishes consent and initialises ads")

	# 狀態機：延遲未到、App 在背景都不開始；回到前景才開始
	ads._consent_state = ADMOB_SERVICE.CONSENT_WAITING
	ads._consent_delay_done = false
	ads._try_start_consent()
	_check(ads.get_consent_state() == ADMOB_SERVICE.CONSENT_WAITING, "consent does not start before the visible-frame delay")
	ads._consent_delay_done = true
	ads.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ads._try_start_consent()
	_check(ads.get_consent_state() == ADMOB_SERVICE.CONSENT_WAITING, "consent does not start while the app is in the background")
	ads.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await process_frame
	await process_frame
	_check(ads.get_consent_state() == ADMOB_SERVICE.CONSENT_RUNNING, "consent starts once the app is back in the foreground")
	ads._consent_state = ADMOB_SERVICE.CONSENT_IDLE
	ads._consent_delay_done = false


func _check_menu(ads: Node, view: Dictionary) -> void:
	var name: String = view["name"]
	var size: Vector2 = view["size"]
	MOBILE_TUNING.set_device_hints_override_for_tests(PHONE_HINTS if bool(view["phone"]) else DESKTOP_HINTS)
	ads.debug_clear_privacy_simulation()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.disable_3d = true
	root.add_child(viewport)
	var menu: Node = main_menu_script.new()
	viewport.add_child(menu)
	await process_frame
	await process_frame
	menu._show_panel("settings")
	await process_frame
	await process_frame
	var button: Button = menu.privacy_options_button
	_check(button != null and is_instance_valid(button), name + ": settings page builds the ad privacy button")
	if button == null:
		viewport.queue_free()
		return
	_check(button.text == "廣告隱私設定", name + ": button text is 廣告隱私設定")
	_check(not button.visible, name + ": hidden before UMP reports REQUIRED")

	ads.debug_simulate_privacy_options(false, STATUS_REQUIRED)
	await process_frame
	_check(not button.visible, name + ": hidden on web/desktop even when REQUIRED")
	ads.debug_simulate_privacy_options(true, STATUS_NOT_REQUIRED)
	await process_frame
	_check(not button.visible, name + ": hidden when UMP says NOT_REQUIRED")

	var calls := [0]
	var pending_dismiss: Array = []
	ads.debug_simulate_privacy_options(true, STATUS_REQUIRED, func(on_dismissed: Callable) -> void:
		calls[0] += 1
		pending_dismiss.append(on_dismissed))
	await process_frame
	await process_frame
	await process_frame
	_check(button.visible, name + ": shown on native mobile when UMP says REQUIRED")
	_check_button_layout(menu, button, name)

	button.pressed.emit()
	await process_frame
	_check(calls[0] == 1, name + ": pressing opens the UMP privacy options form once")
	button.pressed.emit()
	await process_frame
	_check(calls[0] == 1, name + ": a second press while the form is open does not stack forms")
	if not pending_dismiss.is_empty():
		(pending_dismiss[0] as Callable).call(null)
	await process_frame
	_check(button.visible, name + ": still offered after the form closes while UMP keeps REQUIRED")
	button.pressed.emit()
	await process_frame
	_check(calls[0] == 2, name + ": can reopen the form after closing it")

	ads.debug_simulate_privacy_options(true, STATUS_NOT_REQUIRED)
	await process_frame
	_check(not button.visible, name + ": hides again when UMP no longer requires it")
	ads.debug_clear_privacy_simulation()
	viewport.queue_free()
	MOBILE_TUNING.set_device_hints_override_for_tests()
	await process_frame


func _check_button_layout(menu: Node, button: Button, name: String) -> void:
	var rect := button.get_global_rect()
	var bounds: Rect2 = (menu.root as Control).get_global_rect()
	var scroll_rect: Rect2 = (menu.side_scroll as Control).get_global_rect()
	var panel_rect: Rect2 = (menu.side_panel as Control).get_global_rect()
	_check(rect.size.y >= 44.0 and rect.size.x >= 44.0, name + ": touch target >= 44px " + str(rect.size))
	_check(bounds.grow(0.5).encloses(rect), name + ": inside the screen " + str(rect) + " in " + str(bounds))
	_check(panel_rect.grow(0.5).encloses(rect), name + ": inside the settings panel " + str(rect) + " in " + str(panel_rect))
	# 釘在面板底部、不在捲動區裡：不用捲動就按得到
	_check(not (menu.side_scroll as Control).is_ancestor_of(button), name + ": pinned outside the scrolling list (no scrolling needed)")
	_check(rect.position.y >= scroll_rect.end.y - 0.5, name + ": sits below the settings list, not on top of it " + str(rect) + " / " + str(scroll_rect))
	_check(scroll_rect.size.y >= 120.0, name + ": settings list keeps a usable height %.0f" % scroll_rect.size.y)
	var overlaps: Array[String] = []
	var inner := rect.grow(-0.5)
	for other in [menu.side_scroll, menu.side_title, menu.side_close_button, menu.side_footer_button]:
		if other is Control and (other as Control).is_visible_in_tree() and inner.intersects((other as Control).get_global_rect()):
			overlaps.append("%s %s" % [(other as Control).name, str((other as Control).get_global_rect())])
	var visible_list: Array[Control] = []
	_collect_visible_controls(menu.side_content as Control, button, visible_list)
	for other in visible_list:
		# 清單內容只在捲動區可見範圍內才算畫面上的元件
		var shown := other.get_global_rect().intersection(scroll_rect)
		if shown.has_area() and inner.intersects(shown):
			overlaps.append("%s %s" % [other.name, str(shown)])
	_check(overlaps.is_empty(), name + ": does not overlap other settings controls " + str(overlaps))
	report.append({"view": name, "button": [rect.position.x, rect.position.y, rect.size.x, rect.size.y], "list": [scroll_rect.position.x, scroll_rect.position.y, scroll_rect.size.x, scroll_rect.size.y], "panel": [panel_rect.position.x, panel_rect.position.y, panel_rect.size.x, panel_rect.size.y]})


func _collect_visible_controls(node: Control, skip: Control, out: Array[Control]) -> void:
	for child in node.get_children():
		if child == skip or not (child is Control):
			continue
		var control := child as Control
		if not control.is_visible_in_tree():
			continue
		if control is Container:
			_collect_visible_controls(control, skip, out)
		else:
			out.append(control)


func _finish() -> void:
	MOBILE_TUNING.set_device_hints_override_for_tests()
	print("R93_AD_PRIVACY_LAYOUT " + JSON.stringify(report))
	if failures.is_empty():
		print("R93_AD_PRIVACY_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R93_AD_PRIVACY_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
