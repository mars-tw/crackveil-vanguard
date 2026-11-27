extends Node2D

static var visual_rng: RandomNumberGenerator = _create_visual_rng()
static var label_layout_updates: int = 0
static var process_updates: int = 0
# R12: HUD controls drawn over the battlefield (the equipment bar) in the same
# CSS layout space as BattleLayout; a number that would be cut by one is hidden.
static var hud_blockers: Array[Rect2] = []
# R36: width of the right HUD column (minimap, stage tag, 戰報) large words keep out of.
const RIGHT_COLUMN_CLEAR := 132.0
const PLATE_YIELD_FONT_SIZE := 30
static var alpha_updates: int = 0
static var scale_updates: int = 0
# R24: while an attack wave is warned or active, plain damage numbers step back
# so the formation answer, the captain and the danger zone read first.
static var focus_dim := false
const FOCUS_DIM_ALPHA := 0.45

var text_value: String = "0"
var number_color: Color = Color.WHITE
var velocity: Vector2 = Vector2(0.0, -46.0)
var age: float = 0.0
var lifetime: float = 0.62
var font_size: int = 18
var is_active: bool = false
var numeric_total: float = 0.0
var has_numeric_value: bool = true
var pop_strength: float = 0.0
var applied_font_size: int = -1
var applied_label_size := Vector2.ZERO
var applied_alpha: float = 1.0
var pop_finished := false
# Optional label prefix (e.g. critical hits) kept through numeric merges.
var prefix: String = ""
# R53: the enemy this number belongs to (instance id, 0 = none): every hit on
# one target adds to one number (entity_factory.gd), and priority numbers (the
# squad's own damage, 破甲, 擊破) keep showing while an attack wave is up.
var source_id: int = 0
var priority: bool = false

var shadow_label: Label = null
var value_label: Label = null
# R52: a dark pill the size of the words sits under them (outline alone left
# 爆擊 1046 and 擊破 unreadable on grass and grey floors), and the words step
# off every member's body box (they lay on the squad in the R51 review).
const CLARITY := preload("res://scripts/vfx/combat_clarity.gd")
const BACKING_PAD := Vector2(10.0, 4.0)
# R54: neighbouring numbers keep at least this many viewport pixels apart.
const NUMBER_GAP := 6.0
const BACKING_COLOR := Color(0.025, 0.035, 0.07)
# R53: the pill is opaque (R52's 0.56／0.78 let the bright floor through, and
# 「1034」 on the 月華 grass read grey), so the words keep the same contrast on
# every floor.
const BACKING_ALPHA_SMALL := 1.0
const BACKING_ALPHA_LARGE := 1.0
# Drawn by this node (z 180, above battlefield mark layers at 120) under its
# one Label child (z +1): still a single child, so merges stay cheap. The
# mark layers used to sit between the pill and the glyphs, which left the
# words looking bare.
var backing_shown := false
# The words' own extent (local units, centred on the node), cached per text.
var backing_size := Vector2.ZERO
var backing_text := ""
var backing_font_size := -1
static var body_steps: int = 0
static var body_hides: int = 0


func _ready() -> void:
	z_as_relative = false
	z_index = 180
	_ensure_labels()


func pool_on_acquire() -> void:
	is_active = true
	visible = true
	set_process(true)
	_ensure_labels()
	_set_labels_visible(true)


func pool_on_release() -> void:
	is_active = false
	visible = false
	set_process(false)
	age = 0.0
	text_value = "0"
	prefix = ""
	source_id = 0
	priority = false
	numeric_total = 0.0
	has_numeric_value = true
	font_size = 18
	pop_strength = 0.0
	pop_finished = true
	applied_alpha = 1.0
	modulate = Color.WHITE
	scale = Vector2.ONE
	rotation = 0.0
	_set_labels_visible(false)


