extends Node
## Online identity is separate from offline campaign progress. No requests at boot.
signal changed
signal received(kind: String, body: Dictionary)
const HOST := "https://crackveil-live.digimkt.workers.dev"
var identity_path := "user://crackveil-online-v1.dat"
var profile: Dictionary = {}
var board: Dictionary = {}
var match_state: Dictionary = {}
var error := ""
var busy := false
var token := ""
var room_code := ""
var peer: WebSocketPeer
var connecting := false
var local_deadline := 0
var _started := 0
var _op := ""
var _http: HTTPRequest
var sequence := 0
const RETRY_MS := [450, 1200, 2400]
const STALE_MS := 4800
var retry_count := 0
var retry_at := 0
var _last_packet := 0
var _recovering := false
var _retry_started := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.body_size_limit = 65536
	_http.max_redirects = 0
	add_child(_http)
	_http.request_completed.connect(_complete)
	if FileAccess.file_exists(identity_path):
		var saved := FileAccess.get_file_as_string(identity_path).strip_edges()
		if saved.length() == 64 and saved.is_valid_hex_number(false):
			token = saved
	set_process(false)

func _wait_for_rejoin(now: int, message: String) -> void:
	busy=false
	connecting=false
	if peer:
		peer.close()
	peer=null
	set_process(false)
	if not _recovering:
		_retry_started=now
	if not room_code.is_empty() and not token.is_empty() and retry_count<RETRY_MS.size() and (local_deadline==0 or now<local_deadline) and now-_retry_started<15000:
		_recovering=true
		retry_at=now+int(RETRY_MS[retry_count])
		retry_count+=1
		error=""
		connecting=true
		set_process(true)
		changed.emit()
		return
	_recovering=false
	retry_at=0
	retry_count=0
	_problem(message)

func _transport_problem(message: String) -> void:
	if _recovering and _op=="rooms/join":
		_wait_for_rejoin(Time.get_ticks_msec(),message)
	else:
		_problem(message)

func _problem(message: String) -> void:
	busy = false
	error = message
	changed.emit()

func api(path: String, data: Dictionary = {}, method: String = "POST") -> void:
	if busy:
		return
	if token.is_empty() and path != "enroll":
		_problem("請先建立連線代號。")
		return
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not token.is_empty():
		headers.append("Authorization: Bearer " + token)
	var verb := HTTPClient.METHOD_POST if method == "POST" else (HTTPClient.METHOD_GET if method == "GET" else HTTPClient.METHOD_DELETE)
	_op = path if method != "DELETE" else "erase"
	error = ""
	busy = true
	_http.timeout=4.0 if _recovering else 15.0
	var code := _http.request(HOST+"/v1/"+path,headers,verb,JSON.stringify(data) if method == "POST" else "")
	if code != OK:
		_transport_problem("目前無法連線，單人遊戲可照常使用。")
	else:
		changed.emit()

