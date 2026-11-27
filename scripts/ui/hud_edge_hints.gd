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
# R52: a target the captain must walk to (the moon bloom's bud) gets its own
# hint once its centre is off the screen or under a HUD box: the moon flower
# in its violet band, a chevron at the bud and the walk ("走2秒"), so the
# top bar's 走過去 always points somewhere. Same edge spot rule as above.
const TARGET_GROUPS := ["moon_blooms"]
const BLOOM_WHITE := Color("fbf7ff")
const BLOOM_VIOLET := Color("b26bff")
const BLOOM_INK := Color("1c0b33")
const BLOOM_GOLD := Color("ffd65a")
const TARGET_ICON := 17.0
# The bud counts as in sight while its centre is this far inside the screen
# and off every HUD box.
const TARGET_INSET := 10.0
const TARGET_LABEL_SIZE := 13
const TARGET_FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
var target_hints: Array[Dictionary] = []
# R53 (B4): a 時輪工坊 socket out of sight (forge_core.socket_hidden: past the
# edge or under the top bar) gets the same kind of hint: the socket's colour
# ring with gear teeth, an arrow at the socket and 「近座・走N秒」. In the R52
# review the near socket sat under the top bar and its plate's tether ran up
# under the bar, so the player saw a line into the HUD and no socket.
const SOCKET_TITLES := {"near": "近座", "far": "遠座"}
const SOCKET_TONES := {"near": Color("9fe3ff"), "far": Color("f2c66d")}
const SOCKET_INK := Color("0d1426")

func _ready() -> void:
	name = "EdgeHints"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 20
	add_to_group("edge_hints")

func bloom_hint_up() -> bool:
	for row in target_hints:
		if str(row.get("kind", "")) == "bloom":
			return true
	return false

func _process(_delta: float) -> void:
	var before := hints.size() + target_hints.size()
	hints.clear()
	target_hints.clear()
	hint_taken.clear()
	if GameManager.game_running and not get_tree().paused and is_inside_tree():
		_collect()
	visible = not hints.is_empty() or not target_hints.is_empty()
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
	# R52: a walk target's hint also keeps off the touch joystick (it is not a
	# reserved box, and the phone's bottom-left edge spot landed on it).
	var target_blockers := blockers.duplicate()
	var joystick = hud.get("virtual_joystick")
	if joystick is Control and (joystick as Control).is_visible_in_tree():
		target_blockers.append((joystick as Control).get_global_rect())
	_collect_targets(to_layout, view, target_blockers)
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

# R52: buds out of sight, first: they are what the top bar asks for.
func _collect_targets(to_layout: Transform2D, view: Rect2, blockers: Array[Rect2]) -> void:
	for group in TARGET_GROUPS:
		for target in get_tree().get_nodes_in_group(group):
			if not (target is Node2D) or bool(target.get("done")) or not (target as Node2D).is_inside_tree():
				continue
			var center: Vector2 = to_layout * (target as Node2D).global_position
			if target_in_sight(center, view, blockers):
				continue
			var at := hint_spot(center, view, blockers)
			if not at.is_finite():
				continue
			var seconds := walk_seconds(target as Node2D)
			var label := "走%d秒" % seconds
			var box := target_label_box(at, at.direction_to(center), label, view, blockers)
			_take(at, center, box)
			target_hints.append({"center": center, "at": at, "kind": "bloom", "seconds": seconds, "label": label, "label_box": box})
	# R53: sockets out of sight, near first
	for core in get_tree().get_nodes_in_group("forge_cores"):
		if not (core is Node2D) or bool(core.get("done")) or not (core as Node2D).is_inside_tree() or not core.has_method("socket_hidden"):
			continue
		for id in ["near", "far"]:
			if not bool(core.socket_hidden(id)):
				continue
			var spot: Vector2 = core.socket_global(id)
			var center: Vector2 = to_layout * spot
			var seconds := socket_walk_seconds(spot, bool(core.get("carried")))
			var label := socket_label(id, seconds)
			var placed := _place_apart(center, label, view, blockers)
			if placed.is_empty():
				continue
			_take(placed.at, center, placed.label_box)
			target_hints.append({"center": center, "at": placed.at, "kind": "socket_" + id, "seconds": seconds, "label": label, "label_box": placed.label_box})

# R53: both sockets out of sight on the same side landed on one spot, and a
# phone edge spot could leave the icon in the top bar. A later hint walks the
# edge until its icon, arrow and label match the forge gate: on screen, off
# the HUD, and clear of hints already placed.
var hint_taken: Array[Rect2] = []

func _icon_rect(at: Vector2) -> Rect2:
	return Rect2(at - Vector2.ONE * (TARGET_ICON + 3.0), Vector2.ONE * (TARGET_ICON + 3.0) * 2.0)

func _take(at: Vector2, _center: Vector2, box: Rect2) -> void:
	hint_taken.append(_icon_rect(at))
	hint_taken.append(box)

func _is_taken(at: Vector2, box: Rect2) -> bool:
	var icon := _icon_rect(at)
	for rect in hint_taken:
		if rect.intersects(icon) or rect.intersects(box):
			return true
	return false

