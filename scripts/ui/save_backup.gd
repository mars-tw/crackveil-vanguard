extends CanvasLayer

## 設定裡的「存檔備份」：把進度存一份到雲端，換手機或重灌時拿回來。
const Account := preload("res://scripts/services/backup_account.gd")
const Shelf := preload("res://scripts/services/save_shelf.gd")
const Mobile := preload("res://scripts/services/mobile_tuning.gd")
const PRIVACY := "https://mars-tw.github.io/crackveil-vanguard/privacy.html"
const SUPPORT := "https://mars-tw.github.io/crackveil-vanguard/support.html"
const TEAL := Color("7ce9df")
const GOLD := Color("ffdc87")
const INK := Color("eff6ff")
const MUTED := Color("b4cfe0")
const TITLES := {"home": "存檔備份", "code": "拿回舊手機的進度", "upload": "備份這台的進度", "download": "拿回雲端的進度", "revoke": "取消其他手機", "leave": "這台不再備份", "erase": "刪除雲端資料", "shelf": "換回這台之前的進度", "swap": "換回這一份"}
var account := Account.new()
var page := "home"
var code_text := ""
var note := ""
var base: ColorRect
var col: VBoxContainer
var title: Label
var back: Button
var scr: ScrollContainer
var footer: HBoxContainer
var seen_revision := 0
var chosen := ""
var compact := false
var _repaint := false


static func present(tree: SceneTree, first_page := "home") -> void:
	if tree.root.has_node("SaveBackup"):
		return
	var view: CanvasLayer = load("res://scripts/ui/save_backup.gd").new()
	view.name = "SaveBackup"
	view.page = first_page
	tree.root.add_child(view)


