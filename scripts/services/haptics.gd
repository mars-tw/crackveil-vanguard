class_name Haptics
extends RefCounted

## R94 A2：實機手感的震動提示。只在手機原生版（安卓、iOS）震動，網頁版與桌機一律不震。
## 玩家可在暫停設定與主選單設定關掉（PlayerSettings.haptics_enabled，預設開）。
## 時機：選到升級卡（level_up_screen）、隊長倒下與復活（hero）、封隙完成（formation_relay，A1 呼叫 pulse("seal")）。
## 安卓需要 export_presets.cfg 的 permissions/vibrate=true。

## 每種時機的震動長度（毫秒）與強度（0～1，iOS 13 以上與部分安卓有效）。
const PATTERNS := {
	"upgrade": {"ms": 18, "amplitude": 0.35},
	"seal": {"ms": 40, "amplitude": 0.6},
	"revive": {"ms": 60, "amplitude": 0.7},
	"captain_down": {"ms": 120, "amplitude": 1.0},
}
const DEFAULT_PATTERN := {"ms": 25, "amplitude": 0.5}

## 測試用：-1 照實際平台判斷；0／1 強制當成「非原生」／「手機原生」。
static var _native_override := -1
## 測試用替身：有設定時改呼叫它 (kind, ms, amplitude)，不呼叫 Input.vibrate_handheld。
static var _sink := Callable()
## 每次呼叫 pulse() 的紀錄（含沒震的原因），只留最近 32 筆，給測試與除錯看。
static var history: Array[Dictionary] = []


static func is_native_mobile() -> bool:
	if _native_override >= 0 and OS.is_debug_build():
		return _native_override == 1
	return (OS.has_feature("android") or OS.has_feature("ios")) and not OS.has_feature("web")


static func enabled() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var settings: Node = tree.root.get_node_or_null("PlayerSettings") if tree != null and tree.root != null else null
	if settings == null:
		return true
	return bool(settings.get("haptics_enabled"))


## 送出一次震動提示；有真的震（或交給替身）才回傳 true。
static func pulse(kind: String) -> bool:
	var pattern: Dictionary = PATTERNS.get(kind, DEFAULT_PATTERN)
	var reason := ""
	if not is_native_mobile():
		reason = "not_native_mobile"
	elif not enabled():
		reason = "disabled"
	history.append({"kind": kind, "fired": reason == "", "reason": reason, "ms": int(pattern.ms)})
	if history.size() > 32:
		history.remove_at(0)
	if reason != "":
		return false
	if _sink.is_valid():
		_sink.call(kind, int(pattern.ms), float(pattern.amplitude))
	else:
		Input.vibrate_handheld(int(pattern.ms), float(pattern.amplitude))
	return true


static func set_test_hooks(native_override: int, sink: Callable = Callable()) -> void:
	_native_override = native_override
	_sink = sink
	history.clear()


static func clear_test_hooks() -> void:
	_native_override = -1
	_sink = Callable()
	history.clear()
