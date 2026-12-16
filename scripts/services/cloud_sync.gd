extends Node
# The login bearer and the local encryption key are distinct. Pairing transfers
# only the save key, sealed under a one-time random code, never the primary login.
signal changed
signal paired
signal restored
const Vault := preload("res://scripts/services/complete_save.gd")
const HOST := "https://crackveil-live.digimkt.workers.dev"
const KEY := "user://crackveil-online-v1.dat"
const META := "user://rift-sync-v1.json"
var info: Dictionary = {}
var busy := false
var note := ""
var pair_code := ""
var pair_until := 0
var revision := -1
var remote_time := 0
var conflict := false
var waiting := 2.0
var _away_from_menu := false
var _app_paused := false
var _tx: HTTPRequest
var _op := ""
var _secret := ""
var _sent_hash := ""
var _auto := false
var _identity := ""
var _remote_hash := ""
var _local_hash := ""

func _ready() -> void:
	_tx = HTTPRequest.new()
	_tx.timeout = 22.0
	_tx.max_redirects = 0
	_tx.body_size_limit = 1450000
	add_child(_tx)
	_tx.request_completed.connect(_response)
	_reload()
	MetaProgress.progress_changed.connect(_changed_locally)
	PlayerSettings.settings_changed.connect(_changed_locally)
	AudioManager.settings_changed.connect(_changed_locally)

func _changed_locally() -> void:
	if info.get("auto",false) and not conflict:
		waiting=minf(waiting,3.0)

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_PAUSED:
		_app_paused=true
	elif what==NOTIFICATION_APPLICATION_RESUMED:
		_app_paused=false
		waiting=minf(waiting,1.0)

func _reload() -> void:
	_identity = FileAccess.get_file_as_string(KEY).strip_edges() if FileAccess.file_exists(KEY) else ""
	info={}
	if FileAccess.file_exists(META):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(META))
		if d is Dictionary and d.get("device","")==_identity.sha256_text() and str(d.get("secret","")).length()==64:
			info=d

func _remember() -> bool:
	info.device = _identity.sha256_text()
	return Vault.put(META,JSON.stringify(info).to_utf8_buffer())

func clear_binding() -> void:
	info.clear()
	if FileAccess.file_exists(META):
		DirAccess.remove_absolute(META)
	_identity=""
	pair_code=""
	pair_until=0
	revision=-1
	conflict=false
	note=""

func _process(delta: float) -> void:
	if not pair_code.is_empty() and pair_until<=Time.get_ticks_msec():
		pair_code=""
		changed.emit()
	if info.get("auto",false)!=true or conflict or _app_paused:
		return
	if GameManager.game_running or get_tree().current_scene==null or get_tree().current_scene.scene_file_path!="res://scenes/ui/MainMenu.tscn" or get_tree().root.has_node("OnlineLobby"):
		_away_from_menu=true
		return
	if busy:
		return
	if _away_from_menu:
		_away_from_menu=false
		waiting=minf(waiting,1.5)
	waiting-=delta
	if waiting<=0:
		waiting=40.0
		check_cloud(true)

func _show(value: String) -> void:
	busy=false
	note=value
	changed.emit()

func _send(op: String, data: Dictionary={}, method: int=HTTPClient.METHOD_POST) -> void:
	if busy:
		return
	if _identity=="" and op!="pair/claim":
		_show("請先連線。")
		return
	var headers:=PackedStringArray(["Content-Type: application/json"])
	if op!="pair/claim":
		headers.append("Authorization: Bearer "+_identity)
	var body:=JSON.stringify(data) if method==HTTPClient.METHOD_POST else ""
	_op=op
	busy=true
	note="正在同步…"
	changed.emit()
	if _tx.request(HOST+"/v2/"+op,headers,method,body)!=OK:
		_show("無法連線，本機進度保留。")

func check_cloud(auto_mode:=false) -> void:
	if busy:
		return
	_reload()
	_auto=auto_mode
	_send("head",{},HTTPClient.METHOD_GET)

func _snapshot() -> PackedByteArray:
	if GameManager.game_running or FileAccess.file_exists("user://veil_echo.cfg.r3-journal"):
		return PackedByteArray()
	if not FileAccess.file_exists("user://campaign.cfg") or GameManager.wallet_dirty:
		if not GameManager._save_campaign():
			return PackedByteArray()
	if not FileAccess.file_exists("user://veil_echo.cfg") and not MetaProgress.save_progress():
		return PackedByteArray()
	return Vault.capture()

func upload(override_revision: int=-1) -> void:
	if busy or revision<0:
		return
	if revision>0 and info.is_empty():
		_show("這台裝置沒有此進度的金鑰，請由原裝置配對。")
		return
	if override_revision<0 and revision!=int(info.get("rev",0)):
		conflict=true
		_show("雲端已有新版，請先選擇要保留哪一份。")
		return
	var raw:=_snapshot()
	if raw.is_empty() or Vault.unpack(raw).is_empty():
		_show("存檔尚未就緒，請先回到主畫面。")
		return
	if info.is_empty():
		info={"secret":Crypto.new().generate_random_bytes(32).hex_encode(),"rev":0,"hash":"","auto":false,"primary":true}
		if not _remember():
			info={}
			_show("裝置無法保存金鑰，已停止上傳。")
			return
	var data:=Vault.seal(raw,info.secret)
	if data.is_empty() or data.length()>1400000:
		_show("存檔超出同步上限，已保留本機檔。")
		return
	_sent_hash=Vault.sha(raw).hex_encode()
	_send("save",{"base":override_revision if override_revision>=0 else int(info.rev),"blob":data,"digest":data.sha256_text()})