func _ready() -> void:
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(account)
	account.changed.connect(_account_changed)
	CloudSync.changed.connect(_refresh)
	CloudSync.paired.connect(_paired)
	base = ColorRect.new()
	base.color = Color("08162c")
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(base)
	var frame := VBoxContainer.new()
	frame.name = "SafeFrame"
	frame.add_theme_constant_override("separation", 8)
	base.add_child(frame)
	var head := HBoxContainer.new()
	frame.add_child(head)
	back = _button(head, "返回", _back)
	back.name = "BackupBack"
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size = Vector2(86, 48)
	title = _label(head, "", 21, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scr = ScrollContainer.new()
	scr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scr.follow_focus = true
	frame.add_child(scr)
	col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	scr.add_child(col)
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	frame.add_child(footer)
	get_viewport().size_changed.connect(_layout)
	_layout()
	if account.token != "":
		CloudSync.check_cloud()


func _layout() -> void:
	var size := Mobile.apply_web_canvas_scale(self, get_viewport().get_visible_rect().size, base)
	var inset := Mobile.safe_insets(size)
	var pad := maxf(10.0, (size.x - 720.0) * 0.5)
	var frame := base.get_node("SafeFrame") as Control
	frame.position = Vector2(maxf(pad, inset.left + 8), inset.top + 8)
	frame.size = size - frame.position - Vector2(maxf(pad, inset.right + 8), inset.bottom + 10)
	compact = frame.size.y < 455
	_refresh()


func _refresh() -> void:
	if not _repaint and is_inside_tree():
		_repaint = true
		_paint.call_deferred()


func _account_changed() -> void:
	if not account.busy and account.error == "":
		if account.token != "" and CloudSync.revision < 0:
			CloudSync.check_cloud()
		elif account.token == "" and page in ["erase", "leave"]:
			note = "雲端的資料都刪掉了。" if page == "erase" else "這台手機不會再備份了，遊戲進度還在。"
			page = "home"
	_refresh()


func _paired() -> void:
	code_text = ""
	account.reload()
	_open("home")


func _label(parent: Control, text: String, px: int = 16, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _skin(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(11)
	style.set_content_margin_all(8)
	return style


func _button(parent: Control, text: String, action: Callable, main := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 48 if compact else 54
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 17)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var color := Color("ffc96c") if main else Color("1b395a")
		if state == "pressed":
			color = Color("93c8ed")
		elif state == "disabled":
			color = Color("23334a")
		button.add_theme_stylebox_override(state, _skin(color))
		button.add_theme_color_override("font_" + state + "_color", Color("0b2137") if (main or state == "pressed") and state != "disabled" else INK)
	button.add_theme_color_override("font_color", Color("08162c") if main else INK)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _open(next: String) -> void:
	page = next
	code_text = ""
	note = ""
	account.error = ""
	scr.scroll_vertical = 0
	_refresh()


func _back() -> void:
	if account.busy or CloudSync.busy:
		return
	if page == "home":
		queue_free()
	else:
		_open("home")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


func _paint() -> void:
	_repaint = false
	for parent in [col, footer]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	var working := account.busy or CloudSync.busy
	back.disabled = working
	title.text = TITLES[page]
	if account.error != "":
		_label(col, account.error, 16, Color("ffa88e"))
	if note != "":
		_label(col, note, 16, GOLD)
	if working:
		_label(col, "處理中，請等一下…", 18, MUTED)
		return
	match page:
		"home":
			if account.token == "":
				_start_page()
			else:
				_home_page()
		"code":
			_code_page()
		"shelf":
			_shelf_page()
		_:
			_confirm_page()


func _start_page() -> void:
	_label(col, "把遊戲進度存一份到雲端，換手機、重灌都拿得回來。", 19, INK)
	_label(col, "會備份關卡、角色、裝備、寵物、抽到的東西和設定。上傳前會先加密，不需要你的名字、電話或信箱。", 15, MUTED)
	_label(col, "超過 90 天沒有連上網路打開遊戲，雲端那份會自動清掉。", 15, MUTED)
	_button(col, "開始備份", account.create, true).name = "BackupStart"
	_button(col, "拿回舊手機的進度", _open.bind("code")).name = "BackupClaim"
	_shelf_button()
	_button(col, "隱私說明", func() -> void: OS.shell_open(PRIVACY)).name = "BackupPrivacy"


## 這台手機自己留的副本，不用連網路。
func _shelf_button() -> void:
	if not Shelf.copies().is_empty():
		_button(col, "換回這台之前的進度", _open.bind("shelf")).name = "BackupShelf"


func _shelf_page() -> void:
	_label(col, "每次打開遊戲，手機都會先留一份進度。覺得東西不對勁，可以換回之前那一份，不用連網路。", 16)
	var offset := int(Time.get_time_zone_from_system().bias) * 60
	for copy in Shelf.copies():
		var line: String = Time.get_datetime_string_from_unix_time(int(copy.at) + offset, true).left(16) + "　" + Shelf.summary(copy.path)
		_button(col, line, _pick_copy.bind(copy.path))


func _pick_copy(path: String) -> void:
	chosen = path
	_open("swap")


func _home_page() -> void:
	var info: Dictionary = CloudSync.info
	var revision: int = CloudSync.revision
	var differs: bool = CloudSync.conflict or (revision > 0 and int(info.get("rev", 0)) != revision)
	if CloudSync.gone:
		_label(col, "雲端已經沒有這台手機的備份了，超過 90 天沒上網會自動清掉。手機裡的進度還在。", 17, GOLD)
		_button(col, "重新開始備份", _start_over, true)
		_button(col, "拿回舊手機的進度", _start_over.bind(true))
	elif revision < 0:
		_label(col, CloudSync.note if CloudSync.note != "" else "還沒連上雲端。", 17, GOLD)
		_button(col, "再連一次", CloudSync.check_cloud.bind(false), true)
	else:
		_label(col, "雲端還沒有備份，按下面的按鈕存第一份。" if revision == 0 else "雲端那份和這台手機不一樣，選一份來用。" if differs else "備份是最新的。", 19, GOLD if revision == 0 or differs else TEAL)
		if CloudSync.remote_time > 0:
			var offset := int(Time.get_time_zone_from_system().bias) * 60
			_label(col, "上次備份　" + Time.get_datetime_string_from_unix_time(int(CloudSync.remote_time / 1000.0) + offset, true).left(16), 15, MUTED)
		if CloudSync.note != "":
			_label(col, CloudSync.note, 15, MUTED)
		_button(col, "備份這台的進度", _confirm.bind("upload"), not differs).name = "BackupUpload"
		if revision > 0:
			_button(col, "拿回雲端的進度", _confirm.bind("download"), differs).name = "BackupDownload"
		if revision > 0 and not info.is_empty() and not differs:
			var auto_on := bool(info.get("auto", false))
			_button(col, "自動備份：" + ("開" if auto_on else "關"), CloudSync.set_auto.bind(not auto_on)).name = "BackupAuto"
			_label(col, "打開後，回到首頁就會自動備份。", 14, MUTED)
			if CloudSync.pair_code != "":
				_label(col, "換機碼　" + CloudSync.pair_code, 18, TEAL)
				_button(col, "複製換機碼", _copy_code)
			else:
				_button(col, "要換手機：產生換機碼", CloudSync.create_pair).name = "BackupPair"
	_shelf_button()
	if bool(info.get("primary", true)):
		if revision > 0 and not info.is_empty():
			_button(col, "取消其他手機的使用權", _open.bind("revoke"))
	else:
		_button(col, "這台不再備份", _open.bind("leave"))
	_button(col, "隱私說明", func() -> void: OS.shell_open(PRIVACY)).name = "BackupPrivacy"
	_button(col, "聯絡我們", func() -> void: OS.shell_open(SUPPORT))
	if bool(info.get("primary", true)):
		_button(col, "刪除雲端資料", _open.bind("erase")).name = "BackupErase"


func _start_over(with_code := false) -> void:
	account.forget()
	CloudSync.gone = false
	if with_code:
		_open("code")
	else:
		account.create()


func _copy_code() -> void:
	DisplayServer.clipboard_set(CloudSync.pair_code)
	note = "複製好了，只能在你自己的新手機上用。"
	_refresh()


func _code_page() -> void:
	_label(col, "在舊手機打開「設定 → 存檔備份」，先按「備份這台的進度」，再按「產生換機碼」。把那串 24 碼輸入在這裡。")
	_label(col, "舊手機還是 1.2.9 以前的版本：連線戰場 → 存檔與戰績，先按「上傳本機」，再按「產生新裝置配對碼」。那串 24 碼一樣能用。", 15, MUTED)
	var line := LineEdit.new()
	line.name = "BackupCode"
	line.placeholder_text = "輸入 24 碼換機碼"
	line.text = code_text
	line.max_length = 32
	line.custom_minimum_size.y = 52
	line.text_changed.connect(func(value: String) -> void: code_text = value)
	col.add_child(line)
	_button(col, "連上那份備份", func() -> void: CloudSync.claim(code_text), true)
	_label(col, "連上之後，再按「拿回雲端的進度」，這台手機才會換過去。", 15, MUTED)
	if CloudSync.note != "":
		_label(col, CloudSync.note, 15, GOLD)


func _confirm(action: String) -> void:
	seen_revision = CloudSync.revision
	_open(action)


func _confirm_page() -> void:
	_label(col, {
		"upload": "雲端那份會換成這台手機現在的進度。另一台手機也有玩的話，先確定你要留的是這一台的。",
		"download": "這台手機的進度會換成雲端那份。這台還沒備份的部分會不見。",
		"revoke": "其他手機要重新輸入換機碼才能再用這份備份。雲端的備份不會動。",
		"leave": "這台手機會停止備份。手機裡的遊戲進度和雲端那份都不會動。",
		"swap": "遊戲會換回這一份：\n%s\n\n現在的進度會先留起來，換錯了可以再換回來。" % Shelf.summary(chosen),
		"erase": "雲端的備份，還有以前的線上紀錄，全部都會刪掉，刪了就找不回來。這台手機裡的遊戲進度不會動。"}[page], 18)
	_button(footer, "取消", _open.bind("home"))
	_button(footer, "刪除" if page == "erase" else "確定", _apply, true).name = "BackupConfirm"


func _apply() -> void:
	match page:
		"upload":
			_open("home")
			CloudSync.upload(seen_revision)
		"download":
			_open("home")
			CloudSync.download(seen_revision)
		"revoke":
			_open("home")
			CloudSync.revoke()
		"swap":
			var done := not GameManager.game_running and Shelf.bring_back(chosen)
			if done:
				CloudSync.adopt_files()
			_open("home")
			note = "換好了。" if done else "這次沒有換成功，現在的進度沒有動。"
		"leave":
			account.forget()
		"erase":
			account.erase()
