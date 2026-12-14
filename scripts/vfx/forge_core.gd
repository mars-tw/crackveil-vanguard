extends Node2D

# R47: tenth-stage elites (時輪工坊) drop a stalled gear core (停擺齒核) between
# the captain and themselves and light two sockets. The captain walks onto the
# core to pick it up, then carries it into a socket before LIMIT_SECONDS run
# out (carrying slows the captain a little):
# - the near socket (近座・穩) sits on the captain's side, a short walk; it lags
#   the enemies around it;
# - the far socket (遠座・強) sits past the elite, through the crowd; it lags a
#   wider area for longer, makes it vulnerable, clears enemy shots in reach,
#   gives the squad +15% damage for a while and pushes a caught boss's next
#   volley back.
# Left too long the core overloads: heroes beside it are hit and it bursts
# into gear shards (enemy shots that can be dodged). The garden asked where to
# stand and the bloom for the captain's skill at a spot; the forge asks which
# route to take, and how much risk to carry through.
# R48: the far socket was too safe (R47 bots 6/6, every core set in ~2 s of the
# 9). Pushing the far socket further does nothing: it is already clamped to
# the on-screen band (820x320 world units on desktop, far less on a phone). So
# the clock is shorter, and a hit while carrying knocks the core loose (back
# the way the captain came); it has to be picked up again on the same clock.
const LIMIT_SECONDS := 8.0
const KNOCK_DISTANCE := 110.0
const KNOCK_SECONDS := 0.45
const RESULT_SECONDS := 2.0
const PICK_RADIUS := 56.0
const SOCKET_RADIUS := 50.0
const DROP_DISTANCE := 150.0
const NEAR_DISTANCE := 210.0
const FAR_DISTANCE := 430.0
const CARRY_SLOW := 0.15
const CARRY_LIFT := Vector2(0, -64)
const SOCKETS := {
	"near": {"radius": 340.0, "lag": 3.0, "slow": 0.5, "vulnerable": 0.0, "volley_delay": 0.0, "clear_shots": false, "rally": 0.0},
	"far": {"radius": 460.0, "lag": 5.0, "slow": 0.65, "vulnerable": 0.3, "volley_delay": 3.0, "clear_shots": true, "rally": 6.0}
}
const OVERLOAD_RADIUS := 150.0
const OVERLOAD_DAMAGE := 14.0
const SHARDS := 10
const SHARD_DAMAGE := 6.0
const MAX_ACTIVE := 1
const MIN_GAP_SECONDS := 12.0
const GEAR := Color("cfbadf")
const BRASS := Color("f2c66d")
const NEAR_TONE := Color("9fe3ff")
const HAZARD := Color("ff8a6a")
const SAFE := Color("8ff0a4")
const INK := Color("0d1426")
const LABEL := "時輪齒核・隊長撿起送進基座"
const SOCKET_TAGS := {"near": "穩", "far": "強"}
# R52: each socket carries a plate naming it and what it does, in layout px
# (the same size on a phone and a desktop): 「近座」「緩速3秒」 and
# 「遠座」「緩速5秒・易傷30%」. On a phone the R51 sockets only had one or
# two notches, so 遠座更強 named a socket the player could not tell apart.
const SOCKET_TITLES := {"near": "近座", "far": "遠座"}
const SOCKET_TITLE_SIZE := 15
const SOCKET_DETAIL_SIZE := 12
const SOCKET_PLATE_PAD := 6.0
const SOCKET_PLATE_GAP := 4.0
# R48: the disc behind a socket tag (centre offset from the socket, radius).
const TAG_CENTER := Vector2(0, -2)
const TAG_RADIUS := 19.0
const FAIL_TIPS := {"pick": "下次先走過去撿起齒核", "carry": "下次撿起後直接走向基座", "drop": "下次搬運時繞開敵群"}
# Hand-painted replacements: drawn instead of the vector gear when present.
const ART := {"core": "res://assets/art/r47/forge_core.png", "near": "res://assets/art/r47/forge_socket_near.png", "far": "res://assets/art/r47/forge_socket_far.png"}
const FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const MOON_BLOOM := preload("res://scripts/vfx/moon_bloom.gd")
const VINE_SNARE := preload("res://scripts/vfx/vine_snare.gd")
const TIDE := preload("res://scripts/vfx/tide_sigil.gd")
const CLARITY := preload("res://scripts/vfx/combat_clarity.gd")
static var last_spawned: Node2D = null
static var last_verdict_time := -99.0

var age := 0.0
var carried := false
var done := false
var solved := false
var socket_used := ""
var reason := ""
var hits := 0
var lagged := 0
var shots_cleared := 0
var boss_delayed := false
var done_age := 0.0
var sortie_token := -1
# R48: hits that knocked the carried core loose, the flight still left (no
# pick-up meanwhile), where it flew from, and the ground spot of the last
# pick-up (a knocked core flies back toward it).
var drops := 0
var knock_left := 0.0
var knock_from := Vector2.ZERO
var pick_spot := Vector2.ZERO
# The on-screen band at the drop (world units); a knocked core stays inside.
var band := Rect2()
# Local offsets from the drop point (this node's origin).
var core_at := Vector2.ZERO
var sockets := {"near": Vector2(-NEAR_DISTANCE, 0), "far": Vector2(FAR_DISTANCE, 0)}
var lagged_enemies: Array = []
var textures := {}
var mark_layer: Node2D = null
# R48: where each mark landed on screen last frame (viewport pixels), split by
# the canvas that drew it; the review probe checks them against the HUD.
var ground_marks := {}
var top_marks := {}
var spawn_screen := {}

static func too_soon(now: float, last: float) -> bool:
	return now >= last and now - last < MIN_GAP_SECONDS

# Where the core drops: toward the elite, a short walk from the captain.
static func drop_at(captain_at: Vector2, elite_at: Vector2) -> Vector2:
	var dir := elite_at - captain_at
	if dir.length() < 1.0:
		dir = Vector2.RIGHT
	return captain_at + dir.normalized() * minf(DROP_DISTANCE, maxf(PICK_RADIUS * 1.6, dir.length() * 0.6))

static func clamp_to(band: Rect2, at: Vector2) -> Vector2:
	return Vector2(clampf(at.x, band.position.x, band.end.x), clampf(at.y, band.position.y, band.end.y))

# The two sockets, kept inside `band` (world units): the near one on the
# captain's side of the core, the far one past it toward the elite (behind the
# captain only when a narrow phone band leaves no room past the core). Neither
# sits on the core, on the captain or on the other socket, and the far one is
# always the longer walk from the captain.
const NEAR_TURNS := [0.75, -0.75, 1.15, -1.15, 0.35, -0.35, PI * 0.5, -PI * 0.5]
const FAR_TURNS := [0.0, 0.45, -0.45, 0.9, -0.9, 1.35, -1.35, PI, PI - 0.5, PI + 0.5]
static func pick_sockets(captain_at: Vector2, core: Vector2, axis: Vector2, band: Rect2) -> Dictionary:
	if axis.length() < 0.01:
		axis = Vector2.RIGHT
	axis = axis.normalized()
	var core_gap := SOCKET_RADIUS + PICK_RADIUS + 24.0
	var near := Vector2.INF
	var near_fallback := core
	for turn in NEAR_TURNS:
		var spot := clamp_to(band, core - axis.rotated(turn) * NEAR_DISTANCE)
		if spot.distance_to(core) > near_fallback.distance_to(core):
			near_fallback = spot
		if spot.distance_to(core) >= core_gap and spot.distance_to(captain_at) >= SOCKET_RADIUS + 24.0:
			near = spot
			break
	if near == Vector2.INF:
		near = near_fallback
	var far := Vector2.INF
	var best := -INF
	for turn in FAR_TURNS:
		var spot := clamp_to(band, core + axis.rotated(turn) * FAR_DISTANCE)
		var clear := spot.distance_to(near) >= SOCKET_RADIUS * 2.6 and spot.distance_to(core) >= core_gap
		var score := spot.distance_to(captain_at) - absf(wrapf(turn, -PI, PI)) * 20.0 - (0.0 if clear else 100000.0)
		if score > best:
			best = score
			far = spot
	if far.distance_to(captain_at) < near.distance_to(captain_at):
		var swap := near
		near = far
		far = swap
	return {"near": near, "far": far}

