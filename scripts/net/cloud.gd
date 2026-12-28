extends Node
## 將範例位址換成自己的相容服務後，才可啟用備份。
## 只有玩家自己按「開始備份」才會建立；沒按過就完全不連線。進度在手機上先加密，伺服器看不到內容。
signal changed
signal replaced                 # 換成雲端那份了，遊戲要重新讀檔
const Vault:=preload("res://scripts/net/vault.gd")
const KEY:="user://crackveil-online-v1.dat"
const META:="user://rift-sync-v1.json"
const SHELF:="user://before-cloud.bin"      # 換之前這台原本的那份
var host:="https://example.invalid"
var folder:="user://"
var info:Dictionary={}
var token:=""
var busy:=false
var note:=""
var pair_code:=""
var pair_until:=0
var revision:=-1
var remote_time:=0
var conflict:=false
var waiting:=2.0
var idle:Callable=func() -> bool:return true      # 現在能不能備份（在村子裡才行）
var _tx:=HTTPRequest.new()
var _op:=""
var _secret:=""
var _sent:=""
var _auto:=false
var _asked:=0
var _local:=""

var offline_slot:=false
func _ready() -> void:
	_tx.timeout=22.0
	_tx.max_redirects=0
	_tx.body_size_limit=1450000
	add_child(_tx)
	_tx.request_completed.connect(_response)
	if offline_slot:
		set_process(false)
		return
	Vault.recover(folder)      # 上次換到一半斷電，先復原
	reload()

func reload() -> void:
	token=FileAccess.get_file_as_string(KEY).strip_edges() if FileAccess.file_exists(KEY) else ""
	if token.length()!=64 or not token.is_valid_hex_number(false):token=""
	info={}
	if token!="" and FileAccess.file_exists(META):
		var d:Variant=JSON.parse_string(FileAccess.get_file_as_string(META))
		if d is Dictionary and d.get("device","")==token.sha256_text() and str(d.get("secret","")).length()==64:info=d

func _remember() -> bool:
	info.device=token.sha256_text()
	return Vault.put(META,JSON.stringify(info).to_utf8_buffer())

func _say(t:String) -> void:
	busy=false
	note=t
	changed.emit()

func touched() -> void:      # 進度有變：自動備份的人三秒後送
	if info.get("auto",false) and not conflict:waiting=minf(waiting,3.0)

func _process(dt:float) -> void:
	if pair_code!="" and pair_until<=Time.get_ticks_msec():
		pair_code=""
		changed.emit()
	if token=="" or info.get("auto",false)!=true or conflict or busy or not idle.call():return
	waiting-=dt
	if waiting<=0:
		waiting=40.0
		check(true)

func _send(op:String,data:={},method:=HTTPClient.METHOD_POST,v:="v2") -> void:
	if host=="https://example.invalid":
		_say("此版本未連接雲端服務，進度仍會存放在這台裝置。")
		return
	if busy:return
	var head:=PackedStringArray(["Content-Type: application/json"])
	if token!="":head.append("Authorization: Bearer "+token)
	_op=op
	busy=true
	note="正在連上雲端…"
	changed.emit()
	if _tx.request("%s/%s/%s"%[host,v,op],head,method,JSON.stringify(data) if method==HTTPClient.METHOD_POST else "")!=OK:_say("連不上，這台的進度還在。")

func start() -> void:
	if token=="":_send("enroll",{},HTTPClient.METHOD_POST,"v1")
	else:check()

func check(quiet:=false) -> void:
	_auto=quiet
	if token!="":_send("head",{},HTTPClient.METHOD_GET)

func upload(over:=-1) -> void:
	if busy or revision<0 or not idle.call():return
	if revision>0 and info.is_empty():
		_say("這份備份是另一台手機存的，請用那台產生換機碼，再到這台輸入。")
		return
	if over<0 and revision!=int(info.get("rev",0)):
		conflict=true
		_say("雲端那份比較新，先選要留哪一份。")
		return
	var raw:=Vault.capture(folder)
	if raw.is_empty() or Vault.unpack(raw).is_empty():
		_say("現在還不能備份，先回村子再試。")
		return
	if info.is_empty():
		info={"secret":Crypto.new().generate_random_bytes(32).hex_encode(),"rev":0,"hash":"","auto":true,"primary":true}
		if not _remember():
			info={}
			_say("手機空間不夠，這次沒有備份。")
			return
	var data:=Vault.seal(raw,info.secret)
	if data.is_empty() or data.length()>1400000:
		_say("進度檔太大，這次沒有備份，這台的進度還在。")
		return
	_sent=Vault.sha(raw).hex_encode()
	_send("save",{"base":over if over>=0 else int(info.rev),"blob":data,"digest":data.sha256_text()})

func download() -> void:
	if busy or revision<=0 or info.is_empty() or not idle.call():return
	_asked=revision
	_local=Vault.sha(Vault.capture(folder)).hex_encode()
	_send("save",{},HTTPClient.METHOD_GET)
	_op="download"

## 換回換之前那一份
func can_undo() -> bool:
	return FileAccess.file_exists(SHELF)

func undo() -> void:
	if not can_undo() or not idle.call():return
	var raw:=FileAccess.get_file_as_bytes(SHELF)
	if Vault.install(raw,folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SHELF))
		conflict=true
		replaced.emit()
		_say("換回這台原本的進度了。")
	else:_say("沒有換成功，現在的進度沒有動。")