func setup(value: Variant, world_position: Vector2, color_value: Color) -> void:
	global_position = world_position
	number_color = color_value
	age = 0.0
	lifetime = 0.62
	rotation = 0.0
	velocity = Vector2(visual_rng.randf_range(-14.0, 14.0), -visual_rng.randf_range(34.0, 48.0))
	_set_value(value)
	pop_strength = 0.22 if font_size > 20 else 0.1
	pop_finished = false
	applied_alpha = 1.0
	modulate = Color.WHITE
	scale = Vector2.ONE * (1.0 + pop_strength)
	if not has_numeric_value:
		lifetime = 0.86
		velocity = Vector2(0.0, -34.0)
	_update_labels()
	_update_hud_visibility()


func pool_reset(args: Dictionary) -> void:
	var override_size := int(args.get("font_size", 0))
	font_size = override_size if override_size > 0 else 18
	prefix = str(args.get("prefix", ""))
	source_id = int(args.get("source_id", 0))
	priority = bool(args.get("priority", false))
	setup(args.get("value", 0), args.get("position", Vector2.ZERO), args.get("color", Color.WHITE))
	_apply_label_font_size()


func can_merge(world_position: Vector2, merge_radius: float, max_age: float) -> bool:
	return is_active and has_numeric_value and age <= max_age and global_position.distance_squared_to(world_position) <= merge_radius * merge_radius


func can_merge_source(id: int, max_age: float) -> bool:
	return id != 0 and is_active and has_numeric_value and source_id == id and age <= max_age

# R53: a critical hit landing on a target that already shows a plain number
# turns that number into the critical one (prefix, size and colour), so the
# target still shows one number.
func promote(next_prefix: String, next_font_size: int, color_value: Color) -> void:
	if next_prefix == prefix:
		return
	prefix = next_prefix
	font_size = maxi(font_size, next_font_size)
	number_color = color_value
	text_value = prefix + str(int(round(numeric_total)))
	_apply_label_font_size()
	_update_labels()


func merge_value(value: Variant, world_position: Vector2, color_value: Color) -> void:
	if not has_numeric_value:
		return
	numeric_total += float(value)
	text_value = prefix + str(int(round(numeric_total)))
	number_color = color_value
	global_position = global_position.lerp(world_position, 0.35)
	age = min(age, 0.08)
	lifetime = 0.68
	velocity = velocity.lerp(Vector2(0.0, -48.0), 0.5)
	pop_strength = 0.16
	pop_finished = false
	applied_alpha = 1.0
	modulate = Color.WHITE
	_update_labels()
	# R53: a merge moves the words toward the new hit; they step off the bodies
	# and the kept-clear marks again at once, not on their next frame.
	_update_hud_visibility()


func _process(delta: float) -> void:
	if not is_active:
		return
	process_updates += 1
	age += delta
	if not pop_finished:
		scale_updates += 1
		scale = Vector2.ONE * (1.0 + pop_strength * (1.0 - smoothstep(0.0, 0.13, age)))
		if age >= 0.13:
			pop_finished = true
	global_position += velocity * delta
	velocity = velocity.move_toward(Vector2(0.0, -18.0), 90.0 * delta)
	_separate_numbers()
	if age >= lifetime:
		is_active = false
		EntityFactory.release_damage_number(self)
	else:
		_update_alpha()
		_update_hud_visibility()


