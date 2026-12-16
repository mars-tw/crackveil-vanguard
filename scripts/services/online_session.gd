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
var _last_sent := -1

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
	var code := _http.request(HOST+"/v1/"+path,headers,verb,JSON.stringify(data) if method == "POST" else "")
	if code != OK:
		_problem("目前無法連線，單人遊戲可照常使用。")
	else:
		changed.emit()

func _complete(result: int, status: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
	busy = false
	var payload: Variant = JSON.parse_string(bytes.get_string_from_utf8()) if bytes.size()>0 else null
	if result != HTTPRequest.RESULT_SUCCESS or not payload is Dictionary:
		_problem("連線逾時，請稍後再試。單機進度不受影響。")
		return
	var obj: Dictionary = payload
	if status < 200 or status >= 300:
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
	detach()
	profile.clear()
	board.clear()
	token = ""
	if FileAccess.file_exists(identity_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(identity_path))

func sync_progress() -> void:
	api("progress",{"clears":GameManager.campaign_clears.size(),"beacons":MetaProgress.beacon_routes,
		"draws":MetaProgress.gacha_total_pulls,"discoveries":MetaProgress.relic_levels.size(),"bestKills":maxi(0,MetaProgress.best_run_kills)})

func _connect_room(data: Dictionary) -> void:
	detach()
	room_code = str(data.code)
	peer = WebSocketPeer.new()
	peer.supported_protocols = PackedStringArray(["rift-v1","seat-"+str(data.ticket)])
	peer.inbound_buffer_size = 16384
	peer.outbound_buffer_size = 4096
	_started = Time.get_ticks_msec()
	connecting = true
	if peer.connect_to_url(HOST.replace("https://","wss://")+"/play/"+room_code) != OK:
		connecting = false
		_problem("房間連線失敗，可用原房號重連。")
		return
	set_process(true)

func detach(leave := false) -> void:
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
	_last_sent = -1
	if leave:
		room_code = ""

func ready_for_turn() -> bool:
	if not peer or peer.get_ready_state()!=WebSocketPeer.STATE_OPEN or not match_state.get("active",false) or not str(match_state.get("result","")).is_empty():
		return false
	if _last_sent == int(match_state.turn):
		return false
	for actor in match_state.players:
		if actor.id == profile.get("id",""):
			return not bool(actor.ready)
	return false

func move(pick: int) -> void:
	if ready_for_turn() and pick in [0,1,2]:
		var turn := int(match_state.turn)
		if peer.send_text(JSON.stringify({"op":"move","turn":turn,"pick":pick})) == OK:
			_last_sent = turn
			changed.emit()

func start() -> void:
	if peer and peer.get_ready_state()==WebSocketPeer.STATE_OPEN:
		peer.send_text('{"op":"start"}')

func _process(_delta: float) -> void:
	if not peer:
		return
	peer.poll()
	if peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
		while peer and peer.get_available_packet_count()>0:
			var obj: Variant = JSON.parse_string(peer.get_packet().get_string_from_utf8())
			if not obj is Dictionary or str(obj.get("code",""))!=room_code:
				continue
			match_state = obj
			connecting = false
			error = ""
			local_deadline = Time.get_ticks_msec()+maxi(0,int(obj.ends)-int(obj.time))
			received.emit("room",match_state)
			changed.emit()
	elif peer.get_ready_state()==WebSocketPeer.STATE_CLOSED or (connecting and Time.get_ticks_msec()-_started>15000):
		var done := not str(match_state.get("result","")).is_empty()
		peer = null
		set_process(false)
		connecting = false
		if not done:
			_problem("連線中斷，房間仍在時可以重連。")

func _exit_tree() -> void:
	detach()