func set_auto(on:bool) -> void:
	if info.is_empty() or busy:return
	info.auto=on
	waiting=1.5
	_say(("回到村子就會自動備份。" if on else "改成自己按才備份。") if _remember() else "手機空間不夠，設定沒有存到。")

func make_code() -> void:
	if info.is_empty() or revision<=0 or busy or conflict:return
	_secret=Crypto.new().generate_random_bytes(12).hex_encode().to_upper()
	_send("pair",{"proof":Vault.key("pair",_secret).hex_encode(),"sealed":Vault.seal(str(info.secret).to_utf8_buffer(),_secret)})

func use_code(code:String) -> void:
	if busy or token!="":
		_say("這台手機已經有自己的備份，沒有換過去。")
		return
	var c:=code.strip_edges().replace(" ","").replace("-","").to_upper()
	if c.length()!=24 or not c.is_valid_hex_number(false):
		_say("換機碼是 24 個英文和數字，再檢查一次。")
		return
	_secret=c
	_send("pair/claim",{"proof":Vault.key("pair",_secret).hex_encode()})

func erase() -> void:
	if token!="":_send("me",{},HTTPClient.METHOD_DELETE,"v1")

func _forget() -> void:
	for f in [KEY,META]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	token=""
	info={}
	revision=-1
	conflict=false
	pair_code=""

func _response(status:int,http:int,_h:PackedStringArray,bytes:PackedByteArray) -> void:
	busy=false
	var o:Variant=JSON.parse_string(bytes.get_string_from_utf8()) if status==HTTPRequest.RESULT_SUCCESS and not bytes.is_empty() else null
	if not o is Dictionary:
		_say("網路斷了，這台的進度沒有動。")
		return
	if http==409 and o.has("rev"):
		revision=int(o.rev)
		conflict=true
		remote_time=int(o.get("saved",0))
		_say("另一台手機剛剛先備份了，選一份來用。")
		return
	if http!=200 and not (_op in ["enroll","me"] and http<300):
		_secret=""
		if http==401:
			_forget()
			_say("雲端的備份已經不在了，要的話可以重新開始備份。")
			return
		_say(str({"expired":"這組換機碼用過了，或已經過期。","device_limit":"能用這份備份的手機已經滿了，先在原本那台取消其他手機。","slow_down":"按太快了，等一分鐘再試。","owner_only":"只有第一次開備份的那台手機能刪。","no_save":"雲端還沒有進度，先備份一次。"}.get(o.get("error",""),"這次沒有成功，等一下再試。這台的進度沒有動。")))
		return
	match _op:
		"enroll":
			var t:=str(o.get("token",""))
			if t.length()!=64 or not Vault.put(KEY,t.to_utf8_buffer()):
				_say("手機空間不夠，備份沒有打開。先清出一點空間再試。")
				return
			token=t
			check()
			return
		"me":
			_forget()
			_say("雲端的備份刪掉了，這台的進度還在。")
			return
		"pair":
			pair_code=_secret
			pair_until=Time.get_ticks_msec()+600000
			_secret=""
			_say("10 分鐘內有效，只能用一次。別傳給別人。")
			return
		"pair/claim":
			var s:=Vault.unseal(str(o.get("sealed","")),_secret).get_string_from_utf8()
			_secret=""
			if s.length()!=64 or not s.is_valid_hex_number(false):
				_say("換機碼不對，再試一次。")
				return
			token=str(o.token)
			info={"secret":s,"rev":0,"hash":"","auto":false,"primary":false}
			if not Vault.put(KEY,token.to_utf8_buffer()) or not _remember():
				_say("手機空間不夠，清出一點空間再試。")
				return
			check()
			return
	var old:=int(info.get("rev",0))
	revision=int(o.get("rev",0))
	remote_time=int(o.get("saved",0))
	if _op=="head":
		conflict=revision!=old
		if revision==0 and info.is_empty():      # 剛開始：第一份馬上送
			upload()
			return
		if _auto and idle.call():
			var raw:=Vault.capture(folder)
			if not raw.is_empty() and not conflict and Vault.sha(raw).hex_encode()!=str(info.get("hash","")):
				upload()
				return
		_say("雲端和這台的進度不一樣，選一份來用。" if conflict else "雲端和這台一樣新。")
		return
	if _op=="download":
		if not idle.call() or _asked!=revision or _local!=Vault.sha(Vault.capture(folder)).hex_encode():
			conflict=true
			_say("剛剛進度有變，先停下來。再試一次。")
			return
		var blob:=str(o.get("blob",""))
		if blob.sha256_text()!=o.get("digest",""):
			_say("資料沒有傳完整，再試一次。")
			return
		var raw:=Vault.unseal(blob,str(info.secret))
		Vault.put(SHELF,Vault.capture(folder))      # 這台原本的先留一份，同一頁可以換回來
		if not Vault.install(raw,folder):
			_say("雲端的進度沒有換成功，這台的進度沒有動。")
			return
		_sent=Vault.sha(raw).hex_encode()
	info.hash=_sent
	info.rev=revision
	conflict=false
	_remember()
	if _op=="download":replaced.emit()
	_say("已換成雲端的進度。" if _op=="download" else "備份好了。")