# The spawn area in world units: the moon bloom's band (between the top bar
# and the buttons, clear of the side controls) seen through the camera.
static func world_band(captain: Node2D) -> Rect2:
	if not captain.is_inside_tree():
		return Rect2(captain.global_position - Vector2(560, 300), Vector2(1120, 600))
	var xf := captain.get_viewport().get_canvas_transform()
	var view := captain.get_viewport().get_visible_rect().size
	var layout := MobileTuning.ui_layout_size(view)
	var unit := view.x / maxf(1.0, layout.x)
	var band := MOON_BLOOM.spawn_band(layout)
	return xf.affine_inverse() * Rect2(band.position * unit, band.size * unit)

# R48: the camera follows the captain, so once the captain has walked onto the
# core the whole band has slid by that walk. The sockets go where the band at
# the drop and the band at the pick-up overlap, so neither ends up under the
# HUD (the joystick and 召喚 on a phone, the score and minimap on a desktop)
# or off the edge. A narrow phone band walked across vertically has too little
# overlap; it then eases to half the walk, then to the drop's band.
static func stay_band(band: Rect2, walk: Vector2) -> Rect2:
	for share in [1.0, 0.5]:
		var both := band.intersection(Rect2(band.position + walk * float(share), band.size))
		if both.size.x >= SOCKET_RADIUS * 4.0 and both.size.y >= SOCKET_RADIUS * 0.5:
			return both
	return band

# R48: the band is where a point may sit; a painted socket is drawn 1.2 radii
# around its centre, so on a roomy desktop band its centre keeps that far
# inside and the whole drawing starts clear of the HUD. A phone band keeps all
# of its size: its width keeps the far socket a real walk from the core, and
# its height lets the near socket sit off the line to the far one (squeezed
# flat, the walk to the far socket ran through the near one and set it).
const SOCKET_ART_HALF := SOCKET_RADIUS * 1.2
const WIDE_BAND := Vector2(640.0, 200.0)
static func socket_band(band: Rect2, walk: Vector2) -> Rect2:
	var inset := Vector2(minf(SOCKET_ART_HALF, maxf(0.0, band.size.x - WIDE_BAND.x) * 0.5), minf(SOCKET_ART_HALF, maxf(0.0, band.size.y - WIDE_BAND.y) * 0.5))
	return stay_band(Rect2(band.position + inset, band.size - inset * 2.0), walk)

# R51: a socket's painted art (SOCKET_ART_HALF) plus a 6 px gap must sit inside
# the screen (8 layout px in) and off every HUD box, both with the camera where
# it is (xf) and once it has followed the captain onto the core (shifted by
# `walk`; when no spot clears both, the camera at the drop comes first). Each
# socket steps out of what covers it a few times (socket_off_hud); a socket
# that cannot clear without landing on the other socket or the core keeps its
# R48 spot. The far one stays the longer walk from the captain.
const SOCKET_HUD_GAP := 6.0
# Overlap (viewport px²) of a socket's art plus gap with the HUD boxes, plus
# the part outside the screen, seen from both camera places.
static func socket_cover(spot: Vector2, xf: Transform2D, hud: Array, view: Vector2, walk: Vector2, unit: float) -> float:
	var room := Rect2(Vector2.ZERO, view).grow(-8.0 * unit)
	var cover := 0.0
	for shift in [Vector2.ZERO, walk]:
		var screen: Rect2 = (xf * Rect2(spot - shift - Vector2.ONE * SOCKET_ART_HALF, Vector2.ONE * SOCKET_ART_HALF * 2.0)).grow(SOCKET_HUD_GAP * unit)
		cover += screen.get_area() - screen.intersection(room).get_area()
		for area in hud:
			cover += screen.intersection(area).get_area()
	return cover

# Steps out of whatever covers the socket: each round tries leaving every
# covering box by its four sides (and the screen edge inward) and keeps the
# spot left with the least cover. INF when no spot comes out clear.
static func socket_off_hud(spot: Vector2, xf: Transform2D, hud: Array, view: Vector2, walk: Vector2, unit: float) -> Vector2:
	var zoom := maxf(0.01, xf.get_scale().x)
	var cover := socket_cover(spot, xf, hud, view, walk, unit)
	for attempt in range(5):
		if cover <= 0.0:
			return spot
		var room := Rect2(Vector2.ZERO, view).grow(-8.0 * unit)
		var best := spot
		var best_cover := cover
		for shift in [Vector2.ZERO, walk]:
			var screen: Rect2 = (xf * Rect2(spot - shift - Vector2.ONE * SOCKET_ART_HALF, Vector2.ONE * SOCKET_ART_HALF * 2.0)).grow(SOCKET_HUD_GAP * unit)
			var moves: Array[Vector2] = []
			for area in hud:
				if screen.intersects(area):
					moves.append(Vector2(area.end.x - screen.position.x + 1.0, 0.0))
					moves.append(Vector2(area.position.x - screen.end.x - 1.0, 0.0))
					moves.append(Vector2(0.0, area.end.y - screen.position.y + 1.0))
					moves.append(Vector2(0.0, area.position.y - screen.end.y - 1.0))
			moves.append(Vector2(maxf(0.0, room.position.x - screen.position.x) - maxf(0.0, screen.end.x - room.end.x), maxf(0.0, room.position.y - screen.position.y) - maxf(0.0, screen.end.y - room.end.y)))
			for move in moves:
				var tried: Vector2 = spot + move / zoom
				var tried_cover := socket_cover(tried, xf, hud, view, walk, unit)
				if tried_cover < best_cover:
					best_cover = tried_cover
					best = tried
		if best == spot:
			break
		spot = best
		cover = best_cover
	return spot if cover <= 0.0 else Vector2.INF

static func sockets_off_hud(spots: Dictionary, core: Vector2, xf: Transform2D, hud: Array, view: Vector2, walk: Vector2, unit: float) -> Dictionary:
	var result := spots.duplicate()
	var core_gap := SOCKET_RADIUS + PICK_RADIUS + 24.0
	for id in ["near", "far"]:
		var current: Vector2 = result[id]
		if socket_cover(current, xf, hud, view, walk, unit) <= 0.0:
			continue
		var other: Vector2 = result["far" if id == "near" else "near"]
		# a narrow phone view may have no spot clear from both camera places;
		# the one the player sees at the drop comes next
		for cams in [walk, Vector2.ZERO]:
			var moved := socket_off_hud(current, xf, hud, view, cams, unit)
			if not (moved.is_finite() and moved.distance_to(other) >= SOCKET_RADIUS * 2.6 and moved.distance_to(core) >= core_gap):
				# the phone band is too tight to step out locally: the nearest
				# clear spot anywhere on screen that keeps both gaps
				moved = socket_search(current, core, other, core_gap, xf, hud, view, cams, unit)
			if moved.is_finite():
				result[id] = moved
				break
	var captain_at := core - walk
	if Vector2(result.far).distance_to(captain_at) < Vector2(result.near).distance_to(captain_at):
		var swap: Vector2 = result.near
		result.near = result.far
		result.far = swap
	return result