func _complete(result: int, status: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
	busy = false
	var payload: Variant = JSON.parse_string(bytes.get_string_from_utf8()) if bytes.size()>0 else null
	if result != HTTPRequest.RESULT_SUCCESS or not payload is Dictionary:
		_transport_problem("連線逾時，請稍後再試。單機進度不受影響。")
		return
	var obj: Dictionary = payload
	if status < 200 or status >= 300:
		if _recovering and status>=500:
			_transport_problem("暫時連不上房間，請稍後重連。")
			return
		_recovering=false
		retry_count=0
		retry_at=0
		if status == 401:
			_forget()
		var reasons := {"full":"房間已滿或已開戰。","no_room":"房間已關閉或找不到房號。","invite":"邀請碼須為 8 碼。","room":"房號須為 8 碼。","leader_only":"只有會長可換邀請碼。","in_guild":"你已加入公會。","no_guild":"邀請碼失效，或公會已滿。","slow_down":"操作太頻繁，請稍後重試。","auth":"連線代號已失效，請重新建立。"}
		_problem(str(reasons.get(obj.get("error",""),"操作未完成，請再試一次。")))
		return
	if _op == "enroll":
		token = str(obj.get("token",""))
		var f := FileAccess.open(identity_path,FileAccess.WRITE)
		if f != null:
			f.store_string(token)
			f.close()
		if f == null or FileAccess.get_file_as_string(identity_path) != token:
			error = "連線代號只能保留到本次離開。"
		profile = {"id":obj.id}
		received.emit(_op,profile)
		api("me",{},"GET")
		return
	if _op == "erase":
		_forget()
	elif _op.begins_with("rooms/"):
		_connect_room(obj)
		changed.emit()
		return
	elif _op.begins_with("board/"):
		board = obj
	else:
		profile = obj
	received.emit(_op,obj)
	changed.emit()

func _forget() -> void:
	if identity_path==CloudSync.KEY:
		CloudSync.clear_binding()
	detach()
	profile.clear()
	board.clear()
	token = ""
	if FileAccess.file_exists(identity_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(identity_path))

func reconnect_identity() -> void:
	if FileAccess.file_exists(identity_path):
		token=FileAccess.get_file_as_string(identity_path).strip_edges()
		api("me",{},"GET")


func unlink() -> void:
	_forget()
	changed.emit()


func _connect_room(data: Dictionary) -> void:
	var recovering:=_recovering
	var attempts:=retry_count
	var started:=_retry_started
	var deadline:=local_deadline
	detach()
	if recovering:
		_recovering=true
		retry_count=attempts
		_retry_started=started
		local_deadline=deadline
	room_code = str(data.code)
	peer = WebSocketPeer.new()
	peer.supported_protocols = PackedStringArray(["rift-v1","seat-"+str(data.ticket)])
	peer.inbound_buffer_size = 16384
	peer.outbound_buffer_size = 4096
	_started = Time.get_ticks_msec()
	connecting = true
	if peer.connect_to_url(HOST.replace("https://","wss://")+"/play/"+room_code) != OK:
		connecting = false
		_wait_for_rejoin(Time.get_ticks_msec(),"房間連線失敗，可用原房號重連。")
		return
	set_process(true)

func detach(leave := false) -> void:
	if _recovering and busy:
		_http.cancel_request()
		busy=false
	_recovering=false
	retry_at=0
	retry_count=0
	local_deadline=0
	_last_packet=0
	if peer:
		if peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
			if leave and not match_state.get("active",false):
				peer.send_text('{"op":"leave"}')
				peer.poll()
			peer.close()
		peer = null
	set_process(false)
	connecting = false
	match_state = {}
	sequence = 0
	if leave:
		room_code = ""

func motion(direction: Vector2, dash: bool, burst: bool) -> void:
	if not peer or peer.get_ready_state()!=WebSocketPeer.STATE_OPEN or not match_state.get("active",false) or match_state.get("result","")!="":
		return
	sequence+=1
	var v:=direction.limit_length()
	peer.send_text(JSON.stringify({"op":"input","seq":sequence,"x":snappedf(v.x,0.001),"y":snappedf(v.y,0.001),"dash":dash,"burst":burst}))


func start() -> void:
	if peer and peer.get_ready_state()==WebSocketPeer.STATE_OPEN:
		peer.send_text('{"op":"start"}')

func _process(_delta: float) -> void:
	var now:=Time.get_ticks_msec()
	if retry_at>0:
		if now>=retry_at and not busy:
			retry_at=0
			connecting=false
			set_process(false)
			api("rooms/join",{"code":room_code})
		return
	if not peer:
		return
	peer.poll()
	if peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
		while peer and peer.get_available_packet_count()>0:
			var obj: Variant = JSON.parse_string(peer.get_packet().get_string_from_utf8())
			if not obj is Dictionary or str(obj.get("code",""))!=room_code:
				continue
			_last_packet=now
			_recovering=false
			retry_count=0
			if connecting:
				for actor in obj.get("actors",[]):
					if actor[0]==profile.get("id",""):
						sequence=int(actor[12])
			match_state = obj
			connecting = false
			error = ""
			local_deadline = Time.get_ticks_msec()+maxi(0,int(obj.ends)-int(obj.time))
			received.emit("room",match_state)
			changed.emit()
	if not peer:
		return
	var closed:=peer.get_ready_state()==WebSocketPeer.STATE_CLOSED
	var stalled:=not connecting and bool(match_state.get("active",false)) and _last_packet>0 and now-_last_packet>STALE_MS
	var no_first_frame:=connecting and now-_started>(4500 if _recovering else 11000)
	if not str(match_state.get("result","")).is_empty():
		# Do not rebuild the result controls when other players leave.
		peer.close()
		peer=null
		set_process(false)
	elif closed or stalled or no_first_frame:
		var code:=peer.get_close_code() if closed else -1
		if code in [1000,1008,4001]:
			detach(true)
			_problem("另一台裝置已接手這個房間。" if code==4001 else "房間已關閉，請回大廳。")
		else:
			_wait_for_rejoin(now,"連線中斷，可按重連返回原房間。")

func _exit_tree() -> void:
	detach()
