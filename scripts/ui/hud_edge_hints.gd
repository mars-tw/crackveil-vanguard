extends Control

# R51: a high-threat attack area (the rose-diamond telegraphs from R49) that
# lies mostly under a HUD box or past the screen edge gets a small hint at the
# edge of the free play area: the same rose diamond and a chevron pointing at
# the hidden area's centre. In 時輪工坊 the reaper's ring sat under the
# minimap, stage name, 戰報 and pause buttons with nothing showing where it was.
# Presentation only; it reads the telegraph nodes and never changes them.
const DANGER := Color("ff4569")
const INK := Color("321628")
# A hint shows once at least this share of the area is out of sight.
const HIDDEN_SHARE := 0.5
# An area counts while its centre lies within this share of its radius of
# the screen, so part of it reaches into the view.
const REACH_IN := 0.8
# The diamond (12) plus the chevron (30) stay clear of every HUD box.
const MARGIN := 46.0
const MAX_HINTS := 3
var hints: Array[Dictionary] = []

func _ready() -> void:
	name = "EdgeHints"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 20

func _process(_delta: float) -> void:
	var before := hints.size()
	hints.clear()
	if GameManager.game_running and not get_tree().paused and is_inside_tree():
		_collect()
	visible = not hints.is_empty()
	if visible or before > 0:
		queue_redraw()

func _collect() -> void:
	var hud := get_parent()
	while hud != null and hud.get("reserved_hud_rects") == null:
		hud = hud.get_parent()
	if hud == null:
		return
	var blockers: Array[Rect2] = []
	for rect in (hud.get("reserved_hud_rects") as Dictionary).values():
		blockers.append(rect)
	# world -> viewport pixels -> this HUD layer's layout units
	var to_layout := get_canvas_transform().affine_inverse() * get_viewport().get_canvas_transform()
	var view := Rect2(Vector2.ZERO, size)
	if not view.has_area():
		return
	for cue in get_tree().get_nodes_in_group("attack_telegraphs"):
		if hints.size() >= MAX_HINTS:
			break
		if not (cue is Node2D) or cue.get("active") != true or cue.get("feature") != true or not (cue as Node2D).is_visible_in_tree():
			continue
		var area := danger_circle(cue)
		var center: Vector2 = to_layout * area.center
		var radius: float = float(area.radius) * to_layout.get_scale().x
		# only an area that reaches into the screen: one wholly past the edge
		# belongs to an attacker the player cannot see yet
		if not view.grow(radius * REACH_IN).has_point(center):
			continue
		var hidden := hidden_share(center, radius, view, blockers)
		if hidden < HIDDEN_SHARE:
			continue
		var at := hint_spot(center, view, blockers)
		if at.is_finite():
			hints.append({"center": center, "radius": radius, "at": at, "hidden": hidden, "kind": str(cue.get("kind"))})

# World-space centre and radius of what the telegraph threatens.
static func danger_circle(cue: Node2D) -> Dictionary:
	var reach := float(cue.get("reach"))
	if str(cue.get("kind")) == "ring":
		return {"center": cue.global_position, "radius": reach}
	var length := float(cue.get("cue_length"))
	var forward: Vector2 = cue.get("forward")
	return {"center": cue.global_position + forward * length * 0.5, "radius": length * 0.5}

# Share of a circle (layout px) under HUD boxes or off the screen, sampled.
static func hidden_share(center: Vector2, radius: float, view: Rect2, blockers: Array[Rect2]) -> float:
	var total := 0
	var hidden := 0
	for ring: float in [0.0, 0.45, 0.8]:
		var count := 1 if ring == 0.0 else 12
		for i in range(count):
			var point: Vector2 = center + Vector2.RIGHT.rotated(TAU * float(i) / float(count)) * radius * ring
			total += 1
			if not view.has_point(point):
				hidden += 1
				continue
			for rect in blockers:
				if rect.has_point(point):
					hidden += 1
					break
	return float(hidden) / float(maxi(1, total))

# Walks from the hidden centre toward the middle of the screen to the first
# spot clear of every HUD box and the screen edge.
# A cramped phone view may leave no spot that far from every box; the hint
# then settles for the diamond's own clearance (TIGHT_MARGIN).
const TIGHT_MARGIN := 18.0
static func hint_spot(center: Vector2, view: Rect2, blockers: Array[Rect2]) -> Vector2:
	var middle := view.get_center()
	var distance := center.distance_to(middle)
	var step := 6.0
	for margin in [MARGIN, TIGHT_MARGIN]:
		var room := view.grow(-float(margin))
		var travelled := 0.0
		while travelled <= distance:
			var point := center.move_toward(middle, travelled)
			travelled += step
			if not room.has_point(point):
				continue
			var clear := true
			for rect in blockers:
				if rect.grow(float(margin)).has_point(point):
					clear = false
					break
			if clear:
				return point
	return Vector2.INF

func _draw() -> void:
	for hint in hints:
		var at: Vector2 = hint.at
		var direction: Vector2 = at.direction_to(hint.center)
		if direction == Vector2.ZERO:
			direction = Vector2.UP
		var diamond := PackedVector2Array([at + Vector2.UP * 12, at + Vector2.RIGHT * 12, at + Vector2.DOWN * 12, at + Vector2.LEFT * 12])
		draw_colored_polygon(diamond, INK)
		diamond.append(diamond[0])
		draw_polyline(diamond, DANGER, 3.4, true)
		var tip := at + direction * 30.0
		var side := direction.orthogonal() * 9.0
		var chevron := PackedVector2Array([tip - direction * 11.0 - side, tip, tip - direction * 11.0 + side])
		draw_polyline(chevron, INK, 8.0, true)
		draw_polyline(chevron, DANGER, 4.5, true)
