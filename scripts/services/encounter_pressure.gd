extends Node2D

# The shapes are tactical UI over existing animated enemies, not character art.
# Each cycle locks its geometry during anticipation; damage exists only in active.
const KINDS := ["front", "pincer", "artillery"]
const COUNTERS := {"front":"wedge", "pincer":"ring", "artillery":"scatter"}
const NAMES := {"front":"重盾正面推進", "pincer":"兩翼包抄", "artillery":"遠射鎖定落點"}
# R94.2（第三次體驗試玩橫 030：任務列「兩翼包抄・預警 1.7 秒」「遠射鎖定落點」是術語）：任務列上的狀態改白話。
# 戰報與預警提示照舊用 NAMES。
const PLAIN_NAMES := {"front":"正面衝撞", "pincer":"左右夾擊", "artillery":"遠處砲擊"}
const WARNING := 2.0
const ACTIVE := 0.55
const RECOVERY := 4.95
var kind := "front"
var anchor := Vector2.ZERO
var clock := 0.0
var cycles := 0
var impacts := 0
var hits := 0
var avoided := 0
var started := false
var phase := "warning"
var targets: Array[Vector2] = []
var hit_registry: Dictionary = {}
var enemies: Array[WeakRef] = []
var events: Array[Dictionary] = []
var enabled := true
# Presentation receipt of the last resolved impact; derived from the same
# hit registry and damage branch above, never fed back into combat.
var cycle_protected := 0
var last_result: Dictionary = {}
var result_age := 99.0
# R51: this cycle's warning length. The first-ever seal wave starts its
# warning early (see formation_relay LESSON_LEAD) so the lesson can be read;
# its strike still lands at the usual time. Every later warning is WARNING.
var warning_seconds := WARNING
# R51: attack waves resolved across every seal of the run and how many met an
# accepted formation at the strike, for the endless result's campaign line.
var waves_resolved := 0
var waves_answered := 0
# R51: an early lesson warning draws its zone and countdown first; the guards
# still arrive when the seal opens, so kills, XP and the strike keep their time.
var threats_pending := false
const ZONE_FILL_WARNING := 0.03
const ZONE_FILL_ACTIVE := 0.07
const ZONE_EDGE_WIDTH := 2.2
const FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const FORMATION_ORDER := ["wedge", "ring", "scatter"]
const FORMATION_NAMES := {"wedge": "楔形", "ring": "圓陣", "scatter": "散兵"}
const FORMATION_COLORS := {"wedge": Color("ffae78"), "ring": Color("91dafa"), "scatter": Color("b2ec9b")}
# R51: lanes, landing circles and their runes are ground decals under the
# units; the answer badges and their captions are painted with the 楔快／圓慢
# tags on tag_layer (above the units), from answer_marks recorded in _draw.
const CLARITY := preload("res://scripts/vfx/combat_clarity.gd")
var answer_marks: Array = []

func configure(point: Vector2, index: int) -> void:
	anchor = point
	var offset: int = {"moon":0,"garden":1,"ember":2}.get(GameManager.selected_stage_id,0)
	kind = KINDS[(index + int(offset)) % 3]
	clock = 0.0
	cycles = 0
	started = false
	phase = "waiting"
	warning_seconds = WARNING
	threats_pending = false
	targets.clear()
	hit_registry.clear()
	# A new seal starts without the previous seal's verdict.
	last_result = {}
	result_age = 99.0
	for ref in enemies:
		var enemy: Object = ref.get_ref()
		if is_instance_valid(enemy):
			enemy.set_meta("seal_guard",false)
	enemies.clear()
	z_index = 2 if CLARITY.r50_layout else 1
	if not is_instance_valid(tag_layer):
		tag_layer = Node2D.new()
		tag_layer.name = "PaceTagLayer"
		tag_layer.z_as_relative = false
		tag_layer.z_index = PACE_TAG_Z
		tag_layer.draw.connect(_draw_pace_tags)
		add_child(tag_layer)
	queue_redraw()

func begin(first_warning: float = WARNING, spawn_now: bool = true) -> void:
	if started:
		return
	started = true
	if spawn_now:
		_spawn_threats()
	else:
		threats_pending = true
	_lock_warning(first_warning)

func spawn_pending_threats() -> void:
	if threats_pending:
		threats_pending = false
		_spawn_threats()

func _spawn_threats() -> void:
	var spawner := GameManager.arena.get_node_or_null("EnemySpawner") if is_instance_valid(GameManager.arena) else null
	if spawner == null:
		return
	var profile: String = {"front":"shield","pincer":"charge","artillery":"frost"}[kind]
	var offsets: Array[Vector2] = []
	offsets.assign([Vector2(155,-35)] if kind == "front" else [Vector2(-150,20),Vector2(150,20)] if kind == "pincer" else [Vector2(-150,-95),Vector2(150,-95)])
	for offset in offsets:
		var enemy: Node = spawner.spawn_tactical_guard(profile)
		if is_instance_valid(enemy):
			enemy.global_position = anchor + offset
			enemy.set_meta("seal_guard",true)
			enemies.append(weakref(enemy))