# R51: the free spot (screen grid of 20 layout px) nearest to `spot` whose art
# is clear of the HUD and the edge, at least `core_gap` from the core and 2.6
# socket radii from the other socket; INF when there is none.
static func socket_search(spot: Vector2, core: Vector2, other: Vector2, core_gap: float, xf: Transform2D, hud: Array, view: Vector2, walk: Vector2, unit: float) -> Vector2:
	var to_world := xf.affine_inverse()
	var reach := SOCKET_ART_HALF * maxf(0.01, xf.get_scale().x) + (SOCKET_HUD_GAP + 8.0) * unit
	var step := 20.0 * unit
	var best := Vector2.INF
	var best_distance := INF
	var y := reach
	while y <= view.y - reach:
		var x := reach
		while x <= view.x - reach:
			var world: Vector2 = to_world * Vector2(x, y)
			var distance := world.distance_squared_to(spot)
			if distance < best_distance and world.distance_to(core) >= core_gap and world.distance_to(other) >= SOCKET_RADIUS * 2.6 and socket_cover(world, xf, hud, view, walk, unit) <= 0.0:
				best = world
				best_distance = distance
			x += step
		y += step
	return best

# R48: a narrow phone band clamps a drop toward an elite above or below the
# captain back onto the captain, who then picks it up without a step. Such a
# drop turns sideways (toward the elite's side), where the band has room.
static func drop_clear(captain_at: Vector2, elite_at: Vector2, band: Rect2, drop: Vector2) -> Vector2:
	if drop.distance_to(captain_at) >= PICK_RADIUS * 1.6:
		return drop
	var side := signf(elite_at.x - captain_at.x)
	if side == 0.0:
		side = 1.0
	var best := drop
	for dir in [Vector2(side, 0), Vector2(-side, 0)]:
		var spot := clamp_to(band, captain_at + dir * DROP_DISTANCE)
		if spot.distance_to(captain_at) > best.distance_to(captain_at):
			best = spot
		if spot.distance_to(captain_at) >= PICK_RADIUS * 1.6:
			return spot
	return best

static func spawn(parent: Node, from: Node2D, captain: Node2D) -> Node2D:
	if parent == null or parent.get_tree() == null or not is_instance_valid(captain) or not is_instance_valid(from):
		return null
	if parent.get_tree().get_nodes_in_group("forge_cores").size() >= MAX_ACTIVE:
		return null
	if too_soon(GameManager.elapsed_time, last_verdict_time):
		return null
	# Not cast while the captain holds an open seal: one question at a time.
	if VINE_SNARE.off_seal(captain.global_position, 60.0) != captain.global_position:
		return null
	var band := world_band(captain)
	var drop := clamp_to(band, VINE_SNARE.off_seal(drop_at(captain.global_position, from.global_position), PICK_RADIUS))
	drop = drop_clear(captain.global_position, from.global_position, band, drop)
	var spots := pick_sockets(captain.global_position, drop, from.global_position - captain.global_position, socket_band(band, drop - captain.global_position))
	# R51: both painted sockets start whole on screen and clear of every HUD
	# box, seen from where the captain stands now and from the core once the
	# captain has walked onto it (a phone band let the art reach under the
	# 連斬 box or the top bar).
	if not CLARITY.r50_layout and captain.is_inside_tree():
		var view := captain.get_viewport().get_visible_rect().size
		spots = sockets_off_hud(spots, drop, captain.get_viewport().get_canvas_transform(), Enemy.hud_areas(), view, drop - captain.global_position, view.x / maxf(1.0, MobileTuning.ui_layout_size(view).x))
	# R52: the far socket at least FAR_RATIO times the near one's walk.
	if not CLARITY.r50_layout:
		var on_screen := captain.is_inside_tree()
		var view2 := captain.get_viewport().get_visible_rect().size if on_screen else Vector2.ZERO
		var xf2 := captain.get_viewport().get_canvas_transform() if on_screen else Transform2D.IDENTITY
		spots = sockets_far_ratio(spots, drop, captain.global_position, socket_band(band, drop - captain.global_position), xf2, Enemy.hud_areas() if on_screen else [], view2, drop - captain.global_position, view2.x / maxf(1.0, MobileTuning.ui_layout_size(view2).x) if on_screen else 1.0, on_screen)
	var core: Node2D = load("res://scripts/vfx/forge_core.gd").new()
	core.global_position = drop
	core.sockets = {"near": Vector2(spots.near) - drop, "far": Vector2(spots.far) - drop}
	core.band = band
	core.z_index = 0
	core.add_to_group("forge_cores")
	if captain.is_inside_tree():
		# for the review probe: where things sat on screen at the drop
		var xf := captain.get_viewport().get_canvas_transform()
		core.spawn_screen = {"band": xf * band, "core": xf * drop, "near": xf * Vector2(spots.near), "far": xf * Vector2(spots.far), "captain": xf * captain.global_position}
	parent.add_child(core)
	last_spawned = core
	return core

static func lag_seconds(socket: String) -> int:
	return int(float((SOCKETS.get(socket, SOCKETS["near"]) as Dictionary).lag))

# R52: the socket plate's two lines, from the socket's real numbers.
static func socket_detail(socket: String) -> String:
	var config: Dictionary = SOCKETS.get(socket, SOCKETS["near"])
	var text := "緩速%d秒" % lag_seconds(socket)
	if float(config.vulnerable) > 0.0:
		text += "・易傷%d%%" % roundi(float(config.vulnerable) * 100.0)
	return text

static func socket_lines(socket: String) -> PackedStringArray:
	return PackedStringArray([str(SOCKET_TITLES.get(socket, "")), socket_detail(socket)])

# Plate size in layout px.
static func socket_plate_size(socket: String) -> Vector2:
	var title := FONT.get_string_size(str(SOCKET_TITLES.get(socket, "")), HORIZONTAL_ALIGNMENT_LEFT, -1, SOCKET_TITLE_SIZE).x
	var detail := FONT.get_string_size(socket_detail(socket), HORIZONTAL_ALIGNMENT_LEFT, -1, SOCKET_DETAIL_SIZE).x
	return Vector2(maxf(title, detail) + SOCKET_PLATE_PAD * 2.0, float(SOCKET_TITLE_SIZE + SOCKET_DETAIL_SIZE) + SOCKET_PLATE_PAD * 2.0 + 3.0)

# R52: the far socket is at least FAR_RATIO times the near socket's walk from
# the core, where the captain picks it up and chooses. In the R51 review the
# two sat 310 and 340 px from a carrying captain on a phone, so 遠座更強 was no
# choice. When the placed pair falls short (or a socket still touches the
# HUD), the pair is picked again among the screen cells where a socket keeps
# every R48/R51 rule (whole on screen and clear of the HUD from both camera
# places, off the core and the captain), the closest to where they were;
# without a viewport (tests) the cells come from `band`.
const FAR_RATIO := 1.8
# aim a little past the ratio, so a later nudge never lands under it
const RATIO_AIM := 1.05
static func far_ratio(spots: Dictionary, core: Vector2) -> float:
	return Vector2(spots.far).distance_to(core) / maxf(1.0, Vector2(spots.near).distance_to(core))

