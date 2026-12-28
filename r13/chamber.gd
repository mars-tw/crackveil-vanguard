extends Node2D
## 只在進密室時加入 HUD 的 CanvasLayer。選項、提示及返回鍵沿用呼叫端介面。
const Field := preload("res://r13/field.gd")
var icons := {}
var _items: Array = []

func show_room(field: RefCounted, font: Font, shadow: Texture2D) -> void:
	var info: Dictionary = field.secret.view()
	if info.status != "inside" or not icons.is_empty():
		return
	_items = info.props.duplicate()
	var bg: Texture2D = field.tex("room" + str(info.id).right(2))
	_image(bg, Vector2(640,364), Vector2(1416,940), Color(0.84,0.84,0.87))
	for i in _items.size():
		var id: String = _items[i]
		var point := Vector2(360+i*280,439-absf(i-1)*46)
		var texture: Texture2D = field.tex(id)
		var size := texture.get_size()
		size *= 158.0/maxf(size.x,size.y)
		if shadow:
			_image(shadow,point,Vector2(size.x*1.72,size.x*0.55),Color(0.01,0.009,0.025,0.94))
		icons[id] = _image(texture,point-size*Vector2(0,0.47),size,Color.WHITE)
		var label := Label.new()
		label.position = point + Vector2(-116,5)
		label.size = Vector2(232,42)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size",23)
		label.add_theme_color_override("font_color",Color("ffefd7"))
		label.add_theme_color_override("font_outline_color",Color("08101adc"))
		label.add_theme_constant_override("outline_size",5)
		label.text = Field.book[id].name
		add_child(label)
	refresh(info)

func _image(t: Texture2D, center: Vector2, span: Vector2, tint: Color) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = t
	s.scale = span / t.get_size()
	s.position = center
	s.self_modulate = tint
	add_child(s)
	return s

func refresh(info: Dictionary) -> void:
	for id in icons:
		icons[id].self_modulate = Color(0.40,0.48,0.51) if id in info.used else Color.WHITE

## point 用密室自己的局部座標。重排或縮放後先將觸控座標轉回本地。
func item_at(point: Vector2) -> String:
	for id in _items:
		var icon: Sprite2D = icons[id]
		var hit: Rect2 = icon.transform * icon.get_rect()
		if hit.grow(9).has_point(point):
			return id
	return ""

func close_room() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	icons.clear()
	_items.clear()
	hide()