func download(expected: int) -> void:
	if busy or expected<=0 or info.is_empty() or GameManager.game_running:
		return
	_local_hash=Vault.sha(Vault.capture()).hex_encode()
	_remote_hash=str(expected)
	_send("save",{},HTTPClient.METHOD_GET)
	_op="download"

func set_auto(on: bool) -> void:
	if info.is_empty() or busy:
		return
	info.auto=on
	if on:
		waiting=1.5
	if not _remember():
		info.auto=not on
		_show("裝置無法保存設定。")
		return
	_show("回到主畫面後自動比對進度。" if on else "改為手動同步。")

func create_pair() -> void:
	if info.is_empty() or revision<=0 or busy or conflict:
		return
	_secret=Crypto.new().generate_random_bytes(12).hex_encode().to_upper()
	var sealed:=Vault.seal(str(info.secret).to_utf8_buffer(),_secret)
	_send("pair",{"proof":Vault.key("pair",_secret).hex_encode(),"sealed":sealed})

func claim(code: String) -> void:
	if busy or FileAccess.file_exists(KEY):
		_show("這台裝置已有登入代號，未更換帳號。")
		return
	var normalized:=code.strip_edges().replace(" ","").replace("-","").to_upper()
	if normalized.length()!=24 or not normalized.is_valid_hex_number(false):
		_show("請輸入原裝置的 24 碼配對碼。")
		return
	_secret=normalized
	_send("pair/claim",{"proof":Vault.key("pair",_secret).hex_encode()})

func revoke() -> void:
	if info.get("primary",false):
		_send("revoke")

func _response(status: int, http: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
	busy=false
	var obj: Variant=JSON.parse_string(bytes.get_string_from_utf8()) if status==HTTPRequest.RESULT_SUCCESS and not bytes.is_empty() else null
	if not obj is Dictionary:
		_show("連線中斷，本機進度不變。")
		return
	if http==409 and obj.has("rev"):
		revision=int(obj.rev)
		conflict=true
		remote_time=int(obj.saved)
		_show("另一台裝置先存檔了，請選擇進度。")
		return
	if http!=200:
		_secret=""
		if http==401 and not info.get("primary",true):
			info.auto=false
			_remember()
		_show(str({"expired":"配對碼已使用或逾時。","device_limit":"配對裝置已滿，請用原裝置解除其他連線。","auth":"請重新登入或配對。","slow_down":"請稍後再試。"}.get(obj.get("error",""),"同步未完成，本機進度不變。")))
		return
	if _op=="pair":
		pair_code=_secret
		pair_until=Time.get_ticks_msec()+600000
		_secret=""
		_show("10 分鐘內有效，只能使用一次。請勿傳給他人。")
		return
	if _op=="revoke":
		pair_code=""
		_show("已解除其他裝置的存取。")
		return
	if _op=="pair/claim":
		var secret:=Vault.unseal(str(obj.sealed),_secret).get_string_from_utf8()
		_secret=""
		if secret.length()!=64 or not secret.is_valid_hex_number(false):
			_show("配對驗證未通過，請重試。")
			return
		_identity=str(obj.token)
		info={"secret":secret,"rev":0,"hash":"","auto":false,"primary":false}
		if not _remember() or not Vault.put(KEY,_identity.to_utf8_buffer()):
			_show("無法儲存配對，請檢查裝置空間。")
			return
		paired.emit()
		check_cloud()
		return
	var old:=int(info.get("rev",0))
	revision=int(obj.get("rev",0))
	remote_time=int(obj.get("saved",0))
	if _op=="head":
		conflict=revision!=old
		if _auto and not GameManager.game_running:
			var raw:=_snapshot()
			if not raw.is_empty():
				var dirty:=Vault.sha(raw).hex_encode()!=str(info.get("hash",""))
				if not conflict and dirty:
					upload()
					return
				if conflict and not dirty and revision>old and not get_tree().root.has_node("OnlineLobby"):
					download(revision)
					return
		_show("雲端和本機版本不同，請選擇進度。" if conflict else ("還沒有雲端存檔。" if revision==0 else "已連線。"))
		return
	if _op=="download":
		if GameManager.game_running or _remote_hash!=str(revision) or _local_hash!=Vault.sha(Vault.capture()).hex_encode():
			conflict=true
			_show("進度有變動，已停止套用。")
			return
		var blob:=str(obj.get("blob",""))
		if blob.sha256_text()!=obj.get("digest",""):
			_show("下載資料不完整，請重試。")
			return
		var raw:=Vault.unseal(blob,str(info.secret))
		if not Vault.install(raw):
			_show("存檔驗證或寫入失敗，未套用雲端版本。")
			return
		_sent_hash=Vault.sha(raw).hex_encode()
		GameManager._load_campaign()
		GameManager.gold=GameManager.wallet_gold
		MetaProgress.load_progress()
		AchievementProgress.load_progress()
		PlayerSettings.load_settings()
		AudioManager._load_settings()
		AudioManager._apply_bus_settings()
		preload("res://scripts/services/first_run_flags.gd")._loaded_path=""
		GameManager.ensure_unlocked_selected_stage()
		MetaProgress.progress_changed.emit()
		restored.emit()
	if _op in ["save","download"]:
		info.hash=_sent_hash
		info.rev=revision
		conflict=false
		if not _remember():
			conflict=true
			_show("雲端資訊已變動，請重新檢查版本。")
			return
		_show("已套用完整存檔。" if _op=="download" else "完整存檔已上傳。")
