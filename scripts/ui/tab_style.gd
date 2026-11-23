extends RefCounted

# R51: one look for page tabs (result, preparation, journal, world map
# chapters). The open tab is lit: gold rim, lighter fill, bright text. The
# others are dimmer but still pressable. An open tab is never drawn as
# disabled, which players read as "locked". Content margins and corner radius
# are kept from the button's current style so text room does not change.
const LIT_FILL := Color("2d4b5e")
const LIT_RIM := Color("ffdc82")
const LIT_TEXT := Color("fff4d6")
const DIM_FILL := Color("0e1b29")
const DIM_RIM := Color("3e5f70")
const DIM_TEXT := Color("9db2c0")
const DIM_HOVER_TEXT := Color("d5e3ec")

static func apply(button: Button, selected: bool) -> void:
	var base := button.get_theme_stylebox("normal")
	var margins := [6.0, 3.0, 6.0, 3.0]
	var radius := 6
	if base != null:
		margins = [base.get_margin(SIDE_LEFT), base.get_margin(SIDE_TOP), base.get_margin(SIDE_RIGHT), base.get_margin(SIDE_BOTTOM)]
	if base is StyleBoxFlat:
		radius = (base as StyleBoxFlat).corner_radius_top_left
	button.disabled = false
	button.modulate = Color.WHITE
	button.set_meta("tab_selected", selected)
	var fill := LIT_FILL if selected else DIM_FILL
	var rim := LIT_RIM if selected else DIM_RIM
	button.add_theme_stylebox_override("normal", _box(fill, rim, 2 if selected else 1, radius, margins))
	button.add_theme_stylebox_override("hover", _box(fill.lightened(0.08), LIT_RIM if selected else DIM_HOVER_TEXT, 2 if selected else 1, radius, margins))
	button.add_theme_stylebox_override("pressed", _box(LIT_FILL, LIT_RIM, 2, radius, margins))
	var focus := _box(Color(0, 0, 0, 0), Color(1, 1, 1, 0.55), 1, radius, margins)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	var text := LIT_TEXT if selected else DIM_TEXT
	for key in ["font_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(key, text)
	button.add_theme_color_override("font_hover_color", LIT_TEXT if selected else DIM_HOVER_TEXT)

static func _box(fill: Color, rim: Color, width: int, radius: int, margins: Array) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margins[0]
	style.content_margin_top = margins[1]
	style.content_margin_right = margins[2]
	style.content_margin_bottom = margins[3]
	return style
