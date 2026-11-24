extends SceneTree

# R52 B line gate: targets can be found, words never lie on the squad.
#   1. Moon bloom: its own colours and shape (not the red lock-on circle), a
#      countdown band outside the ring, an edge hint with the walk whenever
#      the bud is out of sight; a natural bot cuts the first bud within 40 s
#      in at least 8 of 10 seeds.
#   2. Wedge ground template: an arrow whose tip follows the walk (within 30
#      degrees of the captain's travel); the three formation colours stand
#      off every floor tile.
#   3. 時輪工坊: the far socket is at least 1.8 times the near socket's walk,
#      both from the core and from the captain at the drop; both start whole
#      on screen and off the HUD and carry 近座／遠座 with their numbers.
#   4. Verdict words and damage numbers sit on a dark backing and never on a
#      member's body box (0 frames).
# Real arenas, natural spawns. The bots use only a player's inputs (desktop:
# WASD, Space for 旋斬, Q, 1 for level-up cards; phone: the touch stick vector
# the joystick sets, touches on the 旋斬 and formation buttons) and only what
# a player sees (the bud on screen, or its edge hint). HP, damage and time
# are never written. The forge sweep calls the spawn rule directly for twelve
# elite directions on the live screen (geometry only, no play).
#
# Run (isolated save required):
#   CV_QA_PROFILE=combat_targets_r52 godot --headless --fixed-fps 60 --path . \
#     --script res://scripts/debug/combat_targets_r52_test.gd [-- phone] [out=<json>] [only=<section>]
# `phone` = 844x390 with touch device hints, `phone3` = a 3x phone (2532x1170
# viewport, 844x390 layout), otherwise 1280x720 desktop.
# Sections: unit, bloom, wedge, forge, words (only= runs one; the gate needs all).
# Game scripts are loaded after the autoloads exist.
var CLARITY: GDScript
var EDGE: GDScript
var ENEMY: GDScript
var BLOOM: GDScript
var CORE: GDScript
var TEMPLATE: GDScript
var NUMBER: GDScript
var FONT: Font
var gm: Node
var meta: Node
var phone := false
# `phone3`: a 3x phone (2532x1170 viewport px, 844x390 layout px), as in the
# review captures; the same touch inputs.
var phone3 := false
var view: SubViewport
var arena: Node
var hud: Node
var keys_down: Dictionary = {}
var spin_down := false
var formation_cooldown := 0
var failures: Array[String] = []
var checks := 0
var report: Dictionary = {}

const BLOOM_SEEDS := 10
const BLOOM_SEED_BASE := 52900
const BLOOM_DEADLINE := 40.0
const BLOOM_PASS_SHARE := 0.8
# A player's reaction to a new bud before walking (seconds).
const REACTION := 0.4
# The distracted run walks away this long first, so the bud leaves the screen.
const AWAY_SECONDS := 1.6
const WEDGE_LIMIT_DEG := 30.0
const FAR_RATIO := 1.8
const FLOOR_DELTA_E := 30.0
const CORE_CONTRAST := 3.0
const LOCK_RED := Color("ff586f")
const WORD_SCENARIOS := [
	{"id": "seal", "stage": "moon", "seconds": 70.0, "seed": 51001, "bot": "seal"},
	{"id": "veil", "stage": "veil", "seconds": 46.0, "seed": 51006, "bot": "wander"},
	{"id": "tide", "stage": "tide", "seconds": 50.0, "seed": 51008, "bot": "seal"},
	{"id": "bloom", "stage": "bloom", "seconds": 46.0, "seed": 51009, "bot": "wander"},
	{"id": "forge", "stage": "forge", "seconds": 60.0, "seed": 51010, "bot": "forge"},
]

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("COMBAT_TARGETS_R52 FAIL: " + label)

func _view_name() -> String:
	return "phone3" if phone3 else ("phone" if phone else "desktop")