# R12: run on spawn as well as every frame, so a number created on the frame
# the game pauses (screenshots, level-up) is never left over a HUD control.
func _update_hud_visibility() -> void:
	if not is_inside_tree():
		return
	# World numbers never enter the fixed HUD lanes, even near the top edge.
	var canvas := get_viewport().get_canvas_transform()
	var screen: Vector2 = canvas * global_position
	# R43: a number whose enemy is off screen is not pulled in along the edge
	# (it read as a stray grey "790" above the pause button); it stays hidden.
	if not on_screen(screen, get_viewport_rect().size):
		value_label.visible = false
		Enemy.clear_label_areas(self)
		_refresh_backing()
		return
	# R12: pull a number that pokes past the screen edge back inside, instead of
	# showing half of it (crits near the top and bottom edges).
	var inside := clamp_to_screen(screen, value_label.size * scale * 0.5 + Vector2(6, 6), get_viewport_rect().size)
	if inside != screen:
		global_position = canvas.affine_inverse() * inside
		screen = inside
	# R52: the words step off every member's body box (the shortest way out
	# that stays on screen); a number with no clear spot nearby is hidden.
	if not CLARITY.r50_layout:
		var step := CLARITY.clear_shift(backing_screen_rect(), CLARITY.body_blockers(self), Rect2(Vector2.ZERO, get_viewport_rect().size), CLARITY.text_reach(self))
		if not step.is_finite():
			body_hides += 1
			value_label.visible = false
			Enemy.clear_label_areas(self)
			_refresh_backing()
			return
		if step != Vector2.ZERO:
			body_steps += 1
			screen += step
			global_position = canvas.affine_inverse() * screen
	var css := MobileTuning.ui_layout_size(get_viewport_rect().size)
	var ratio := css.x / maxf(1.0, get_viewport_rect().size.x)
	var zones := BattleLayout.regions(css, MobileTuning.use_mobile_ui(css))
	var extent := value_label.size * scale * ratio
	var text_rect := Rect2(screen * ratio - extent * 0.5,extent)
	# R36: a large event word (擊破・name) slides sideways out of the right
	# column (minimap, stage tag, 戰報) instead of being drawn under it.
	if font_size >= PLATE_YIELD_FONT_SIZE and text_rect.end.x > css.x - RIGHT_COLUMN_CLEAR:
		var shift := text_rect.end.x - (css.x - RIGHT_COLUMN_CLEAR)
		text_rect.position.x -= shift
		screen.x -= shift / ratio
		global_position = canvas.affine_inverse() * screen
	var obscures := focus_hidden()
	for key in ["stats","score","time","mission","combo","notice","minimap"]:
		if text_rect.intersects(zones[key]):
			obscures = true
			break
	var control_height := 184.0 if css.y > css.x else 140.0 if MobileTuning.has_confirmed_touch() else 84.0
	if text_rect.intersects(Rect2(0,css.y-control_height,minf(250,css.x*0.55),control_height)) or text_rect.intersects(Rect2(css.x-124,css.y-220,124,220)):
		obscures = true
	# R43: small numbers stay out of the top HUD band, including the gap above
	# the pause button and kill/gold panel.
	if font_size < PLATE_YIELD_FONT_SIZE and in_top_band(text_rect, zones):
		obscures = true
	if blocked_by_hud(text_rect):
		# R29: a large event word (擊破・name) climbs above the HUD row it would
		# collide with instead of being drawn under it.
		if font_size >= PLATE_YIELD_FONT_SIZE:
			var lift := lift_above_hud(text_rect)
			if lift > 0.0:
				screen.y -= lift / ratio
				global_position = canvas.affine_inverse() * screen
				text_rect.position.y -= lift
		if blocked_by_hud(text_rect):
			obscures = true
	# R12: rule text (verdict lines, seal banner, answer badges) is reserved in
	# viewport pixels; a number or "擊破" over it would make both unreadable.
	# Grown by the 4 px text outline so a number is never left half showing.
	var screen_rect := Rect2(screen - value_label.size * scale * 0.5, value_label.size * scale).grow(4.0)
	Enemy.clear_label_areas(self)
	if not obscures and covers_rule_text(screen_rect, Enemy.active_label_areas()):
		obscures = true
	# Small numbers yield to elite name plates; large event words push plates instead.
	if not obscures and font_size < PLATE_YIELD_FONT_SIZE and covers_rule_text(screen_rect, Enemy.elite_plate_rects()):
		obscures = true
	# R52: a later lift (past the item row, out of the right column) must not
	# set the words back on a member.
	if not obscures and not CLARITY.r50_layout and CLARITY.hits_bodies(backing_screen_rect(), CLARITY.body_screen_rects(self)):
		body_hides += 1
		obscures = true
	value_label.visible = not obscures
	_refresh_backing()
	# R12: large event words (擊破, 破甲) reserve their area so elite plates move
	# aside instead of being written over; small numbers do not, so plates stay put.
	if value_label.visible and font_size >= PLATE_YIELD_FONT_SIZE:
		Enemy.reserve_label_area(screen_rect, self)


# R53: while an attack wave is warned or active (focus_dim), plain numbers on
# enemies step back by not showing; critical hits, the squad's own damage
# (priority) and event words stay.
func focus_hidden() -> bool:
	return focus_dim and prefix == "" and has_numeric_value and not priority


