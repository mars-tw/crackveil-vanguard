extends RefCounted

# R51: the battle centre stays readable. During a seal three things meet at the
# squad: the seal frame (封隙圈), the formation guide (陣形導引) and the attack
# lanes (攻擊線). The rules shared by everything drawn there:
# - ground decals (seal frame, slot rings, foot rings, lanes, landing circles)
#   draw at GROUND_Z, under every unit, so no member's body is painted over;
# - plates, name tags and stamps that are placed near the squad step off the
#   members' bodies (body_screen_rects);
# - when more than MAX_CENTER_LAYERS of those layers meet at the squad, the
#   lower-priority one yields (layer_strength). C line's formation ground
#   template registers as "guide" through the same two calls.
# Presentation only: nothing here changes targets, damage, HP or timing.

const GROUND_Z := -2
# The formation ground template (C line, formation_ground_template.gd) is the
# widest ground decal: it reaches under the hero shadows (-4), the captain's
# soft light (-12) and the ground slash effects (-44), so it sits further down
# the same ground band, still above the battlefield (-100). Its pale bands then
# never tint a body or a shadow, and the seal frame and attack lanes (GROUND_Z)
# draw over it.
const TEMPLATE_Z := GROUND_Z - 48
# Hero sprites draw at absolute z 1 (player_visual.gd); anything at or above
# this, drawn after them, is painted over the bodies.
const UNIT_Z := 1
const MAX_CENTER_LAYERS := 2
# Highest priority first: danger, then the task, then the guide.
const LAYER_ORDER: Array[String] = ["attack", "seal", "guide"]
const YIELD_ALPHA := 0.35
# A layer counts as present while it touched the squad within this many frames.
const LAYER_MEMORY_FRAMES := 3
# The body box, measured on the idle frames of the R35/R38 hero atlas cells
# (128 px): the figure runs from row 14 to row 116, and the columns it fills
# for at least half that height lie between x 37 and x 87 (weapons, capes and
# hair reach x 17–111 but only for a few rows). So the body is 34 % of the
# cell wide around the centre, from 38 % above the actor's origin to 40 %
# below it, scaled by the hero's drawn art size. The captain's gold rails
# (r4_battle_identity.gd, at ±19 of a 105 art) sit just outside this box.
const BODY_HALF_WIDTH := 0.17
const BODY_TOP := -0.38
const BODY_BOTTOM := 0.40
const CAPTAIN_ART := 105.0
const MEMBER_ART := 80.0

# Debug only: the R51 combat-clarity test sets this to measure the R50 layout
# in the same run (ground decals over the units, plates free to sit on bodies,
# duplicate warning banner). Players never change it.
static var r50_layout := false

static var _body_frame := -1
static var _body_viewport_id := 0
# R52: and the camera the rects were taken with; a camera that moved later in
# the same frame (smoothing, shake) makes them stale for words placed after.
static var _body_canvas := Transform2D()
static var _body_physics := -1
static var _body_rects: Array[Rect2] = []
static var _body_generation := 0
static var _body_unit := 1.0
static var _layer_frames: Dictionary = {}

static func art_size(member: Node) -> float:
	var scale := 1.0
	var visual = member.get("visual")
	if visual is Node and visual.get("sprite_scale") != null:
		scale = float(visual.get("sprite_scale"))
	return (CAPTAIN_ART if bool(member.get("is_leader")) else MEMBER_ART) * scale

# Body box in world units, relative to the member's origin.
static func body_local(member: Node) -> Rect2:
	var art := art_size(member)
	return Rect2(Vector2(-BODY_HALF_WIDTH * art, BODY_TOP * art), Vector2(BODY_HALF_WIDTH * 2.0 * art, (BODY_BOTTOM - BODY_TOP) * art))

static func live_members() -> Array[Node2D]:
	var result: Array[Node2D] = []
	var squad: Node = GameManager.squad_manager if is_instance_valid(GameManager) else null
	if not is_instance_valid(squad) or not squad.has_method("get_members"):
		return result
	for member in squad.get_members():
		if is_instance_valid(member) and member is Node2D and member.get("is_alive") != false and (member as Node2D).is_inside_tree():
			result.append(member as Node2D)
	return result

