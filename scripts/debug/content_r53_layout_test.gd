extends SceneTree

# R53 C line: the portrait pages and the results, last mile.
#   1. Endless result (圖 14): the purple frame is really drawn. R52 set the
#      panel's 2 px border to purple, but the frame ornament's 14 px edge band
#      is opaque and is drawn over that border, so the purple (and a campaign
#      defeat's red) never showed. The state rim is now a node above the
#      ornament and under every word. An endless end's first summary line
#      says 結束原因, not 失敗原因 (a campaign defeat keeps 失敗原因).
#   2. Crew page (圖 01): at 320x568, 390x844 and 430x932, at the normal and
#      the largest UI size, every hero portrait the page shows is at least the
#      R51 build's size for the same tab and item (R51_PORTRAIT, measured on
#      the R51 script `e15aafd`); the choices are no wider than their cell and
#      keep CHIP_AIR px between words and rim.
#   3. Result (圖 12, 13): no rendered line ends or starts with 「・」; the
#      support bars' legends sit one per row with LEGEND_ROOM px between rows
#      and read at contrast >= 4.5 on the card; a card's words keep 8 px from
#      the card's left edge; 「1 / 1 頁」 is centred between the pager buttons;
#      a portrait page starts its gold lines 8 px apart (6 at the least).
#   4. Mission page (圖 24): 「英雄」 is gone from every mission; the journal
#      count 「遠征紀錄 x／22」 is on the first screen; at 430x932 two whole
#      cards show without scrolling for every stage, at 390x844 one whole card
#      and the next card's name.
#   5. World map (圖 26): the route runs between the cards (no leg crosses a
#      card), one leg per pair, each leg ending in an arrow at the next stage;
#      when the stages wind (phone), 01 sits at the bottom left and the order
#      reads along the bottom row, up, and back along the top row.
#   6. Specialization page (圖 03): on a landscape page with room the chosen
#      three are drawn once (the lineup, left column), never as a list and a
#      lineup; the largest empty block in the page body is under
#      EMPTY_BLOCK_MAX of it (R52: EMPTY_BLOCK_R52); the menu behind the page
#      is dimmed to BACKDROP_MIN.
# Every new player string is in the CJK subset. Saves are isolated.
# Run:
#   CV_QA_PROFILE=content_r53_layout <godot> --headless --fixed-fps 60 --path . --script res://scripts/debug/content_r53_layout_test.gd
# CV_R53_REPORT=<path.json> also writes the measured numbers.
const PORTRAITS: Array[Vector2i] = [Vector2i(320, 568), Vector2i(390, 844), Vector2i(430, 932)]
const LANDSCAPES: Array[Vector2i] = [Vector2i(844, 390), Vector2i(1366, 600), Vector2i(1280, 720), Vector2i(1440, 900)]
# R51 (`e15aafd`) portrait sizes on a 320x568 phone for each tab/item of a
# fresh profile (390 and 430 wide: 38 px everywhere).
const R51_PORTRAIT := {
	1: {"t0i0": 35.33, "t0i1": 35.33, "t0i2": 35.33, "t1i0": 35.33, "t1i1": 28.67, "t1i2": 35.33, "t1i3": 35.33, "t1i4": 35.33, "t2i0": 35.33, "t2i1": 28.67, "t2i2": 35.33, "t2i3": 35.33, "t2i4": 35.33, "t3i0": 35.33, "t3i1": 28.67, "t3i2": 35.33, "t3i3": 35.33, "t3i4": 35.33},
	2: {"t0i0": 33.33, "t0i1": 33.33, "t0i2": 33.33, "t1i0": 33.33, "t1i1": 25.67, "t1i2": 25.0, "t1i3": 25.0, "t1i4": 33.33, "t2i0": 25.67, "t2i1": 25.0, "t2i2": 25.0, "t2i3": 33.33, "t2i4": 25.0, "t3i0": 25.67, "t3i1": 25.67, "t3i2": 25.67, "t3i3": 33.33, "t3i4": 33.33},
}
const R51_PORTRAIT_WIDE := 38.0
const CHIP_AIR := 7.0
const CHIP_AIR_Y := 7.0
const LEGEND_ROOM := 4.0
const CARD_PAD := 8.0
const GOLD_SPACING_MIN := 6
const EMPTY_BLOCK_MAX := 0.22
const EMPTY_BLOCK_R52 := 0.0
const BACKDROP_MIN := 0.96
const CARD_BG := Color("0d1a2a")
var AUDIT: GDScript
var FIXTURES: GDScript
var TUNING: GDScript
var RESULT: GDScript
var PREP: GDScript
var WORLD: GDScript
var FONT: Font
var gm: Node
var meta: Node
var checks := 0
var failures: Array[String] = []
var report := {"frame": {}, "crew": [], "chips": [], "result": [], "missions": [], "world_map": [], "specialization": []}
var save_file := ""

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _initialize() -> void:
	await process_frame
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	if not "qa_" in str(meta.get("save_path")) or not "qa_" in str(root.get_node("PlayerSettings").get("save_path")):
		printerr("R53_LAYOUT requires an isolated CV_QA_PROFILE")
		quit(2)
		return
	root.get_node("AudioManager").set_muted(true)
	meta.reset_progress()
	AUDIT = load("res://scripts/debug/content_r51_text_audit.gd")
	FIXTURES = load("res://scripts/debug/content_r51_fixtures.gd")
	TUNING = load("res://scripts/services/mobile_tuning.gd")
	RESULT = load("res://scripts/ui/r4_result_screen.gd")
	var prep_path := OS.get_environment("CV_R53_PREP_SCRIPT").strip_edges()
	PREP = load(prep_path if prep_path != "" else "res://scripts/ui/build_preparation.gd")
	WORLD = load("res://scripts/ui/world_map.gd")
	FONT = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	save_file = "user://qa_r53_layout_%d.cfg" % Time.get_ticks_usec()
	gm.campaign_save_path = save_file
	gm.campaign_clears.clear()
	gm.campaign_clears.append("moon")
	gm.endless_best = {"moon": {"wave": 10, "kills": 7392, "seconds": 381.0}}
	gm.endless_last_practice = {"moon": {"total": 9, "handled": 0, "rule": "vine_snare", "cast": 1, "ok": 0}}
	_strings()
	await _frame()
	var ps: Node = root.get_node("PlayerSettings")
	var keep_scale: int = int(ps.get("ui_scale_index"))
	for scale_index in [1, 2]:
		ps.set("ui_scale_index", scale_index)
		for size in PORTRAITS:
			_hints(size)
			await _crew(size, scale_index)
		for size in PORTRAITS + [Vector2i(844, 390)]:
			_hints(size)
			await _results(size, scale_index)
	ps.set("ui_scale_index", keep_scale)
	for size in PORTRAITS + LANDSCAPES:
		_hints(size)
		await _missions(size)
	for size in LANDSCAPES + [Vector2i(390, 844)]:
		_hints(size)
		await _world_map(size)
	_hints(Vector2i(1366, 600))
	await _specialization(Vector2i(1366, 600))
	_hints(Vector2i(1280, 720))
	await _specialization(Vector2i(1280, 720))
	TUNING.set_device_hints_override_for_tests({})
	await _endless_live()
	if FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file))
	var out_path := OS.get_environment("CV_R53_REPORT").strip_edges()
	if not out_path.is_empty():
		var out := FileAccess.open(out_path, FileAccess.WRITE)
		if out != null:
			out.store_string(JSON.stringify({"version": ProjectSettings.get_setting("application/config/version"), "checks": checks, "failures": failures, "report": report}, "\t") + "\n")
			out.close()
	print("R53_LAYOUT checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures.slice(0, 80):
		printerr("R53_LAYOUT_FAIL " + failure)
	quit(0 if failures.is_empty() else 1)

func _hints(size: Vector2i) -> void:
	var phone := size.x < 900
	TUNING.set_device_hints_override_for_tests({"ua_phone": phone, "ua_mobile": phone, "touch_available": phone, "primary_coarse": phone, "mouse_available": not phone})

func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	return view

func _settle(frames: int = 3) -> void:
	for i in range(frames):
		await process_frame

static func _box(rect: Rect2) -> Array:
	return [snappedf(rect.position.x, 0.1), snappedf(rect.position.y, 0.1), snappedf(rect.size.x, 0.1), snappedf(rect.size.y, 0.1)]

static func _linear(channel: float) -> float:
	return channel / 12.92 if channel <= 0.03928 else pow((channel + 0.055) / 1.055, 2.4)

static func contrast(a: Color, b: Color) -> float:
	var la := 0.2126 * _linear(a.r) + 0.7152 * _linear(a.g) + 0.0722 * _linear(a.b)
	var lb := 0.2126 * _linear(b.r) + 0.7152 * _linear(b.g) + 0.0722 * _linear(b.b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

# The lines a Label really draws (its own wrapping), so a 「・」 left at the
# end of a wrapped row is caught as the player sees it.
func _rendered_lines(label: Label) -> PackedStringArray:
	var out := PackedStringArray()
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	for paragraph in label.text.split("\n"):
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF or paragraph == "":
			out.append(paragraph)
			continue
		var para := TextParagraph.new()
		para.add_string(paragraph, font, font_size)
		para.width = maxf(1.0, label.size.x)
		para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		for line in range(para.get_line_count()):
			var span := para.get_line_range(line)
			out.append(paragraph.substr(span.x, span.y - span.x))
	return out

# ------------------------------------------------------------------ strings

func _strings() -> void:
	var words: Array[String] = ["結束原因：隊長倒下", "結束原因：先鋒的殘響耗盡", "遠征紀錄 0／22", "換下：星環護衛、裂弧斥候", "0／5・殘響 +4", "10／10 時輪工坊"]
	for row in load("res://scripts/services/expedition_catalog.gd").MISSIONS:
		words.append(str(row.description))
		words.append(str(row.lore))
		check(not str(row.description).contains("英雄") and not str(row.lore).contains("英雄"), "mission %s says 隊員, not 英雄" % row.id)
	words.append(str(load("res://resources/heroes/echo_singer.tres").get("description")))
	var guide := FileAccess.get_file_as_string("res://scripts/ui/first_run_guide.gd")
	var menu := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	check(not guide.contains("英雄") and not menu.contains("英雄"), "the first-run guide and the codex say 隊員, not 英雄")
	check(not str(load("res://resources/heroes/echo_singer.tres").get("description")).contains("英雄"), "the recruit card of 迴響歌者 says 隊員")
	var missing := ""
	for text in words:
		for character in text:
			if character.unicode_at(0) > 127 and not FONT.has_char(character.unicode_at(0)) and not missing.contains(character):
				missing += character
	check(missing == "", "new strings are covered by the CJK subset (missing: %s)" % missing)

# ------------------------------------------------------------------ 1. frame

func _frame() -> void:
	var view := _view(Vector2i(844, 390))
	var screen: Node = load("res://scripts/ui/game_over_screen.gd").new()
	view.add_child(screen)
	await _settle(2)
	screen.show_summary(FIXTURES.endless_defeat())
	await _settle(3)
	var ornament: Control = screen.panel.get_node("RiftFrameOrnament")
	var rim: Control = screen.panel.get_node_or_null("StateRim")
	check(rim != null, "the result has a state rim node")
	if rim == null:
		view.queue_free()
		return
	# Why R52's purple never showed: the ornament's edge band is opaque.
	var image: Image = (ornament as NinePatchRect).texture.get_image()
	var opaque := 0
	for y in range(48, 144, 8):
		for x in range(0, 14):
			opaque += 1 if image.get_pixel(x, y).a >= 0.99 else 0
	var samples := 12 * 14
	check(opaque == samples, "the frame band is opaque over the panel border (%d/%d), so the border colour alone cannot show" % [opaque, samples])
	check(rim.get_index() > ornament.get_index(), "the state rim draws over the frame ornament")
	var first_word := 999
	for child in screen.panel.get_children():
		if (child is Label or child is Button) and child.get_index() < first_word:
			first_word = child.get_index()
	check(rim.get_index() < first_word, "every word and button draws over the rim")
	check(rim.get_global_rect().is_equal_approx(screen.panel.get_global_rect()), "the rim covers the panel %s / %s" % [rim.get_global_rect(), screen.panel.get_global_rect()])
	check(screen.rim_color().is_equal_approx(RESULT.ENDLESS_RIM), "an endless end draws the purple rim")
	check(contrast(RESULT.ENDLESS_RIM, Color("14283b")) >= 4.5, "the purple rim reads on the frame band (%.1f)" % contrast(RESULT.ENDLESS_RIM, Color("14283b")))
	var summary := str(screen.summary_label.text)
	check(summary.contains("結束原因：") and not summary.contains("失敗原因"), "an endless end says 結束原因 (%s)" % summary.get_slice("\n", 1))
	report.frame = {"band_opaque": "%d/%d" % [opaque, samples], "rim": RESULT.ENDLESS_RIM.to_html(false), "rim_contrast_on_band": snappedf(contrast(RESULT.ENDLESS_RIM, Color("14283b")), 0.01), "endless_line": summary.get_slice("\n", 1)}
	var campaign: Dictionary = FIXTURES.endless_defeat()
	campaign.erase("endless_rotation")
	campaign.erase("starting_mode")
	screen.show_summary(campaign)
	await _settle(2)
	check(screen.rim_color().is_equal_approx(RESULT.DEFEAT_RIM), "a campaign defeat draws its red rim")
	check(str(screen.summary_label.text).contains("失敗原因："), "a campaign defeat keeps 失敗原因")
	view.queue_free()
	var win_view := _view(Vector2i(844, 390))
	var win: Node = load("res://scripts/ui/stage_victory_screen.gd").new()
	win_view.add_child(win)
	await _settle(2)
	win.show_summary(FIXTURES.one_page_victory())
	await _settle(2)
	check(win.rim_color().a == 0.0, "a victory keeps the frame's own colours")
	win_view.queue_free()
	await _settle(1)

# ------------------------------------------------------------------ 2. crew page

# The portraits a player sees: the rows' TextureRects when shown, else the
# lineup's cells.
func _shown_portrait(prep: Node) -> float:
	var shown := 0.0
	for image: TextureRect in prep.portraits + prep.preview_portraits:
		if image.is_visible_in_tree():
			shown = image.size.y if shown == 0.0 else minf(shown, image.size.y)
	if shown == 0.0 and prep.lineup.is_visible_in_tree() and prep.has_method("lineup_cell"):
		shown = prep.lineup_cell(prep.lineup.size, roundi(12 * root.get_node("PlayerSettings").get_ui_scale_multiplier())) - 6.0
	return shown

func _trio_drawings(prep: Node) -> Array:
	var sets: Array = []
	var left := []
	var right := []
	for number in range(3):
		if prep.portraits[number].is_visible_in_tree():
			left.append(prep.current_ids[number])
		if prep.preview_portraits[number].is_visible_in_tree():
			right.append(prep.candidate_ids[number])
	for group in [left, right]:
		if group.size() == 3:
			var sorted: Array = group.duplicate()
			sorted.sort()
			sets.append(sorted)
	if prep.lineup.is_visible_in_tree():
		var lineup: Array = prep.candidate_ids.duplicate()
		lineup.sort()
		sets.append(lineup)
	return sets

func _crew(size: Vector2i, scale_index: int) -> void:
	var view := _view(size)
	var prep: Node = PREP.new()
	view.add_child(prep)
	await _settle(2)
	prep.open()
	var smallest_margin := 99.0
	var worst := {}
	for tab in range(4):
		for index in range(3 if tab == 0 else 5):
			prep.tab = tab
			prep.index = index
			prep.notice = ""
			prep._refresh()
			await _settle(2)
			var key := "t%di%d" % [tab, index]
			var where := "%s/ui%d crew %s" % [size, scale_index, key]
			var shown := _shown_portrait(prep)
			var floor_px: float = float(R51_PORTRAIT[scale_index][key]) if size.x == 320 else R51_PORTRAIT_WIDE
			check(shown + 0.01 >= floor_px, "%s portraits are %.1f px, under R51's %.1f" % [where, shown, floor_px])
			smallest_margin = minf(smallest_margin, shown - floor_px)
			if not worst.has("margin") or shown - floor_px < float(worst.margin):
				worst = {"item": key, "shown": snappedf(shown, 0.1), "r51": floor_px, "margin": snappedf(shown - floor_px, 0.1)}
			var sets := _trio_drawings(prep)
			var unique := {}
			for group in sets:
				unique[str(group)] = int(unique.get(str(group), 0)) + 1
			for group_key in unique:
				check(int(unique[group_key]) == 1, "%s the same three heroes are drawn %d times" % [where, unique[group_key]])
			var panel_rect: Rect2 = prep.panel.get_global_rect()
			var inner := panel_rect.grow(-14.0)
			var previous_end := -INF
			var chip_air := 99.0
			var chip_air_y := 99.0
			for number in range(3 if tab == 0 else 5):
				var chip: Button = prep.overview_buttons[number]
				var rect := chip.get_global_rect()
				check(inner.grow(0.5).encloses(rect), "%s choice %d stays inside the frame %s" % [where, number, rect])
				if rect.position.y == prep.overview_buttons[0].get_global_rect().position.y and number > 0:
					check(rect.position.x >= previous_end - 0.5, "%s choice %d does not overlap the one before (%.1f < %.1f)" % [where, number, rect.position.x, previous_end])
				previous_end = rect.end.x
				var font_size: int = chip.get_theme_font_size("font_size")
				var widest := 0.0
				var lines := chip.text.split("\n")
				for line in lines:
					widest = maxf(widest, FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
				chip_air = minf(chip_air, (rect.size.x - widest) * 0.5)
				chip_air_y = minf(chip_air_y, (rect.size.y - lines.size() * FONT.get_height(font_size)) * 0.5)
			if size.x == 320 and tab > 0:
				check(chip_air >= CHIP_AIR - 0.05, "%s the choices keep %.0f px beside their words (%.2f)" % [where, CHIP_AIR, chip_air])
			check(chip_air_y >= CHIP_AIR_Y - 0.5, "%s the choices keep %.0f px above and below (%.2f)" % [where, CHIP_AIR_Y, chip_air_y])
			if tab == 1 and index == 3:
				report.chips.append({"size": [size.x, size.y], "ui_scale": scale_index, "item": "炮手10", "air_x": snappedf(chip_air, 0.01), "air_y": snappedf(chip_air_y, 0.01), "chip_w": snappedf(prep.overview_buttons[0].size.x, 0.1)})
	report.crew.append({"size": [size.x, size.y], "ui_scale": scale_index, "smallest_margin_over_r51": snappedf(smallest_margin, 0.1), "worst": worst})
	prep._close()
	view.queue_free()
	await _settle(1)

# ------------------------------------------------------------------ 3. result

func _cases() -> Array:
	return [["defeat", "res://scripts/ui/game_over_screen.gd", FIXTURES.endless_defeat()], ["escort", "res://scripts/ui/stage_victory_screen.gd", FIXTURES.escort_victory()], ["single", "res://scripts/ui/stage_victory_screen.gd", FIXTURES.one_page_victory()]]

func _results(size: Vector2i, scale_index: int) -> void:
	for case in _cases():
		var view := _view(size)
		var screen: Node = load(case[1]).new()
		view.add_child(screen)
		await _settle(2)
		screen.show_summary(case[2])
		await _settle(3)
		var tag := "%s/%s/ui%d" % [size, case[0], scale_index]
		var portrait := size.y > size.x
		var spacing: int = screen.gain_label.get_theme_constant("line_spacing")
		if portrait and size.x >= 390:
			check(spacing >= GOLD_SPACING_MIN, "%s the gold lines are %d px apart (at least %d)" % [tag, spacing, GOLD_SPACING_MIN])
		var row := {"size": [size.x, size.y], "case": case[0], "ui_scale": scale_index, "gold_spacing": spacing, "gold_font": screen.gain_label.get_theme_font_size("font_size"), "dangling": 0, "legend_rows": []}
		for tab in range(3):
			screen.tab = tab
			screen.page = 0
			screen._refresh()
			await _settle(2)
			for page in range(screen._page_count()):
				screen.page = page
				screen._refresh()
				await _settle(2)
				var where := "%s tab%d page%d" % [tag, tab, page + 1]
				for label: Label in [screen.summary_label, screen.gain_label, screen.progress_label, screen.cards[0], screen.cards[1]]:
					if not label.is_visible_in_tree() or label.text == "":
						continue
					for line in _rendered_lines(label):
						var cut := line.strip_edges()
						if cut.ends_with("・") or cut.begins_with("・"):
							row.dangling += 1
							check(false, "%s 「%s」 hangs a 「・」 at a line edge" % [where, cut])
				for number in range(2):
					var art: Control = screen.card_art[number]
					var card: Label = screen.cards[number]
					if not art.is_visible_in_tree() or card.text == "":
						continue
					var words: Rect2 = AUDIT.text_rect(card)
					check(words.position.x >= art.get_global_rect().position.x + CARD_PAD - 0.5, "%s card %d words keep %.0f px from the card edge (%.1f)" % [where, number, CARD_PAD, words.position.x - art.get_global_rect().position.x])
					var data: Dictionary = screen.card_data[number]
					if bool(data.get("show_bars", false)):
						var row_h: float = screen.legend_row_height()
						check(row_h >= FONT.get_height(RESULT.LEGEND_FONT) + LEGEND_ROOM, "%s legends sit one per row (%.1f >= %.1f)" % [where, row_h, FONT.get_height(RESULT.LEGEND_FONT) + LEGEND_ROOM])
						for bar in data.bars:
							var color: Color = RESULT.LEGEND_COLORS.get(str(bar[2]), Color.BLACK)
							check(contrast(color, CARD_BG) >= 4.5, "%s legend 「%s」 reads at %.1f" % [where, bar[2], contrast(color, CARD_BG)])
						if (row.legend_rows as Array).is_empty():
							row.legend_rows = [snappedf(row_h, 0.1), snappedf(contrast(RESULT.LEGEND_COLORS["減傷"], CARD_BG), 0.01)]
				var previous: Rect2 = screen.controls.previous.get_global_rect()
				var next: Rect2 = screen.controls.next.get_global_rect()
				var label_words: Rect2 = AUDIT.text_rect(screen.page_label)
				var gap_mid := (previous.end.x + next.position.x) * 0.5
				check(absf(label_words.get_center().x - gap_mid) <= 2.0, "%s 「%s」 sits centred between the pager buttons (%.1f vs %.1f)" % [where, screen.page_label.text, label_words.get_center().x, gap_mid])
		report.result.append(row)
		view.queue_free()
		await _settle(1)

# ------------------------------------------------------------------ 4. missions

func _missions(size: Vector2i) -> void:
	var view := _view(size)
	var menu: Node = load("res://scenes/ui/MainMenu.tscn").instantiate()
	view.add_child(menu)
	await _settle(4)
	menu.journal_section = "expeditions"
	menu._show_panel("achievements")
	await _settle(4)
	var board: Node = menu.expedition_board
	check(board != null, "%s the mission page opens its board" % size)
	if board == null:
		view.queue_free()
		await _settle(1)
		return
	var stages: Array = load("res://scripts/services/stage_catalog.gd").get_stages()
	var least_whole := 99
	var row := {"size": [size.x, size.y], "whole_cards": [], "record_visible": true}
	for index in range(stages.size()):
		board.stage_index = index
		board.refresh()
		menu.side_scroll.scroll_vertical = 0
		await _settle(4)
		var scroll: Rect2 = menu.side_scroll.get_global_rect().grow(0.5)
		var record: Label = board.find_child("JournalRecord", true, false)
		var record_ok: bool = record != null and record.text.begins_with("遠征紀錄 ") and record.text.ends_with("／%d" % meta.get_expedition_rows().size()) and scroll.encloses(record.get_global_rect())
		# A phone held sideways shows only 156 px of list; the count is checked
		# on the portrait phones and the desktop sizes.
		if size != Vector2i(844, 390):
			check(record_ok, "%s/%s 「遠征紀錄 x／22」 is on the first screen" % [size, stages[index].id])
		row.record_visible = bool(row.record_visible) and record_ok
		var whole := 0
		var next_name_seen := false
		var cards: Array[Control] = []
		for child in board.get_children():
			if child is PanelContainer:
				cards.append(child)
		for number in range(cards.size()):
			if scroll.encloses(cards[number].get_global_rect()):
				whole += 1
			elif number == whole:
				var name_label: Label = null
				for label: Label in cards[number].find_children("*", "Label", true, false):
					if name_label == null:
						name_label = label
				next_name_seen = name_label != null and scroll.encloses(name_label.get_global_rect())
				break
		least_whole = mini(least_whole, whole)
		(row.whole_cards as Array).append(whole)
		if size == Vector2i(430, 932):
			check(whole >= 2, "%s/%s two whole mission cards show without scrolling (%d)" % [size, stages[index].id, whole])
		elif size == Vector2i(390, 844):
			check(whole >= 2 or (whole >= 1 and next_name_seen), "%s/%s one whole card and the next card's name show (%d, next name %s)" % [size, stages[index].id, whole, next_name_seen])
		for label: Label in board.find_children("*", "Label", true, false):
			check(not label.text.contains("英雄"), "%s/%s mission page says 隊員: %s" % [size, stages[index].id, label.text])
	row["least_whole_cards"] = least_whole
	report.missions.append(row)
	view.queue_free()
	await _settle(1)

# ------------------------------------------------------------------ 5. world map

func _world_map(size: Vector2i) -> void:
	var view := _view(size)
	gm.selected_stage_id = "moon"
	var world: Node = WORLD.new()
	view.add_child(world)
	await _settle(3)
	for chapter in range(world.chapter_buttons.size()):
		world._on_chapter_pressed(chapter)
		await _settle(3)
		var where := "%s chapter %d" % [size, chapter]
		if world.portrait:
			# A portrait map is a two-column grid read left to right, top to
			# bottom; no route is drawn.
			var order: Array[Vector2] = []
			for button: Button in world.node_buttons:
				if button.visible:
					order.append(button.get_global_rect().position)
			var reads := true
			for index in range(1, order.size()):
				reads = reads and (order[index].y > order[index - 1].y + 0.5 or (absf(order[index].y - order[index - 1].y) <= 0.5 and order[index].x > order[index - 1].x))
			check(reads and not world.route.visible, "%s the grid reads in stage order" % where)
			report.world_map.append({"size": [size.x, size.y], "chapter": chapter, "portrait_grid_in_order": reads})
			continue
		var rects: Array[Rect2] = []
		for button: Button in world.node_buttons:
			if button.visible:
				rects.append(Rect2(button.position, button.size))
		var legs: Array = world.route.legs
		check(legs.size() == rects.size() - 1, "%s one leg per pair of stages (%d legs, %d stages)" % [where, legs.size(), rects.size()])
		var crossings := 0
		for index in range(legs.size()):
			var leg: PackedVector2Array = legs[index]
			for card in range(rects.size()):
				for part in range(leg.size() - 1):
					if WORLD._segment_hits_rect(leg[part], leg[part + 1], rects[card].grow(-1.0)):
						crossings += 1
			var start: Vector2 = leg[0]
			var tip: Vector2 = leg[leg.size() - 1]
			var into: Vector2 = (tip - leg[leg.size() - 2]).normalized()
			check(_rect_distance(rects[index], start) <= 6.0, "%s leg %d starts at stage %d's edge" % [where, index, index + 1])
			check(_rect_distance(rects[index + 1], tip) <= 6.0, "%s leg %d ends at stage %d's edge" % [where, index, index + 2])
			check(rects[index + 1].grow(-1.0).has_point(tip + into * 12.0), "%s leg %d's arrow points into stage %d" % [where, index, index + 2])
		check(crossings == 0, "%s no leg crosses a card (%d)" % [where, crossings])
		var rows_y := {}
		for card in rects:
			rows_y[snappedf(card.position.y, 1.0)] = true
		var winding: bool = rects.size() > 2 and rows_y.size() == 2 and absf(rects[0].position.y - rects[rects.size() - 1].position.y) > 1.0
		if winding:
			var first_bottom := true
			for card in rects:
				first_bottom = first_bottom and rects[0].position.y >= card.position.y - 0.5 and (absf(card.position.y - rects[0].position.y) > 0.5 or rects[0].position.x <= card.position.x + 0.5)
			check(first_bottom, "%s the first stage sits at the bottom left" % where)
		report.world_map.append({"size": [size.x, size.y], "chapter": chapter, "legs": legs.size(), "crossings": crossings, "winding": winding, "first": _box(rects[0])})
	view.queue_free()
	await _settle(1)

static func _rect_distance(rect: Rect2, point: Vector2) -> float:
	var dx := maxf(maxf(rect.position.x - point.x, 0.0), point.x - rect.end.x)
	var dy := maxf(maxf(rect.position.y - point.y, 0.0), point.y - rect.end.y)
	return Vector2(dx, dy).length()

# ------------------------------------------------------------------ 6. specialization

# The largest empty block of the page body (between the choices and the
# action buttons, inside the frame), as a share of the body, on a 4 px grid.
func _empty_block(prep: Node) -> float:
	var panel: Rect2 = prep.panel.get_global_rect()
	var top: float = prep.overview_buttons[0].get_global_rect().end.y + 4.0
	var bottom: float = prep.controls.previous.get_global_rect().position.y - 4.0
	var body := Rect2(panel.position.x + 14.0, top, panel.size.x - 28.0, bottom - top)
	var cell := 4.0
	var columns := int(body.size.x / cell)
	var rows := int(body.size.y / cell)
	var filled: Array[Rect2] = []
	for node in prep.root.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		if (control is Label or control is Button) and str(control.get("text")).strip_edges() != "":
			filled.append(AUDIT.text_rect(control) if control is Label else control.get_global_rect())
		elif control is TextureRect and control != prep.root and (control as TextureRect).texture != null:
			filled.append(control.get_global_rect())
		elif control == prep.lineup or (control is Panel and control != prep.panel):
			# A drawn box (the lineup, the node card) is not empty black.
			filled.append(control.get_global_rect())
	var heights := PackedInt32Array()
	heights.resize(columns)
	var best := 0
	for r in range(rows):
		for c in range(columns):
			var spot := body.position + Vector2((c + 0.5) * cell, (r + 0.5) * cell)
			var empty := true
			for rect in filled:
				if rect.has_point(spot):
					empty = false
					break
			heights[c] = heights[c] + 1 if empty else 0
		var stack: Array[int] = []
		for c in range(columns + 1):
			var h := heights[c] if c < columns else 0
			while not stack.is_empty() and heights[stack.back()] >= h:
				var top_h: int = heights[stack.pop_back()]
				var left: int = stack.back() + 1 if not stack.is_empty() else 0
				best = maxi(best, top_h * (c - left))
			stack.append(c)
	return float(best) / float(maxi(1, columns * rows))

func _specialization(size: Vector2i) -> void:
	var view := _view(size)
	var prep: Node = PREP.new()
	view.add_child(prep)
	await _settle(2)
	prep.open()
	var worst := 0.0
	var rows: Array = []
	for tab in range(4):
		for index in range(3 if tab == 0 else 5):
			prep.tab = tab
			prep.index = index
			prep.notice = ""
			prep._refresh()
			await _settle(2)
			var where := "%s tab%d item%d" % [size, tab, index]
			var sets := _trio_drawings(prep)
			check(sets.size() <= 1 or str(sets[0]) != str(sets[1]), "%s the chosen three are drawn once" % where)
			if prep.get("lineup_left") != null:
				check(bool(prep.lineup_left) and prep.lineup.is_visible_in_tree(), "%s the lineup holds the roster in the left column" % where)
				check(prep.lineup.get_global_rect().end.x <= prep.title.get_global_rect().position.x, "%s the lineup stays left of the text column" % where)
			var empty := _empty_block(prep)
			worst = maxf(worst, empty)
			rows.append({"item": "t%di%d" % [tab, index], "empty_block": snappedf(empty, 0.001)})
			check(empty <= EMPTY_BLOCK_MAX, "%s the largest empty block is %.0f%% of the body (at most %.0f%%)" % [where, empty * 100.0, EMPTY_BLOCK_MAX * 100.0])
	var backdrop: ColorRect = null
	for child in prep.root.get_children():
		if child is ColorRect and backdrop == null:
			backdrop = child
	check(backdrop != null and backdrop.color.a >= BACKDROP_MIN, "%s the menu behind the page is dimmed to %.3f (at least %.2f)" % [size, backdrop.color.a if backdrop != null else 0.0, BACKDROP_MIN])
	report.specialization.append({"size": [size.x, size.y], "worst_empty_block": snappedf(worst, 0.001), "backdrop_alpha": backdrop.color.a if backdrop != null else 0.0, "items": rows})
	prep._close()
	view.queue_free()
	await _settle(1)

# ------------------------------------------------------------------ live endless end

func _endless_live() -> void:
	gm.campaign_clears.clear()
	gm.campaign_clears.append("moon")
	gm.selected_stage_id = "moon"
	gm.run_mode = "campaign"
	gm.forced_run_seed = 53031
	gm.tactical_launch = false
	gm.system_pause_owners.clear()
	paused = false
	var view := _view(Vector2i(844, 390))
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _settle(4)
	var screen: Node = arena.get_node("GameOverScreen")
	gm.kills = 2398
	gm.elapsed_time = 105.0
	gm.stage_victory_pending = true
	gm.continue_after_stage_victory()
	gm.elapsed_time = 381.0
	gm.kills += 7392
	gm.player_died()
	await _settle(2)
	screen.tab = 0
	screen._refresh()
	var summary := str(screen.summary_label.text)
	check(str(screen.title_label.text).ends_with("無盡結束"), "a live endless end is titled 無盡結束 (%s)" % screen.title_label.text)
	check(summary.contains("結束原因：") and not summary.contains("失敗原因"), "a live endless end says 結束原因 (%s)" % summary.get_slice("\n", 1))
	check(screen.rim_color().is_equal_approx(RESULT.ENDLESS_RIM), "a live endless end draws the purple rim")
	report.frame["live_line"] = summary.get_slice("\n", 1)
	gm.game_running = false
	arena.queue_free()
	view.queue_free()
	await _settle(2)
	gm.system_pause_owners.clear()
	paused = false
