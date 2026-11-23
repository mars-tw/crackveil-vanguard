extends Node2D

# R51: the squad's formation drawn on the ground. A pale decal under the squad
# (below every hero layer, so it never covers a body) traces the real slots of
# squad_manager: a forward V for 楔形, a circle for 圓陣 and spread dots for
# 散兵. A switch morphs the old shape into the new one over MORPH_SECONDS.
# Presentation only: slots, stats and collision are unchanged. The shape is
# drawn in the captain's frame (+x forward, +y right), so following the
# captain is a transform update; it redraws only while morphing or when the
# head count changes the ring's outer circle.
const SQUAD := preload("res://scripts/heroes/squad_manager.gd")
# R51 integration: the template is the "guide" layer of B line's centre layer
# budget (combat_clarity.gd). It sits on the ground band (CLARITY.TEMPLATE_Z),
# registers its screen footprint at the squad every frame and fades to the
# yield strength while the attack lanes and the seal frame already meet there.
const CLARITY := preload("res://scripts/vfx/combat_clarity.gd")
const MORPH_SECONDS := 0.3
const POINTS := 24
# Absolute: under every hero layer (shadow -4, the captain's soft light -12)
# and the ground slash effects (-44); above the battlefield background (-100).
# The value lives in combat_clarity.gd with the other ground decals.
const Z := CLARITY.TEMPLATE_Z
# A dark underlay keeps the pale band readable on any ground (the R42 ring
# line at 0.22 alpha vanished on the teal 珊潮 floor); the band itself stays
# pale and the bright core line carries the shape.
# (A 0.30 band read only as a thin line on the busy 珊潮 floor in the
# software-rendered Web capture; these values read at phone size.)
const SHADOW_WIDTH := 48.0
const SHADOW_ALPHA := 0.38
const BAND_WIDTH := 28.0
const BAND_ALPHA := 0.45
const LINE_ALPHA := 0.95
const LINE_WIDTH := 3.5
const DOT_RADIUS := 24.0
const DOT_ALPHA := 0.50
const TURN_RATE := 12.0
# The pale formation colours (formation_relay.COLORS), not the saturated HUD ones.
const COLORS := {"wedge": Color("ffae78"), "ring": Color("91dafa"), "scatter": Color("b2ec9b")}
const INK := Color("08121f")

var squad: Node = null
var shape_id := "wedge"
var from_id := "wedge"
var morph_age := MORPH_SECONDS
var outer_ring := false
var from_points := PackedVector2Array()
var to_points := PackedVector2Array()
var redraws := 0
# The drawn shape's bounds in the template's own frame (band or dot width and
# the ring's outer circle included), for the centre layer footprint.
var local_bounds := Rect2()
# layer_strength("guide") applied this frame (1.0, or YIELD_ALPHA when two
# higher layers meet at the squad).
var guide_strength := 1.0

func setup(owner_squad: Node) -> void:
	squad = owner_squad
	name = "FormationGroundTemplate"
	z_index = Z
	z_as_relative = false
	shape_id = str(squad.get_formation_id()) if squad != null else "wedge"
	from_id = shape_id
	to_points = shape_points(shape_id)
	from_points = to_points
	morph_age = MORPH_SECONDS
	_update_bounds()
	queue_redraw()

# Local (lateral, back) slot offset -> template frame (+x forward, +y right).
static func to_frame(offset: Vector2) -> Vector2:
	return Vector2(-offset.y, offset.x)

