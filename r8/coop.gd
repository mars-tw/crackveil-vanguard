extends Node
## 2.0 的遠征連線。主機與登入資訊由現有的 cloud.gd 提供，這裡不讀寫存檔。
## 由伺服器決定命中、結算、個人獎勵。只送操作，絕不把線上裝備寫進單機背包。
signal changed()
signal snapshot(data: Dictionary)

const JOBS := {"vanguard":"captain", "necromancer":"necromancer", "storm":"storm"}
const STAGES := ["moon","garden","ember","storm","frost","veil","dunes","tide","bloom","forge"]
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const ERRORS := {
	"auth":"請到雲端備份確認登入狀態。",
	"full":"隊伍已滿，或已經出發。",
	"room":"請檢查八碼房號。", "no_room":"找不到房間，請確認房號。",
	"inventory_full":"遠征背包已滿，請先整理。",
	"collision":"房號重複，請重新開房。",
	"slow_down":"操作太快，請稍候再試。"
}
var state := "idle"
var message := ""
var code := ""
var pilot_id := ""
var frame: Dictionary = {}
var _url := ""
var _token := ""
var _http: HTTPRequest
var _ws: WebSocketPeer
var _body: Dictionary
var _pending := ""
var _deadline := 0
var _axis := Vector2.ZERO
var _dash := false
var _burst := false
var _seq := 0
var _next_send := 0
var _waiting_start := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)

func _status(next: String, note: String) -> void:
	state = next
	message = note
	changed.emit()

func configure(base_url: String, id: String, token: String) -> bool:
	leave()
	_url = ""
	_token = ""
	pilot_id = ""
	var base := base_url.trim_suffix("/")
	var loopback := base.begins_with("http://127.0.0.1:") or base.begins_with("http://localhost:")
	var port := base.get_slice(":", 2)
	if base != "https://example.invalid":
		if not loopback or not port.is_valid_int() or int(port) < 1 or int(port) > 65535:
			_status("idle","無法使用這個連線位址。")
			return false
	if token.length() != 64 or not token.is_valid_hex_number(false):
		_status("idle","請先到設定開啟雲端備份。")
		return false
	_url = base
	_token = token
	pilot_id = id
	return true

func host(role: String, stage: String = "moon") -> bool:
	if not STAGES.has(stage):
		return false
	return _enter(role, {"mode":"expedition", "stage":stage})

func join(room_code: String, role: String) -> bool:
	if state != "idle" and state != "disconnected":
		return false
	var key := room_code.strip_edges().replace(" ","").replace("-","").to_upper()
	for c in key:
		if not ALPHABET.contains(c):
			_status(state,"房號含有無法辨識的字元。")
			return false
	if key.length() != 8:
		_status(state, "房號要填八碼，請再確認。")
		return false
	return _enter(role, {"code":key})

func _enter(role: String, body: Dictionary) -> bool:
	if not is_inside_tree() or (state != "idle" and state != "disconnected"):
		return false
	if _url == "" or not JOBS.has(role):
		_status("idle","請先確認職業與雲端備份。")
		return false
	_body = body
	_body.role = JOBS[role]
	frame = {}
	code = body.get("code","")
	_seq = 0
	_status("connecting", "正在進入遠征隊伍…")
	return _request("me" if pilot_id == "" else _room_path())

func _room_path() -> String:
	return "rooms/join" if _body.has("code") else "rooms/create"

func reconnect() -> bool:
	if state != "disconnected" or code == "" or not is_inside_tree():
		return false
	_body = {"code":code, "role":_body.role}
	_status("connecting","正在返回隊伍…")
	return _request("rooms/join")

func _request(path: String) -> bool:
	_pending = path
	_http = HTTPRequest.new()
	_http.max_redirects = 0
	_http.body_size_limit = 65536
	_http.timeout = 10.0
	add_child(_http)
	_http.request_completed.connect(_response.bind(_http), CONNECT_ONE_SHOT)
	var headers := PackedStringArray(["Authorization: Bearer " + _token, "Content-Type: application/json"])
	var err := _http.request(_url + "/v1/" + path, headers,
		HTTPClient.METHOD_GET if path == "me" else HTTPClient.METHOD_POST,
		"" if path == "me" else JSON.stringify(_body))
	if err != OK:
		_fail("無法連上遠征隊伍。")
		return false
	return true

func _response(result: int, status: int, _headers: PackedStringArray, data: PackedByteArray, sender: HTTPRequest) -> void:
	if sender != _http or state != "connecting":
		return
	_http.queue_free()
	_http = null
	var obj: Variant = JSON.parse_string(data.get_string_from_utf8()) if not data.is_empty() else null
	if result != HTTPRequest.RESULT_SUCCESS or not obj is Dictionary:
		_fail("連線中斷，請檢查網路。")
		return
	if status != 200:
		_fail(ERRORS.get(obj.get("error",""),"進不了隊伍，請稍後再試。"))
		return
	if _pending == "me":
		pilot_id = str(obj.get("id",""))
		if pilot_id == "" or obj.get("expedition") != true:
			_fail("這個帳號目前不能出征。")
			return
		_request(_room_path())
		return
	var room := str(obj.get("code",""))
	var ticket := str(obj.get("ticket",""))
	if obj.get("mode") != "expedition" or ticket.length() != 48 or not ticket.is_valid_hex_number(false) or room.length() != 8 or (code != "" and code != room):
		_fail("這不是協力遠征的房號。")
		return
	code = room
	_ws = WebSocketPeer.new()
	_ws.supported_protocols = PackedStringArray(["rift-v1","seat-" + ticket])
	_deadline = Time.get_ticks_msec() + 10000
	set_process(true)
	if _ws.connect_to_url("ws" + _url.substr(4) + "/play/" + code) != OK:
		_fail("連不上房間，請重新加入。")