static func on_screen(center: Vector2, view: Vector2) -> bool:
	return Rect2(Vector2.ZERO, view).has_point(center)


static func in_top_band(text_rect: Rect2, zones: Dictionary) -> bool:
	var bottom := 0.0
	for key in ["stats", "score", "pause", "mission"]:
		bottom = maxf(bottom, (zones[key] as Rect2).end.y)
	return text_rect.position.y < bottom


static func clamp_to_screen(center: Vector2, half_extent: Vector2, view: Vector2) -> Vector2:
	return Vector2(clampf(center.x, half_extent.x, maxf(half_extent.x, view.x - half_extent.x)), clampf(center.y, half_extent.y, maxf(half_extent.y, view.y - half_extent.y)))


static func covers_rule_text(screen_rect: Rect2, areas: Array[Rect2]) -> bool:
	for area in areas:
		if screen_rect.intersects(area):
			return true
	return false


static func lift_above_hud(text_rect: Rect2) -> float:
	var lift := 0.0
	for blocker in hud_blockers:
		if text_rect.intersects(blocker.grow(4.0)):
			lift = maxf(lift, text_rect.end.y - blocker.position.y + 16.0)
	return lift

static func blocked_by_hud(text_rect: Rect2) -> bool:
	for blocker in hud_blockers:
		if text_rect.intersects(blocker.grow(4.0)):
			return true
	return false


func _set_value(value: Variant) -> void:
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		has_numeric_value = true
		numeric_total = float(value)
		text_value = prefix + str(int(round(numeric_total)))
	else:
		has_numeric_value = false
		numeric_total = 0.0
		text_value = str(value)


static func _create_visual_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 432149
	return rng


func _ensure_labels() -> void:
	if is_instance_valid(value_label):
		return
	value_label = get_node_or_null("ValueLabel") as Label
	if value_label == null:
		value_label = Label.new()
		value_label.name = "ValueLabel"
		add_child(value_label)

	# One Label's native dark outline carries contrast. A second copied text
	# Label previously doubled layout/theme notifications for every merged hit.
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_as_relative = false
	z_index = 180
	value_label.z_as_relative = true
	value_label.z_index = 1
	value_label.add_theme_color_override("font_outline_color", Color(0.015, 0.025, 0.045, 1.0))
	_apply_label_font_size()


func _apply_label_font_size() -> void:
	if value_label == null:
		return
	if applied_font_size != font_size:
		value_label.add_theme_font_size_override("font_size", font_size)
		# R41: large event words (擊破・name) get a thick outline so arrows and
		# grass behind them do not cut through the letters.
		value_label.add_theme_constant_override("outline_size", 9 if font_size >= 32 else (3 if font_size > 20 else 2))
		applied_font_size = font_size
		label_layout_updates += 1
	var text_width := maxf(128.0, float(text_value.length()) * float(font_size) * 0.65)
	var label_size := Vector2(minf(420.0, text_width), 42.0) if font_size > 20 else Vector2(72.0, 28.0)
	if applied_label_size != label_size:
		value_label.size = label_size
		value_label.position = -label_size * 0.5
		applied_label_size = label_size
		label_layout_updates += 1


func _update_labels() -> void:
	_ensure_labels()
	if value_label.text != text_value:
		value_label.text = text_value
	value_label.modulate = Color(number_color.r, number_color.g, number_color.b, 1.0)
	_apply_label_font_size()


func _update_alpha() -> void:
	# R53: opaque words. Full strength for the whole life and gone over the
	# last CLARITY.WORD_EXIT_SECONDS (R52 faded from 42 % of the life and dimmed
	# plain numbers to FOCUS_DIM_ALPHA during a wave; both left grey half-read
	# words). While a wave is up (focus_dim) plain numbers stand down instead:
	# they are not shown at all (see focus_hidden).
	var alpha: float = CLARITY.word_alpha(lifetime - age)
	if absf(alpha - applied_alpha) > 0.001:
		applied_alpha = alpha
		alpha_updates += 1
		modulate = Color(1.0, 1.0, 1.0, alpha)


