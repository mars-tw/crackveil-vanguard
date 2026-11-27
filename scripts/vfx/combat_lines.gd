extends RefCounted

# R53 B line: the three kinds of marks on the battlefield each keep their own
# colour family and their own shape, so a player tells them apart without
# reading a word.
# - Our formation (formation_ground_template.gd, squad_manager.gd): a pale
#   ground decal at the squad in the formation's own colour (wedge lemon,
#   ring blue, scatter mint), soft bands and dots on a dark underlay, never a
#   red or orange arrow. The wedge is a small V whose point is the captain.
# - Enemy warnings (monster_attack_telegraph.gd, the seal's attack lanes in
#   encounter_pressure.gd, hud_edge_hints.gd danger hints): the red and rose
#   family only, filled zones with crack edges, cones, rose diamonds.
# - Where to go (the seal pointer, a bud's edge hint, a socket's edge hint,
#   the dashed tethers from a plate to its target): a badge or icon with a
#   chevron and a dashed line, in the target's own colour.
# In the R52 review the wedge's big orange-red arrow, the orange ordinary
# attack cues and the sand-coloured lane warnings looked alike, and in 月華靈森
# the wedge pointed one way while the bud's hint pointed the other.
# Presentation only: nothing here changes targets, damage, HP or timing.

# The enemy family: hue within this many degrees of red (0°).
const ENEMY_HUE_REACH := 25.0
# Our formation colours stay at least this far in hue from red, so none of
# them reads as an enemy warning.
const ALLY_HUE_GAP := 50.0
# The wedge's widest extent on screen, as a share of the screen height
# (Claude R52 review: 「箭頭最寬處不超過畫面高約五分之一」).
const WEDGE_SCREEN_SHARE := 0.2
# While a walk target is up, the wedge decal fades to this share of its
# strength, so the target's hint is the one thing pointing the way.
const WALK_YIELD := 0.55
const WALK_TARGET_GROUPS := ["moon_blooms", "forge_cores"]

static func hue_from_red(c: Color) -> float:
	var h := c.h * 360.0
	return minf(h, 360.0 - h)

static func in_enemy_family(c: Color) -> bool:
	return c.s >= 0.25 and hue_from_red(c) <= ENEMY_HUE_REACH

# R53 (B2): the one walk-to hint rule. While a walk target (a moon bloom's bud,
# or a gear core and its sockets) is up, it is the question of the moment and
# its own marks point the way; the seal's edge pointer, the line from the
# 第N道 marker to it and the arrow beside the captain wait until it is done.
static func walk_target_up(context: Node) -> bool:
	if context == null or not context.is_inside_tree():
		return false
	var tree := context.get_tree()
	for group in WALK_TARGET_GROUPS:
		for node in tree.get_nodes_in_group(group):
			if is_instance_valid(node) and node is Node2D and not bool(node.get("done")):
				return true
	return false

# R54: the bud's own edge hint ("走N秒") is on screen. While it is, it is the
# only travel mark: the nearest-threat stroke, the wedge dart and other
# direction chevrons wait. A bud that is already in view has no edge hint,
# so this stays false and the field marks keep their jobs.
static func bloom_walk_hint_up(context: Node) -> bool:
	if context == null or not context.is_inside_tree():
		return false
	for node in context.get_tree().get_nodes_in_group("edge_hints"):
		if not is_instance_valid(node):
			continue
		var rows = node.get("target_hints")
		if rows == null:
			continue
		for row in rows:
			if str(row.get("kind", "")) == "bloom":
				return true
	return false

