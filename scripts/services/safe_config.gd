extends RefCounted
## 單機存檔的安全讀寫（主線進度、成就、設定）。
## ConfigFile.save() 會先把舊檔清空再寫。寫到一半 App 被關掉、手機空間不足，舊進度就不見了，它還是回報成功。
## 這裡改成先寫到旁邊、讀回來比對，再一次換過去；每次讀成功另外留一份，主檔壞掉時拿那份救回來。
const FILES := preload("res://scripts/services/complete_save.gd")
const KEEP := ".keep"
const BROKEN := ".broken"


static func store(config: ConfigFile, path: String) -> bool:
	return FILES.put(path, config.encode_to_text().to_utf8_buffer())


## 讀得到、而且裡面真的有東西才算數；被截斷的空檔 ConfigFile 也會說讀成功。
static func _read(config: ConfigFile, path: String) -> bool:
	return FileAccess.file_exists(path) and config.load(path) == OK and not config.get_sections().is_empty()


## 讀主檔；主檔壞了就用上次留的那份，壞檔改名留著。主檔本來就不存在（新玩家、剛重置）不會拿舊的回來。
static func fetch(config: ConfigFile, path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	if _read(config, path):
		keep(path)
		return OK
	set_aside(path)
	config.clear()
	if _read(config, path + KEEP):
		store(config, path)
		return OK
	config.clear()
	return ERR_FILE_CORRUPT


static func keep(path: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(path)
	if not FileAccess.file_exists(path + KEEP) or FileAccess.get_file_as_bytes(path + KEEP) != bytes:
		FILES.put(path + KEEP, bytes)


## 壞掉的主檔讓開，之後才存得進去。不直接刪，留著查原因。
static func set_aside(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + BROKEN)