func _lock_warning(seconds: float = WARNING) -> void:
	phase = "warning"
	warning_seconds = maxf(WARNING, seconds)
	hit_registry.clear()
	cycle_protected = 0
	targets.clear()
	if kind == "artillery" and is_instance_valid(GameManager.squad_manager):
		for member in GameManager.squad_manager.get_members():
			if member.is_alive and targets.size() < 3:
				targets.append(member.global_position)
	events.append({"phase":"warning","kind":kind,"time":GameManager.elapsed_time,"cycle":cycles + 1})
	# No fixed seconds here: the top bar counts the warning down live.
	GameManager.show_toast("%s｜預警・%s" % [NAMES[kind], choice_text(kind, GameManager.active_starting_node)], "battle", true)

# R15: before the wave lands, name both answers and what each costs, so the
# player can choose without trial and error.
static func choice_text(pressure_kind: String, node_id: String) -> String:
	var catalog: GDScript = load("res://scripts/services/starting_build_catalog.gd")
	var names := {"wedge":"楔形","ring":"圓陣","scatter":"散兵"}
	var primary := str(catalog.PRIMARY.get(pressure_kind, ""))
	var secondary := str(catalog.SECONDARY.get(pressure_kind, ""))
	# Short enough for one toast line: the slow answer's extra reward only.
	# R17: both seal times, so the trade can be compared at a glance.
	# R19: the top bar now carries both seal times and heals for the whole wave,
	# so the toast names the two answers and the slow one's longer counter only.
	# R94.1：白話「圓陣最快／散兵也行」（體驗試玩：「快封圓陣／慢封散兵」看不懂）。較慢陣形的反擊秒數只留在
	# 戰報（hud 顯示時切掉「・較慢陣形」之後的字）。
	# R94.3（主控轉 B 線意見）：戰報裡的「慢封反擊」也改白話「較慢陣形・反擊 N 秒」。
	return "%s最快／%s也行・較慢陣形・反擊 %d 秒" % [names.get(primary, ""), names.get(secondary, ""), int(catalog.counter_seconds(node_id, pressure_kind, secondary))]

func _exit_tree() -> void:
	DAMAGE_NUMBER_SCRIPT.focus_dim = false

func _process(delta: float) -> void:
	DAMAGE_NUMBER_SCRIPT.focus_dim = enabled and started and GameManager.game_running and phase in ["warning", "active"]
	if not enabled or not started or get_tree().paused or not GameManager.game_running:
		return
	advance(delta)
	queue_redraw()

func advance(delta: float) -> void:
	if not started:
		return
	clock += maxf(0,delta)
	result_age += maxf(0,delta)
	if phase == "warning" and clock >= warning_seconds:
		phase = "active"
		impacts += 1
		events.append({"phase":"active","kind":kind,"time":GameManager.elapsed_time,"cycle":cycles + 1})
	if phase == "active":
		for member in GameManager.squad_manager.get_members():
			if not member.is_alive or hit_registry.has(member.get_instance_id()):
				continue
			if contains_danger(member.global_position):
				hit_registry[member.get_instance_id()] = true
				var protected: bool = kind == "pincer" and GameManager.squad_manager.get_formation_id() == "ring" and member.global_position.distance_to(GameManager.player.global_position) <= 96
				if member.take_damage(4.0 if protected else 14.0,anchor):
					hits += 1
					if protected:
						cycle_protected += 1
		if clock >= warning_seconds + ACTIVE:
			phase = "recovery"
			cycles += 1
			if not hit_registry.has(GameManager.player.get_instance_id()):
				avoided += 1
			var alive := 0
			for member in GameManager.squad_manager.get_members():
				if member.is_alive:
					alive += 1
			var formation: String = GameManager.squad_manager.get_formation_id()
			last_result = {"kind":kind,"members":alive,"hit":hit_registry.size(),"protected":cycle_protected,"reduced":cycle_protected*10,"formation":formation,"correct":GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node,kind,formation)}
			result_age = 0.0
			waves_resolved += 1
			if bool(last_result.correct):
				waves_answered += 1
			events.append({"phase":"recovery","kind":kind,"time":GameManager.elapsed_time,"cycle":cycles})
	if clock >= warning_seconds + ACTIVE + RECOVERY:
		clock = 0
		_lock_warning()

