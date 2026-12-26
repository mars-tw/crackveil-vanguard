extends Node

## 存檔備份用的身分：在這台手機上存一組隨機的通行碼，伺服器靠它認得這份備份是誰的。
## 只有玩家自己按「開始備份」才會建立。以前開過的人沿用原本那組，檔案位置不變。
signal changed
const HOST := "https://example.invalid"
var identity_path := "user://crackveil-online-v1.dat"
var token := ""
var error := ""
var busy := false
var _op := ""
var _http: HTTPRequest


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.body_size_limit = 65536
	_http.max_redirects = 0
	add_child(_http)
	_http.request_completed.connect(_complete)
	reload()


func reload() -> void:
	token = saved_token(identity_path)


static func saved_token(path: String = "user://crackveil-online-v1.dat") -> String:
	if not FileAccess.file_exists(path):
		return ""
	var saved := FileAccess.get_file_as_string(path).strip_edges()
	return saved if saved.length() == 64 and saved.is_valid_hex_number(false) else ""


func create() -> void:
	if token.is_empty():
		_send("enroll", HTTPClient.METHOD_POST)


func erase() -> void:
	if not token.is_empty():
		_send("me", HTTPClient.METHOD_DELETE)


func _send(path: String, verb: int) -> void:
	if busy:
		return
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not token.is_empty():
		headers.append("Authorization: Bearer " + token)
	_op = path
	error = ""
	busy = _http.request(HOST + "/v1/" + path, headers, verb, "{}" if verb == HTTPClient.METHOD_POST else "") == OK
	if not busy:
		error = "現在連不上網路，等一下再試。這台手機的進度沒有動。"
	changed.emit()


func _complete(result: int, status: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
	busy = false
	var body: Variant = JSON.parse_string(bytes.get_string_from_utf8()) if bytes.size() > 0 else null
	if result != HTTPRequest.RESULT_SUCCESS or not body is Dictionary:
		error = "現在連不上網路，等一下再試。這台手機的進度沒有動。"
	elif status == 401:
		# 伺服器上已經沒有這份資料，手機裡留著的通行碼也沒用了
		forget()
		error = "雲端的備份已經不在了，要的話可以重新開始備份。" if _op != "me" else ""
	elif status < 200 or status >= 300:
		error = "這次沒有成功，等一下再試。這台手機的進度沒有動。"
	elif _op == "enroll":
		_keep(str(body.get("token", "")))
	else:
		forget()
	changed.emit()


func _keep(value: String) -> void:
	var file := FileAccess.open(identity_path, FileAccess.WRITE)
	if file != null:
		file.store_string(value)
		file.close()
	token = saved_token(identity_path)
	if token.is_empty():
		error = "手機空間不夠，備份沒有打開。先清出一點空間再試。"


## 只清這台手機上的通行碼，遊戲進度不動。
func forget() -> void:
	var sync := get_node_or_null("/root/CloudSync")
	if sync != null and identity_path == sync.KEY:
		sync.clear_binding()
	token = ""
	if FileAccess.file_exists(identity_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(identity_path))
	changed.emit()
