extends RefCounted
## 手機裡自動留的進度副本。每次打開遊戲、從雲端拿回進度、換回舊副本之前，都先把現在這份完整存檔留起來。
## 存檔不見或壞到讀不出來時，下次打開會自動用最新一份補回去；玩家也能在「存檔備份」裡自己換回去。
const VAULT := preload("res://scripts/services/complete_save.gd")
const SAFE_CONFIG := preload("res://scripts/services/safe_config.gd")
const FOLDER := "rift-copies/"
const NEWEST := 5
const DAYS := 7
const MAIN := ["campaign.cfg", "veil_echo.cfg"]


## 留一份。內容和最新那份一樣就不重複留。
static func stash(root := VAULT.ROOT, now := 0) -> bool:
	var raw := VAULT.capture(root)
	if raw.is_empty():
		return false
	var kept := copies(root)
	if not kept.is_empty() and read(kept[0].path) == raw:
		return true
	DirAccess.make_dir_recursive_absolute(root + FOLDER)
	var at := now if now > 0 else int(Time.get_unix_time_from_system())
	# 手機時間被往回調也要排在最前面，不然新的那份會被當成舊的清掉。
	if not kept.is_empty():
		at = maxi(at, int(kept[0].at) + 1)
	if not VAULT.put("%s%d.sav" % [root + FOLDER, at], raw.compress(FileAccess.COMPRESSION_GZIP)):
		return false
	_tidy(root)
	return true


## 新的排前面。
static func copies(root := VAULT.ROOT) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var folder := DirAccess.open(root + FOLDER)
	if folder == null:
		return out
	for file in folder.get_files():
		if file.ends_with(".sav") and file.get_basename().is_valid_int():
			out.append({"path": root + FOLDER + file, "at": int(file.get_basename())})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at > b.at)
	return out


static func read(path: String) -> PackedByteArray:
	var bytes := FileAccess.get_file_as_bytes(path)
	return PackedByteArray() if bytes.is_empty() else bytes.decompress_dynamic(VAULT.MAX_BYTES, FileAccess.COMPRESSION_GZIP)


## 給玩家看的一句話：過了幾關、多少金幣。
static func summary(path: String) -> String:
	var parts := VAULT.unpack(read(path))
	var config := ConfigFile.new()
	if parts.is_empty() or config.parse((parts["campaign.cfg"] as PackedByteArray).get_string_from_utf8()) != OK:
		return ""
	return "過 %d 關、金幣 %d" % [(config.get_value("campaign", "clears", []) as Array).size(), int(config.get_value("campaign", "wallet_gold", 0))]


## 換回某一份。現在這份會先留起來，換錯了還能換回來。
static func bring_back(path: String, root := VAULT.ROOT) -> bool:
	var raw := read(path)
	if VAULT.unpack(raw).is_empty():
		return false
	stash(root)
	return VAULT.install(raw, root)


## 打開遊戲時呼叫。存檔不見或整份讀不出來才補，補了回傳 true。
static func rescue(root := VAULT.ROOT) -> bool:
	for name in MAIN:
		# 上一次存檔存到一半的話，交給原本的復原流程處理。
		if FileAccess.file_exists(root + name + ".r3-journal") or FileAccess.file_exists(root + name + ".r3-backup"):
			return false
	if MAIN.all(func(name: String) -> bool: return _readable(root + name) or (FileAccess.file_exists(root + name) and _readable(root + name + ".keep"))):
		return false
	for copy in copies(root):
		if VAULT.unpack(read(copy.path)).is_empty():
			continue
		# 壞掉的檔先改名讓開，不直接刪，不然補的那份裝不進去。
		for name in MAIN:
			if not _readable(root + name):
				SAFE_CONFIG.set_aside(root + name)
		return VAULT.install(read(copy.path), root)
	return false


static func _readable(path: String) -> bool:
	var config := ConfigFile.new()
	return FileAccess.file_exists(path) and config.load(path) == OK and not config.get_sections().is_empty()


## 最新的 5 份全留，再往前一天留一份，最多 7 天。
static func _tidy(root: String) -> void:
	var seen := {}
	var order := 0
	for copy in copies(root):
		var day := int(copy.at / 86400)
		var first_of_day := not seen.has(day)
		seen[day] = true
		if order >= NEWEST and not (first_of_day and seen.size() <= DAYS):
			DirAccess.remove_absolute(copy.path)
		order += 1