func contains_danger(point: Vector2) -> bool:
	var local := point - anchor
	match kind:
		"front": return local.x > -40 and local.x < 245 and absf(local.y) < 34
		"pincer": return absf(local.x) > 28 and absf(local.x) < 230 and absf(local.y) < 85
		"artillery":
			for target in targets:
				if point.distance_to(target) < 47:
					return true
	return false

func status_text() -> String:
	if not started:
		return str(NAMES[kind])
	return "%s・%s" % [PLAIN_NAMES[kind],"%.1f 秒後來" % maxf(0,warning_seconds-clock) if phase == "warning" else "攻擊中" if phase == "active" else "攻擊空檔"]

# Cracked stone edge: deterministic zig-zag so the frame reads as a rift
# fissure, not a debug rectangle. Geometry matches contains_danger exactly.
func _crack_points(from: Vector2, to: Vector2, salt: int) -> PackedVector2Array:
	var points := PackedVector2Array([from])
	var length := from.distance_to(to)
	var steps := maxi(2, int(length / 17.0))
	var normal := (to - from).normalized().orthogonal()
	for i in range(1, steps):
		var jitter := float(((i * 37 + salt * 11) % 7) - 3) * 1.15
		points.append(from.lerp(to, float(i) / steps) + normal * jitter)
	points.append(to)
	return points

func seal_banner_showing() -> bool:
	var relay := get_parent()
	return relay != null and relay.get("seal_flash_time") != null and float(relay.get("seal_flash_time")) < float(relay.get("SEAL_FLASH_SECONDS"))

# R51: the lanes and landing circles are the "attack" layer at the squad.
func _note_attack(local_rect: Rect2) -> void:
	if is_inside_tree():
		CLARITY.note_center_layer("attack", (get_viewport().get_canvas_transform() * get_global_transform()) * local_rect, self)

func _draw_rune(at: Vector2, color: Color, size: float) -> void:
	CLARITY.rec_disc(self, at, size * 0.85, "attack")
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,-size),at+Vector2(size*0.7,0),at+Vector2(0,size),at+Vector2(-size*0.7,0)]),Color("101b30",0.85))
	draw_polyline(PackedVector2Array([at+Vector2(0,-size),at+Vector2(size*0.7,0),at+Vector2(0,size),at+Vector2(-size*0.7,0),at+Vector2(0,-size)]),color,1.6,true)

# The danger zone itself names the formation that answers it, from the same
# accepts() table that gates the seal; it blinks red while the squad is wrong.
const BADGES := {"wedge": preload("res://assets/art/r86/badge_wedge.webp"), "ring": preload("res://assets/art/r86/badge_ring.webp"), "scatter": preload("res://assets/art/r86/badge_scatter.webp")}
const WRONG_RING := preload("res://assets/ui/r8_vector/badge_wrong_ring.svg")
const BADGE_SIZE := 64.0

func answer_label(accepted: Array) -> String:
	var names := PackedStringArray()
	for each in accepted:
		names.append(FORMATION_NAMES[each])
	if names.is_empty():
		return ""
	return ("\u9700\uff1a" + "\uff0f".join(names)) if names.size() == 1 else ("\u53ef\u7528\uff1a" + "\uff0f".join(names))

func _answer_under_hud(center: Vector2) -> bool:
	if not is_inside_tree():
		return false
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var area: Rect2 = xf * Rect2(center + Vector2(-100, -BADGE_SIZE * 0.5 - 26), Vector2(200, BADGE_SIZE + 60))
	for panel in Enemy.hud_panel_rects(get_viewport().get_visible_rect().size):
		if area.intersects(panel):
			return true
	return false

# R18: the bottom equipment bar (published by the HUD in layout units) also
# hides ground text; local rects are converted to those units before testing.
func _under_equipment_bar(local_rect: Rect2) -> bool:
	if not is_inside_tree():
		return false
	var view := get_viewport().get_visible_rect().size
	var to_px := view.x / maxf(1.0, MobileTuning.ui_layout_size(view).x)
	var px: Rect2 = get_viewport().get_canvas_transform() * get_global_transform() * local_rect
	return DAMAGE_NUMBER_SCRIPT.blocked_by_hud(Rect2(px.position / to_px, px.size / to_px))

