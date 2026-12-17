extends Control

signal action(key: String)
const BOOK := preload("res://scripts/services/path_mastery.gd")
const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const TITLES := ["先鋒隊長", "死靈法師", "雷鳴術士"]
var badges: Array[Button] = []
var art: Array[TextureRect] = []
var labels: Array[Label] = []
var skills: Button
var sets: Button
var selected := -1


func _ready() -> void:
	name = "LandscapeRoster"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_meta(MOBILE.META_KEEP_OWN_SIZES, true)
	for i in 3:
		var card := _action("role_" + str(BOOK.ROLES[i]))
		card.clip_contents = true
		card.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var avatar := TextureRect.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = BOOK.ART
		atlas.region = Rect2(i * 512 + 4, 0, 504, 950)
		avatar.texture = atlas
		avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		avatar.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(avatar)
		art.append(avatar)
		var plate := Label.new()
		plate.mouse_filter = MOUSE_FILTER_IGNORE
		plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card.add_child(plate)
		labels.append(plate)
		badges.append(card)
	skills = _action("skills")
	sets = _action("legends")
	refresh()


func _action(key: String) -> Button:
	var b := Button.new()
	b.set_meta(MOBILE.META_KEEP_OWN_SIZES, true)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.pressed.connect(func(): action.emit(key))
	b.add_theme_stylebox_override("normal", _style(Color("102337"), Color("678bb4")))
	b.add_theme_stylebox_override("pressed", _style(Color("28535f"), Color("fce2a8")))
	b.add_theme_stylebox_override("hover", _style(Color("234560"), Color("7fffe1")))
	add_child(b)
	return b


func _style(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	return box


func refresh() -> void:
	var role: String = MetaProgress.captain_path
	var data: Dictionary = MetaProgress.mastery
	var rank: Array = data.ranks.get(role, [0, 0])
	skills.text = "技能樹　%d 點" % (BOOK.points(data.pieces) - int(rank[0]) - int(rank[1]))
	sets.text = "套裝　%d / 10" % data.pieces.size()
	var choice := BOOK.ROLES.find(role)
	if selected == choice:
		return
	selected = choice
	for i in 3:
		var used := i == selected
		art[i].modulate = Color.WHITE if used else Color("acb6c7")
		labels[i].text = TITLES[i]
		labels[i].add_theme_color_override("font_color", Color("152137") if used else Color.WHITE)
		labels[i].add_theme_stylebox_override("normal", _style(Color("ffd78f") if used else Color("102337ea"), Color("fcd591") if used else Color("557292")))
		badges[i].add_theme_stylebox_override("normal", _style(Color("061527"), Color("ffe3a1") if used else Color("4a6982")))


func arrange(area: Rect2) -> void:
	position = area.position
	size = area.size
	var w := floorf((size.x-12)/3)
	var action_h := clampf(size.y * 0.15, 46, 64)
	var h := size.y - action_h - 8
	var font := clampi(int(w/7.5), 12, 19)
	for i in 3:
		badges[i].position = Vector2(i * (w+6), 0)
		badges[i].size = Vector2(w, h)
		art[i].position = Vector2(3, 3)
		art[i].size = Vector2(w-6, h-6)
		labels[i].position = Vector2(2, h-40)
		labels[i].size = Vector2(w-4, 38)
		labels[i].add_theme_font_size_override("font_size",font)
	var width := (size.x - 8)/2
	for i in 2:
		var b: Button = [skills,sets][i]
		b.position = Vector2(i*(width+8), size.y-action_h)
		b.size = Vector2(width,action_h)
		b.add_theme_font_size_override("font_size",font)
	refresh()