func _initialize() -> void:
	await process_frame
	gm = root.get_node("GameManager")
	meta = root.get_node("MetaProgress")
	CLARITY = load("res://scripts/vfx/combat_clarity.gd")
	EDGE = load("res://scripts/ui/hud_edge_hints.gd")
	ENEMY = load("res://scripts/enemies/enemy.gd")
	BLOOM = load("res://scripts/vfx/moon_bloom.gd")
	CORE = load("res://scripts/vfx/forge_core.gd")
	TEMPLATE = load("res://scripts/heroes/formation_ground_template.gd")
	NUMBER = load("res://scripts/vfx/damage_number.gd")
	FONT = load("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
	var profile := OS.get_environment("CV_QA_PROFILE")
	if profile.is_empty() or not "qa_" in str(meta.save_path):
		printerr("COMBAT_TARGETS_R52 refused: isolated QA profile required")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	phone3 = args.has("phone3")
	phone = args.has("phone") or phone3
	var out := ""
	var only := ""
	for arg in args:
		if arg.begins_with("out="):
			out = arg.trim_prefix("out=")
		if arg.begins_with("only="):
			only = arg.trim_prefix("only=")
	root.get_node("AudioManager").set_muted(true)
	var tuning: GDScript = load("res://scripts/services/mobile_tuning.gd")
	if phone3:
		tuning.set_device_hints_override_for_tests({"ua_phone": true, "ua_mobile": true, "touch_available": true, "mouse_available": false, "mobile_os": true, "native_form_factor": "phone", "native_ui_size": Vector2(844, 390)})
	elif phone:
		tuning.set_device_hints_override_for_tests({"ua_phone": true, "ua_mobile": true, "touch_available": true, "mouse_available": false})
	else:
		tuning.set_device_hints_override_for_tests({"ua_phone": false, "ua_mobile": false, "touch_available": false, "mouse_available": true})
	report = {"view": "phone3 2532x1170 (844x390 layout)" if phone3 else ("phone 844x390" if phone else "desktop 1280x720"), "version": str(ProjectSettings.get_setting("application/config/version"))}
	var started := Time.get_ticks_msec()
	if only in ["", "unit"]:
		_unit_checks()
	if only in ["", "bloom"]:
		await _bloom_section()
	if only in ["", "wedge"]:
		await _wedge_section()
	if only in ["", "forge"]:
		await _forge_section()
	if only in ["", "words"]:
		await _words_section()
	report["seconds"] = snappedf(float(Time.get_ticks_msec() - started) / 1000.0, 0.1)
	CLARITY.recording = false
	tuning.set_device_hints_override_for_tests({})
	if out != "":
		var path := out if out.is_absolute_path() or out.begins_with("res://") else "res://" + out
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			report["checks"] = checks
			report["failures"] = failures
			file.store_string(JSON.stringify(report, "\t"))
	var directory := DirAccess.open(OS.get_user_data_dir())
	if directory != null:
		for filename in directory.get_files():
			if filename.begins_with("qa_%s_" % profile):
				DirAccess.remove_absolute(OS.get_user_data_dir().path_join(filename))
	print("COMBAT_TARGETS_R52 status=%s view=%s checks=%d failures=%s" % ["PASS" if failures.is_empty() else "FAIL", _view_name(), checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- unit checks

static func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)

static func _luminance(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)

static func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a) + 0.05
	var lb := _luminance(b) + 0.05
	return maxf(la, lb) / minf(la, lb)

static func _lab(c: Color) -> Vector3:
	var r := _lin(c.r)
	var g := _lin(c.g)
	var b := _lin(c.b)
	var x := (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
	var y := 0.2126 * r + 0.7152 * g + 0.0722 * b
	var z := (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	return Vector3(116.0 * float(f.call(y)) - 16.0, 500.0 * (float(f.call(x)) - float(f.call(y))), 200.0 * (float(f.call(y)) - float(f.call(z))))

static func _delta_e(a: Color, b: Color) -> float:
	return _lab(a).distance_to(_lab(b))

static func _hue_gap(a: Color, b: Color) -> float:
	var gap := absf(a.h - b.h) * 360.0
	return minf(gap, 360.0 - gap)

func _fonts_cover(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c > 0x7f and not FONT.has_char(c):
			return false
	return true

func _unit_checks() -> void:
	var unit := {}
	# --- 1. the bloom's own look
	var palette: Array[Color] = [BLOOM.MOON_WHITE, BLOOM.MOON_VIOLET, BLOOM.MOON_GOLD]
	_check(_hue_gap(BLOOM.MOON_VIOLET, LOCK_RED) >= 60.0 and BLOOM.MOON_WHITE.s < 0.1 and _hue_gap(BLOOM.MOON_GOLD, LOCK_RED) >= 40.0, "the bloom's colours stay off the lock-on red (violet %.0f°, gold %.0f° away)" % [_hue_gap(BLOOM.MOON_VIOLET, LOCK_RED), _hue_gap(BLOOM.MOON_GOLD, LOCK_RED)])
	var edge: PackedVector2Array = BLOOM.rosette(BLOOM.CUT_RADIUS, BLOOM.ROSETTE_LOBES, BLOOM.ROSETTE_DEPTH)
	var low := INF
	var high := 0.0
	var dips := 0
	for i in range(edge.size()):
		low = minf(low, edge[i].length())
		high = maxf(high, edge[i].length())
		if i > 0 and i < edge.size() - 1 and edge[i].length() < edge[i - 1].length() and edge[i].length() <= edge[i + 1].length():
			dips += 1
	_check(is_equal_approx(high, BLOOM.CUT_RADIUS) and high - low >= 8.0 and dips == BLOOM.ROSETTE_LOBES, "the cut area is a scalloped rosette, not a plain circle (%d lobes, %.0f px deep)" % [dips, high - low])
	_check(BLOOM.TIMER_GAP >= 10.0 and BLOOM.TIMER_WIDTH >= 8.0, "the countdown is a thick band outside the rosette")
	var bsrc := FileAccess.get_file_as_string("res://scripts/vfx/moon_bloom.gd")
	_check(bsrc.contains("draw_arc(Vector2.ZERO, band_radius, -PI * 0.5, -PI * 0.5 + TAU * left, 64, timer_tone(), TIMER_WIDTH, true)") and bsrc.contains("_bud(40.0 + 16.0 * open, open, MOON_WHITE, 1.0)") and not bsrc.contains("Color(HAZARD, 0.95), 3.5, true)"), "the live bud draws the moon flower and the violet band, not the R51 pink ring")
	# --- edge hint rules
	var view := Rect2(0, 0, 844, 390)
	var boxes: Array[Rect2] = [Rect2(8, 8, 200, 60)]
	_check(EDGE.target_in_sight(Vector2(400, 200), view, boxes) and not EDGE.target_in_sight(Vector2(900, 200), view, boxes) and not EDGE.target_in_sight(Vector2(50, 30), view, boxes) and not EDGE.target_in_sight(Vector2(400, 4), view, boxes), "a bud is in sight only on screen and off every HUD box")
	var spot: Vector2 = EDGE.hint_spot(Vector2(1400, 200), view, boxes)
	_check(spot.is_finite() and view.has_point(spot) and spot.x > 700.0, "a bud past the right edge gets its hint at the right edge (%s)" % str(spot))
	var label_box: Rect2 = EDGE.target_label_box(spot, spot.direction_to(Vector2(1400, 200)), "走3秒", view, boxes)
	_check(view.encloses(label_box) and label_box.get_center().x < spot.x, "the walk label sits inward of the icon, on screen")
	for text in ["走1秒", "走12秒", "近座", "遠座", CORE.socket_detail("near"), CORE.socket_detail("far")]:
		_check(_fonts_cover(text), "the subset font covers %s" % text)
	_check(CORE.socket_detail("near") == "緩速3秒" and CORE.socket_detail("far") == "緩速5秒・易傷30%", "socket plates carry the real numbers: %s / %s" % [CORE.socket_detail("near"), CORE.socket_detail("far")])
	# --- 2. the wedge arrow and the floor contrast
	var wedge: PackedVector2Array = TEMPLATE.shape_points("wedge")
	var tip := -INF
	var lateral := 0.0
	for point in wedge:
		tip = maxf(tip, point.x)
		lateral += point.y
	var straight := true
	for i in range(1, TEMPLATE.POINTS / 2 - 1):
		var a: Vector2 = wedge[0]
		var b: Vector2 = wedge[TEMPLATE.POINTS / 2 - 1]
		if absf((b - a).cross(wedge[i] - a)) / (b - a).length() > 0.5:
			straight = false
	var dart: PackedVector2Array = TEMPLATE.dart_points()
	# R53 (B1) rule change: the V is small and the captain stands at its point,
	# so the tip is just ahead of the captain (R52: more than 200 px ahead).
	_check(straight and absf(lateral) < 1.0 and tip > 0.0 and tip <= 30.0 and dart[0].x > TEMPLATE.TIP_AHEAD and absf(dart[0].y) < 0.01, "the wedge is a straight-armed V capped by a dart pointing forward, its tip just ahead of the captain (tip %.0f)" % tip)
	var half_angle := rad_to_deg(atan2(TEMPLATE.ARM_SPREAD, TEMPLATE.TIP_AHEAD - TEMPLATE.ARM_BACK))
	_check(half_angle <= 40.0, "the V reads as an arrowhead, not a right angle (half angle %.0f°)" % half_angle)
	# R53 (B1) rule change: the V no longer encloses the members' slots (they
	# reach 212 px to each side, more than a fifth of a phone screen); the
	# captain stands at its point and both arms trail behind the captain.
	# (combat_lines_r53_test.gd measures its size on screen.)
	_check(wedge[0].x < 0.0 and wedge[TEMPLATE.POINTS - 1].x < 0.0 and TEMPLATE.ARM_BACK < 0.0, "both wedge arms trail behind the captain (ends at x %.0f)" % wedge[0].x)
	var floors := _floor_colours()
	var worst := {}
	for id in ["wedge", "ring", "scatter"]:
		var colour: Color = TEMPLATE.COLORS[id]
		var core: Color = colour.lerp(Color.WHITE, TEMPLATE.CORE_LIFT)
		var least_delta := INF
		var least_contrast := INF
		var where := ""
		for name in floors:
			var ground: Color = floors[name]
			var under := ground.lerp(TEMPLATE.INK, TEMPLATE.SHADOW_ALPHA)
			var band := under.lerp(colour, TEMPLATE.BAND_ALPHA)
			var delta := _delta_e(band, ground)
			if delta < least_delta:
				least_delta = delta
				where = name
			least_contrast = minf(least_contrast, _contrast(core, under))
		worst[id] = {"delta_e_min": snappedf(least_delta, 0.1), "floor": where, "core_contrast_min": snappedf(least_contrast, 0.01)}
		_check(least_delta >= FLOOR_DELTA_E, "%s band stands off every floor (ΔE %.1f on %s, need %.0f)" % [id, least_delta, where, FLOOR_DELTA_E])
		_check(least_contrast >= CORE_CONTRAST, "%s core line against its dark underlay (%.2f:1)" % [id, least_contrast])
	unit["template_floor_contrast"] = worst
	unit["floors"] = floors.size()
	_check(_hue_gap(TEMPLATE.COLORS.wedge, TEMPLATE.COLORS.ring) >= 90.0 and _hue_gap(TEMPLATE.COLORS.ring, TEMPLATE.COLORS.scatter) >= 90.0 and _hue_gap(TEMPLATE.COLORS.wedge, TEMPLATE.COLORS.scatter) >= 90.0, "the three formation colours are far apart in hue")
	var rsrc := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	_check(rsrc.contains("var tone: Color = Color(\"08121f\", 0.75) if pass_index == 0 else stage_edge") and not rsrc.contains("draw_line(tip - direction * 18, tip, color, 3, true)"), "the seal's direction arrow uses the seal's colour, not the wedge orange")
	# --- 3. the forge ratio on the R47 bands
	var captain := Vector2(640, 360)
	var band := Rect2(220, 200, 820, 320)
	var phone_band := Rect2(0, 0, 384, 101)
	var ratios: Array = []
	for b in [band, phone_band]:
		var c0: Vector2 = Vector2(192, 50) if b == phone_band else captain
		for k in range(12):
			var dir := Vector2.RIGHT.rotated(TAU * float(k) / 12.0)
			var core_at: Vector2 = CORE.clamp_to(b, CORE.drop_at(c0, c0 + dir * 500.0))
			var spots: Dictionary = CORE.pick_sockets(c0, core_at, dir, b)
			var fixed: Dictionary = CORE.sockets_far_ratio(spots, core_at, c0, b, Transform2D.IDENTITY, [], Vector2.ZERO, Vector2.ZERO, 1.0, false)
			var ratio: float = CORE.far_ratio(fixed, core_at)
			ratios.append(snappedf(ratio, 0.01))
			var ok: bool = b.grow(0.5).has_point(fixed.near) and b.grow(0.5).has_point(fixed.far) and Vector2(fixed.near).distance_to(fixed.far) >= CORE.SOCKET_RADIUS * 2.0 and Vector2(fixed.near).distance_to(core_at) >= CORE.SOCKET_RADIUS + CORE.PICK_RADIUS and Vector2(fixed.far).distance_to(c0) >= Vector2(fixed.near).distance_to(c0)
			if b == band:
				_check(ratio >= FAR_RATIO and ok, "desktop band, elite at %d°: far %.2f× near and both usable" % [k * 30, ratio])
			else:
				_check(ok, "phone band, elite at %d°: both sockets usable (ratio %.2f)" % [k * 30, ratio])
	unit["band_ratios"] = ratios
	# --- 4. words off the bodies
	var bodies: Array = [Rect2(100, 100, 40, 80)]
	var shift: Vector2 = CLARITY.clear_shift(Rect2(90, 120, 60, 24), bodies, Rect2(0, 0, 400, 400))
	_check(shift.is_finite() and not Rect2(Vector2(90, 120) + shift, Vector2(60, 24)).intersects(bodies[0]) and shift.length() <= 70.0, "a word on a body takes the shortest way off (%s)" % str(shift))
	var boxed: Array = [Rect2(0, 0, 400, 90), Rect2(0, 130, 400, 300), Rect2(0, 0, 50, 400), Rect2(300, 0, 100, 400)]
	_check(not CLARITY.clear_shift(Rect2(100, 95, 120, 60), boxed, Rect2(0, 0, 400, 400)).is_finite(), "a word with no clear spot nearby is reported (and hidden)")
	_check(CLARITY.clear_shift(Rect2(10, 10, 20, 20), bodies) == Vector2.ZERO, "a clear word does not move")
	var number: Node2D = NUMBER.new()
	root.add_child(number)
	number.pool_on_acquire()
	number.pool_reset({"value": "爆擊 1046", "position": root.get_visible_rect().size * 0.5, "color": Color.WHITE, "font_size": 22})
	number._measure_backing()
	var pill: Vector2 = number.backing_size
	var text_w: float = number.value_label.get_theme_font("font").get_string_size("爆擊 1046", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	_check(pill.x >= text_w and pill.x <= text_w + 40.0 and pill.y >= 20.0 and number.get_child_count() == 1 and number.backing_shown, "a damage number carries a pill the size of its words (%.0f×%.0f for %.0f px of text), still one child" % [pill.x, pill.y, text_w])
	number.pool_on_release()
	_check(not number.backing_shown, "a released number hides its pill")
	number.free()
	report["unit"] = unit

# Every theme's field and road colour, as the ground shader paints them.
func _floor_colours() -> Dictionary:
	var background: GDScript = load("res://scripts/arena/r36_loop_world_background.gd")
	var tiles: Dictionary = background.TILE_PATHS
	var average := {}
	for id in tiles:
		var texture: Texture2D = load(str(tiles[id]))
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		image.resize(32, 32)
		var sum := Vector3.ZERO
		for y in range(32):
			for x in range(32):
				var c := image.get_pixel(x, y)
				sum += Vector3(c.r, c.g, c.b)
		sum /= 1024.0
		average[id] = Color(sum.x, sum.y, sum.z)
	var out := {}
	for theme in background.THEMES:
		var config: Dictionary = background.THEMES[theme]
		var field: Color = average[str(config.tile)]
		var road: Color = average[str(config.get("road_tile", config.tile))]
		var ft: Color = config.field
		var rt: Color = config.road
		out[theme + "/field"] = Color(minf(1.0, field.r * ft.r * 0.82), minf(1.0, field.g * ft.g * 0.82), minf(1.0, field.b * ft.b * 0.82))
		out[theme + "/road"] = Color(minf(1.0, road.r * rt.r), minf(1.0, road.g * rt.g), minf(1.0, road.b * rt.b))
	return out

# ---------------------------------------------------------------- arena + inputs

func _open(stage: String, seed: int) -> void:
	meta.reset_progress()
	CLARITY.reset_for_tests()
	gm.selected_stage_id = stage
	gm.forced_run_seed = seed
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	gm.pending_starting_formal = false
	view = SubViewport.new()
	view.size = Vector2i(2532, 1170) if phone3 else (Vector2i(844, 390) if phone else Vector2i(1280, 720))
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	arena = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	for i in range(4):
		await process_frame
	hud = arena.get_node("HUD")

func _close() -> void:
	_release_all()
	gm.game_running = false
	CLARITY.recording = false
	view.queue_free()
	for i in range(3):
		await process_frame

func _key(physical: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	event.keycode = physical
	event.pressed = pressed
	Input.parse_input_event(event)

func _release_all() -> void:
	for key in keys_down.keys():
		_key(key, false)
	keys_down.clear()
	_spin(false)
	gm.set_touch_move_vector(Vector2.ZERO)

func _steer(direction: Vector2) -> void:
	if phone:
		gm.set_touch_move_vector(direction.limit_length(1.0))
		return
	var want := {}
	if direction.length() > 0.2:
		var d := direction.normalized()
		if d.x > 0.38: want[KEY_D] = true
		if d.x < -0.38: want[KEY_A] = true
		if d.y > 0.38: want[KEY_S] = true
		if d.y < -0.38: want[KEY_W] = true
	for key in keys_down.keys():
		if not want.has(key):
			_key(key, false)
			keys_down.erase(key)
	for key in want.keys():
		if not keys_down.has(key):
			_key(key, true)
			keys_down[key] = true

# 旋斬: Space on a desktop; on a phone a finger held on the 旋斬 button (the
# touch, and the mouse press a browser synthesizes from it).
func _spin(pressed: bool) -> void:
	if pressed == spin_down:
		return
	spin_down = pressed
	if not phone:
		_key(KEY_SPACE, pressed)
		return
	var button: Control = hud.get("active_ability_button") if is_instance_valid(hud) else null
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		return
	var at: Vector2 = hud.root.get_canvas_transform() * button.get_global_rect().get_center()
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.position = at
	touch.pressed = pressed
	view.push_input(touch, true)
	var mouse := InputEventMouseButton.new()
	mouse.device = -1
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = at
	mouse.global_position = at
	mouse.pressed = pressed
	view.push_input(mouse, true)

func _tap_formation() -> void:
	if not phone:
		_key(KEY_Q, true)
		await process_frame
		_key(KEY_Q, false)
		return
	var button: Control = hud.get("formation_button")
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		return
	var at: Vector2 = hud.root.get_canvas_transform() * button.get_global_rect().get_center()
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = at
		touch.pressed = pressed
		view.push_input(touch, true)
		await process_frame

func _press_level_up() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_1
		event.physical_keycode = KEY_1
		event.pressed = pressed
		view.push_input(event, true)

# Paused (level-up cards): pick the first card. True while paused.
func _handle_pause() -> bool:
	if not paused:
		return false
	_steer(Vector2.ZERO)
	_spin(false)
	if gm.get("waiting_for_upgrade") == true:
		_press_level_up()
	return true

func _hints() -> Node:
	return hud.root.find_child("EdgeHints", true, false) if is_instance_valid(hud) else null

func _hud_blockers() -> Array[Rect2]:
	var blockers: Array[Rect2] = []
	for rect in (hud.get("reserved_hud_rects") as Dictionary).values():
		blockers.append(rect)
	return blockers

func _to_layout() -> Transform2D:
	return hud.root.get_canvas_transform().affine_inverse() * view.get_canvas_transform()

func _live(group: String) -> Node2D:
	for node in get_nodes_in_group(group):
		if not bool(node.get("done")):
			return node
	return null

# ---------------------------------------------------------------- 1. bloom

func _bloom_section() -> void:
	var rows: Array = []
	var cut_first := 0
	var cut_by_deadline := 0
	var off_frames := 0
	var hinted_frames := 0
	for i in range(BLOOM_SEEDS):
		var row: Dictionary = await _bloom_run(BLOOM_SEED_BASE + i * 7, false)
		rows.append(row)
		print("R52_BLOOM %s %s" % [_view_name(), JSON.stringify(row)])
		if bool(row.first_cut) and float(row.cut_at) <= BLOOM_DEADLINE:
			cut_first += 1
		if float(row.cut_at) >= 0.0 and float(row.cut_at) <= BLOOM_DEADLINE:
			cut_by_deadline += 1
		off_frames += int(row.off_frames)
		hinted_frames += int(row.hinted_frames)
	# the distracted player: walks away first, then follows the edge hint back
	var away_rows: Array = []
	var away_cut := 0
	for i in range(4):
		var row: Dictionary = await _bloom_run(BLOOM_SEED_BASE + 100 + i * 7, true)
		away_rows.append(row)
		print("R52_BLOOM_AWAY %s %s" % [_view_name(), JSON.stringify(row)])
		if bool(row.first_cut):
			away_cut += 1
		off_frames += int(row.off_frames)
		hinted_frames += int(row.hinted_frames)
	var share := float(cut_first) / float(BLOOM_SEEDS)
	report["bloom"] = {"seeds": BLOOM_SEEDS, "first_bud_cut_within_40s": cut_first, "share": share, "any_cut_within_40s": cut_by_deadline, "runs": rows, "away_runs": away_rows, "away_cut": away_cut, "out_of_sight_frames": off_frames, "hinted_frames": hinted_frames}
	_check(share >= BLOOM_PASS_SHARE, "%s: the first bud is cut within %.0f s in %d of %d seeds (need %.0f%%)" % [_view_name(), BLOOM_DEADLINE, cut_first, BLOOM_SEEDS, BLOOM_PASS_SHARE * 100.0])
	_check(off_frames > 0, "%s: the distracted runs took the bud out of sight (%d frames)" % [_view_name(), off_frames])
	_check(hinted_frames == off_frames, "%s: every frame the bud is out of sight shows its edge hint (%d of %d)" % [_view_name(), hinted_frames, off_frames])

func _bloom_run(seed: int, away: bool) -> Dictionary:
	await _open("bloom", seed)
	var row := {"seed": seed, "away": away, "first_at": -1.0, "first_cut": false, "cut_at": -1.0, "reason": "", "off_frames": 0, "hinted_frames": 0, "unseen_frames": 0}
	var first_id := 0
	var seen_at := -1.0
	var frames := int((BLOOM_DEADLINE + 6.0) * 60.0 * 1.6)
	for frame in range(frames):
		if not gm.game_running or gm.is_game_over or float(gm.elapsed_time) >= BLOOM_DEADLINE:
			break
		if _handle_pause():
			await process_frame
			continue
		var captain: Node2D = gm.player
		var bloom := _live("moon_blooms")
		if bloom != null and is_instance_valid(captain):
			if first_id == 0:
				first_id = bloom.get_instance_id()
				row.first_at = snappedf(float(gm.elapsed_time), 0.01)
			if seen_at < 0.0:
				seen_at = float(gm.elapsed_time)
			var since := float(gm.elapsed_time) - seen_at
			# what a player sees: the bud on screen, or its edge hint
			var hints := _hints()
			if hints != null:
				hints._process(0.0)
			var center: Vector2 = _to_layout() * bloom.global_position
			var in_sight: bool = EDGE.target_in_sight(center, Rect2(Vector2.ZERO, hud.root.size), _hud_blockers())
			var hint_list: Array = hints.get("target_hints") if hints != null else []
			if not in_sight:
				row.off_frames += 1
				if not hint_list.is_empty():
					row.hinted_frames += 1
			var to_bud: Vector2 = bloom.global_position - captain.global_position
			var heading := Vector2.ZERO
			if in_sight:
				heading = to_bud
			elif not hint_list.is_empty():
				heading = Vector2(hint_list[0].at).direction_to(hint_list[0].center) * 200.0
			else:
				row.unseen_frames += 1
			if away and since < AWAY_SECONDS:
				_spin(false)
				_steer(-to_bud.normalized())
			elif since < REACTION:
				_steer(Vector2.ZERO)
			elif heading == Vector2.ZERO:
				_spin(false)
				_steer(Vector2.ZERO)
			elif not in_sight or to_bud.length() > BLOOM.CUT_RADIUS * 0.5:
				_steer(heading / 40.0)
				_spin(in_sight and to_bud.length() <= BLOOM.CUT_RADIUS * 0.85)
			else:
				_steer(to_bud / 80.0)
				_spin(true)
		else:
			seen_at = -1.0
			_spin(false)
			var angle := float(gm.elapsed_time) * 0.45
			_steer(Vector2(cos(angle), sin(angle)) * 0.7)
		await process_frame
		for done_bloom in get_nodes_in_group("moon_blooms"):
			if done_bloom.get_instance_id() == first_id and bool(done_bloom.get("done")) and row.reason == "":
				row.first_cut = bool(done_bloom.get("solved"))
				row.reason = "cut" if row.first_cut else str(done_bloom.get("reason"))
				if row.first_cut:
					row.cut_at = snappedf(float(gm.elapsed_time), 0.01)
		if int(gm.moon_blooms_cut) > 0 and float(row.cut_at) < 0.0:
			row.cut_at = snappedf(float(gm.elapsed_time), 0.01)
		if row.reason != "" and float(row.cut_at) >= 0.0:
			break
	row.casts = int(gm.moon_blooms_cast)
	row.end = snappedf(float(gm.elapsed_time), 0.01)
	await _close()
	return row

# ---------------------------------------------------------------- 2. wedge

func _wedge_section() -> void:
	await _open("moon", 52201)
	var squad: Node = gm.squad_manager
	var template: Node2D = squad.get("ground_template")
	var samples := 0
	var steady := 0
	var steady_over := 0
	var within := 0
	var worst_steady := 0.0
	var ahead_fail := 0
	var last_pos := Vector2.INF
	var heading := Vector2.RIGHT
	var heading_since := 0.0
	var directions: Array[Vector2] = []
	for k in range(8):
		directions.append(Vector2.RIGHT.rotated(TAU * float(k) / 8.0 + 0.3))
	var frames := int(30.0 * 60.0 * 1.6)
	for frame in range(frames):
		if not gm.game_running or gm.is_game_over or float(gm.elapsed_time) >= 30.0:
			break
		if _handle_pause():
			last_pos = Vector2.INF
			await process_frame
			continue
		var choice: Vector2 = directions[int(float(gm.elapsed_time) / 1.7) % directions.size()]
		if choice != heading:
			heading = choice
			heading_since = float(gm.elapsed_time)
		_steer(heading)
		await process_frame
		var captain: Node2D = gm.player
		if not is_instance_valid(captain) or not is_instance_valid(template) or squad.get_formation_id() != "wedge":
			continue
		var at := captain.global_position
		if last_pos.is_finite():
			var velocity := (at - last_pos) * 60.0
			var speed := float(captain.get("move_speed"))
			if velocity.length() >= speed * 0.5:
				samples += 1
				var gap := absf(rad_to_deg(wrapf(template.pointing() - velocity.angle(), -PI, PI)))
				if gap <= WEDGE_LIMIT_DEG:
					within += 1
				if float(gm.elapsed_time) - heading_since >= 0.35:
					steady += 1
					worst_steady = maxf(worst_steady, gap)
					if gap > WEDGE_LIMIT_DEG:
						steady_over += 1
					# the dart's tip lies ahead of the captain along the walk
					var dart_tip: Vector2 = template.get_global_transform() * TEMPLATE.dart_points()[0]
					if (dart_tip - at).dot(velocity.normalized()) < TEMPLATE.TIP_AHEAD * 0.8:
						ahead_fail += 1
		last_pos = at
	await _close()
	var share := float(within) / float(maxi(1, samples))
	report["wedge"] = {"moving_samples": samples, "within_30_share": share, "steady_samples": steady, "steady_worst_deg": snappedf(worst_steady, 0.1), "steady_over_30": steady_over, "tip_behind": ahead_fail}
	print("R52_WEDGE %s %s" % [_view_name(), JSON.stringify(report.wedge)])
	_check(steady > 300 and steady_over == 0, "%s: walking steadily the wedge tip stays within %.0f° of the travel (worst %.1f°, %d samples)" % [_view_name(), WEDGE_LIMIT_DEG, worst_steady, steady])
	_check(share >= 0.95, "%s: %.1f%% of all moving frames within %.0f° (turns included)" % [_view_name(), share * 100.0, WEDGE_LIMIT_DEG])
	_check(ahead_fail == 0, "%s: the dart is always ahead of the captain (%d frames behind)" % [_view_name(), ahead_fail])

# ---------------------------------------------------------------- 3. forge

func _forge_section() -> void:
	await _open("forge", 52310)
	for i in range(30):
		await process_frame
	var captain: Node2D = gm.player
	var parent: Node = arena.get_node_or_null("Runtime")
	if parent == null:
		parent = arena
	var sweep: Array = []
	var worst_ratio := INF
	var worst_captain_ratio := INF
	for k in range(12):
		for reach in [260.0, 520.0]:
			CORE.last_verdict_time = -99.0
			for old in get_nodes_in_group("forge_cores"):
				old.remove_from_group("forge_cores")
				old.queue_free()
			var elite := Node2D.new()
			parent.add_child(elite)
			elite.global_position = captain.global_position + Vector2.RIGHT.rotated(TAU * float(k) / 12.0) * float(reach)
			var core: Node2D = CORE.spawn(parent, elite, captain)
			elite.queue_free()
			if core == null:
				_check(false, "%s: forge sweep %d°/%d spawned no core" % [_view_name(), k * 30, int(reach)])
				continue
			await process_frame
			await process_frame
			var row := _socket_row(core, captain)
			row["dir"] = k * 30
			row["reach"] = reach
			sweep.append(row)
			worst_ratio = minf(worst_ratio, float(row.ratio))
			worst_captain_ratio = minf(worst_captain_ratio, float(row.captain_ratio))
			_check(float(row.ratio) >= FAR_RATIO and float(row.captain_ratio) >= FAR_RATIO, "%s: elite at %d°/%d: far %.2f× near from the core, %.2f× from the captain" % [_view_name(), k * 30, int(reach), float(row.ratio), float(row.captain_ratio)])
			_check(float(row.hud_area) <= 0.5 and float(row.off_screen) <= 0.5, "%s: elite at %d°/%d: both sockets whole on screen and off the HUD (%.0f / %.0f px²)" % [_view_name(), k * 30, int(reach), float(row.hud_area), float(row.off_screen)])
			_check(bool(row.plates), "%s: elite at %d°/%d: both sockets carry their plate on screen, off the HUD (%s)" % [_view_name(), k * 30, int(reach), str(row.plate_rects)])
	for old in get_nodes_in_group("forge_cores"):
		old.queue_free()
	await _close()
	# natural play: the cores the forge elites drop by themselves
	var natural: Array = await _forge_natural()
	for row in natural:
		worst_ratio = minf(worst_ratio, float(row.ratio))
		worst_captain_ratio = minf(worst_captain_ratio, float(row.captain_ratio))
		_check(float(row.ratio) >= FAR_RATIO and float(row.captain_ratio) >= FAR_RATIO and float(row.hud_area) <= 0.5 and float(row.off_screen) <= 0.5, "%s: a natural core at %.1f s: far %.2f× near (%.2f× from the captain), sockets on screen off the HUD" % [_view_name(), float(row.t), float(row.ratio), float(row.captain_ratio)])
	report["forge"] = {"sweep": sweep, "natural": natural, "worst_ratio": snappedf(worst_ratio, 0.01), "worst_captain_ratio": snappedf(worst_captain_ratio, 0.01)}
	print("R52_FORGE %s worst_ratio=%.2f worst_captain_ratio=%.2f natural=%d" % [_view_name(), worst_ratio, worst_captain_ratio, natural.size()])
	_check(natural.size() >= 1, "%s: natural play dropped a gear core" % _view_name())

func _socket_row(core: Node2D, captain: Node2D) -> Dictionary:
	var xf: Transform2D = view.get_canvas_transform()
	var drop: Vector2 = core.global_position
	var near: Vector2 = core.socket_global("near")
	var far: Vector2 = core.socket_global("far")
	var at: Vector2 = captain.global_position
	var hud_areas: Array[Rect2] = ENEMY.hud_areas()
	var half: float = float(CORE.SOCKET_ART_HALF) * xf.get_scale().x
	var hud_area := 0.0
	var off_screen := 0.0
	var room := Rect2(Vector2.ZERO, Vector2(view.size))
	var spawn: Dictionary = core.get("spawn_screen")
	for id in ["near", "far"]:
		var art := Rect2(Vector2(spawn[id]) - Vector2.ONE * half, Vector2.ONE * half * 2.0)
		off_screen = maxf(off_screen, art.get_area() - art.intersection(room).get_area())
		for area in hud_areas:
			hud_area = maxf(hud_area, art.intersection(area).get_area())
	var marks: Dictionary = core.get("top_marks")
	var plates := marks.has("tag_near") and marks.has("tag_far")
	var plate_rects := {}
	for id in ["tag_near", "tag_far"]:
		if not marks.has(id):
			continue
		var rect: Rect2 = marks[id]
		plate_rects[id] = [snappedf(rect.position.x, 1), snappedf(rect.position.y, 1), snappedf(rect.size.x, 1), snappedf(rect.size.y, 1)]
		if not room.encloses(rect):
			plates = false
		for area in hud_areas:
			if rect.intersection(area).get_area() > 0.5:
				plates = false
	return {"ratio": snappedf(far.distance_to(drop) / maxf(1.0, near.distance_to(drop)), 0.01), "captain_ratio": snappedf(far.distance_to(at) / maxf(1.0, near.distance_to(at)), 0.01), "near": snappedf(near.distance_to(drop), 1), "far": snappedf(far.distance_to(drop), 1), "hud_area": hud_area, "off_screen": off_screen, "plates": plates, "plate_rects": plate_rects}

func _forge_natural() -> Array:
	await _open("forge", 51010)
	var rows: Array = []
	var frames := int(70.0 * 60.0 * 1.6)
	for frame in range(frames):
		if not gm.game_running or gm.is_game_over or float(gm.elapsed_time) >= 70.0:
			break
		if _handle_pause():
			await process_frame
			continue
		var core := _live("forge_cores")
		var captain: Node2D = gm.player
		if core != null and not bool(core.get_meta("r52_counted", false)) and is_instance_valid(captain):
			core.set_meta("r52_counted", true)
			await process_frame
			var row := _socket_row(core, captain)
			row["t"] = snappedf(float(gm.elapsed_time), 0.1)
			rows.append(row)
		_drive_bot("forge")
		await process_frame
	await _close()
	return rows

# The R51 bots: "seal" walks onto each open seal and holds the formation it
# asks for; "wander" loops wide; "forge" carries each core to the far socket.
func _drive_bot(kind: String) -> void:
	var captain: Node2D = gm.player
	if not is_instance_valid(captain):
		return
	var relay: Node = gm.tactical_director.relay if is_instance_valid(gm.tactical_director) else null
	var core := _live("forge_cores")
	if kind == "wander" or (kind == "forge" and core == null):
		var angle := float(gm.elapsed_time) * 0.45
		_steer(Vector2(cos(angle), sin(angle)))
		return
	var goal := captain.global_position
	if core != null:
		goal = core.socket_global("far") if bool(core.get("carried")) else core.core_global()
	elif relay != null and not relay.completed:
		goal = relay.anchor
	var to_goal := goal - captain.global_position
	_steer(to_goal / 60.0 if to_goal.length() > 18.0 else Vector2.ZERO)
	formation_cooldown -= 1
	if relay != null and not relay.completed and relay.is_open() and core == null and formation_cooldown <= 0:
		var accepted: Array = relay.accepted_formations()
		if not accepted.is_empty() and not accepted.has(gm.squad_manager.get_formation_id()):
			formation_cooldown = 24
			_tap_formation()

# ---------------------------------------------------------------- 4. words

func _words_section() -> void:
	var all := {}
	var pick := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("scenario="):
			pick = arg.trim_prefix("scenario=")
	for scenario in WORD_SCENARIOS:
		if pick != "" and scenario.id != pick:
			continue
		var m: Dictionary = await _words_run(scenario)
		all[scenario.id] = m
		print("R52_WORDS %s %s %s" % [_view_name(), scenario.id, JSON.stringify(m)])
		_check(int(m.samples) > 600, "%s/%s: the run lasted (%d samples)" % [_view_name(), scenario.id, int(m.samples)])
		_check(int(m.overlap_frames) == 0, "%s/%s: no verdict word or damage number on a member's body (%d frames, worst %.0f px², by %s)" % [_view_name(), scenario.id, int(m.overlap_frames), float(m.overlap_area_max), JSON.stringify(m.overlap_sources)])
	report["words"] = all
	var numbers := 0
	var verdicts := 0
	for id in all:
		numbers += int(all[id].number_samples)
		verdicts += int(all[id].text_samples)
	_check(numbers > 100 and verdicts > 50, "%s: the runs showed damage numbers (%d) and verdict words (%d)" % [_view_name(), numbers, verdicts])
	_check(int(NUMBER.body_steps) > 0, "%s: numbers did step off members (%d moves, %d hidden)" % [_view_name(), int(NUMBER.body_steps), int(NUMBER.body_hides)])

func _words_run(scenario: Dictionary) -> Dictionary:
	await _open(str(scenario.stage), int(scenario.seed))
	CLARITY.recording = true
	var m := {"samples": 0, "overlap_frames": 0, "overlap_area_max": 0.0, "overlap_sources": {}, "number_samples": 0, "text_samples": 0, "unbacked_numbers": 0, "game_seconds": 0.0, "process_ms_p95": 0.0}
	var process_ms: Array[float] = []
	var frames := int(float(scenario.seconds) * 60.0 * 1.6)
	for frame in range(frames):
		if not gm.game_running or gm.is_game_over or gm.stage_victory_pending or float(gm.elapsed_time) >= float(scenario.seconds):
			break
		if _handle_pause():
			await process_frame
			continue
		_drive_bot(str(scenario.bot))
		await process_frame
		process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		# measured as drawn: after this frame's process (words placed) and
		# before the next physics step moves the members again
		await physics_frame
		if paused or not gm.game_running:
			continue
		m.samples += 1
		var bodies: Array[Rect2] = CLARITY.body_screen_rects(arena)
		var worst := 0.0
		var sources := {}
		for shape in CLARITY.recorded_shapes():
			if shape.kind != "rect" or not (str(shape.layer) in ["text", "number"]):
				continue
			if shape.layer == "number":
				m.number_samples += 1
			else:
				m.text_samples += 1
			for body in bodies:
				var common := (shape.rect as Rect2).intersection(body).get_area()
				if common > 0.5:
					worst = maxf(worst, common)
					sources[str(shape.get("source", "")) + ":" + str(shape.layer)] = true
					if int(m.overlap_frames) < 4:
						print("R52_OVERLAP %s t=%.2f %s rect=%s body=%s" % [scenario.id, float(gm.elapsed_time), str(shape.get("source", "")), str(shape.rect), str(body)])
		if worst > 0.5:
			m.overlap_frames += 1
			m.overlap_area_max = maxf(m.overlap_area_max, worst)
			for source in sources:
				m.overlap_sources[source] = int(m.overlap_sources.get(source, 0)) + 1
		for number in root.get_node("EntityFactory").active_damage_numbers:
			if is_instance_valid(number) and number.value_label.visible and not bool(number.get("backing_shown")):
				m.unbacked_numbers += 1
	m.game_seconds = snappedf(float(gm.elapsed_time), 0.1)
	process_ms.sort()
	if not process_ms.is_empty():
		m.process_ms_p95 = snappedf(process_ms[int(float(process_ms.size() - 1) * 0.95)], 0.01)
	await _close()
	_check(int(m.unbacked_numbers) == 0, "%s/%s: every shown damage number sits on its pill (%d without)" % [_view_name(), scenario.id, int(m.unbacked_numbers)])
	return m