# Every living member's body in viewport pixels, once per frame and viewport.
static func body_screen_rects(context: Node) -> Array[Rect2]:
	if context == null or not context.is_inside_tree():
		return []
	var viewport := context.get_viewport()
	var frame := Engine.get_process_frames()
	var canvas_now := viewport.get_canvas_transform()
	# R52: a list taken during the physics step (a hit spawning a number while
	# the members are still moving) is not reused once the step is over.
	var physics := Engine.get_physics_frames() * 2 + (1 if Engine.is_in_physics_frame() else 0)
	if frame == _body_frame and physics == _body_physics and viewport.get_instance_id() == _body_viewport_id and canvas_now.is_equal_approx(_body_canvas):
		return _body_rects
	_body_frame = frame
	_body_physics = physics
	_body_viewport_id = viewport.get_instance_id()
	_body_canvas = canvas_now
	_body_generation += 1
	# R52: viewport px per layout px (3 on a 3x phone), for the word gap and reach
	var shown := viewport.get_visible_rect().size
	_body_unit = shown.x / maxf(1.0, MobileTuning.ui_layout_size(shown).x)
	_body_rects = []
	var canvas := viewport.get_canvas_transform()
	for member in live_members():
		if member.get_viewport() != viewport:
			continue
		_body_rects.append(canvas * Rect2(member.global_position + body_local(member).position, body_local(member).size))
	return _body_rects

static func squad_screen_area(context: Node) -> Rect2:
	var area := Rect2()
	for body in body_screen_rects(context):
		area = body if not area.has_area() else area.merge(body)
	return area

# The largest share of any one body that `rect` covers (0 = clear of all).
static func body_cover_share(rect: Rect2, bodies: Array) -> float:
	var worst := 0.0
	for body in bodies:
		var b: Rect2 = body
		if b.has_area() and rect.intersects(b):
			worst = maxf(worst, rect.intersection(b).get_area() / b.get_area())
	return worst

static func hits_bodies(rect: Rect2, bodies: Array) -> bool:
	for body in bodies:
		if rect.intersects(body):
			return true
	return false

# ---- floating words off the members (R52) ----------------------------------
# Verdict plates, stamps and damage numbers never lie on a member's body box.
# `clear_shift` returns the shortest move (viewport px) that takes `rect` off
# every rect in `blockers` (bodies first, then anything else the caller keeps
# clear of) while staying inside `room` (ignored when it has no area); it
# escapes each blocker by its four sides, three rounds deep, and gives
# Vector2.INF when nothing within `reach` clears. Cheap when the rect is
# already clear (one pass over the blockers).
# Bodies and words both move between the frame a word is placed and the frame
# it is seen (a member walks about 5 px a frame on screen), so the gap covers
# one frame of movement. Both are layout px: on a 3x phone a 170 viewport px
# reach was 57 layout px, too short to leave a ring of members, and the tide
# verdict hid.
const TEXT_BODY_GAP := 8.0
const TEXT_SHIFT_REACH := 170.0
# The reach in viewport px for the viewport the bodies were last taken in.
static func text_reach(context: Node) -> float:
	body_screen_rects(context)
	return TEXT_SHIFT_REACH * _body_unit