# POINTS points of a shape, ordered from back-left through the front to
# back-right, so a morph moves each point to the matching side of the next shape.
static func shape_points(id: String) -> PackedVector2Array:
	match id:
		"ring":
			var ring := PackedVector2Array()
			for i in range(POINTS):
				ring.append(Vector2.from_angle(-PI + (float(i) + 0.5) * TAU / float(POINTS)) * SQUAD.RING_INNER_RADIUS)
			return ring
		"scatter":
			var slots: Array[Vector2] = scatter_slots()
			var spread := PackedVector2Array()
			for i in range(POINTS):
				var slot: Vector2 = slots[mini(slots.size() - 1, i * slots.size() / POINTS)]
				# three points per slot, a small triangle so the dot reads as a cluster
				spread.append(slot + Vector2.from_angle(float(i % 3) * TAU / 3.0 - PI * 0.5) * 7.0)
			return spread
		_:
			return resample(wedge_path(), POINTS)

# The wedge's V through its real slots: back-left arm, the tip ahead of the
# front pair, back-right arm.
static func wedge_path() -> PackedVector2Array:
	var o: Array[Vector2] = SQUAD.WEDGE_OFFSETS
	var path := PackedVector2Array([to_frame(o[7]), to_frame(o[3]), to_frame(o[1]), to_frame(o[5])])
	path.append(Vector2(to_frame(o[5]).x + 38.0, 0.0))
	path.append_array(PackedVector2Array([to_frame(o[6]), to_frame(o[2]), to_frame(o[4]), to_frame(o[8])]))
	return path

# The eight scatter slots (squad_manager.get_formation_local_offset), sorted by
# angle from back-left through the front to back-right.
static func scatter_slots() -> Array[Vector2]:
	var slots: Array[Vector2] = []
	for slot_index in range(1, 9):
		var spread_angle := TAU * float(slot_index - 1) / 8.0 + PI / 8.0
		var spread_radius: float = SQUAD.SCATTER_RADIUS * (0.78 if slot_index % 2 == 0 else 1.0)
		slots.append(to_frame(Vector2(cos(spread_angle), sin(spread_angle)) * spread_radius))
	slots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.angle() < b.angle())
	return slots

static func resample(path: PackedVector2Array, count: int) -> PackedVector2Array:
	var lengths: Array[float] = [0.0]
	for i in range(1, path.size()):
		lengths.append(lengths[i - 1] + path[i - 1].distance_to(path[i]))
	var total: float = lengths.back()
	var out := PackedVector2Array()
	var segment := 1
	for i in range(count):
		var at := total * float(i) / float(count - 1)
		while segment < path.size() - 1 and lengths[segment] < at:
			segment += 1
		var span: float = maxf(0.001, lengths[segment] - lengths[segment - 1])
		out.append(path[segment - 1].lerp(path[segment], clampf((at - lengths[segment - 1]) / span, 0.0, 1.0)))
	return out

func morph_progress() -> float:
	return clampf(morph_age / MORPH_SECONDS, 0.0, 1.0)

func current_points() -> PackedVector2Array:
	var t := smoothstep(0.0, 1.0, morph_progress())
	var out := PackedVector2Array()
	for i in range(POINTS):
		out.append(from_points[i].lerp(to_points[i], t))
	return out

func _process(delta: float) -> void:
	if squad == null or not is_instance_valid(squad):
		return
	var leader: Node = squad.get("leader")
	var showing: bool = GameManager.game_running and leader is Node2D and is_instance_valid(leader) and bool(leader.get("is_alive"))
	visible = showing
	if not showing:
		return
	global_position = (leader as Node2D).global_position
	var forward: Vector2 = leader.get_locomotion_facing_direction() if leader.has_method("get_locomotion_facing_direction") else Vector2.RIGHT
	rotation = lerp_angle(rotation, forward.angle(), 1.0 - exp(-TURN_RATE * maxf(0.0, delta)))
	var id := str(squad.get_formation_id())
	if id != shape_id:
		from_points = current_points()
		from_id = shape_id
		shape_id = id
		to_points = shape_points(id)
		morph_age = 0.0
	var outer: bool = squad.get_members().size() > 7
	var dirty := outer != outer_ring
	outer_ring = outer
	if morph_age < MORPH_SECONDS:
		morph_age += maxf(0.0, delta)
		dirty = true
	if dirty:
		_update_bounds()
		queue_redraw()
	# The centre layer budget: note the footprint, then take the strength. The
	# alpha rides on self_modulate, so a yield never forces a redraw.
	CLARITY.note_center_layer("guide", get_viewport().get_canvas_transform() * get_global_transform() * local_bounds, self)
	guide_strength = CLARITY.layer_strength("guide")
	if not is_equal_approx(self_modulate.a, guide_strength):
		self_modulate.a = guide_strength