func can_start() -> bool:
	if state != "lobby" or _waiting_start != 0:
		return false
	var players: Array = frame.get("players",[])
	return players.size() >= 2 and players[0].id == pilot_id and players.all(func(p): return p.online == true)

func start() -> bool:
	if not can_start():
		return false
	if _ws.send_text(JSON.stringify({"op":"start", "humansOnly":true})) != OK:
		_fail("出發時連線中斷。")
		return false
	_waiting_start = Time.get_ticks_msec() + 5000
	_status("lobby","正在出發…")
	return true

func steer(axis: Vector2, dash: bool = false, burst: bool = false) -> void:
	if state == "battle" and axis.is_finite():
		_axis = axis.limit_length()
		_dash = _dash or dash
		_burst = _burst or burst

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_reset_controls()

func _reset_controls() -> void:
	_axis = Vector2.ZERO
	_dash = false
	_burst = false
	_next_send = 0

func _process(_delta: float) -> void:
	if not _ws:
		return
	var now := Time.get_ticks_msec()
	_ws.poll()
	while _ws and _ws.get_available_packet_count() > 0:
		var data: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if not data is Dictionary or not _accept(data):
			_fail("收到的遠征資料不完整。")
			return
		_deadline = now + (12000 if state == "battle" else 185000)
	if not _ws:
		return
	if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED or now > _deadline:
		_fail("連線已中斷，可以用原房號重連。")
		return
	if _waiting_start and now > _waiting_start:
		_fail("沒收到出發通知，請重連確認。")
		return
	if state == "battle" and now >= _next_send:
		_seq += 1
		var payload := {"op":"input","seq":_seq,"x":_axis.x,"y":_axis.y,"dash":_dash,"burst":_burst}
		if _ws.send_text(JSON.stringify(payload)) != OK:
			_fail("送出操作時連線中斷。")
			return
		_next_send = now + 80
		_dash = false
		_burst = false

func _accept(data: Dictionary) -> bool:
	if _ws.get_selected_protocol() != "rift-v1" or data.get("v") != 2 or data.get("mode") != "expedition" or data.get("code") != code:
		return false
	var players: Variant = data.get("players")
	if not players is Array or players.is_empty() or players.size() > 4:
		return false
	var member := false
	for p in players:
		if not p is Dictionary or not p.has("online") or not p.has("id"):
			return false
		member = member or p.id == pilot_id
	if not member:
		return false
	if data.get("active"):
		if not data.get("actors") is Array or data.get("result","") not in ["","win","lost"]:
			return false
		for key in ["wave","left","t"]:
			if typeof(data.get(key)) not in [TYPE_INT,TYPE_FLOAT]:return false
		for key in ["shots","zones","fx"]:
			var rows:Variant=data.get(key,[])
			if not rows is Array:return false
			for row in rows:
				if not row is Array or row.size()<int({"shots":2,"zones":4,"fx":5}[key]):return false
				for j in range(2 if key=="shots" else 4 if key=="zones" else 3):
					if typeof(row[j]) not in [TYPE_INT,TYPE_FLOAT]:return false
		var found := false
		for actor in data.actors:
			if not actor is Array or actor.size() < 14:
				return false
			for index in [1,2,3,4,5,6,7,9,10,12,13]:
				if typeof(actor[index]) not in [TYPE_INT,TYPE_FLOAT]:return false
			if actor[0] == pilot_id:
				found = true
				_seq = maxi(_seq, int(actor[12]))
		if not found:
			return false
	_waiting_start = 0
	frame = data
	if not data.get("active"):
		_status("lobby","等候隊友加入" if players.size()<2 else "等候隊長出發")
	elif data.get("result","") != "":
		_release()
		_status("result","遠征成功" if data.result == "win" else "遠征結束")
	elif state != "battle":
		_status("battle","遠征中")
	snapshot.emit(data)
	return true

func _release() -> void:
	set_process(false)
	_waiting_start = 0
	_reset_controls()
	if _http:
		_http.cancel_request()
		_http.queue_free()
		_http = null
	if _ws:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			if state == "lobby":
				_ws.send_text(JSON.stringify({"op":"leave"}))
			_ws.close(1000,"bye")
			_ws.poll()
		_ws = null

func _fail(reason: String) -> void:
	_release()
	_status("disconnected",reason)

func leave() -> void:
	_release()
	code = ""
	frame = {}
	_body = {}
	_status("idle","")

func _exit_tree() -> void:
	_release()
	_token = ""