static func sockets_far_ratio(spots: Dictionary, core: Vector2, captain_at: Vector2, band: Rect2, xf: Transform2D, hud: Array, view: Vector2, walk: Vector2, unit: float, screen: bool) -> Dictionary:
	var core_gap := SOCKET_RADIUS + PICK_RADIUS + 24.0
	if screen:
		var clear_now := true
		for id in ["near", "far"]:
			if socket_cover(Vector2(spots[id]), xf, hud, view, walk, unit) > 0.0:
				clear_now = false
		if far_ratio(spots, core) >= FAR_RATIO and clear_now:
			return spots
		# the camera at the drop and once it has followed the captain onto the
		# core; a view too small for both settles for the drop's view (R51)
		# R52 (integration): when no pair qualifies on the 20 px cells, the
		# search runs again on 10 px cells, then aiming at FAR_RATIO itself.
		# A phone keeps few cells clear of the HUD: after the A-line merge a
		# natural forge drop found no pair among 12 cells and kept 1.61x.
		for search in [[20.0, RATIO_AIM], [10.0, RATIO_AIM], [10.0, 1.0]]:
			for cams in [walk, Vector2.ZERO]:
				var cells := socket_cells(core, captain_at, core_gap, xf, hud, view, cams, unit, search[0])
				# the ratio from where the captain stands as well, when it fits
				for from_captain in [true, false]:
					var pair := ratio_pair(spots, core, captain_at, cells, from_captain, search[1])
					if not pair.is_empty():
						return pair
		return spots
	if far_ratio(spots, core) >= FAR_RATIO:
		return spots
	var cells: Array[Vector2] = []
	var y := band.position.y
	while y <= band.end.y + 0.01:
		var x := band.position.x
		while x <= band.end.x + 0.01:
			var spot := Vector2(x, y)
			if spot.distance_to(core) >= core_gap and spot.distance_to(captain_at) >= SOCKET_RADIUS + 24.0:
				cells.append(spot)
			x += 10.0
		y += 10.0
	var pair := ratio_pair(spots, core, captain_at, cells, true)
	if pair.is_empty():
		pair = ratio_pair(spots, core, captain_at, cells, false)
	return spots if pair.is_empty() else pair

# Screen cells (world units, a `grid` layout px grid) where a socket's art and gap
# sit whole on screen and off every HUD box from both camera places, off the
# core and the captain.
static func socket_cells(core: Vector2, captain_at: Vector2, core_gap: float, xf: Transform2D, hud: Array, view: Vector2, walk: Vector2, unit: float, grid: float = 20.0) -> Array[Vector2]:
	var to_world := xf.affine_inverse()
	var reach := SOCKET_ART_HALF * maxf(0.01, xf.get_scale().x) + (SOCKET_HUD_GAP + 8.0) * unit
	var step := grid * unit
	var cells: Array[Vector2] = []
	var y := reach
	while y <= view.y - reach:
		var x := reach
		while x <= view.x - reach:
			var world: Vector2 = to_world * Vector2(x, y)
			if world.distance_to(core) >= core_gap and world.distance_to(captain_at) >= SOCKET_RADIUS + 24.0 and socket_cover(world, xf, hud, view, walk, unit) <= 0.0:
				cells.append(world)
			x += step
		y += step
	return cells

# The near and far sockets among `cells` closest to where they were, with the
# far one at least FAR_RATIO (aimed RATIO_AIM past it) times the near one's
# distance from the core, 2.6 socket radii apart and the longer walk from the
# captain; {} when no pair qualifies. Near candidates are tried nearest first,
# so the search stops as soon as moving the near one alone costs more. With
# `from_captain` the ratio also holds from where the captain stands (the
# player sees both walks before picking the core up).
static func ratio_pair(spots: Dictionary, core: Vector2, captain_at: Vector2, cells: Array[Vector2], from_captain: bool = false, aim: float = RATIO_AIM) -> Dictionary:
	var near0: Vector2 = spots.near
	var far0: Vector2 = spots.far
	var nears := cells.duplicate()
	nears.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(near0) < b.distance_squared_to(near0))
	var best := {}
	var best_cost := INF
	for near in nears:
		var shift: float = near.distance_to(near0)
		if shift >= best_cost:
			break
		var need: float = near.distance_to(core) * FAR_RATIO * aim
		var near_walk: float = near.distance_to(captain_at)
		for far in cells:
			if far.distance_to(core) < need or far.distance_to(near) < SOCKET_RADIUS * 2.6 or far.distance_to(captain_at) < near_walk:
				continue
			if from_captain and far.distance_to(captain_at) < near_walk * FAR_RATIO * aim:
				continue
			var cost := shift + far.distance_to(far0)
			if cost < best_cost:
				best_cost = cost
				best = {"near": near, "far": far}
	return best

static func verdict_text(ok: bool, socket: String, boss: bool) -> String:
	if not ok:
		return "齒核過載・碎片四散"
	# Player words say 緩速 (as everywhere else in the game), so 縫獵協議's
	# 緩速目標 bonus visibly applies; 時滯 stays the code's name for it.
	var text := "遠座校準・敵群緩速 %d 秒＋易傷" % lag_seconds("far") if socket == "far" else "近座校準・敵群緩速 %d 秒" % lag_seconds("near")
	return text + ("・彈幕延後" if boss else "")

# R48: a core knocked loose and left on the ground says so ("drop").
static func fail_reason(was_carried: bool, was_dropped: bool = false) -> String:
	return "carry" if was_carried else "drop" if was_dropped else "pick"

# The top bar's second line while the core is up (and for its verdict).
static func status_text(left: int, carrying: bool, finished: bool, ok: bool, socket: String, boss: bool, why: String = "pick", dropped: bool = false) -> String:
	if finished:
		return verdict_text(true, socket, boss) if ok else "%s・%s" % [verdict_text(false, "", false), FAIL_TIPS.get(why, FAIL_TIPS["pick"])]
	if carrying:
		return "搬運齒核・送進基座・遠座更強・%d 秒" % left
	# R48: knocked loose by a hit, on the same clock.
	if dropped:
		return "齒核脫手・走回去撿起・%d 秒" % left
	return "時輪齒核・%d 秒內走過去撿起" % left

# Lags every enemy within the socket's reach; the far socket also clears the
# enemy shots there. Returns what it did, for the verdict and the result.
static func apply_lag(tree: SceneTree, at: Vector2, config: Dictionary) -> Dictionary:
	var out := {"lagged": 0, "boss": false, "shots": 0, "enemies": []}
	var reach := float(config.get("radius", 0.0))
	for enemy in tree.get_nodes_in_group("enemies"):
		if not enemy is Node2D or not enemy.has_method("apply_time_lag") or (enemy as Node2D).global_position.distance_to(at) > reach:
			continue
		if enemy.apply_time_lag(float(config.lag), float(config.slow), float(config.vulnerable), float(config.volley_delay)):
			out.lagged += 1
			if out.enemies.size() < 24:
				out.enemies.append(enemy)
			if enemy.get("is_boss") == true and float(config.volley_delay) > 0.0:
				out.boss = true
	if bool(config.get("clear_shots", false)):
		for shot in EntityFactory.active_enemy_projectiles.duplicate():
			if is_instance_valid(shot) and shot is Node2D and shot.get("is_active") == true and (shot as Node2D).global_position.distance_to(at) <= reach:
				shot.set("is_active", false)
				EntityFactory.release_projectile(shot)
				out.shots += 1
	return out

func seconds_left() -> int:
	return maxi(1, ceili(LIMIT_SECONDS - age))

func core_global() -> Vector2:
	if carried and is_instance_valid(GameManager.player):
		return GameManager.player.global_position + CARRY_LIFT
	return to_global(core_at)

func socket_global(id: String) -> Vector2:
	return to_global(Vector2(sockets.get(id, Vector2.ZERO)))

