extends RefCounted

## R93：內容版本號的唯一來源是 project.godot 的 application/config/version。
## 以前每一輪測試都寫死當時的版本字串，每升一次版就有幾十支測試一起過期。
## 現在各輪測試改成核對「所有發行標記都和這個來源一致」：
##   - native/build-config.json 的 sourceVersion
##   - tools/finalize_r25_web_export.py 的 RELEASE（Web 匯出收尾與 PWA 快取標記）
##   - export_presets.cfg Web 預設 head 裡的 rift-cache-version
## 版本字串本身也要符合 主.次.修-content-r輪 的格式；同一輪的修正版可加 .次（例如 1.1.2-content-r93.2）。

const VERSION_PATTERN := "^\\d+\\.\\d+\\.\\d+-content-r\\d+(\\.\\d+)?$"
const BUILD_CONFIG_PATH := "res://native/build-config.json"
const FINALIZER_PATH := "res://tools/finalize_r25_web_export.py"
const PRESETS_PATH := "res://export_presets.cfg"


static func project_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


static func mismatches() -> PackedStringArray:
	var out := PackedStringArray()
	var version := project_version()
	if RegEx.create_from_string(VERSION_PATTERN).search(version) == null:
		out.append("format:" + version)
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUILD_CONFIG_PATH))
	if typeof(config) != TYPE_DICTIONARY or str((config as Dictionary).get("sourceVersion", "")) != version:
		out.append("native/build-config.json sourceVersion")
	if not FileAccess.get_file_as_string(FINALIZER_PATH).contains('RELEASE = "%s"' % version):
		out.append("tools/finalize_r25_web_export.py RELEASE")
	if not FileAccess.get_file_as_string(PRESETS_PATH).contains('<meta name=\\"rift-cache-version\\" content=\\"%s\\">' % version):
		out.append("export_presets.cfg rift-cache-version")
	return out


static func is_consistent() -> bool:
	return mismatches().is_empty()


static func label() -> String:
	var missing := mismatches()
	var text := "project version %s matches every release marker" % project_version()
	if not missing.is_empty():
		text += " (mismatch: %s)" % ", ".join(missing)
	return text