func _arrow_whole(at: Vector2, center: Vector2) -> Rect2:
	var direction := at.direction_to(center)
	if direction == Vector2.ZERO:
		direction = Vector2.UP
	var tip := at + direction * (TARGET_ICON + 17.0)
	return _icon_rect(at).expand(tip + direction * 3.0).expand(tip - direction * 14.0 + direction.orthogonal() * 12.0).expand(tip - direction * 14.0 - direction.orthogonal() * 12.0)

func _hint_clear(at: Vector2, center: Vector2, label: String, view: Rect2, blockers: Array[Rect2]) -> Dictionary:
	var box := target_label_box(at, at.direction_to(center), label, view, blockers)
	var icon := _icon_rect(at)
	var whole := _arrow_whole(at, center)
	if not view.encloses(whole) or not view.encloses(box):
		return {}
	for rect in blockers:
		if rect.intersects(icon) or rect.intersects(box):
			return {}
	if _is_taken(at, box):
		return {}
	return {"at": at, "label_box": box}

func _clamp_hint(spot: Vector2, view: Rect2) -> Vector2:
	var inset := TARGET_ICON + 22.0
	var room := view.grow(-inset)
	if not room.has_area():
		return view.get_center()
	return Vector2(clampf(spot.x, room.position.x, room.end.x), clampf(spot.y, room.position.y, room.end.y))

func _place_apart(center: Vector2, label: String, view: Rect2, blockers: Array[Rect2]) -> Dictionary:
	var origin := hint_spot(center, view, blockers)
	if not origin.is_finite():
		origin = _clamp_hint(center, view)
	var text := TARGET_FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, TARGET_LABEL_SIZE)
	var step := maxf(text.x + 20.0, (TARGET_ICON + 3.0) * 2.0 + 12.0)
	var direction := origin.direction_to(center)
	if direction == Vector2.ZERO:
		direction = Vector2.UP
	var along := direction.orthogonal()
	var candidates: Array[Vector2] = [origin]
	for k in range(1, 16):
		candidates.append(origin + along * step * float(k))
		candidates.append(origin - along * step * float(k))
		candidates.append(origin + direction * (step * 0.45) * float(k))
	for spot in candidates:
		var placed := _hint_clear(_clamp_hint(spot, view), center, label, view, blockers)
		if not placed.is_empty():
			return placed
	return {}

static func socket_label(id: String, seconds: int) -> String:
	return "%s・走%d秒" % [SOCKET_TITLES.get(id, "近座"), seconds]

# Seconds of walking from the captain into the socket's ring (slower while
# carrying the core, as forge_core.gd slows the captain).
static func socket_walk_seconds(spot: Vector2, carried: bool) -> int:
	var captain: Node2D = GameManager.player
	if not is_instance_valid(captain):
		return 1
	var forge: GDScript = load("res://scripts/vfx/forge_core.gd")
	var distance := maxf(0.0, captain.global_position.distance_to(spot) - float(forge.SOCKET_RADIUS) * 0.6)
	var speed := maxf(60.0, float(captain.get("move_speed")) if captain.get("move_speed") != null else 220.0)
	if carried:
		speed *= 1.0 - float(forge.CARRY_SLOW)
	return maxi(1, ceili(distance / speed))

static func target_in_sight(center: Vector2, view: Rect2, blockers: Array[Rect2]) -> bool:
	if not view.grow(-TARGET_INSET).has_point(center):
		return false
	for rect in blockers:
		if rect.has_point(center):
			return false
	return true

# Seconds of walking from the captain to the edge of the bud's cut ring.
static func walk_seconds(target: Node2D) -> int:
	var captain: Node2D = GameManager.player
	if not is_instance_valid(captain):
		return 1
	var reach := float(target.get("CUT_RADIUS")) if target.get("CUT_RADIUS") != null else 96.0
	var distance := maxf(0.0, captain.global_position.distance_to(target.global_position) - reach * 0.6)
	var speed := maxf(60.0, float(captain.get("move_speed")) if captain.get("move_speed") != null else 220.0)
	return maxi(1, ceili(distance / speed))