const DAMAGE_NUMBER_SCRIPT := preload("res://scripts/vfx/damage_number.gd")
const PACE_TAG_Z := 97
var tag_layer: Node2D = null
var pace_tags: Array = []
# R94.2（平 024：「散快 6秒 回8／楔慢 9秒 回16」是縮寫）：白話「散兵最快／站6秒・回8血」，牌子加寬。
const TAG_WIDTH := 132.0
const TAG_HEIGHT := 50.0
const DETAIL_SIZE := 18
const TITLE_SIZE := 20
# R39: "6秒 回8" (R52: was 補8) under the 楔快／圓慢 tag: this build's seal time and heal.
# R40: wider and larger so the numbers read at phone size; the two tags sit
# slightly outward from their badges so the wider plates never touch.
static func pace_detail(kind_value: String, id: String) -> String:
	var catalog: GDScript = load("res://scripts/services/starting_build_catalog.gd")
	var node: String = str(GameManager.active_starting_node) if is_instance_valid(GameManager) else ""
	# R52: 回 like the lesson's 回血 (was 補); 不回 for the prepare build.
	var heal: int = catalog.applied_seal_heal(node, kind_value, id)
	# R94.2（平 024：「6秒 回8」看不懂）：白話「站6秒・回8血」。
	return "站%d秒・%s" % [int(catalog.seal_seconds(node, kind_value, id)), ("回%d血" % heal) if heal > 0 else "不回血"]
func _draw_pace_tags() -> void:
	CLARITY.begin_covers(tag_layer)
	for mark in answer_marks:
		match str(mark[0]):
			"texture":
				tag_layer.draw_texture_rect(mark[1], mark[2], false, mark[3])
				if tag_layer.modulate.a >= 0.5:
					CLARITY.rec_disc(tag_layer, (mark[2] as Rect2).get_center(), (mark[2] as Rect2).size.x * 0.45, "attack")
			"caption":
				var backing: Rect2 = mark[1]
				tag_layer.draw_rect(backing, Color("08121f", 0.88), true)
				tag_layer.draw_rect(backing, mark[2], false, 1.5, true)
				tag_layer.draw_string_outline(FONT, mark[3], str(mark[4]), HORIZONTAL_ALIGNMENT_CENTER, 180, 20, 7, Color("08121f", 0.92))
				tag_layer.draw_string(FONT, mark[3], str(mark[4]), HORIZONTAL_ALIGNMENT_CENTER, 180, 20, mark[5])
				if tag_layer.modulate.a >= 0.5:
					CLARITY.rec_rect(tag_layer, backing, "attack")
	for row in pace_tags:
		var tag: Rect2 = row[0]
		if tag_layer.modulate.a >= 0.5:
			CLARITY.rec_rect(tag_layer, tag, "attack")
		var fast: bool = row[1] == "快"
		var tint := (Color("ffd27a") if fast else Color("7fe3ff")) * Color(row[4])
		tag_layer.draw_rect(tag, Color("08121f", 0.92), true)
		tag_layer.draw_rect(tag, tint, false, 2.0, true)
		var title := str(row[2]) + ("最快" if fast else "也行")
		var source := str(row[5])
		tag_layer.draw_string(FONT, tag.position + Vector2(0, 22), title + source, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 13 if source != "" else TITLE_SIZE, tint)
		# R39: the seal seconds and heal under the name (moved off the top bar).
		if row.size() > 3:
			tag_layer.draw_string_outline(FONT, tag.position + Vector2(0, 44), str(row[3]), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, DETAIL_SIZE, 4, Color("08121f", 0.95))
			tag_layer.draw_string(FONT, tag.position + Vector2(0, 44), str(row[3]), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, DETAIL_SIZE, Color("f4faff") * Color(row[4]))

# R40: one tag per badge; `side` is -0.5 / +0.5 for the left / right badge.
static func pace_tag_rect(badge: Rect2, side: float, below: bool) -> Rect2:
	var spread := maxf(0.0, TAG_WIDTH - (BADGE_SIZE + 6.0)) * 0.5 + 2.0
	var x := badge.position.x + badge.size.x * 0.5 - TAG_WIDTH * 0.5 + signf(side) * spread
	var y := badge.end.y + 4.0 if below else badge.position.y - TAG_HEIGHT - 4.0
	return Rect2(Vector2(x, y), Vector2(TAG_WIDTH, TAG_HEIGHT))

# The badges plus their tags, for the label registry.
static func tags_area(center: Vector2, count: int, below: bool) -> Rect2:
	var icons := Rect2(center - Vector2(count * (BADGE_SIZE + 6.0) * 0.5, BADGE_SIZE * 0.5), Vector2(count * (BADGE_SIZE + 6.0), BADGE_SIZE))
	var badge := Rect2(center - Vector2.ONE * BADGE_SIZE * 0.5, Vector2.ONE * BADGE_SIZE)
	var left := pace_tag_rect(Rect2(badge.position - Vector2((BADGE_SIZE + 6.0) * 0.5 * (count - 1), 0), badge.size), -0.5, below)
	var right := pace_tag_rect(Rect2(badge.position + Vector2((BADGE_SIZE + 6.0) * 0.5 * (count - 1), 0), badge.size), 0.5, below)
	return icons.merge(left).merge(right)