# Web review readout (hud_runtime_probe.gd, review captures only): the marks of the three
# kinds as drawn this frame, in viewport px.
static func probe(hud: Node) -> Dictionary:
	var out := {}
	if hud == null or not hud.is_inside_tree():
		return out
	var tree := hud.get_tree()
	var viewport := hud.get_viewport()
	var canvas := viewport.get_canvas_transform()
	var size := viewport.get_visible_rect().size
	out["view"] = [size.x, size.y]
	out["walk_target_up"] = walk_target_up(hud)
	var squad: Node = GameManager.squad_manager
	if is_instance_valid(squad) and is_instance_valid(squad.get("ground_template")):
		var template: Node2D = squad.get("ground_template")
		var shape: GDScript = load("res://scripts/heroes/formation_ground_template.gd")
		var xf := canvas * template.get_global_transform()
		var points := []
		for p in [Vector2(shape.ARM_BACK, -shape.ARM_SPREAD), Vector2(shape.TIP_AHEAD, 0.0), Vector2(shape.ARM_BACK, shape.ARM_SPREAD), Vector2(shape.TIP_AHEAD + shape.DART_LENGTH * 0.6, 0.0)]:
			var at: Vector2 = xf * p
			points.append([at.x, at.y])
		var camera = GameManager.player.get("camera") if is_instance_valid(GameManager.player) else null
		out["formation"] = {"shape": template.get("shape_id"), "visible": template.visible, "alpha": template.self_modulate.a, "walk_yield": template.get("walk_yield"), "colour": (shape.COLORS.get(str(template.get("shape_id")), Color.WHITE) as Color).to_html(false), "points": points, "shadow_px": float(shape.WEDGE_SHADOW_WIDTH) * xf.get_scale().x, "world_px": xf.get_scale().x, "zoom": camera.zoom.x if camera is Camera2D else 0.0}
	var director = GameManager.tactical_director
	if is_instance_valid(director) and is_instance_valid(director.relay):
		var relay: Node = director.relay
		out["seal_guides"] = {"wait": relay.get("guides_wait"), "pointer": not (relay.get("pointer_marks") as Dictionary).is_empty(), "completed": relay.get("completed")}
	var cues := []
	for cue in tree.get_nodes_in_group("attack_telegraphs"):
		if cue is Node2D and cue.get("active") == true and (cue as Node2D).is_visible_in_tree():
			var at: Vector2 = canvas * (cue as Node2D).global_position
			cues.append({"at": [at.x, at.y], "kind": str(cue.get("kind")), "feature": cue.get("feature"), "tint": (cue.get("tint") as Color).to_html(false)})
	out["enemy_cues"] = cues
	var beacons := []
	for beacon in tree.get_nodes_in_group("bloom_sprout_beacons"):
		if is_instance_valid(beacon) and beacon.has_method("probe") and bool(beacon.tracking()):
			var p: Dictionary = beacon.probe()
			var badge: Rect2 = p.badge
			var pillar: Rect2 = p.pillar
			beacons.append({"badge": [badge.position.x, badge.position.y, badge.size.x, badge.size.y], "pillar": [pillar.position.x, pillar.position.y, pillar.size.x, pillar.size.y]})
	out["sprout_beacons"] = beacons
	var sockets := []
	for core in tree.get_nodes_in_group("forge_cores"):
		if is_instance_valid(core) and not bool(core.get("done")) and core.has_method("socket_hidden"):
			for id in ["near", "far"]:
				var at: Vector2 = canvas * core.socket_global(id)
				sockets.append({"id": id, "hidden": core.socket_hidden(id), "at": [at.x, at.y], "plate": (core.get("top_marks") as Dictionary).has("tag_" + id)})
	out["sockets"] = sockets
	var hints: Node = hud.get("root").find_child("EdgeHints", false, false) if hud.get("root") != null else null
	if hints != null:
		var to_px: Transform2D = (hints as CanvasItem).get_canvas_transform()
		var rows := []
		for h in hints.get("target_hints"):
			var at: Vector2 = to_px * Vector2(h.at)
			var box: Rect2 = to_px * Rect2(h.label_box)
			rows.append({"kind": str(h.kind), "label": str(h.label), "at": [at.x, at.y], "label_box": [box.position.x, box.position.y, box.size.x, box.size.y], "icon_px": (float((hints.get_script() as Script).get_script_constant_map().get("TARGET_ICON", 17.0)) + 3.0) * to_px.get_scale().x})
		out["walk_hints"] = rows
		out["danger_hints"] = (hints.get("hints") as Array).size()
	var label = hud.get("version_label")
	out["version_visible"] = label is Label and (label as Label).is_visible_in_tree()
	return out