func _update_bounds() -> void:
	var points := current_points()
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	bounds = bounds.grow(maxf(SHADOW_WIDTH * 0.5, DOT_RADIUS + 7.0))
	if outer_ring:
		var outer: float = SQUAD.RING_OUTER_RADIUS + SHADOW_WIDTH * 0.3
		bounds = bounds.merge(Rect2(-Vector2.ONE * outer, Vector2.ONE * outer * 2.0))
	local_bounds = bounds

# How much of each style the blend shows: a band (wedge, ring) or dots (scatter).
func _weights() -> Dictionary:
	var t := smoothstep(0.0, 1.0, morph_progress())
	var band_from := 0.0 if from_id == "scatter" else 1.0
	var band_to := 0.0 if shape_id == "scatter" else 1.0
	var ring_from := 1.0 if from_id == "ring" else 0.0
	var ring_to := 1.0 if shape_id == "ring" else 0.0
	return {"t": t, "band": lerpf(band_from, band_to, t), "ring": lerpf(ring_from, ring_to, t)}

func _draw() -> void:
	redraws += 1
	var points := current_points()
	var weights := _weights()
	var color: Color = COLORS.get(shape_id, COLORS.wedge)
	if morph_progress() < 1.0:
		color = (COLORS.get(from_id, COLORS.wedge) as Color).lerp(color, float(weights.t))
	var band: float = weights.band
	if band > 0.01:
		var line := points
		if float(weights.ring) > 0.5:
			line = points.duplicate()
			line.append(points[0])
		draw_polyline(line, Color(INK, SHADOW_ALPHA * band), SHADOW_WIDTH, true)
		draw_polyline(line, Color(color, BAND_ALPHA * band), BAND_WIDTH, true)
		draw_polyline(line, Color(color.lightened(0.25), LINE_ALPHA * band), LINE_WIDTH, true)
	if band < 0.99:
		# one disc per cluster (every third point is a slot's first, 7 px above it)
		for i in range(0, POINTS, 3):
			var at: Vector2 = points[i] + Vector2(0, 7)
			draw_circle(at, DOT_RADIUS, Color(INK, SHADOW_ALPHA * (1.0 - band)))
			draw_circle(at, DOT_RADIUS * 0.62, Color(color, DOT_ALPHA * (1.0 - band)))
			draw_arc(at, DOT_RADIUS * 0.8, 0.0, TAU, 24, Color(color.lightened(0.25), LINE_ALPHA * (1.0 - band)), LINE_WIDTH, true)
	if outer_ring and float(weights.ring) > 0.01:
		var ring_weight := float(weights.ring)
		draw_arc(Vector2.ZERO, SQUAD.RING_OUTER_RADIUS, 0.0, TAU, 56, Color(INK, SHADOW_ALPHA * 0.7 * ring_weight), SHADOW_WIDTH * 0.6, true)
		draw_arc(Vector2.ZERO, SQUAD.RING_OUTER_RADIUS, 0.0, TAU, 56, Color(color.lightened(0.25), LINE_ALPHA * 0.6 * ring_weight), 2.0, true)

# For tests and the review probe: the shape, morph state and redraw count.
func probe() -> Dictionary:
	return {"shape": shape_id, "from": from_id, "morph": morph_progress(), "z": z_index, "visible": visible, "redraws": redraws, "outer": outer_ring, "guide_strength": guide_strength}
