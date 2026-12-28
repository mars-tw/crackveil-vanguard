extends RefCounted
## 沿用 1.x 的打包和加密格式（金鑰、伺服器都一樣），只多一個 2.0 自己的存檔。1.x 的手機讀到 2.0 的備份會拒收，不會弄壞。
## The complete set of durable single-player files. Never transfer identity,
## authentication, SDK state, caches, or a path supplied by a remote client.
const FILES := ["campaign.cfg","veil_echo.cfg","campaign_pets.cfg","coin_summon_pets.cfg",
	"crackveil_achievements.cfg","crackveil_audio.cfg","crackveil_settings.cfg",
	"crackveil_first_run.cfg","crackveil_guide.cfg","v2_first.json"]
const NEW := "v2_first.json"
const ROOT := "user://"
const MAX_BYTES := 6291456
const MARK := "rift-restore-v1.tmp"
const SAVE_ID := "rift-sync-v1.json"
const KEY_PATH := "crackveil-online-v1.dat"

static func sha(bytes: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		ctx.update(bytes)
	return ctx.finish()

static func key(label: String, secret: String) -> PackedByteArray:
	return sha(("Crackveil/v2/"+label+"/"+secret).to_utf8_buffer())

static func seal(raw: PackedByteArray, secret: String) -> String:
	if secret.length()<24 or raw.is_empty() or raw.size()>MAX_BYTES:
		return ""
	var plain := raw.compress(FileAccess.COMPRESSION_GZIP)
	var pad := 16-plain.size()%16
	for i in pad:
		plain.append(pad)
	var crypto := Crypto.new()
	var iv := crypto.generate_random_bytes(16)
	var cipher := AESContext.new()
	if cipher.start(AESContext.MODE_CBC_ENCRYPT,key("enc",secret),iv)!=OK:
		return ""
	var bytes := iv + cipher.update(plain)
	cipher.finish()
	var tag := crypto.hmac_digest(HashingContext.HASH_SHA256,key("mac",secret),bytes)
	return Marshalls.raw_to_base64(tag+bytes)

static func unseal(text: String, secret: String) -> PackedByteArray:
	if secret.length()<24 or text.length()>1400000 or text.length()<88:
		return PackedByteArray()
	var packed := Marshalls.base64_to_raw(text)
	if packed.size()<64 or packed.size()%16!=0:
		return PackedByteArray()
	var crypto := Crypto.new()
	var tag := crypto.hmac_digest(HashingContext.HASH_SHA256,key("mac",secret),packed.slice(32))
	if not crypto.constant_time_compare(tag,packed.slice(0,32)):
		return PackedByteArray()
	var aes := AESContext.new()
	if aes.start(AESContext.MODE_CBC_DECRYPT,key("enc",secret),packed.slice(32,48))!=OK:
		return PackedByteArray()
	var plain := aes.update(packed.slice(48))
	aes.finish()
	if plain.is_empty():
		return PackedByteArray()
	var n := int(plain[-1])
	if n<1 or n>16 or n>plain.size():
		return PackedByteArray()
	for i in n:
		if plain[-1-i]!=n:
			return PackedByteArray()
	return plain.slice(0,plain.size()-n).decompress_dynamic(MAX_BYTES,FileAccess.COMPRESSION_GZIP)

static func capture(folder: String = ROOT) -> PackedByteArray:
	var parts := {}
	for file in FILES:
		var path := folder+str(file)
		if FileAccess.file_exists(path):
			var bytes := FileAccess.get_file_as_bytes(path)
			if bytes.is_empty() or bytes.size()>MAX_BYTES:
				return PackedByteArray()
			parts[file] = Marshalls.raw_to_base64(bytes)
	if not parts.has(NEW) and not (parts.has("veil_echo.cfg") and parts.has("campaign.cfg")):
		return PackedByteArray()
	return JSON.stringify({"schema":1,"files":parts}).to_utf8_buffer()

static func unpack(raw: PackedByteArray) -> Dictionary:
	if raw.is_empty() or raw.size()>MAX_BYTES:
		return {}
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not parsed is Dictionary or parsed.get("schema")!=1 or not parsed.get("files") is Dictionary:
		return {}
	var parts: Dictionary = parsed.files
	if not parts.has(NEW) and not (parts.has("veil_echo.cfg") and parts.has("campaign.cfg")):
		return {}
	var map := {}
	for file in parts:
		if file not in FILES or not parts[file] is String:
			return {}
		var contents := Marshalls.base64_to_raw(parts[file])
		if contents.is_empty() or (not JSON.parse_string(contents.get_string_from_utf8()) is Dictionary if file==NEW else ConfigFile.new().parse(contents.get_string_from_utf8())!=OK):
			return {}
		map[file]=contents
	return map

static func put(path: String, bytes: PackedByteArray) -> bool:
	if bytes.is_empty():
		return false
	var file := FileAccess.open(path+".write",FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(bytes)
	file.flush()
	file.close()
	if FileAccess.get_file_as_bytes(path+".write")!=bytes:
		return false
	return DirAccess.rename_absolute(path+".write",path)==OK

static func install(raw: PackedByteArray, folder: String=ROOT) -> bool:
	var parts := unpack(raw)
	if parts.is_empty() or FileAccess.file_exists(folder+MARK):
		return false
	# A small rollback journal is committed before replacing any file.
	var old := {}
	for name in FILES:
		if FileAccess.file_exists(folder+name):
			var bytes := FileAccess.get_file_as_bytes(folder+name)
			if bytes.is_empty():
				return false
			old[name] = Marshalls.raw_to_base64(bytes)
	if not put(folder+MARK,JSON.stringify({"old":old}).to_utf8_buffer()):
		return false
	var ok := true
	for name in FILES:
		if parts.has(name):
			ok = put(folder+name,parts[name])
		elif FileAccess.file_exists(folder+name):
			ok = DirAccess.remove_absolute(folder+name)==OK
		if not ok:
			break
	if ok and capture(folder)==raw and DirAccess.remove_absolute(folder+MARK)==OK:
		return true
	recover(folder)
	return false

static func recover(folder: String=ROOT) -> bool:
	if not FileAccess.file_exists(folder+MARK):
		return true
	var journal: Variant=JSON.parse_string(FileAccess.get_file_as_string(folder+MARK))
	if not journal is Dictionary or not journal.get("old") is Dictionary:
		return false
	for name in FILES:
		if journal.old.has(name):
			if not put(folder+name,Marshalls.base64_to_raw(journal.old[name])):
				return false
		elif FileAccess.file_exists(folder+name) and DirAccess.remove_absolute(folder+name)!=OK:
			return false
	return DirAccess.remove_absolute(folder+MARK)==OK
