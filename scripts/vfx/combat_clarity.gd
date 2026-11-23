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
static var _body_rects: Array[Rect2] = []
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
	if frame == _body_frame and viewport.get_instance_id() == _body_viewport_id:
		return _body_rects
	_body_frame = frame
	_body_viewport_id = viewport.get_instance_id()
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
	_covers.clear()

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

static func rec_rect(item: CanvasItem, local: Rect2, layer: String) -> void:
	if recording and item.is_inside_tree():
		_push(item, layer, {"kind": "rect", "rect": _xf(item) * local})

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
	if recording and control.is_visible_in_tree():
		_push(owner, layer, {"kind": "rect", "rect": control.get_viewport().get_canvas_transform() * control.get_global_transform() * Rect2(Vector2.ZERO, control.size)})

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