func _tags_blocked_above(center: Vector2, count: int) -> bool:
	if not is_inside_tree():
		return false
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var above: Rect2 = xf * tags_area(center, count, false)
	var below: Rect2 = xf * tags_area(center, count, true)
	var hit_above := false
	var hit_below := false
	for area in Enemy.active_label_areas_except(self):
		hit_above = hit_above or above.intersects(area)
		hit_below = hit_below or below.intersects(area)
	return hit_above and not hit_below and not _under_equipment_bar(tags_area(center, count, true))

# R94.2（手 029、038：快選牌跑到右側「戰報／村莊」按鈕後面）：上面那排會壓到按鈕、下面那排不會，就放下面。
func _tags_above_hit_hud(center: Vector2, count: int) -> bool:
	if not is_inside_tree():
		return false
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var hud := Enemy.hud_areas()
	return tags_below_for_hud(xf * tags_area(center, count, false), xf * tags_area(center, count, true), hud) and not _under_equipment_bar(tags_area(center, count, true))

static func tags_below_for_hud(above: Rect2, below: Rect2, hud: Array[Rect2]) -> bool:
	var hit_above := false
	var hit_below := false
	for area in hud:
		hit_above = hit_above or above.intersects(area)
		hit_below = hit_below or below.intersects(area)
	return hit_above and not hit_below

# R44: the badges, or both tag rows (above and below), would sit on a HUD
# button or panel the HUD reserved this frame.
func _answer_hits_hud(center: Vector2, count: int) -> bool:
	if not is_inside_tree():
		return false
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var hud := Enemy.hud_areas()
	var icons: Rect2 = xf * Rect2(center - Vector2(count * (BADGE_SIZE + 6.0) * 0.5, BADGE_SIZE * 0.5), Vector2(count * (BADGE_SIZE + 6.0), BADGE_SIZE))
	var above: Rect2 = xf * tags_area(center, count, false)
	var below: Rect2 = xf * tags_area(center, count, true)
	return answer_hits(icons, above, below, count, hud)

static func answer_hits(icons: Rect2, above: Rect2, below: Rect2, count: int, hud: Array[Rect2]) -> bool:
	var hit := func(rect: Rect2) -> bool:
		for area in hud:
			if rect.intersects(area):
				return true
		return false
	return hit.call(icons) or (count > 1 and hit.call(above) and hit.call(below))

# R41: above or below whichever artillery target leaves the badge and its tags
# clear of the HUD, instead of vanishing when the first target sits under the top bar.
func answer_spot(targets: Array) -> Vector2:
	# R51: first a spot whose badges and tags keep off every member's body
	# (the landing circles are on the members, so the spot above one target
	# could sit on another member).
	if not CLARITY.r50_layout and is_inside_tree():
		var bodies := CLARITY.body_screen_rects(self)
		var xf := get_viewport().get_canvas_transform() * get_global_transform()
		for target in targets:
			for dy in [-96.0, 120.0, -150.0, 170.0]:
				var spot: Vector2 = target + Vector2(0, dy)
				if not _answer_under_hud(spot) and not _under_equipment_bar(tags_area(spot, 2, false)) and not _answer_hits_hud(spot, 2) and not CLARITY.hits_bodies(xf * tags_area(spot, 2, false), bodies):
					return spot
	for target in targets:
		for dy in [-96.0, 120.0]:
			var center: Vector2 = target + Vector2(0, dy)
			if not _answer_under_hud(center) and not _under_equipment_bar(tags_area(center, 2, false)) and not _answer_hits_hud(center, 2):
				return center
	return targets[0] + Vector2(0, -96)

# R51: of these spots, the one whose badges and tags (above or below them)
# cover the members' bodies least, clear of the HUD and the equipment bar;
# the first clear one wins at once.
const ANSWER_SHIFTS := [Vector2.ZERO, Vector2(0, -84), Vector2(0, 84), Vector2(-72, 0), Vector2(72, 0), Vector2(0, -140), Vector2(0, 140), Vector2(-72, -84), Vector2(72, -84), Vector2(-72, 84), Vector2(72, 84), Vector2(0, -200), Vector2(0, 200)]
# The spot found last frame is tried first, so the badges do not hop about
# as members walk past. When every spot is on a member, the badges and tags
# fade to YIELD_ALPHA (the tag layer's modulate) and the body shows through.
var _answer_shift := Vector2.ZERO
var answer_alpha := 1.0
func _answer_off_bodies(center: Vector2) -> Vector2:
	answer_alpha = 1.0
	if not is_inside_tree():
		return center
	var bodies := CLARITY.body_screen_rects(self)
	if bodies.is_empty():
		return center
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var best := center
	var best_cover := INF
	var shifts: Array = [_answer_shift]
	shifts.append_array(ANSWER_SHIFTS)
	for shift in shifts:
		var spot: Vector2 = center + shift
		if _answer_under_hud(spot) or _under_equipment_bar(tags_area(spot, 2, false)) or _answer_hits_hud(spot, 2):
			continue
		var footprint: Rect2 = xf * tags_area(spot, 2, false).merge(tags_area(spot, 2, true))
		# a phone draws one small badge and no tags
		if BattleLayout.compact_battle(get_viewport_rect().size):
			footprint = xf * Rect2(spot - Vector2.ONE * BADGE_SIZE * 0.35, Vector2.ONE * BADGE_SIZE * 0.7)
		var cover := 0.0
		for body in bodies:
			cover += footprint.intersection(body).get_area()
		if cover <= 0.0:
			_answer_shift = shift
			return spot
		if cover < best_cover:
			best_cover = cover
			best = spot
	answer_alpha = CLARITY.YIELD_ALPHA
	_answer_shift = best - center
	return best

