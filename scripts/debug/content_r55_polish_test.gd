extends SceneTree
const RELEASE_VERSION := preload("res://scripts/debug/release_version_contract.gd")

# R55 presentation checks: countable foot dots without moving the ring radii,
# full elite names, tide hue split, verdict gap, bloom text above the columns,
# a readable 減傷 track, and screen-edge clamps. No combat simulation.

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	await process_frame
	_test_feet_and_ring()
	_test_elite_plates()
	_test_tide()
	_test_verdict_gap()
	_test_bloom_text()
	_test_legend()
	_test_edge_rings()
	_test_version()
	if failures.is_empty():
		print("R55_POLISH status=PASS checks=%d" % checks)
	else:
		printerr("R55_POLISH status=FAIL checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)

func _test_feet_and_ring() -> void:
	var squad: GDScript = load("res://scripts/heroes/squad_manager.gd")
	_check(squad.RING_INNER_RADIUS == 96.0 and squad.RING_OUTER_RADIUS == 158.0, "ring radii stay 96 and 158")
	_check(squad.FOOT_MARKER_Z >= 90 and squad.FOOT_MARKER_Z < squad.BOND_TEXT_Z, "foot dots sit above sprites and under bond text")
	var src := FileAccess.get_file_as_string("res://scripts/heroes/squad_manager.gd")
	# R93：R68 照使用者要求拿掉腳下定位點（淡青點＋白金框）；保留的是那一層本身（頂層、不跟著角色排序），
	# 規則改成「這一層還在、但什麼都不畫」。
	var ssrc := src.replace("\r\n", "\n")
	_check(src.contains("foot_layer.z_as_relative = false") and ssrc.get_slice("func _draw_foot_markers() -> void:\n", 1).get_slice("\nfunc ", 0).strip_edges().ends_with("return") and not ssrc.get_slice("func _draw_foot_markers() -> void:\n", 1).get_slice("\nfunc ", 0).contains("draw_"), "R68: the top-layer foot marker pass stays empty (no dots or rims)")
	var follower := FileAccess.get_file_as_string("res://scripts/heroes/follower_controller.gd")
	_check(follower.contains("const SEPARATION_RADIUS := 42.0") and follower.contains("func _clamp_ring_goal"), "followers push apart, then stay inside the existing ring radius")
	_check(not follower.contains("RING_INNER_RADIUS") and not follower.contains("158.0"), "the follower does not rewrite the ring radii")

func _test_elite_plates() -> void:
	var enemy: GDScript = load("res://scripts/enemies/enemy.gd")
	var full: Vector2 = enemy.fitted_elite_plate_size("雷爪獵將")
	var numbered: Vector2 = enemy.fitted_elite_plate_size("雷爪獵將・2")
	_check(full.x < enemy.ELITE_LABEL_SIZE.x and full.x >= 96.0 and full.y == enemy.ELITE_LABEL_SIZE.y, "a four-character name plate is narrower than 200 px (%.0f)" % full.x)
	_check(numbered.x > full.x and numbered.x <= enemy.ELITE_LABEL_SIZE.x, "the second elite's full name still fits a plate")
	_check(enemy.compact_elite_mark("雷爪獵將") == "雷爪", "the compact mark remains the last resort")
	var view := Vector2(1558, 720)
	var size := Vector2(200, 30)
	var inside := Rect2(Vector2(600, 300), size)
	_check(enemy.clamp_label_to_screen(inside, view) == inside, "an on-screen plate is not moved")
	var low: Rect2 = enemy.clamp_label_to_screen(Rect2(Vector2(-60, 700), size), view)
	_check(low.position.x >= 8.0 and low.end.y <= view.y - 8.0 and low.size == size, "a plate is pulled in from the left and the bottom")
	var src := FileAccess.get_file_as_string("res://scripts/enemies/enemy.gd")
	_check(src.contains("special_label.text = compact_elite_mark(special_elite_name) if compact else special_elite_name"), "compact text assignment stays")
	_check(src.contains("func fitted_elite_plate_size") and src.contains("var x := clampf(screen.position.x, ELITE_LABEL_EDGE"), "full names are tried before the short mark, and X is clamped every frame")
	_check(src.contains("_elite_label_rects.size() >= 2") and src.contains("_elite_label_rects.size() >= 3"), "a compact fight keeps the second plate and still tries a third")
	_check(enemy.ELITE_LABEL_Z < 100, "plates stay under the old damage-number cap")

func _test_tide() -> void:
	var tide: GDScript = load("res://scripts/vfx/tide_sigil.gd")
	_check(tide.verdict_text(true, 0) == "潮紋對上・浪頭分開", "the top-bar sentence is unchanged")
	_check(tide.WALL.r > tide.WALL.b and tide.WALL.r > 0.85, "the tide wall is red")
	_check(tide.WALL_HOT.r > tide.WALL_HOT.g and tide.WALL_HOT.g > tide.WALL_HOT.b, "the crest is orange")
	_check(tide.WATER.b > tide.WATER.r and tide.WATER.g > tide.WATER.r, "the target ring stays cyan")
	var src := FileAccess.get_file_as_string("res://scripts/vfx/tide_sigil.gd")
	_check(src.contains("\"浪頭分開！\" if matched") and not src.contains("Color(\"2c8fb0\""), "the field card is the short cue and the wall is no longer cyan")

func _test_verdict_gap() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	_check(src.contains("var sub_at := at + Vector2(0, 52)") and src.contains("30.0 if compact else 88.0"), "the second verdict line has a vertical gap and the reserved box covers it")
	_check(not src.contains("Vector2(0, 26)"), "the old overlapping offset is gone")
	var first := Rect2(Vector2(0, -22), Vector2(280, 30))
	var second := Rect2(Vector2(0, 52 - 17), Vector2(240, 23))
	_check(not first.intersects(second) and second.position.y - first.end.y >= 12.0, "the two verdict plates do not touch")

func _test_bloom_text() -> void:
	var bloom: GDScript = load("res://scripts/vfx/moon_bloom.gd")
	var beacon: GDScript = load("res://scripts/vfx/bloom_sprout_beacon.gd")
	_check(bloom.VERDICT_Z > beacon.BADGE_Z and bloom.VERDICT_Z > beacon.PILLAR_Z, "the bloom sentence draws above the columns")
	var src := FileAccess.get_file_as_string("res://scripts/vfx/moon_bloom.gd")
	_check(src.contains("mark_layer.z_index = 120") and src.contains("func _draw_bloom_verdict") and src.contains("-CUT_RADIUS - 96"), "ground marks stay at z 120 and the sentence is lifted")

func _test_legend() -> void:
	var result: GDScript = load("res://scripts/ui/r4_result_screen.gd")
	var bg := Color("0d1a2a")
	var legend: Color = result.LEGEND_COLORS["減傷"]
	_check(_contrast(legend, bg) >= 4.5, "減傷 legend contrast is %.2f" % _contrast(legend, bg))
	_check(_contrast(result.BAR_TRACK, bg) >= 4.5, "the empty bar track contrast is %.2f" % _contrast(result.BAR_TRACK, bg))
	var src := FileAccess.get_file_as_string("res://scripts/ui/r4_result_screen.gd")
	_check(src.contains("draw_string_outline") and src.contains("BAR_TRACK"), "the legend is outlined and the track uses the lighter slate")

func _test_edge_rings() -> void:
	var telegraph: GDScript = load("res://scripts/vfx/monster_attack_telegraph.gd")
	var view := Vector2(800, 600)
	_check(telegraph.clipped_ring_radius(Vector2(400, 300), 40.0, view) == 40.0, "a ring fully on screen is drawn")
	_check(telegraph.clipped_ring_radius(Vector2(12, 300), 40.0, view) == 0.0, "a ring whose centre is on the left edge is not drawn")
	_check(telegraph.clipped_ring_radius(Vector2(700, 580), 80.0, view) == 0.0, "a ring cut by the bottom-right corner is not drawn")
	var ember := FileAccess.get_file_as_string("res://scripts/vfx/ember_ring.gd")
	var vine := FileAccess.get_file_as_string("res://scripts/vfx/vine_snare.gd")
	_check(ember.contains("clipped_ring_radius") and vine.contains("clipped_ring_radius"), "ember and vine rings use the same edge test")

func _test_version() -> void:
	_check(RELEASE_VERSION.is_consistent(), RELEASE_VERSION.label())

func _contrast(a: Color, b: Color) -> float:
	var l1 := _lum(a)
	var l2 := _lum(b)
	return (maxf(l1, l2) + 0.05) / (minf(l1, l2) + 0.05)

func _lum(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)

func _lin(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