func _set_labels_visible(value: bool) -> void:
	if shadow_label != null:
		shadow_label.visible = value
	if value_label != null:
		value_label.visible = value
	_refresh_backing()


# R52: the words' extent (local units), from the label's own font and size.
func _measure_backing() -> void:
	if value_label == null:
		return
	if backing_text == value_label.text and backing_font_size == font_size:
		return
	backing_text = value_label.text
	backing_font_size = font_size
	var font := value_label.get_theme_font("font")
	var outline := float(value_label.get_theme_constant("outline_size"))
	var width := font.get_string_size(backing_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font != null else float(backing_text.length()) * float(font_size) * 0.65
	var height := font.get_height(font_size) if font != null else float(font_size) * 1.3
	backing_size = Vector2(width + outline, height * 0.86 + outline * 0.5) + BACKING_PAD * 2.0
	queue_redraw()


# The pill in viewport pixels, where it is drawn now.
func backing_screen_rect() -> Rect2:
	_measure_backing()
	if not is_inside_tree():
		return Rect2(global_position - backing_size * 0.5, backing_size)
	return get_viewport().get_canvas_transform() * get_global_transform() * Rect2(-backing_size * 0.5, backing_size)


func _refresh_backing() -> void:
	if value_label == null:
		return
	_measure_backing()
	var shown := value_label.visible and is_active
	if backing_shown != shown:
		backing_shown = shown
		queue_redraw()
	if CLARITY.recording and is_inside_tree():
		CLARITY.begin_covers(self)
		if shown:
			CLARITY.rec_rect(self, Rect2(-backing_size * 0.5, backing_size), "number")


# The newer number steps upward until the pills no longer share a row.
# Setup does not call this, so a merge test still sees the spawn position.
func _separate_numbers() -> void:
	if not is_inside_tree() or not is_active or not has_numeric_value:
		return
	var mine := get_instance_id()
	var canvas := get_viewport().get_canvas_transform()
	for _step in range(4):
		var rect := backing_screen_rect()
		var moved := false
		for other in EntityFactory.active_damage_numbers:
			if other == self or not is_instance_valid(other) or other.get("is_active") != true:
				continue
			if int(other.get_instance_id()) >= mine:
				continue
			if not other.has_method("backing_screen_rect"):
				continue
			var theirs: Rect2 = other.backing_screen_rect()
			var grown := theirs.grow(NUMBER_GAP)
			if not rect.intersects(grown):
				continue
			if absf(rect.get_center().x - theirs.get_center().x) > (rect.size.x + theirs.size.x) * 0.45:
				continue
			var overlap := minf(rect.end.y, grown.end.y) - maxf(rect.position.y, grown.position.y)
			if overlap <= 0.0:
				continue
			global_position += canvas.affine_inverse().basis_xform(Vector2(0.0, -(overlap + 1.0)))
			moved = true
			break
		if not moved:
			break

func _draw() -> void:
	if not backing_shown or backing_size == Vector2.ZERO:
		return
	var rect := Rect2(-backing_size * 0.5, backing_size)
	var tone := Color(BACKING_COLOR, BACKING_ALPHA_LARGE if font_size > 20 or prefix != "" or not has_numeric_value else BACKING_ALPHA_SMALL)
	# a pill with clipped corners: one centre rect and two inset bands
	draw_rect(Rect2(rect.position + Vector2(3.0, 0.0), Vector2(rect.size.x - 6.0, rect.size.y)), tone, true)
	draw_rect(Rect2(rect.position + Vector2(0.0, 3.0), Vector2(3.0, rect.size.y - 6.0)), tone, true)
	draw_rect(Rect2(Vector2(rect.end.x - 3.0, rect.position.y + 3.0), Vector2(3.0, rect.size.y - 6.0)), tone, true)


func get_render_debug_state() -> Dictionary:
	return {"label_nodes": 1 if is_instance_valid(value_label) else 0, "font_size": font_size, "alpha": applied_alpha, "pop_finished": pop_finished, "layout_updates": label_layout_updates, "process_updates": process_updates, "alpha_updates": alpha_updates, "scale_updates": scale_updates}