func _draw_answer(center: Vector2) -> void:
	# R11: the next seal's answer badge waits until the seal banner fades, so it
	# never covers the banner's reward line.
	if seal_banner_showing():
		return
	# R51: the badges and their 楔快／圓慢 tags step off the members' bodies
	# (at a lane's end they sat on the members standing in it).
	if not CLARITY.r50_layout:
		center = _answer_off_bodies(center)
		if is_instance_valid(tag_layer):
			tag_layer.modulate.a = answer_alpha
	# R15: the fast-seal (primary) answer first, matching the top bar.
	var accepted: Array[String] = []
	var primary := str(GameManager.STARTING_BUILD.PRIMARY.get(kind, ""))
	if GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node, kind, primary):
		accepted.append(primary)
	for id in FORMATION_ORDER:
		if id != primary and GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node, kind, id):
			accepted.append(id)
	if accepted.is_empty():
		return
	# R16: a badge that would sit under the HUD panels (HP, timer, top bar,
	# boss bar) is left to the seal marker and top bar instead of being cut.
	if _answer_under_hud(center):
		return
	if _under_equipment_bar(Rect2(center - Vector2.ONE * BADGE_SIZE * 0.5, Vector2.ONE * BADGE_SIZE)):
		return
	# R44: nor under a HUD button or panel (楔形, 旋斬, 連斬): a half-covered
	# "圓慢 9秒 回16" reads as 回1, so the badge waits for a clear spot.
	if _answer_hits_hud(center, accepted.size()):
		return
	var current: String = GameManager.squad_manager.get_formation_id() if is_instance_valid(GameManager.squad_manager) else ""
	var wrong := not accepted.has(current)
	# Original vector badge of the answering formation (two side by side when
	# the node accepts an alternative); the red ring pulses while wrong.
	var count := accepted.size()
	# The phone shows the trade on the top bar. Only the cue for the held
	# formation stays on the ground; a wrong formation points to the primary.
	if BattleLayout.compact_battle(get_viewport_rect().size):
		var answer := primary if wrong else current
		var size := Vector2.ONE * BADGE_SIZE * 0.65
		_answer_texture(BADGES[answer], Rect2(center - size * 0.5, size), Color.WHITE)
		return
	# R40: the tags go under the badges when a HUD notice or another plate
	# already holds the space above them.
	var tags_below := count > 1 and (_tags_blocked_above(center, count) or _tags_above_hit_hud(center, count))
	for i in range(count):
		var offset := Vector2((i - (count - 1) * 0.5) * (BADGE_SIZE + 6.0), 0)
		var rect := Rect2(center + offset - Vector2.ONE * BADGE_SIZE * 0.5, Vector2.ONE * BADGE_SIZE)
		var ink := Color.WHITE if accepted[i] == current or (wrong and accepted[i] == primary) else Color(0.62, 0.62, 0.62)
		_answer_texture(BADGES[accepted[i]], rect, ink)
		# R16: each badge says whether it is the fast or the slow answer.
		if count > 1:
			var pace := "快" if i == 0 and accepted[i] == primary else "慢"
			# R17: a solid tag (gold fast, cyan slow) that reads over links and crowds.
			# R19: the tag names the formation too (楔快／圓慢), so the badge reads
			# without knowing the icon.
			var tag := pace_tag_rect(rect, i - (count - 1) * 0.5, tags_below)
			# R17: drawn on a layer above effects, name plates and the crown.
			# A switch card owns the seconds while it is on screen.
			if get_parent().get("switch_card_time") >= get_parent().SWITCH_CARD_SECONDS:
				pace_tags.append([tag, pace, str(FORMATION_NAMES[accepted[i]]), pace_detail(kind, accepted[i])])
				var row: Array = pace_tags.back()
				row.append(ink)
				row.append(GameManager.STARTING_BUILD.seal_time_source(GameManager.active_starting_node, kind, accepted[i]))
		if wrong:
			var pulse := 0.6 + 0.4 * absf(sin(clock * 6.0))
			_answer_texture(WRONG_RING, rect.grow(6.0), Color(1, 1, 1, pulse))
	# R20: with two answers the 楔快／圓慢 tags already name both formations and
	# the top bar compares them, so the "可用：…" caption is not repeated here
	# (it stays for a single required answer and for a wrong formation).
	if count > 1 and not wrong:
		if is_inside_tree():
			var xf_tags := get_viewport().get_canvas_transform() * get_global_transform()
			Enemy.reserve_label_area(xf_tags * tags_area(center, count, tags_below), self)
		return
	var text := answer_label(accepted)
	var at := center + Vector2(-90, BADGE_SIZE * 0.5 + 24)
	# R40: tags moved under the badges keep this caption above them instead.
	if tags_below:
		at = center + Vector2(-90, -BADGE_SIZE * 0.5 - 10.0)
	var badge_text_width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var badge_backing := Rect2(at + Vector2(90 - badge_text_width * 0.5 - 8, -19), Vector2(badge_text_width + 16, 26))
	# R18: a label that would slide under the equipment bar moves above the
	# fast/slow tags instead of being covered by the slot buttons.
	if _under_equipment_bar(badge_backing):
		at = center + Vector2(-90, -BADGE_SIZE * 0.5 - (TAG_HEIGHT + 8.0 if count > 1 and not tags_below else 10.0))
		badge_backing = Rect2(at + Vector2(90 - badge_text_width * 0.5 - 8, -19), Vector2(badge_text_width + 16, 26))
	# R11: elite name plates step aside from this badge instead of stacking on it.
	if is_inside_tree():
		var xf := get_viewport().get_canvas_transform() * get_global_transform()
		var icons := Rect2(center - Vector2(count * (BADGE_SIZE + 6.0) * 0.5, BADGE_SIZE * 0.5), Vector2(count * (BADGE_SIZE + 6.0), BADGE_SIZE))
		# R94.2（平 012：陣形不對時快選牌和精英名牌「雷爪獵將・2」疊在一起）：陣形不對時快選牌的位置也登記，名牌會讓開。
		var reserved := icons.merge(badge_backing)
		if count > 1:
			reserved = reserved.merge(tags_area(center, count, tags_below))
		Enemy.reserve_label_area(xf * reserved, self)
	if CLARITY.r50_layout:
		draw_rect(badge_backing, Color("08121f", 0.88), true)
		draw_rect(badge_backing, Color("ff8a99" if wrong else FORMATION_COLORS[accepted[0]], 0.85), false, 1.5, true)
		draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, 180, 20, 7, Color("08121f", 0.92))
		draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, 180, 20, Color("ff8a99") if wrong else FORMATION_COLORS[accepted[0]])
		CLARITY.rec_rect(self, badge_backing, "attack")
		return
	answer_marks.append(["caption", badge_backing, Color("ff8a99" if wrong else FORMATION_COLORS[accepted[0]], 0.85), at, text, Color("ff8a99") if wrong else FORMATION_COLORS[accepted[0]]])