static func clear_shift(rect: Rect2, blockers: Array, room: Rect2 = Rect2(), reach: float = TEXT_SHIFT_REACH) -> Vector2:
	var frontier: Array[Vector2] = [Vector2.ZERO]
	var best := Vector2.INF
	var best_length := INF
	for depth in range(3):
		var next: Array[Vector2] = []
		for shift in frontier:
			var moved := Rect2(rect.position + shift, rect.size)
			var clear := true
			for blocker in blockers:
				var b: Rect2 = blocker
				if not moved.intersects(b):
					continue
				clear = false
				next.append(shift + Vector2(0.0, b.position.y - moved.end.y - TEXT_BODY_GAP))
				next.append(shift + Vector2(0.0, b.end.y - moved.position.y + TEXT_BODY_GAP))
				next.append(shift + Vector2(b.position.x - moved.end.x - TEXT_BODY_GAP, 0.0))
				next.append(shift + Vector2(b.end.x - moved.position.x + TEXT_BODY_GAP, 0.0))
			if room.has_area() and not room.encloses(moved):
				clear = false
				next.append(shift + Vector2(maxf(0.0, room.position.x - moved.position.x) - maxf(0.0, moved.end.x - room.end.x), maxf(0.0, room.position.y - moved.position.y) - maxf(0.0, moved.end.y - room.end.y)))
			if clear and shift.length() < best_length:
				best = shift
				best_length = shift.length()
		frontier = []
		for shift in next:
			var length := shift.length()
			if length <= reach and length < best_length and not frontier.has(shift):
				frontier.append(shift)
		if frontier.is_empty():
			break
		frontier.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
		if frontier.size() > 16:
			frontier.resize(16)
	return best

# Members' bodies grown by the gap, for clear_shift (viewport px); built once
# per frame with the body rects. Callers that add to it get a copy.
# R53: the marks a player reads the seal and the controls by (the seal frame,
# its 人數牌, the 第N道 marker, its edge pointer, the gear sockets, the joystick
# ring) are kept clear the same way: every floating word that steps off the
# bodies steps off these too (keep_clear_rects), except the words their own
# owner draws beside them.
static var _blocker_generation := -1
static var _blockers: Array = []
static func body_blockers(context: Node) -> Array:
	var bodies := body_screen_rects(context)
	if _blocker_generation != _body_generation:
		_blocker_generation = _body_generation
		_blockers = []
		for body in bodies:
			_blockers.append((body as Rect2).grow(TEXT_BODY_GAP * _body_unit))
	if r50_layout:
		return _blockers
	var keep := keep_clear_rects(context)
	if keep.is_empty():
		return _blockers
	var all := _blockers.duplicate()
	for rect in keep:
		all.append((rect as Rect2).grow(TEXT_BODY_GAP * _body_unit))
	return all

# ---- keep-clear marks (R53) ------------------------------------------------
# Viewport-pixel rects keyed by the node that drew them; an owner clears its
# own at each draw (keep_clear_begin), and a hidden or freed owner's rects
# lapse. Kinds: "seal" (frame and rim), "seal_plate", "seal_marker",
# "seal_pointer", "socket", "joystick".
static var _keep_clear: Dictionary = {}

static func keep_clear_begin(owner: Object) -> void:
	if owner != null:
		_keep_clear.erase(owner.get_instance_id())

static func keep_clear(owner: Object, rect: Rect2, kind: String) -> void:
	if owner == null or not rect.has_area():
		return
	var key := owner.get_instance_id()
	if not _keep_clear.has(key):
		_keep_clear[key] = {"owner": weakref(owner), "rows": []}
	_keep_clear[key].rows.append({"rect": rect, "kind": kind})

# Every live keep-clear mark (viewport px) except those whose owner is
# `context` or one of its ancestors' direct relatives (a mark layer and the
# node it belongs to count as one owner). The gear sockets are read from the
# forge cores themselves, so forge_core.gd needs no change.
static func keep_clear_rows(context: Node = null) -> Array:
	var rows: Array = []
	var skip: Array = []
	if context != null:
		skip.append(context.get_instance_id())
		if context.get_parent() != null:
			skip.append(context.get_parent().get_instance_id())
	for key in _keep_clear.keys():
		var entry: Dictionary = _keep_clear[key]
		var node = entry.owner.get_ref()
		if node == null:
			_keep_clear.erase(key)
			continue
		if skip.has(key):
			continue
		if node is CanvasItem and (not (node as CanvasItem).is_inside_tree() or not (node as CanvasItem).is_visible_in_tree()):
			continue
		rows.append_array(entry.rows)
	if context != null and context.is_inside_tree():
		var canvas := context.get_viewport().get_canvas_transform()
		for core in context.get_tree().get_nodes_in_group("forge_cores"):
			if not (core is Node2D) or skip.has(core.get_instance_id()) or not (core as Node2D).is_visible_in_tree() or bool(core.get("done")):
				continue
			for id in ["near", "far"]:
				if not core.has_method("socket_global") or not core.has_method("socket_half"):
					continue
				var half := Vector2.ONE * float(core.socket_half(id))
				var at: Vector2 = core.socket_global(id)
				rows.append({"rect": canvas * Rect2(at - half, half * 2.0), "kind": "socket"})
	return rows

