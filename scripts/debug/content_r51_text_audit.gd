extends RefCounted

# R51 A line: measures every visible text box (Label and Button text) under a
# screen. A box fails when its words do not fit their own box (cut by width,
# lines past the bottom, ellipsis), leave the viewport, are cut by a clipping
# parent, sit under an opaque control drawn later, cross another text box, or
# touch the corner seal of a framed panel. Scroll areas count as reachable.
# All measures are in layout (CSS) pixels, the units the screens lay out in.
const SEAL := 46.0
const SLACK := 1.0

var issues: Array[String] = []
var boxes := 0
var scrolled := 0

func audit(text_roots: Array, view: Vector2, context: String, occluder_roots: Array = []) -> void:
	var order := {}
	var texts: Array[Control] = []
	var occluders: Array[Control] = []
	var seals: Array[Dictionary] = []
	var counter := [0]
	var roots: Array = text_roots.duplicate()
	for extra in occluder_roots:
		if not roots.has(extra):
			roots.append(extra)
	for root in roots:
		_walk(root, _layer_of(root), order, counter)
	for node in order.keys():
		var control := node as Control
		if control == null or not control.is_visible_in_tree():
			continue
		var in_text_root := false
		for root in text_roots:
			if root == control or (root as Node).is_ancestor_of(control):
				in_text_root = true
		if in_text_root and _has_text(control):
			texts.append(control)
		if _is_opaque(control):
			occluders.append(control)
		if control is NinePatchRect and control.name == "RiftFrameOrnament" and str(control.get("kind")) == "panel":
			seals.append({"owner": control.get_parent(), "rects": _seal_rects(control.get_parent() as Control)})
	var screen := Rect2(Vector2.ZERO, view)
	var rects := {}
	for control in texts:
		boxes += 1
		var tag := "%s %s %s" % [context, control.name, _short(_text(control))]
		var fit := _fit_issue(control)
		if fit != "":
			issues.append(tag + " " + fit)
		# Only the part a player can see is checked against the screen and
		# the other boxes: a scroll area may hide the rest until scrolled.
		var shown := _visible_part(control, text_rect(control))
		if shown.get("cut", "") != "":
			issues.append(tag + " " + str(shown.cut))
		if bool(shown.get("scroll", false)):
			scrolled += 1
		var area: Rect2 = shown.rect
		rects[control] = area
		if area.size.x <= SLACK or area.size.y <= SLACK:
			continue
		if not screen.grow(SLACK).encloses(area):
			issues.append("%s leaves the viewport %s" % [tag, _box(area)])
		if control is Label and not _is_opaque(control):
			for seal in seals:
				var owner: Control = seal.owner
				if owner.is_ancestor_of(control):
					for corner: Rect2 in seal.rects:
						if _overlap(area, corner):
							issues.append("%s touches the corner seal of %s %s" % [tag, owner.name, _box(corner)])
		for other in occluders:
			if other == control or other.is_ancestor_of(control) or control.is_ancestor_of(other):
				continue
			if not _drawn_after(other, control, order):
				continue
			if _overlap(area, _visible_part(other, other.get_global_rect()).rect):
				issues.append("%s is under %s %s" % [tag, other.name, _box(other.get_global_rect())])
	for i in range(texts.size()):
		for j in range(i + 1, texts.size()):
			var a: Control = texts[i]
			var b: Control = texts[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			if _overlap(rects[a], rects[b]):
				issues.append("%s %s crosses %s %s/%s" % [context, a.name, b.name, _box(rects[a]), _box(rects[b])])

# R52 C line: every visible button under the roots can be seen whole. Outside
# a scroll area it lies inside the viewport and every clipping parent and no
# opaque control drawn later covers it; inside one it is no taller than the
# scroll area, so scrolling brings it whole into view.
var buttons := 0

func exposure(roots: Array, view: Vector2, context: String, occluder_roots: Array = []) -> void:
	var order := {}
	var counter := [0]
	var all_roots: Array = roots.duplicate()
	for extra in occluder_roots:
		if not all_roots.has(extra):
			all_roots.append(extra)
	for root in all_roots:
		_walk(root, _layer_of(root), order, counter)
	var occluders: Array[Control] = []
	for node in order.keys():
		var control := node as Control
		if control != null and control.is_visible_in_tree() and _is_opaque(control):
			occluders.append(control)
	var screen := Rect2(Vector2.ZERO, view)
	for root in roots:
		var found: Array = (root as Node).find_children("*", "Button", true, false)
		if root is Button:
			found.append(root)
		for node in found:
			var button := node as Button
			if button == null or not button.is_visible_in_tree():
				continue
			buttons += 1
			var rect := button.get_global_rect()
			var tag := "%s %s %s" % [context, button.name, _short(button.text)]
			var scroll := _scroll_of(button)
			if scroll != null:
				if rect.size.y > scroll.get_global_rect().size.y + SLACK:
					issues.append(tag + " button is taller than its scroll area")
				continue
			if not screen.grow(SLACK).encloses(rect):
				issues.append("%s button leaves the viewport %s" % [tag, _box(rect)])
			var parent := button.get_parent()
			while parent != null and parent is Control:
				if (parent as Control).clip_contents and not (parent as Control).get_global_rect().grow(SLACK).encloses(rect):
					issues.append("%s button is cut by %s" % [tag, parent.name])
					break
				parent = parent.get_parent()
			for other in occluders:
				if other == button or other.is_ancestor_of(button) or button.is_ancestor_of(other):
					continue
				if _drawn_after(other, button, order) and _overlap(rect, other.get_global_rect()):
					issues.append("%s button is under %s %s" % [tag, other.name, _box(other.get_global_rect())])

static func _scroll_of(control: Control) -> ScrollContainer:
	var parent := control.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			return parent as ScrollContainer
		parent = parent.get_parent()
	return null

func _walk(node: Node, layer: int, order: Dictionary, counter: Array) -> void:
	if node is CanvasLayer:
		layer = (node as CanvasLayer).layer
	if node is Window and node != node.get_tree().root:
		return
	order[node] = [layer, counter[0]]
	counter[0] += 1
	for child in node.get_children():
		_walk(child, layer, order, counter)

func _layer_of(node: Node) -> int:
	var probe := node
	while probe != null:
		if probe is CanvasLayer:
			return (probe as CanvasLayer).layer
		probe = probe.get_parent()
	return 0

func _drawn_after(a: Control, b: Control, order: Dictionary) -> bool:
	var first: Array = order.get(a, [0, 0])
	var second: Array = order.get(b, [0, 0])
	if first[0] != second[0]:
		return first[0] > second[0]
	return first[1] > second[1]

static func _text(control: Control) -> String:
	if control is Label:
		return (control as Label).text
	if control is Button:
		return (control as Button).text
	return ""

func _has_text(control: Control) -> bool:
	if control.modulate.a < 0.05 or control.self_modulate.a < 0.05:
		return false
	return not _text(control).strip_edges().is_empty()

func _is_opaque(control: Control) -> bool:
	if control.modulate.a < 0.5:
		return false
	if control is ColorRect:
		return (control as ColorRect).color.a >= 0.5
	var style: StyleBox = null
	if control is Button:
		style = control.get_theme_stylebox("disabled" if (control as Button).disabled else "normal")
	elif control is Label:
		style = control.get_theme_stylebox("normal")
	elif control is PanelContainer or control is Panel:
		style = control.get_theme_stylebox("panel")
	if style is StyleBoxFlat:
		return (style as StyleBoxFlat).draw_center and (style as StyleBoxFlat).bg_color.a >= 0.5
	return control is Button and style != null and not (style is StyleBoxEmpty)

static func _style(control: Control) -> StyleBox:
	if control is Button:
		return control.get_theme_stylebox("disabled" if (control as Button).disabled else "normal")
	return control.get_theme_stylebox("normal")

static func _content(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	var style := _style(control)
	if style == null:
		return rect
	return Rect2(rect.position + Vector2(style.get_margin(SIDE_LEFT), style.get_margin(SIDE_TOP)), rect.size - style.get_minimum_size())

static func _break_flags(mode: int) -> int:
	if mode == TextServer.AUTOWRAP_ARBITRARY:
		return TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND
	if mode == TextServer.AUTOWRAP_WORD:
		return TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	if mode == TextServer.AUTOWRAP_WORD_SMART:
		return TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	return TextServer.BREAK_MANDATORY

# The words as drawn: width of the widest line and the height of every line.
static func text_size(control: Control) -> Vector2:
	var font := control.get_theme_font("font")
	var font_size := control.get_theme_font_size("font_size")
	var text := _text(control)
	var wrap := int(control.get("autowrap_mode"))
	var width := _content(control).size.x if wrap != TextServer.AUTOWRAP_OFF else -1.0
	var size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1, _break_flags(wrap))
	var spacing := float(control.get_theme_constant("line_spacing"))
	var lines := maxi(1, ceili(size.y / maxf(1.0, font.get_height(font_size)) - 0.01))
	# A wrapping Label counts its own lines: its adaptive wrap may break CJK
	# anywhere, which the Web build's text server does not do for this
	# measuring call (it reported one unbroken CJK line as too wide).
	if control is Label and wrap != TextServer.AUTOWRAP_OFF and control.is_inside_tree():
		lines = maxi(1, (control as Label).get_line_count())
		size.x = minf(size.x, width)
	size.y = lines * font.get_height(font_size) + maxi(0, lines - 1) * spacing
	return size

static func text_rect(control: Control) -> Rect2:
	var box := _content(control)
	var size := text_size(control)
	var x := box.position.x
	var align := int(control.get("horizontal_alignment")) if control is Label else int((control as Button).alignment)
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x += (box.size.x - size.x) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x += box.size.x - size.x
	var y := box.position.y
	var valign := int(control.get("vertical_alignment")) if control is Label else VERTICAL_ALIGNMENT_CENTER
	if valign == VERTICAL_ALIGNMENT_CENTER:
		y += (box.size.y - size.y) * 0.5
	elif valign == VERTICAL_ALIGNMENT_BOTTOM:
		y += box.size.y - size.y
	return Rect2(Vector2(x, y), size)

func _fit_issue(control: Control) -> String:
	var box := _content(control)
	var size := text_size(control)
	if size.x > box.size.x + SLACK:
		return "is %.1f wide in a %.1f box" % [size.x, box.size.x]
	if size.y > box.size.y + SLACK:
		return "is %.1f tall in a %.1f box" % [size.y, box.size.y]
	if control is Label:
		var label := control as Label
		if label.get_line_count() > label.get_visible_line_count() and label.max_lines_visible < 0:
			return "shows %d of %d lines" % [label.get_visible_line_count(), label.get_line_count()]
	return ""

# The text rectangle cut down to every clipping parent. A parent that clips
# without scrolling is a cut; a ScrollContainer keeps the rest reachable.
func _visible_part(control: Control, area: Rect2) -> Dictionary:
	var result := {"rect": area, "scroll": false, "cut": ""}
	var parent := control.get_parent()
	while parent != null and parent is Control:
		var holder := parent as Control
		var frame := holder.get_global_rect()
		if holder is ScrollContainer:
			if not frame.grow(SLACK).encloses(result.rect):
				result.scroll = true
			result.rect = (result.rect as Rect2).intersection(frame)
		elif holder.clip_contents:
			if result.cut == "" and not frame.grow(SLACK).encloses(result.rect):
				result.cut = "is cut by %s %s" % [holder.name, _box(frame)]
			result.rect = (result.rect as Rect2).intersection(frame)
		parent = parent.get_parent()
	return result

static func _seal_rects(panel: Control) -> Array[Rect2]:
	var rect := panel.get_global_rect()
	var size := Vector2(SEAL, SEAL)
	return [Rect2(rect.position, size), Rect2(Vector2(rect.end.x - SEAL, rect.position.y), size), Rect2(Vector2(rect.position.x, rect.end.y - SEAL), size), Rect2(rect.end - size, size)]

static func _overlap(a: Rect2, b: Rect2) -> bool:
	var cut := a.intersection(b)
	return cut.size.x > SLACK and cut.size.y > SLACK

static func _box(rect: Rect2) -> String:
	return "[%.0f,%.0f %.0fx%.0f]" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

static func _short(text: String) -> String:
	var line := text.replace("\n", "/")
	return "「%s」" % (line.substr(0, 18) + ("…" if line.length() > 18 else ""))