# R51: a badge goes to the tag layer (over the units, under nothing on the
# ground); with the R50 layout it is drawn here, on the pressure node.
func _answer_texture(texture: Texture2D, rect: Rect2, ink: Color) -> void:
	if CLARITY.r50_layout:
		draw_texture_rect(texture, rect, false, ink)
		CLARITY.rec_disc(self, rect.get_center(), rect.size.x * 0.45, "attack")
		return
	answer_marks.append(["texture", texture, rect, ink])

func _draw() -> void:
	Enemy.clear_label_areas(self)
	CLARITY.begin_covers(self)
	pace_tags.clear()
	answer_marks.clear()
	answer_alpha = 1.0
	if is_instance_valid(tag_layer):
		tag_layer.modulate.a = 1.0
		tag_layer.queue_redraw()
	if not enabled or not started or not GameManager.game_running or get_tree().paused or phase == "recovery":
		return
	# R53 (B1): the warning phase is a pale rose (was sand edbc8d, the colour of
	# the seal's own guide marks): every enemy warning stays in the red family.
	var color := Color("ff637c") if phase == "active" else Color("f2a6b0")
	var alpha := ZONE_FILL_ACTIVE if phase == "active" else ZONE_FILL_WARNING
	var edge_alpha:=0.74+0.18*sin(clock*8.0)
	if kind in ["front","pincer"]:
		var lanes: Array[Rect2] = []
		lanes.assign([Rect2(anchor+Vector2(-40,-34),Vector2(285,68))] if kind == "front" else [Rect2(anchor+Vector2(-230,-85),Vector2(202,170)),Rect2(anchor+Vector2(28,-85),Vector2(202,170))])
		var salt := 0
		# R23: a pincer draws its answer once, on the lane nearer the captain; the
		# second lane keeps its chevrons only, so the centre is not four badges
		# and four tags repeating the same two answers.
		var answer_lane := 0
		if lanes.size() > 1 and is_instance_valid(GameManager.player):
			var captain_at := to_local(GameManager.player.global_position)
			answer_lane = 0 if captain_at.distance_to(lanes[0].get_center()) <= captain_at.distance_to(lanes[1].get_center()) else 1
		for lane_index in range(lanes.size()):
			var lane: Rect2 = lanes[lane_index]
			_note_attack(lane)
			draw_rect(lane,Color(color,alpha),true)
			var nw:=lane.position
			var ne:=lane.position+Vector2(lane.size.x,0)
			var sw:=lane.position+Vector2(0,lane.size.y)
			var se:=lane.position+lane.size
			for side in [[nw,ne],[ne,se],[se,sw],[sw,nw]]:
				salt += 1
				var crack := _crack_points(side[0],side[1],salt)
				draw_polyline(crack,Color("101b30",0.85),7,true)
				draw_polyline(crack,Color(color,edge_alpha),2.6,true)
				CLARITY.rec_line(self, crack, 7.0, "attack")
			for point in [nw,ne,sw,se]:
				_draw_rune(point,Color(color,edge_alpha),9.0)
			for i in range(1,3):
				_draw_rune(nw.lerp(ne,i/3.0),Color(color,edge_alpha*0.8),5.0)
				_draw_rune(sw.lerp(se,i/3.0),Color(color,edge_alpha*0.8),5.0)
			for i in range(3):
				var tip := lane.position+Vector2(28+i*55,lane.size.y/2)
				var dir := -1.0 if kind == "front" or lane.get_center().x > anchor.x else 1.0
				draw_polyline(PackedVector2Array([tip+Vector2(-dir*11,-12),tip,tip+Vector2(-dir*11,12)]),Color("101b30",0.8),6,true)
				CLARITY.rec_line(self, PackedVector2Array([tip+Vector2(-dir*11,-12),tip,tip+Vector2(-dir*11,12)]), 6.0, "attack")
				draw_polyline(PackedVector2Array([tip+Vector2(-dir*11,-12),tip,tip+Vector2(-dir*11,12)]),color,3,true)
			# Answer badge sits past the chevrons, on top of the lane art.
			if lane_index == answer_lane:
				_draw_answer(lane.position + Vector2(lane.size.x - 52, lane.size.y / 2))
	else:
		for target in targets:
			_note_attack(Rect2(target - Vector2.ONE * 62.0, Vector2.ONE * 124.0))
			draw_circle(target,47,Color(color,alpha))
			var ring := PackedVector2Array()
			for i in range(25):
				var angle := i * TAU / 24.0
				ring.append(target + Vector2.from_angle(angle) * (47.0 + (1.6 if i % 2 == 0 else -1.6)))
			# R20: landing rings read first: a heavier solid edge, and while the
			# wave is warned a countdown arc that closes as the strike nears.
			draw_polyline(ring,Color("101b30",0.9),9,true)
			draw_polyline(ring,Color(color,maxf(edge_alpha,0.9)),4.0,true)
			CLARITY.rec_ring(self, target, 47.0, 9.0, "attack")
			if phase == "warning":
				var left := clampf(1.0 - clock / warning_seconds, 0.0, 1.0)
				draw_arc(target, 58.0, -PI * 0.5, -PI * 0.5 + TAU * left, 40, Color("101b30",0.9), 8.0, true)
				CLARITY.rec_ring(self, target, 58.0, 8.0, "attack")
				draw_arc(target, 58.0, -PI * 0.5, -PI * 0.5 + TAU * left, 40, Color("ffe6a6"), 4.0, true)
			if is_inside_tree():
				Enemy.reserve_plate_area(get_viewport().get_canvas_transform() * get_global_transform() * Rect2(target - Vector2.ONE * 62.0, Vector2.ONE * 124.0), self)
			for i in range(4):
				_draw_rune(target + Vector2.from_angle(i*PI/2+PI/4) * 47.0,Color(color,edge_alpha),7.0)
			draw_line(target-Vector2(13,0),target+Vector2(13,0),color,2,true)
			draw_line(target-Vector2(0,13),target+Vector2(0,13),color,2,true)
		if not targets.is_empty():
			_draw_answer(answer_spot(targets))