static func keep_clear_rects(context: Node = null) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for row in keep_clear_rows(context):
		out.append(row.rect)
	return out

# R53 (measurement): the floating words drawn this frame (verdict plates, the
# lance stamp, the bond words), keyed by the node that drew them and kept for
# the frame they were drawn in, so the probe can tell them from the marks they
# must keep off. Damage numbers are read from EntityFactory directly.
static var _words: Dictionary = {}
static func note_word(owner: Object, rect: Rect2, kind: String) -> void:
	if owner == null or not rect.has_area():
		return
	var key := owner.get_instance_id()
	var frame := Engine.get_process_frames()
	if not _words.has(key) or int(_words[key].frame) != frame:
		_words[key] = {"owner": weakref(owner), "frame": frame, "rows": []}
	_words[key].rows.append({"rect": rect, "kind": kind})

static func noted_words() -> Array:
	var rows: Array = []
	var now := Engine.get_process_frames()
	for key in _words.keys():
		var entry: Dictionary = _words[key]
		var node = entry.owner.get_ref()
		if node == null or now - int(entry.frame) > 1:
			_words.erase(key)
			continue
		if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
			continue
		rows.append_array(entry.rows)
	return rows

# R53: floating words are opaque. A word shows at full strength for its whole
# life and leaves over the last WORD_EXIT_SECONDS (three frames); its plate
# is opaque too.
const WORD_EXIT_SECONDS := 0.05
static func word_alpha(left: float) -> float:
	return clampf(left / WORD_EXIT_SECONDS, 0.0, 1.0)

# A local rect drawn by `item` moved off the members' bodies: the shift in the
# item's own units, Vector2.ZERO when it is already clear or the R50 layout is
# measured, Vector2.INF when it cannot clear (the caller then hides it).
static func local_off_bodies(item: CanvasItem, local: Rect2, also: Array = [], room: Rect2 = Rect2()) -> Vector2:
	if r50_layout or item == null or not item.is_inside_tree():
		return Vector2.ZERO
	var xf := item.get_viewport().get_canvas_transform() * item.get_global_transform()
	var blockers := body_blockers(item).duplicate()
	blockers.append_array(also)
	var shift := clear_shift(xf * local, blockers, room, text_reach(item))
	if not shift.is_finite():
		return Vector2.INF
	return xf.affine_inverse().basis_xform(shift)

# ---- centre layer budget --------------------------------------------------

# A layer whose footprint (viewport pixels) touches the squad this frame.
static func note_center_layer(layer: String, screen_rect: Rect2, context: Node) -> void:
	var squad := squad_screen_area(context).grow(24.0)
	if squad.has_area() and screen_rect.intersects(squad):
		_layer_frames[layer] = Engine.get_process_frames()

static func active_center_layers() -> Array[String]:
	var now := Engine.get_process_frames()
	var result: Array[String] = []
	for layer in LAYER_ORDER:
		if _layer_frames.has(layer) and now - int(_layer_frames[layer]) <= LAYER_MEMORY_FRAMES:
			result.append(layer)
	return result

# 1.0 while the layer is within the budget; YIELD_ALPHA once MAX_CENTER_LAYERS
# higher-priority layers already meet at the squad.
static func layer_strength(layer: String) -> float:
	if r50_layout:
		return 1.0
	var rank := LAYER_ORDER.find(layer)
	var above := 0
	for other in active_center_layers():
		if LAYER_ORDER.find(other) < rank:
			above += 1
	return 1.0 if above < MAX_CENTER_LAYERS else YIELD_ALPHA

