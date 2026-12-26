extends RefCounted

# R94：新手引導的旗標，存在自己的設定檔（不寫進 meta_progress.gd）。
# - coach_cards：開局兩張情境提示卡（移動、過關目標）已看過。
# - seal_guide：第一次封隙的帶領步驟已完成（之後的封隙照正式規則；陣形教學改在下一道封隙出現）。
# - novice_hud：新手期結束（第一次過關後）；新手期戰鬥上方只留血量、時間、一行目標。
# - auto_battle_choice：玩家自己按過「自動戰鬥」的選擇（-1 沒選過、0 關、1 開），下一局照這個開局。
# 舊玩家（已有通關紀錄，或看過舊版封隙教學）視為已完成，不會再看到新手提示。
const QA_BRIDGE := preload("res://scripts/services/qa_bridge.gd")
const SAFE_CONFIG := preload("res://scripts/services/safe_config.gd")
const SAVE_FILE := "user://crackveil_first_run.cfg"
const SECTION := "first_run"
const COACH_CARDS := "coach_cards"
const SEAL_GUIDE := "seal_guide"
const NOVICE_HUD := "novice_hud"
const AUTO_BATTLE_CHOICE := "auto_battle_choice"
const STEPS: Array[String] = [COACH_CARDS, SEAL_GUIDE, NOVICE_HUD]

static var _values: Dictionary = {}
static var _loaded_path := ""


static func save_path() -> String:
	return QA_BRIDGE.save_path(SAVE_FILE)


static func _ensure_loaded() -> void:
	var path := save_path()
	if _loaded_path == path:
		return
	_loaded_path = path
	_values.clear()
	var config := ConfigFile.new()
	if SAFE_CONFIG.fetch(config, path) != OK:
		return
	for key in config.get_section_keys(SECTION) if config.has_section(SECTION) else PackedStringArray():
		_values[key] = config.get_value(SECTION, key)


static func _save() -> bool:
	var config := ConfigFile.new()
	for key in _values:
		config.set_value(SECTION, key, _values[key])
	if SAFE_CONFIG.store(config, save_path()):
		return true
	printerr("FIRST_RUN_FLAGS_SAVE_FAIL")
	return false


# 舊玩家：已經過關，或已看過 R49～R93 的封隙教學（那一定玩過封隙）。
static func returning_player() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var game_manager := tree.root.get_node_or_null("GameManager")
	if game_manager != null:
		var clears: Variant = game_manager.get("campaign_clears")
		if clears is Array and not (clears as Array).is_empty():
			return true
	var meta := tree.root.get_node_or_null("MetaProgress")
	return meta != null and bool(meta.get("seal_lesson_seen"))


static func stored(key: String) -> bool:
	_ensure_loaded()
	return bool(_values.get(key, false))


static func is_done(key: String) -> bool:
	if stored(key):
		return true
	# 新手期只看通關（看過舊教學的人不一定過過關）；其他兩項舊玩家都算完成。
	if key == NOVICE_HUD:
		var tree := Engine.get_main_loop() as SceneTree
		var game_manager: Node = tree.root.get_node_or_null("GameManager") if tree != null and tree.root != null else null
		var clears: Variant = game_manager.get("campaign_clears") if game_manager != null else []
		return clears is Array and not (clears as Array).is_empty()
	return returning_player()


static func mark_done(key: String) -> bool:
	_ensure_loaded()
	if bool(_values.get(key, false)):
		return true
	_values[key] = true
	return _save()


static func mark_all_done() -> bool:
	_ensure_loaded()
	for key in STEPS:
		_values[key] = true
	return _save()


static func novice_hud() -> bool:
	return not is_done(NOVICE_HUD)


static func auto_battle_choice() -> int:
	_ensure_loaded()
	return int(_values.get(AUTO_BATTLE_CHOICE, -1))


static func remember_auto_battle(enabled: bool) -> bool:
	_ensure_loaded()
	_values[AUTO_BATTLE_CHOICE] = 1 if enabled else 0
	return _save()


# 手機的自動戰鬥預設：第一局、或還沒完成第一次封隙前一律關；之後照玩家上次自己的選擇。
# R94.1：玩家從沒自己打開過就維持關（R94 是「沒選過就開」，第二局起自動戰鬥把隊長帶進錯陣封隙，手 094）。
static func auto_battle_default(is_phone: bool) -> bool:
	if not is_phone or not is_done(SEAL_GUIDE):
		return false
	return auto_battle_choice() == 1


# 「重置進度」與測試用：清掉檔案與記憶。
static func reset() -> void:
	_values.clear()
	_loaded_path = save_path()
	var path := save_path()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func snapshot() -> Dictionary:
	_ensure_loaded()
	var out := _values.duplicate(true)
	for key in STEPS:
		out["%s_done" % key] = is_done(key)
	return out
