extends SceneTree

## R94 A2 P2：廣告領獎鍵跳動。體驗試玩：看廣告倒數結束後，「立即領取」往下跳約 27px，
## 手指放在原位置會點空（手 016 → 017）。原因：倒數結束時把「放棄獎勵」藏起來，面板矮 52px，
## 置中容器重新置中，領獎鍵跟著往下移。這支在四種尺寸量：
## 1. 倒數中與倒數完成後，領獎鍵的位置與大小一樣（誤差 ≤0.5px）；面板位置與大小也一樣。
## 2. 完成後「放棄獎勵」看不到、點不到、停用（不會被誤觸而丟掉獎勵）。
## 3. 領獎鍵 ≥44px 高，在畫面內；狀態列的字 ≥12px。
## 4. 領取照舊：點領獎鍵拿到獎勵並關閉。

const AD_OVERLAY := preload("res://scripts/ui/ad_watch_overlay.gd")
const SIZES := [Vector2i(390, 844), Vector2i(844, 390), Vector2i(1024, 1366), Vector2i(320, 568)]

var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(120.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	for size in SIZES:
		root.size = size
		await _frames(3)
		var earned := []
		var overlay: Node = AD_OVERLAY.present(self, "level_up_take_all", func(id: String) -> void: earned.append(id))
		await _frames(4)
		var claim := overlay.find_child("AdClaimBtn", true, false) as Button
		var abandon := overlay.find_child("AdAbandonBtn", true, false) as Button
		var panel := overlay.find_child("AdWatchPanel", true, false) as Control
		var status := overlay.find_child("AdCountdownLabel", true, false) as Label
		var name := "%dx%d" % [size.x, size.y]
		if claim == null or abandon == null or panel == null or status == null:
			failures.append("%s: overlay parts missing" % name)
			continue
		var claim_before := claim.get_global_rect()
		var panel_before := panel.get_global_rect()
		_check(claim.disabled, "%s: the claim button waits during the countdown" % name)
		overlay.advance_time_for_test(5.2)
		await _frames(4)
		var claim_after := claim.get_global_rect()
		var panel_after := panel.get_global_rect()
		print("R94A2_AD_CLAIM %s before=%s after=%s panel_before=%s panel_after=%s" % [name, claim_before, claim_after, panel_before, panel_after])
		_check(not claim.disabled, "%s: the claim button unlocks after the countdown" % name)
		_check(claim_before.position.distance_to(claim_after.position) <= 0.5, "%s: the claim button stays put after the countdown (moved %s)" % [name, str(claim_after.position - claim_before.position)])
		_check(claim_before.size.distance_to(claim_after.size) <= 0.5, "%s: the claim button keeps its size (%s → %s)" % [name, claim_before.size, claim_after.size])
		_check(panel_before.position.distance_to(panel_after.position) <= 0.5 and panel_before.size.distance_to(panel_after.size) <= 0.5, "%s: the panel keeps its place and size (%s → %s)" % [name, panel_before, panel_after])
		var abandon_hidden := not abandon.is_visible_in_tree() or abandon.modulate.a <= 0.01
		_check(abandon_hidden, "%s: the abandon button is no longer shown after the countdown" % name)
		_check(not abandon.is_visible_in_tree() or (abandon.disabled and abandon.mouse_filter == Control.MOUSE_FILTER_IGNORE), "%s: the abandon button cannot be tapped after the countdown" % name)
		_check(claim_after.size.y >= 44.0, "%s: the claim button is at least 44 px tall (%.0f)" % [name, claim_after.size.y])
		var visible := Rect2(Vector2.ZERO, overlay.get_viewport().get_visible_rect().size)
		var claim_canvas := (overlay as CanvasLayer).transform * claim_after
		_check(visible.grow(1.0).encloses(claim_canvas), "%s: the claim button is on screen (%s in %s)" % [name, claim_canvas, visible])
		_check(status.get_theme_font_size("font_size") >= 12, "%s: the status text is at least 12 px (%d)" % [name, status.get_theme_font_size("font_size")])
		claim.pressed.emit()
		await _frames(2)
		_check(earned == ["level_up_take_all"], "%s: claiming still grants the reward once (%s)" % [name, str(earned)])
		_check(root.get_node_or_null("AdWatchOverlay") == null or root.get_node("AdWatchOverlay").is_queued_for_deletion(), "%s: the overlay closes after claiming" % name)
		var toast := root.get_node_or_null("AdRewardToast")
		if toast != null:
			toast.queue_free()
		await _frames(2)
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("R94A2_AD_CLAIM_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94A2_AD_CLAIM_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