# The enemy name plates on screen now (viewport pixels).
static func name_plate_rects(context: Node) -> Array[Rect2]:
	var result: Array[Rect2] = []
	if context == null or not context.is_inside_tree():
		return result
	var canvas := context.get_viewport().get_canvas_transform()
	for enemy in context.get_tree().get_nodes_in_group("enemies"):
		var label = enemy.get("special_label")
		if label is Control and (label as Control).is_visible_in_tree():
			result.append(canvas * (label as Control).get_global_transform() * Rect2(Vector2.ZERO, (label as Control).size))
	return result

static func ground_z() -> int:
	return UNIT_Z if r50_layout else GROUND_Z

static func reset_for_tests() -> void:
	_layer_frames.clear()
	_body_frame = -1
	_blocker_generation = -1
	_covers.clear()
	_keep_clear.clear()
	_words.clear()

# ---- cover recorder (measurement only) ------------------------------------
# While `recording` is on (the R51 test), every mark drawn over the units
# records its opaque shape in viewport pixels, keyed by the node that drew it
# and cleared at that node's next draw, like the label areas in enemy.gd.
static var recording := false
static var _covers: Dictionary = {}

static func absolute_z(item: CanvasItem) -> int:
	var z := 0
	var node: Node = item
	while node is CanvasItem:
		var canvas_item := node as CanvasItem
		z += canvas_item.z_index
		if not canvas_item.z_as_relative:
			break
		node = node.get_parent()
	return z

static func covers_units(item: CanvasItem) -> bool:
	return absolute_z(item) >= UNIT_Z

static func begin_covers(item: Object) -> void:
	if recording:
		_covers.erase(item.get_instance_id())

static func _push(item: CanvasItem, layer: String, shape: Dictionary) -> void:
	if not recording or item == null or not item.is_inside_tree() or not covers_units(item):
		return
	var key := item.get_instance_id()
	if not _covers.has(key):
		_covers[key] = {"owner": weakref(item), "shapes": []}
	shape["layer"] = layer
	shape["source"] = _source_name(item)
	_covers[key].shapes.append(shape)

# The script that drew a shape (its own, or its parent's for a mark layer).
static func _source_name(item: Node) -> String:
	for node in [item, item.get_parent()]:
		if node != null and node.get_script() != null:
			return str((node.get_script() as Script).resource_path.get_file().get_basename())
	return str(item.name)

static func _xf(item: CanvasItem) -> Transform2D:
	return item.get_viewport().get_canvas_transform() * item.get_global_transform()

static func notify_text_rect(context: Node, screen_rect: Rect2) -> void:
	if context == null or not context.is_inside_tree() or not screen_rect.has_area():
		return
	for relay in context.get_tree().get_nodes_in_group("formation_relay"):
		if relay != null and is_instance_valid(relay) and relay.has_method("clear_marker_link_if_hits"):
			relay.clear_marker_link_if_hits(screen_rect)

static func rec_rect(item: CanvasItem, local: Rect2, layer: String) -> void:
	if item.is_inside_tree():
		var screen_rect: Rect2 = _xf(item) * local
		if layer in ["text", "plate"]:
			notify_text_rect(item, screen_rect)
		if recording:
			_push(item, layer, {"kind": "rect", "rect": screen_rect})

static func rec_disc(item: CanvasItem, center: Vector2, radius: float, layer: String) -> void:
	if recording and item.is_inside_tree():
		var xf := _xf(item)
		_push(item, layer, {"kind": "disc", "center": xf * center, "radius": radius * xf.get_scale().x})

static func rec_ring(item: CanvasItem, center: Vector2, radius: float, width: float, layer: String) -> void:
	if recording and item.is_inside_tree():
		var xf := _xf(item)
		_push(item, layer, {"kind": "ring", "center": xf * center, "radius": radius * xf.get_scale().x, "width": width * xf.get_scale().x})

