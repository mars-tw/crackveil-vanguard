extends RefCounted
## 觸控座標與素材共用同一個換算。所有框、線、圖示都是專案的點陣原畫。
const ART := preload("res://r15/atlas.gd")
const GOLD := Color("ffd587")
const MINT := Color("9cffdc")
const INK := Color("0a101c")
const WHITE := Color("fff3da")
const FONT := "res://r25/type.ttf"
var font: Font
var base: Control
var unit := 1.0
var offset := Vector2.ZERO
var textures := {}

func _init(host: Control) -> void:
	base = host
	font = load(FONT)

func image(key: String) -> Texture2D:
	if not textures.has(key):
		textures[key] = load(key) if key.begins_with("res://") else ART.tile(key)
	return textures[key]

func icon(n: Dictionary) -> Texture2D:
	if not textures.has(n.id):
		if n.kind == "skill":
			textures[n.id] = ART.tile(n.job,n.index)
		else:
			var tile := AtlasTexture.new()
			tile.atlas = image("res://r25/sigils.webp")
			tile.region = Rect2(int(n.index)%3*192,0 if n.kind=="passive" else 180,
				192,180 if n.kind=="passive" else 204)
			tile.filter_clip = true
			textures[n.id] = tile
	return textures[n.id]

func px(area: Rect2) -> Rect2:
	return Rect2(offset+area.position*unit,area.size*unit)

func place(node: Control, area: Rect2) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bounds := px(area)
	node.position = bounds.position
	node.size = bounds.size
	base.add_child(node)

func pic(tex: Texture2D, area: Rect2, tint := Color.WHITE) -> TextureRect:
	var node := TextureRect.new()
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.texture = tex
	node.modulate = tint
	place(node,area)
	return node

func words(value: String, area: Rect2, points: float, tone := WHITE, wrap := false) -> Label:
	var l := Label.new()
	l.text = value
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if wrap else HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",maxi(12,roundi(points*unit)))
	l.add_theme_color_override("font_color",tone)
	l.add_theme_color_override("font_outline_color",INK)
	l.add_theme_constant_override("outline_size",maxi(2,roundi(2.8*unit)))
	# 量畫面真正會顯示的譯文。Label 保留原文，切換語系時由 Godot 翻譯。
	var display := L67.show_word(value)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing",maxi(1,roundi(1.5*unit)))
		# Use the actual shaped text to fit long descriptions on compact phones.
		var px_size := l.get_theme_font_size("font_size")
		var limit := area.size * unit
		var gap := l.get_theme_constant("line_spacing")
		while px_size > maxi(12,roundi(10.0*unit)):
			var measured := font.get_multiline_string_size(display,HORIZONTAL_ALIGNMENT_LEFT,limit.x,px_size,-1,TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
			var lines := maxi(1,roundi(measured.y/font.get_height(px_size)))
			if measured.y + gap*(lines-1) <= limit.y:
				break
			px_size -= 1
		l.add_theme_font_size_override("font_size",px_size)
	elif not display.is_empty():
		l.add_theme_font_size_override("font_size",fit_line(display,area.size.x*unit,l.get_theme_font_size("font_size")))
	place(l,area)
	return l

func fit_line(display:String,width:float,preferred:int)->int:
	var px:=maxi(12,preferred)
	while px>12 and font.get_string_size(display,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		px-=1
	return px

func button(title: String, bounds: Rect2, lit: bool, points := 14.0) -> void:
	pic(image("on" if lit else "off"),bounds.grow(-1))
	words(title,bounds,points,GOLD if lit else WHITE)