# R48: the painted socket is drawn 2.4 radii wide, wider than the 2-radius
# vector ring; plates, tags and other marks keep off the whole drawing.
func socket_half(id: String) -> float:
	return SOCKET_RADIUS * (1.2 if textures.has(id) else 1.0)

# R53 (B4): a socket the player cannot see whole (past the screen edge, or
# under the top bar or another HUD box, as the camera follows the captain) is
# shown by an edge hint instead (hud_edge_hints.gd: the socket's icon, an
# arrow and 「近座・走N秒」). Its plate, its tether and its dashed route are
# then not drawn, so no line runs under the top bar (R52 image 23). Decided
# once per frame for every caller; it comes back only once the whole socket
# clears the edge and the HUD by SOCKET_CLEAR layout px (no flicker).
const SOCKET_CLEAR := 8.0
var _hidden := {"near": false, "far": false}
# what the last draw of the marks used, for the probe and tests
var marks_hidden := {"near": false, "far": false}
var _hidden_frame := -1

func socket_hidden(id: String) -> bool:
	if done or not is_inside_tree():
		return false
	var frame := Engine.get_process_frames()
	if frame != _hidden_frame:
		_hidden_frame = frame
		var xf := get_viewport().get_canvas_transform() * get_global_transform()
		var size := get_viewport().get_visible_rect().size
		var unit := size.x / maxf(1.0, MobileTuning.ui_layout_size(size).x)
		var view := Rect2(Vector2.ZERO, size)
		var hud := Enemy.hud_areas()
		for key in ["near", "far"]:
			var half := socket_half(key)
			var area: Rect2 = xf * Rect2(Vector2(sockets[key]) - Vector2.ONE * half, Vector2.ONE * half * 2.0)
			if bool(_hidden[key]):
				var grown: Array[Rect2] = []
				for rect in hud:
					grown.append(rect.grow(SOCKET_CLEAR * unit))
				_hidden[key] = not (view.grow(-SOCKET_CLEAR * unit).encloses(area) and covered(area, grown) <= 0.0)
			else:
				# (the R52 drop rule allows 0.5 px² of HUD edge, so does this)
				_hidden[key] = not (view.grow(0.5).encloses(area) and covered(area, hud) <= 0.5)
	return bool(_hidden.get(id, false))

func socket_under(at: Vector2) -> String:
	for id in ["far", "near"]:
		if at.distance_to(socket_global(id)) <= SOCKET_RADIUS:
			return id
	return ""

func status_line() -> String:
	return status_text(seconds_left(), carried, done, solved, socket_used, boss_delayed, reason, drops > 0)

func _ready() -> void:
	sortie_token = GameManager.run_token
	# R48: the captain's own hurt signal (sent only when a hit lands, so
	# invulnerability frames and blocked hits never knock the core loose).
	GameManager.captain_hurt_requested.connect(_on_captain_hurt)
	for key in ART:
		if ResourceLoader.exists(ART[key]):
			textures[key] = load(ART[key])
	mark_layer = Node2D.new()
	mark_layer.z_as_relative = false
	mark_layer.z_index = 120
	mark_layer.draw.connect(_draw_marks)
	add_child(mark_layer)

# Only a live sortie can pick up, deliver or overload a core; a settled, ended
# or replaced run takes it away with no credit and no penalty.
func _sortie_live() -> bool:
	return sortie_token == GameManager.run_token and GameManager.game_running and not GameManager.is_game_over and is_instance_valid(GameManager.player) and GameManager.player.get("is_alive") != false

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if done:
		done_age += delta
		if done_age >= result_seconds():
			queue_free()
			return
	else:
		if not _sortie_live():
			queue_free()
			return
		age += delta
		knock_left = maxf(0.0, knock_left - delta)
		var captain: Node2D = GameManager.player
		if not carried and knock_left <= 0.0 and captain.global_position.distance_to(to_global(core_at)) <= PICK_RADIUS:
			carried = true
			pick_spot = core_at
			if AudioManager != null and AudioManager.has_method("play_sfx"):
				AudioManager.play_sfx("pickup")
		if carried:
			if captain.has_method("apply_movement_slow"):
				captain.apply_movement_slow(0.2, CARRY_SLOW)
			var socket := socket_under(captain.global_position)
			if socket != "":
				_deliver(socket)
		if not done and age >= LIMIT_SECONDS:
			_overload()
	queue_redraw()
	if is_instance_valid(mark_layer):
		mark_layer.queue_redraw()

func _on_captain_hurt(from_direction: Vector2, _hp_ratio: float) -> void:
	if done or not carried or not _sortie_live():
		return
	knock_loose(from_direction)

# R48: a hit while carrying knocks the core loose. It flies KNOCK_DISTANCE back
# toward where it was picked up (away from the hit when the captain is still
# standing there), cannot be caught while in the air, and the clock keeps
# running: the price of carrying through the crowd.
func knock_loose(from_direction: Vector2) -> void:
	var at: Vector2 = GameManager.player.global_position
	var back := to_global(pick_spot) - at
	var dir := back.normalized() if back.length() > 40.0 else (-from_direction.normalized() if from_direction.length() > 0.01 else Vector2.LEFT)
	var land := at + dir * KNOCK_DISTANCE
	if band.has_area():
		land = clamp_to(band, land)
	carried = false
	drops += 1
	GameManager.forge_core_drops += 1
	knock_from = to_local(at + CARRY_LIFT)
	core_at = to_local(land)
	knock_left = KNOCK_SECONDS
	EntityFactory.spawn_death_burst(at + CARRY_LIFT, HAZARD, 1.6, "burst")

# Where the core is drawn: on its flight after a knock, else on the ground.
func ground_draw_at() -> Vector2:
	if knock_left <= 0.0:
		return core_at
	var t := clampf(1.0 - knock_left / KNOCK_SECONDS, 0.0, 1.0)
	return knock_from.lerp(core_at, t) + Vector2(0, -sin(t * PI) * 46.0)

# A delivered core stays while its lag lasts, so the lagged marks can show.
func result_seconds() -> float:
	return maxf(RESULT_SECONDS, float(lag_seconds(socket_used))) if solved else RESULT_SECONDS

func _deliver(id: String) -> void:
	done = true
	solved = true
	socket_used = id
	carried = false
	core_at = Vector2(sockets[id])
	last_verdict_time = GameManager.elapsed_time
	GameManager.forge_cores_set += 1
	GameManager.exclude_campaign_hazard(self, &"forge_cores_set")
	if id == "far":
		GameManager.forge_cores_far += 1
	var config: Dictionary = SOCKETS[id]
	var at := socket_global(id)
	var result := apply_lag(get_tree(), at, config)
	lagged = int(result.lagged)
	boss_delayed = bool(result.boss)
	if boss_delayed:
		GameManager.forge_boss_delays += 1
	shots_cleared = int(result.shots)
	lagged_enemies = result.enemies
	GameManager.forge_core_lagged += lagged
	if float(config.rally) > 0.0:
		GameManager.grant_forge_rally(float(config.rally))
	EntityFactory.spawn_death_burst(at, SAFE, 2.6, "gold_rain")
	GameManager.request_combat_impact(4.0, 0.03)
	GameManager.record_battle_verdict(verdict_text(true, socket_used, boss_delayed))