static func rec_line(item: CanvasItem, points: PackedVector2Array, width: float, layer: String) -> void:
	if recording and item.is_inside_tree() and points.size() >= 2:
		var xf := _xf(item)
		_push(item, layer, {"kind": "line", "points": xf * points, "width": width * xf.get_scale().x})

# Screen-space rect of a Control (plates are Labels parented to world nodes).
static func rec_control(control: Control, owner: CanvasItem, layer: String) -> void:
	if control.is_visible_in_tree():
		var screen_rect: Rect2 = control.get_viewport().get_canvas_transform() * control.get_global_transform() * Rect2(Vector2.ZERO, control.size)
		if layer in ["text", "plate"]:
			notify_text_rect(control, screen_rect)
		if recording:
			_push(owner, layer, {"kind": "rect", "rect": screen_rect})

static func recorded_shapes() -> Array:
	var result: Array = []
	for key in _covers.keys():
		var entry: Dictionary = _covers[key]
		var node = entry.owner.get_ref()
		if node == null:
			_covers.erase(key)
			continue
		if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
			continue
		result.append_array(entry.shapes)
	return result

static func shape_covers(shape: Dictionary, point: Vector2) -> bool:
	match str(shape.kind):
		"rect":
			return (shape.rect as Rect2).has_point(point)
		"disc":
			return point.distance_to(shape.center) <= float(shape.radius)
		"ring":
			return absf(point.distance_to(shape.center) - float(shape.radius)) <= float(shape.width) * 0.5
		"line":
			var pts: PackedVector2Array = shape.points
			for i in range(pts.size() - 1):
				if point.distance_to(Geometry2D.get_closest_point_to_segment(point, pts[i], pts[i + 1])) <= float(shape.width) * 0.5:
					return true
	return false

# Share of `body` left visible under `shapes`, sampled on a 9 x 12 grid.
static func visible_share(body: Rect2, shapes: Array, layers: Array = []) -> float:
	var total := 0
	var covered := 0
	for gy in range(12):
		for gx in range(9):
			var point := body.position + Vector2((float(gx) + 0.5) / 9.0 * body.size.x, (float(gy) + 0.5) / 12.0 * body.size.y)
			total += 1
			for shape in shapes:
				if not layers.is_empty() and not layers.has(shape.layer):
					continue
				if shape_covers(shape, point):
					covered += 1
					break
	return 1.0 - float(covered) / float(maxi(1, total))

# ---- review probe (Web capture driver) ------------------------------------
static func _row(rect: Rect2) -> Array:
	return [snappedf(rect.position.x, 0.1), snappedf(rect.position.y, 0.1), snappedf(rect.size.x, 0.1), snappedf(rect.size.y, 0.1)]

# What the battle centre holds now, in viewport pixels: the centre layers at
# the squad, the members' bodies, the lance stamps and the enemy name plates.
static func probe(context: Node) -> Dictionary:
	if context == null or not context.is_inside_tree():
		return {}
	var tree := context.get_tree()
	var canvas := context.get_viewport().get_canvas_transform()
	var stamps: Array = []
	for lance in tree.get_nodes_in_group("veil_lances"):
		var rect = lance.get("stamp_rect")
		if rect is Rect2 and (rect as Rect2).has_area() and lance is Node2D:
			stamps.append(_row(canvas * (lance as Node2D).get_global_transform() * (rect as Rect2)))
	var plates: Array = []
	for enemy in tree.get_nodes_in_group("enemies"):
		var label = enemy.get("special_label")
		if label is Control and (label as Control).is_visible_in_tree():
			plates.append(_row(canvas * (label as Control).get_global_transform() * Rect2(Vector2.ZERO, (label as Control).size)))
	var bodies: Array = []
	for body in body_screen_rects(context):
		bodies.append(_row(body))
	var size := context.get_viewport().get_visible_rect().size
	return {"viewport": [size.x, size.y], "layers": active_center_layers(), "bodies": bodies, "stamps": stamps, "plates": plates, "r50_layout": r50_layout}
