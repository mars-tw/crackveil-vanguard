extends SceneTree
const RELEASE_VERSION := preload("res://scripts/debug/release_version_contract.gd")

# R54 presentation checks: spirit-flower beacons, one walk direction, plate
# clearance, opaque damage numbers, and the three interface nits from the
# R53 reviews. No combat simulation.

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	await process_frame
	_test_spirit_flowers()
	_test_one_direction()
	_test_plates_and_ring()
	_test_damage_numbers()
	_test_interface()
	_test_version()
	if failures.is_empty():
		print("R54_POLISH status=PASS checks=%d" % checks)
	else:
		printerr("R54_POLISH status=FAIL checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)

func _test_spirit_flowers() -> void:
	var beacon: GDScript = load("res://scripts/vfx/bloom_sprout_beacon.gd")
	var bloom: GDScript = load("res://scripts/vfx/moon_bloom.gd")
	_check(beacon.PILLAR_Z > 40.0 and beacon.BADGE_Z > beacon.PILLAR_Z, "the spirit-flower column draws above the sprite")
	_check(beacon.PILLAR_HEIGHT >= 180.0 and beacon.PILLAR_HALF >= 18.0, "the column is tall enough to count at thumbnail size")
	_check(beacon.PILLAR_TONE.h > 0.35 and beacon.PILLAR_TONE.h < 0.55, "the column is gold-cyan, not the decorative violet")
	_check(beacon.MOON_WHITE == bloom.MOON_WHITE and beacon.MOON_VIOLET == bloom.MOON_VIOLET, "beacon still shares the bloom's white and violet constants")
	var bsrc := FileAccess.get_file_as_string("res://scripts/vfx/bloom_sprout_beacon.gd")
	_check(bsrc.contains("DIAMOND_TONE") and bsrc.contains("draw_colored_polygon(diamond"), "the column wears a diamond cap")
	var msrc := FileAccess.get_file_as_string("res://scripts/vfx/moon_bloom.gd")
	_check(msrc.contains("wisp[\"spirit_flower\"] = true"), "the four sprouts are marked as the objective")
	var esrc := FileAccess.get_file_as_string("res://scripts/enemies/enemy.gd")
	_check(esrc.contains("sprite_scale *= 0.55") and esrc.contains("spirit_flower"), "decorative bloom wisps shrink; spirit flowers do not")

func _test_one_direction() -> void:
	var lines: GDScript = load("res://scripts/vfx/combat_lines.gd")
	var edge: Control = load("res://scripts/ui/hud_edge_hints.gd").new()
	root.add_child(edge)
	var bloom_row: Array[Dictionary] = [{"kind": "bloom"}]
	edge.target_hints = bloom_row
	_check(lines.bloom_walk_hint_up(edge), "a bloom walk hint counts as the one direction")
	var socket_row: Array[Dictionary] = [{"kind": "socket_near"}]
	edge.target_hints = socket_row
	_check(not lines.bloom_walk_hint_up(edge), "a socket hint does not hide the field's other marks")
	edge.free()
	var squad := FileAccess.get_file_as_string("res://scripts/heroes/squad_manager.gd")
	_check(squad.contains("not LINES.bloom_walk_hint_up(self)"), "the red threat stroke and the switch chevrons wait for the bud hint")
	_check(not squad.contains("var tip := origin + forward * 135") and not squad.contains("var tip := point + forward * 36"), "the old second wedge is still gone")
	var ground := FileAccess.get_file_as_string("res://scripts/heroes/formation_ground_template.gd")
	_check(ground.contains("not LINES.bloom_walk_hint_up(self)"), "the wedge dart waits while the bud hint is up")
	var hints := FileAccess.get_file_as_string("res://scripts/ui/hud_edge_hints.gd")
	_check(hints.contains("add_to_group(\"edge_hints\")") and hints.contains("if bloom_hint_up():"), "danger diamonds stay, their chevron yields to the bud hint")

func _test_plates_and_ring() -> void:
	var enemy: GDScript = load("res://scripts/enemies/enemy.gd")
	var view := Vector2(1558, 720)
	var size := Vector2(200, 30)
	var none: Array[Rect2] = []
	var high_below := Rect2(Vector2(600, 180), size)
	_check(enemy.elite_label_slot(Rect2(Vector2(600, 60), size), high_below, view, none) == high_below, "desktop plate still flips under the 175 px band")
	var phone_top: float = enemy.elite_label_top_limit(Vector2(2532, 1170), Vector2(844, 390))
	_check(phone_top >= 400.0, "phone plates clear the scaled top bar (%.0f)" % phone_top)
	var buried: Rect2 = enemy.elite_label_slot(Rect2(Vector2(400, 80), size), Rect2(Vector2(400, 120), size), Vector2(2532, 1170), none, Vector2(844, 390))
	_check(buried.size == Vector2.ZERO, "a phone plate inside the top bar is refused")
	var esrc := FileAccess.get_file_as_string("res://scripts/enemies/enemy.gd")
	_check(esrc.contains("_elite_label_rects.size() >= 2"), "a compact fight keeps a second elite plate")
	_check(esrc.contains("_tick_hit_flash(delta)\r\n\t_place_special_label()") or esrc.contains("_tick_hit_flash(delta)\n\t_place_special_label()"), "plates are still placed every physics frame")
	_check(esrc.contains("func _clamp_special_label_to_bands"), "a later camera step cannot leave a plate under the bar")
	var squad: GDScript = load("res://scripts/heroes/squad_manager.gd")
	_check(squad.RING_INNER_RADIUS == 96.0 and squad.RING_OUTER_RADIUS == 158.0, "ring radius stays on the frost-gap and cover boundary")
	var ssrc := FileAccess.get_file_as_string("res://scripts/heroes/squad_manager.gd").replace("\r\n", "\n")
	# R93：R68 照使用者要求拿掉戰場上的腳下定位點（原本每人一顆淡色點），規則改成「腳下不畫點」。
	_check(ssrc.get_slice("func _draw_foot_markers() -> void:\n", 1).get_slice("\nfunc ", 0).strip_edges().ends_with("return") and not ssrc.get_slice("func _draw_foot_markers() -> void:\n", 1).get_slice("\nfunc ", 0).contains("draw_"), "R68: members carry no foot dots on the ground")
	var relay := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	_check(relay.contains("CLARITY.name_plate_rects(self)") and not relay.contains("elite_plate_rects"), "verdict words step off name plates without moving the seal marker")

func _test_damage_numbers() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/vfx/damage_number.gd")
	_check(src.contains("z_index = 180") and src.contains("value_label.z_index = 1"), "the opaque pill sits with the glyphs, above battlefield marks")
	_check(src.contains("const NUMBER_GAP") and src.contains("func _separate_numbers"), "neighbouring numbers keep a gap")
	var enemy := FileAccess.get_file_as_string("res://scripts/enemies/enemy.gd")
	_check(enemy.contains("Color(\"f4fbff\")") and not enemy.contains("Color(\"8ea4b0\")"), "plain hits use the same near-white as the rest")
	var number_script: GDScript = load("res://scripts/vfx/damage_number.gd")
	var first: Node2D = number_script.new()
	var second: Node2D = number_script.new()
	root.add_child(first)
	root.add_child(second)
	first.pool_on_acquire()
	second.pool_on_acquire()
	var at := Vector2(320, 240)
	first.pool_reset({"value": 31, "position": at, "color": Color("f4fbff"), "font_size": 13})
	second.pool_reset({"value": 54, "position": at, "color": Color("ffd57a"), "font_size": 22, "prefix": "爆擊 "})
	var factory: Node = root.get_node("EntityFactory")
	factory.active_damage_numbers.append(first)
	factory.active_damage_numbers.append(second)
	for _i in range(4):
		second._separate_numbers()
	var gap: float = second.backing_screen_rect().end.y - first.backing_screen_rect().position.y if second.global_position.y > first.global_position.y else first.backing_screen_rect().end.y - second.backing_screen_rect().position.y
	# The newer pill is pushed until the two no longer share a row.
	var overlap: bool = first.backing_screen_rect().grow(2.0).intersects(second.backing_screen_rect())
	_check(not overlap, "two numbers spawned on one spot no longer share a row (gap proxy %.1f)" % gap)
	_check(first.get_child_count() == 1 and second.get_child_count() == 1, "separation does not add a second child")
	factory.active_damage_numbers.erase(first)
	factory.active_damage_numbers.erase(second)
	first.free()
	second.free()

func _test_interface() -> void:
	var result: GDScript = load("res://scripts/ui/r4_result_screen.gd")
	var legend: Color = result.LEGEND_COLORS["減傷"]
	var bg := Color("0d1a2a")
	_check(_contrast(legend, bg) >= 4.5, "減傷 legend contrast is %.2f" % _contrast(legend, bg))
	var prep: GDScript = load("res://scripts/ui/r4_build_preparation.gd")
	_check(prep.BACKDROP_ALPHA >= 0.99, "the preparation veil is darker than the R53 floor")
	var menu := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	_check(menu.contains("return 0.26"), "the menu portrait drops while preparation is open")
	var enemy := FileAccess.get_file_as_string("res://scripts/enemies/enemy.gd")
	_check(enemy.contains("Color(0.45, 0.92, 1.0, 0.9)") and enemy.contains("func _fit_affix_marker_to_screen"), "the swift double arrow is cyan and hides on the screen edge")
	var telegraph := FileAccess.get_file_as_string("res://scripts/vfx/monster_attack_telegraph.gd")
	_check(telegraph.contains("func _mark_inside"), "dash chevrons that would be cut by the edge are not drawn")
	var relay := FileAccess.get_file_as_string("res://scripts/services/formation_relay.gd")
	_check(relay.contains("func _mark_inside_screen") and relay.contains("Color(\"7fd4ff\")"), "guide and pointer arrows stay inside the screen and off the enemy orange")
	_check(relay.contains("var tone: Color = Color(\"08121f\", 0.75) if pass_index == 0 else stage_edge"), "the seal arrow beside the captain still uses the seal colour")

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