func _overload() -> void:
	var at := core_global()
	done = true
	solved = false
	reason = fail_reason(carried, drops > 0)
	carried = false
	knock_left = 0.0
	core_at = to_local(at)
	last_verdict_time = GameManager.elapsed_time
	GameManager.forge_core_overloads += 1
	for hero in get_tree().get_nodes_in_group("heroes"):
		if hero is Node2D and hero.get("is_alive") != false and hero.has_method("take_damage") and (hero as Node2D).global_position.distance_to(at) <= OVERLOAD_RADIUS:
			if hero.take_damage(OVERLOAD_DAMAGE, at):
				hits += 1
	GameManager.forge_core_hits += hits
	GameManager.record_battle_verdict(verdict_text(false, "", false))
	for i in range(SHARDS):
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / float(SHARDS))
		EntityFactory.spawn_enemy_projectile(at + dir * 24.0, dir, shard_stats(), null, "normal")
	EntityFactory.spawn_death_burst(at, HAZARD, 3.0, "burst")

static func shard_stats() -> Dictionary:
	return {"damage": SHARD_DAMAGE, "range": 520.0, "projectile_speed": 230.0, "projectile_radius": 6.0, "pierce": 0, "color": BRASS, "projectile_sprite_path": "res://assets/art/r95/attack_enemy_ember.webp", "sprite_scale": 1.0, "source_weapon_id": "forge_shard", "visual_level": 0, "evolved_visual": false, "target_group": "heroes"}

# A gear: teeth around a rim, a hub and spokes, turning with `spin`.
func _gear(canvas: CanvasItem, center: Vector2, radius: float, tone: Color, alpha: float, spin: float) -> void:
	var points := PackedVector2Array()
	var teeth := 10
	for i in range(teeth * 4):
		var angle := spin + TAU * float(i) / float(teeth * 4)
		var r := radius * (1.22 if i % 4 in [1, 2] else 1.0)
		points.append(center + Vector2.RIGHT.rotated(angle) * r)
	canvas.draw_colored_polygon(points, Color(tone, 0.9 * alpha))
	points.append(points[0])
	canvas.draw_polyline(points, Color(INK, 0.9 * alpha), 2.5, true)
	canvas.draw_circle(center, radius * 0.55, Color(INK, 0.55 * alpha))
	for k in range(3):
		var spoke := Vector2.RIGHT.rotated(spin + TAU * float(k) / 3.0) * radius * 0.55
		canvas.draw_line(center - spoke, center + spoke, Color(tone.lightened(0.25), alpha), 3.0, true)
	canvas.draw_circle(center, radius * 0.2, Color("fff3d6", alpha))

func _socket(id: String, center: Vector2, alpha: float) -> void:
	var tone: Color = BRASS if id == "far" else NEAR_TONE
	_mark(ground_marks, id, Rect2(center - Vector2.ONE * SOCKET_RADIUS * (1.2 if textures.has(id) else 1.0), Vector2.ONE * SOCKET_RADIUS * (2.4 if textures.has(id) else 2.0)))
	if textures.has(id):
		var size := Vector2.ONE * SOCKET_RADIUS * 2.4
		draw_texture_rect(textures[id], Rect2(center - size * 0.5, size), false, Color(1, 1, 1, alpha))
		return
	draw_circle(center, SOCKET_RADIUS, Color(tone, 0.14 * alpha))
	draw_arc(center, SOCKET_RADIUS, 0.0, TAU, 40, Color(INK, 0.85 * alpha), 7.0, true)
	draw_arc(center, SOCKET_RADIUS, 0.0, TAU, 40, Color(tone, 0.95 * alpha), 3.0, true)
	# eight notches the core's teeth lock into
	for k in range(8):
		var d := Vector2.RIGHT.rotated(TAU * float(k) / 8.0)
		draw_line(center + d * (SOCKET_RADIUS - 12.0), center + d * (SOCKET_RADIUS - 2.0), Color(tone, alpha), 3.0, true)

func _core(canvas: CanvasItem, center: Vector2, alpha: float, spin: float) -> void:
	_mark(top_marks if canvas == mark_layer else ground_marks, "core", Rect2(center - Vector2(32, 32), Vector2(64, 64)))
	if textures.has("core"):
		var size := Vector2.ONE * 64.0
		canvas.draw_texture_rect(textures["core"], Rect2(center - size * 0.5, size), false, Color(1, 1, 1, alpha))
		return
	_gear(canvas, center, 24.0, GEAR, alpha, spin)

# The time left as a ring around the core, wherever it is.
func _timer_ring(canvas: CanvasItem, center: Vector2) -> void:
	_mark(top_marks if canvas == mark_layer else ground_marks, "ring", Rect2(center - Vector2(40, 40), Vector2(80, 80)))
	var left := clampf(1.0 - age / LIMIT_SECONDS, 0.0, 1.0)
	canvas.draw_arc(center, 36.0, -PI * 0.5, -PI * 0.5 + TAU * left, 40, Color(INK, 0.9), 7.0, true)
	canvas.draw_arc(center, 36.0, -PI * 0.5, -PI * 0.5 + TAU * left, 40, Color(HAZARD, 0.95), 3.5, true)

func _mark(into: Dictionary, id: String, local: Rect2) -> void:
	if is_inside_tree():
		into[id] = get_viewport().get_canvas_transform() * get_global_transform() * local

# R48: the marks in the probe's layout units ({id: [x, y, w, h]}) and the state.
func probe_marks(unit: float) -> Dictionary:
	var out := {"done": done, "solved": solved, "carried": carried, "socket": socket_used, "seconds": seconds_left()}
	var rects := {}
	for marks in [ground_marks, top_marks]:
		for id in marks:
			var r: Rect2 = marks[id]
			rects[id] = [r.position.x / unit, r.position.y / unit, r.size.x / unit, r.size.y / unit]
	out["rects"] = rects
	var spawned := {}
	for id in spawn_screen:
		var v: Variant = spawn_screen[id]
		if v is Rect2:
			spawned[id] = [v.position.x / unit, v.position.y / unit, v.size.x / unit, v.size.y / unit]
		else:
			spawned[id] = [Vector2(v).x / unit, Vector2(v).y / unit]
	out["spawned"] = spawned
	if is_inside_tree():
		var xf := get_viewport().get_canvas_transform()
		var at := {"core": xf * core_global(), "near": xf * socket_global("near"), "far": xf * socket_global("far")}
		if is_instance_valid(GameManager.player):
			at["captain"] = xf * GameManager.player.global_position
		var points := {}
		for id in at:
			points[id] = [Vector2(at[id]).x / unit, Vector2(at[id]).y / unit]
		out["at"] = points
	return out

func _draw() -> void:
	ground_marks.clear()
	if done:
		var fade := clampf(1.0 - done_age / RESULT_SECONDS, 0.0, 1.0)
		if solved:
			var config: Dictionary = SOCKETS[socket_used]
			_socket(socket_used, core_at, maxf(fade, 0.35))
			_core(self, core_at, 1.0, done_age * 3.0)
			draw_arc(core_at, float(config.radius) * clampf(done_age / 0.5, 0.0, 1.0), 0.0, TAU, 72, Color(SAFE, 0.8 * fade), 4.0, true)
		else:
			# the overload: shards flung out and a ring sweeping to the blast reach
			for i in range(SHARDS):
				var d := Vector2.RIGHT.rotated(TAU * float(i) / float(SHARDS))
				var at := core_at + d * (20.0 + 90.0 * clampf(done_age / 0.5, 0.0, 1.0))
				draw_colored_polygon(PackedVector2Array([at + d * 9.0, at + d.orthogonal() * 5.0, at - d * 6.0, at - d.orthogonal() * 5.0]), Color(BRASS, fade))
			draw_arc(core_at, OVERLOAD_RADIUS * clampf(done_age / 0.4, 0.0, 1.0), 0.0, TAU, 56, Color(HAZARD, 0.85 * fade), 4.0, true)
		return
	var from := to_local(core_global())
	# faint routes from the core (or the carried core) to both sockets
	for id in ["near", "far"]:
		var to: Vector2 = sockets[id]
		var tone: Color = BRASS if id == "far" else NEAR_TONE
		# R53: no route into a socket out of sight (its edge hint shows the way)
		if from.distance_to(to) > SOCKET_RADIUS + 30.0 and not socket_hidden(id):
			var dir := from.direction_to(to)
			draw_dashed_line(from + dir * 30.0, to - dir * (SOCKET_RADIUS + 4.0), Color(tone, 0.55), 2.0, 10.0, true)
		_socket(id, to, 1.0)
	if not carried:
		draw_circle(core_at, PICK_RADIUS, Color(GEAR, 0.10))
		draw_arc(core_at, PICK_RADIUS, 0.0, TAU, 40, Color(INK, 0.8), 6.0, true)
		draw_arc(core_at, PICK_RADIUS, 0.0, TAU, 40, Color(GEAR, 0.9), 2.5, true)
	# a carried core is drawn on the top layer (over the captain), in _draw_marks
	if not carried:
		# R48: a knocked-loose core is drawn on its arc; the ring above marks where it lands.
		var shown := ground_draw_at()
		if knock_left > 0.0:
			draw_dashed_line(knock_from, core_at, Color(HAZARD, 0.8), 2.0, 8.0, true)
		_timer_ring(self, shown)
		_core(self, shown, 1.0, age * (6.0 if knock_left > 0.0 else 0.4))