# The walk label goes on the side of the icon away from the arrow (toward the
# middle of the screen), else beside it, off every HUD box.
static func target_label_box(at: Vector2, direction: Vector2, label: String, view: Rect2, blockers: Array[Rect2]) -> Rect2:
	var text := TARGET_FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, TARGET_LABEL_SIZE)
	var box_size := Vector2(text.x + 12.0, float(TARGET_LABEL_SIZE) + 8.0)
	if direction == Vector2.ZERO:
		direction = Vector2.UP
	var best := Rect2(at - direction * (TARGET_ICON + 6.0 + box_size.y * 0.5) - box_size * 0.5, box_size)
	for away in [-direction, direction.orthogonal(), -direction.orthogonal()]:
		var reach: float = TARGET_ICON + 6.0 + absf(Vector2(away).x) * box_size.x * 0.5 + absf(Vector2(away).y) * box_size.y * 0.5
		var box := Rect2(at + Vector2(away) * reach - box_size * 0.5, box_size)
		var clear := view.grow(-4.0).encloses(box)
		for rect in blockers:
			if rect.intersects(box):
				clear = false
				break
		if clear:
			return box
	return best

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
	for target in target_hints:
		_draw_target(target)
	for hint in hints:
		var at: Vector2 = hint.at
		var direction: Vector2 = at.direction_to(hint.center)
		if direction == Vector2.ZERO:
			direction = Vector2.UP
		var diamond := PackedVector2Array([at + Vector2.UP * 12, at + Vector2.RIGHT * 12, at + Vector2.DOWN * 12, at + Vector2.LEFT * 12])
		draw_colored_polygon(diamond, INK)
		diamond.append(diamond[0])
		draw_polyline(diamond, DANGER, 3.4, true)
		# R54: the bud's "走N秒" hint is the only travel mark. The danger
		# diamond stays (it is a warning, not a direction); its chevron waits.
		if bloom_hint_up():
			continue
		var tip := at + direction * 30.0
		var side := direction.orthogonal() * 9.0
		var chevron := PackedVector2Array([tip - direction * 11.0 - side, tip, tip - direction * 11.0 + side])
		draw_polyline(chevron, INK, 8.0, true)
		draw_polyline(chevron, DANGER, 4.5, true)

# The moon flower in its violet band, a chevron at the bud and the walk.
func _draw_target(target: Dictionary) -> void:
	var at: Vector2 = target.at
	var direction: Vector2 = at.direction_to(target.center)
	if direction == Vector2.ZERO:
		direction = Vector2.UP
	if str(target.kind).begins_with("socket_"):
		_draw_socket_target(target, at, direction)
		return
	draw_circle(at, TARGET_ICON + 3.0, BLOOM_INK)
	draw_arc(at, TARGET_ICON, 0.0, TAU, 32, BLOOM_VIOLET, 4.0, true)
	for i in range(6):
		var petal_dir := Vector2.UP.rotated(TAU * float(i) / 6.0)
		var side := petal_dir.orthogonal() * 3.6
		var petal := PackedVector2Array([at, at + petal_dir * 5.0 + side, at + petal_dir * 11.0, at + petal_dir * 5.0 - side])
		draw_colored_polygon(petal, BLOOM_WHITE)
	draw_circle(at, 3.2, BLOOM_GOLD)
	var tip := at + direction * (TARGET_ICON + 17.0)
	var side2 := direction.orthogonal() * 10.0
	var chevron := PackedVector2Array([tip - direction * 12.0 - side2, tip, tip - direction * 12.0 + side2])
	draw_polyline(chevron, BLOOM_INK, 9.0, true)
	draw_polyline(chevron, BLOOM_VIOLET, 5.0, true)
	var box: Rect2 = target.label_box
	draw_rect(box, Color(BLOOM_INK, 0.94), true)
	draw_rect(box, BLOOM_VIOLET, false, 1.5)
	draw_string(TARGET_FONT, box.position + Vector2(6.0, float(TARGET_LABEL_SIZE) + 3.0), str(target.label), HORIZONTAL_ALIGNMENT_LEFT, -1, TARGET_LABEL_SIZE, BLOOM_WHITE)

# R53: a socket's hint: its colour ring with eight gear teeth on a dark disc,
# a chevron at the socket and 「近座・走N秒」 in a plate of the same colour.
func _draw_socket_target(target: Dictionary, at: Vector2, direction: Vector2) -> void:
	var tone: Color = SOCKET_TONES.get(str(target.kind).trim_prefix("socket_"), SOCKET_TONES.near)
	draw_circle(at, TARGET_ICON + 3.0, SOCKET_INK)
	for i in range(8):
		var tooth := Vector2.RIGHT.rotated(TAU * float(i) / 8.0)
		var side := tooth.orthogonal() * 2.6
		draw_colored_polygon(PackedVector2Array([at + tooth * 9.0 - side, at + tooth * 9.0 + side, at + tooth * 14.0 + side, at + tooth * 14.0 - side]), tone)
	draw_arc(at, 8.5, 0.0, TAU, 24, tone, 3.0, true)
	draw_circle(at, 3.0, tone)
	draw_arc(at, TARGET_ICON + 1.5, 0.0, TAU, 32, tone, 2.0, true)
	var tip := at + direction * (TARGET_ICON + 17.0)
	var side2 := direction.orthogonal() * 10.0
	var chevron := PackedVector2Array([tip - direction * 12.0 - side2, tip, tip - direction * 12.0 + side2])
	draw_polyline(chevron, SOCKET_INK, 9.0, true)
	draw_polyline(chevron, tone, 5.0, true)
	var box: Rect2 = target.label_box
	draw_rect(box, Color(SOCKET_INK, 0.94), true)
	draw_rect(box, tone, false, 1.5)
	draw_string(TARGET_FONT, box.position + Vector2(6.0, float(TARGET_LABEL_SIZE) + 3.0), str(target.label), HORIZONTAL_ALIGNMENT_LEFT, -1, TARGET_LABEL_SIZE, Color("fff3d6"))