func _plate(plate: Rect2, text: String, tone: Color, size: int) -> void:
	if not plate.position.is_finite():
		return
	CLARITY.rec_rect(mark_layer, plate, "text")
	mark_layer.draw_rect(plate, Color(INK, 0.92), true)
	mark_layer.draw_rect(plate, Color(tone, 0.95), false, 2.0)
	mark_layer.draw_string(FONT, plate.position + Vector2(10, size + 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("fff3fb"))

func _place_plate(rect: Rect2) -> Rect2:
	if not is_inside_tree():
		return rect
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var view := get_viewport().get_visible_rect().size
	# Margins in layout units, so a 3x phone keeps the same HUD clearance.
	var unit := view.x / maxf(1.0, MobileTuning.ui_layout_size(view).x)
	var taken := Enemy.active_label_areas_except(mark_layer)
	# R51: plates keep off the members' bodies too.
	if not CLARITY.r50_layout:
		taken.append_array(CLARITY.body_screen_rects(self))
	if not done:
		for id in ["near", "far"]:
			taken.append(xf * Rect2(Vector2(sockets[id]) - Vector2.ONE * SOCKET_RADIUS, Vector2.ONE * SOCKET_RADIUS * 2.0))
			if textures.has(id):
				taken.append(xf * Rect2(Vector2(sockets[id]) - Vector2.ONE * socket_half(id), Vector2.ONE * socket_half(id) * 2.0))
		# R48: nor on the core's own pick-up ring
		if not carried:
			taken.append(xf * Rect2(core_at - Vector2.ONE * PICK_RADIUS, Vector2.ONE * PICK_RADIUS * 2.0))
	else:
		# R48: the verdict keeps off the socket it names (it slid onto it when
		# the top margin pushed it down on a phone).
		taken.append(xf * Rect2(core_at - Vector2.ONE * socket_half(socket_used), Vector2.ONE * socket_half(socket_used) * 2.0))
	# R48: the plate's own side of the core first, then the other side (a
	# socket right under the core used to leave the plate lying on it).
	var placed := rect
	var best_cover := INF
	for option in [rect, Rect2(Vector2(rect.position.x, 2.0 * core_at.y - rect.end.y), rect.size)]:
		var side: Rect2 = option
		var screen: Rect2 = xf * side
		var shift := Vector2(clampf(screen.position.x, 12.0 * unit, view.x - screen.size.x - 140.0 * unit) - screen.position.x, clampf(screen.position.y, 120.0 * unit, view.y - screen.size.y - 110.0 * unit) - screen.position.y)
		side.position += shift / maxf(0.01, xf.get_scale().x)
		var tried: Rect2 = TIDE.first_clear(side, xf, taken)
		var cover := covered(xf * tried, taken)
		if cover < best_cover:
			best_cover = cover
			placed = tried
		if cover <= 0.0:
			break
	# R52: never left on a member's body.
	if not CLARITY.r50_layout:
		var off := CLARITY.local_off_bodies(mark_layer, placed, Enemy.hud_areas(), Rect2(Vector2.ZERO, view))
		if not off.is_finite():
			# nowhere clear this frame: skipped rather than drawn on a member
			return Rect2(Vector2.INF, rect.size)
		placed.position += off
	Enemy.reserve_label_area(xf * placed, mark_layer)
	CLARITY.note_word(mark_layer, xf * placed, "forge_verdict")
	return placed

# R48: a socket can slide under the HUD or past the edge as the camera follows
# the captain. Its 穩／強 tag then walks along the line toward the captain to
# the first spot that is on screen and clear of every HUD box, so the choice
# stays readable; the tether drawn with it points back at the socket.
func tag_spot(socket: Vector2, xf: Transform2D) -> Vector2:
	var home := socket + TAG_CENTER
	if not is_inside_tree() or not is_instance_valid(GameManager.player):
		return home
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var unit := view.size.x / maxf(1.0, MobileTuning.ui_layout_size(view.size).x)
	var screen_room := view.grow(-8.0 * unit)
	var hud := Enemy.hud_areas()
	var toward := to_local(GameManager.player.global_position)
	for k in range(0, 13):
		var spot := home.lerp(toward, float(k) / 16.0)
		var area: Rect2 = xf * Rect2(spot - Vector2.ONE * TAG_RADIUS, Vector2.ONE * TAG_RADIUS * 2.0)
		if not screen_room.encloses(area):
			continue
		if covered(area, hud) <= 0.0:
			return spot
	return home

static func covered(area: Rect2, taken: Array) -> float:
	var sum := 0.0
	for other in taken:
		sum += area.intersection(other).get_area()
	return sum

# A plate pushed away from its core draws a line back to the core's ring.
static func core_link(plate: Rect2, core: Vector2) -> PackedVector2Array:
	var near := Vector2(clampf(core.x, plate.position.x, plate.end.x), clampf(core.y, plate.position.y, plate.end.y))
	var ring := PICK_RADIUS + 4.0
	if near.distance_to(core) <= ring + 40.0:
		return PackedVector2Array()
	return PackedVector2Array([near, core + core.direction_to(near) * ring])

# The seconds dot takes the first free corner around the core.
const DIGIT_CORNERS := [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
static func digit_spot(center: Vector2, xf: Transform2D, taken: Array) -> Vector2:
	for corner in DIGIT_CORNERS:
		var at: Vector2 = center + corner * 40.0
		var screen: Rect2 = xf * Rect2(at - Vector2(18, 18), Vector2(36, 36))
		var hit := false
		for area in taken:
			if screen.intersects(area):
				hit = true
				break
		if not hit:
			return at
	return center + DIGIT_CORNERS[0] * 40.0

# R52: world units per layout px here, so a plate keeps its layout size.
func _layout_scale(xf: Transform2D) -> float:
	if not is_inside_tree():
		return 1.0
	var view := get_viewport().get_visible_rect().size
	var unit := view.x / maxf(1.0, MobileTuning.ui_layout_size(view).x)
	return unit / maxf(0.01, xf.get_scale().x)

# R52: the plate sits on top of its socket's art; under the HUD or past the
# edge it goes below it, or walks toward the captain like the R48 tag (with a
# tether back); it steps off the members' bodies too.
func socket_plate_rect(id: String, at: Vector2, xf: Transform2D) -> Rect2:
	var s := _layout_scale(xf)
	var size := socket_plate_size(id) * s
	var half := socket_half(id)
	var above := Rect2(at + Vector2(-size.x * 0.5, -half - SOCKET_PLATE_GAP * s - size.y), size)
	if not is_inside_tree():
		return above
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var unit := view.size.x / maxf(1.0, MobileTuning.ui_layout_size(view.size).x)
	var room := view.grow(-8.0 * unit)
	var hud := Enemy.hud_areas()
	var options: Array[Rect2] = [above, Rect2(at + Vector2(-size.x * 0.5, half + SOCKET_PLATE_GAP * s), size)]
	if is_instance_valid(GameManager.player):
		var toward := to_local(GameManager.player.global_position)
		for k in range(1, 13):
			options.append(Rect2(above.position.lerp(toward - size * 0.5, float(k) / 16.0), size))
	var chosen := above
	for option in options:
		var screen: Rect2 = xf * option
		if room.encloses(screen) and covered(screen, hud) <= 0.0:
			chosen = option
			break
	var off := CLARITY.local_off_bodies(mark_layer, chosen, hud, room)
	if not off.is_finite():
		return Rect2(Vector2.INF, size)
	chosen.position += off
	return chosen

func _draw_socket_plate(id: String, at: Vector2, xf: Transform2D) -> void:
	var tone: Color = BRASS if id == "far" else NEAR_TONE
	var plate := socket_plate_rect(id, at, xf)
	if not plate.position.is_finite():
		return
	var s := _layout_scale(xf)
	var home := at + Vector2(0.0, -socket_half(id))
	var anchor := Vector2(clampf(home.x, plate.position.x, plate.end.x), clampf(home.y, plate.position.y, plate.end.y))
	if anchor.distance_to(home) > SOCKET_PLATE_GAP * s + 2.0 and anchor.distance_to(at) > socket_half(id):
		# moved away from its socket: a tether back to it
		mark_layer.draw_line(anchor, at, Color(INK, 0.75), 5.0 * s, true)
		mark_layer.draw_dashed_line(anchor, at, Color(tone, 0.95), 2.0 * s, 8.0 * s, true)
	if is_inside_tree():
		Enemy.reserve_label_area(xf * plate, mark_layer)
	CLARITY.rec_rect(mark_layer, plate, "text")
	mark_layer.draw_rect(plate, Color(INK, 0.93), true)
	mark_layer.draw_rect(plate, Color(tone, 1.0), false, 2.5 * s)
	var lines := socket_lines(id)
	mark_layer.draw_set_transform(plate.position, 0.0, Vector2.ONE * s)
	var width := plate.size.x / s
	mark_layer.draw_string(FONT, Vector2(0.0, SOCKET_PLATE_PAD + float(SOCKET_TITLE_SIZE) - 1.0), lines[0], HORIZONTAL_ALIGNMENT_CENTER, width, SOCKET_TITLE_SIZE, tone.lightened(0.35))
	mark_layer.draw_string(FONT, Vector2(0.0, SOCKET_PLATE_PAD + float(SOCKET_TITLE_SIZE + SOCKET_DETAIL_SIZE) + 2.0), lines[1], HORIZONTAL_ALIGNMENT_CENTER, width, SOCKET_DETAIL_SIZE, Color("fff3d6"))
	mark_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_mark(top_marks, "tag_" + id, plate)

func _draw_marks() -> void:
	top_marks.clear()
	Enemy.clear_label_areas(mark_layer)
	CLARITY.begin_covers(mark_layer)
	var xf := get_viewport().get_canvas_transform() * get_global_transform() if is_inside_tree() else Transform2D.IDENTITY
	if not done:
		# socket plates first, reserved so plates and name tags step off them
		for id in ["near", "far"]:
			var at: Vector2 = sockets[id]
			if is_inside_tree():
				Enemy.reserve_label_area(xf * Rect2(at - Vector2.ONE * socket_half(id), Vector2.ONE * socket_half(id) * 2.0), mark_layer)
			# R53: a socket out of sight has its edge hint instead of a plate
			marks_hidden[id] = socket_hidden(id)
			if not socket_hidden(id):
				_draw_socket_plate(id, at, xf)
		var from := to_local(core_global())
		if carried:
			_timer_ring(mark_layer, from)
			_core(mark_layer, from, 1.0, age * 2.2)
		if BattleLayout.compact_battle(get_viewport_rect().size):
			# The ring is the world timer; the HUD carries the numeric countdown.
			return
		var taken := Enemy.active_label_areas()
		taken.append_array(Enemy.hud_areas())
		var digit_at := digit_spot(from, xf, taken)
		if is_inside_tree():
			Enemy.reserve_label_area(xf * Rect2(digit_at - Vector2(18, 18), Vector2(36, 36)), mark_layer)
			# R48: the core (on the ground or carried over the captain) holds its
			# spot too, so the 第N道 marker and other plates step off its ring.
			var hold := 40.0 if carried else PICK_RADIUS
			Enemy.reserve_label_area(xf * Rect2(from - Vector2.ONE * hold, Vector2.ONE * hold * 2.0), mark_layer)
		_mark(top_marks, "digit", Rect2(digit_at - Vector2(18, 18), Vector2(36, 36)))
		mark_layer.draw_circle(digit_at, 16.0, Color(INK, 0.95))
		mark_layer.draw_arc(digit_at, 16.0, 0.0, TAU, 28, Color(HAZARD, 1.0), 2.5, true)
		mark_layer.draw_string(FONT, digit_at + Vector2(-7, 8), str(seconds_left()), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("fff3fb"))
		if carried:
			return
		var w := FONT.get_string_size(LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var placed := _place_plate(Rect2(core_at + Vector2(-w * 0.5 - 10, PICK_RADIUS + 16), Vector2(w + 20, 28)))
		var link := core_link(placed, core_at) if placed.position.is_finite() else PackedVector2Array()
		if link.size() == 2:
			mark_layer.draw_line(link[0], link[1], Color(INK, 0.75), 5.0, true)
			mark_layer.draw_dashed_line(link[0], link[1], Color(GEAR, 0.95), 2.0, 9.0, true)
		_mark(top_marks, "plate", placed)
		_plate(placed, LABEL, GEAR, 18)
		return
	if solved:
		# a small clock over every lagged enemy while the lag lasts
		var hold := clampf(1.0 - done_age / result_seconds(), 0.0, 1.0)
		for enemy in lagged_enemies:
			if is_instance_valid(enemy) and enemy is Node2D and enemy.get("is_active") == true:
				var at: Vector2 = (enemy as Node2D).global_position - global_position + Vector2(0, -34)
				mark_layer.draw_circle(at, 9.0, Color(INK, 0.85 * hold))
				mark_layer.draw_arc(at, 9.0, 0.0, TAU, 20, Color(SAFE, hold), 2.0, true)
				mark_layer.draw_line(at, at + Vector2(0, -6), Color(SAFE, hold), 2.0, true)
				mark_layer.draw_line(at, at + Vector2(5, 0), Color(SAFE, hold), 2.0, true)
	if done_age >= RESULT_SECONDS:
		return
	var verdict := verdict_text(solved, socket_used, boss_delayed)
	var w2 := FONT.get_string_size(verdict, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var verdict_plate := _place_plate(Rect2(core_at + Vector2(-w2 * 0.5 - 10, -SOCKET_RADIUS - 52), Vector2(w2 + 20, 30)))
	if verdict_plate.position.is_finite():
		_mark(top_marks, "verdict", verdict_plate)
	_plate(verdict_plate, verdict, SAFE if solved else HAZARD, 20)
