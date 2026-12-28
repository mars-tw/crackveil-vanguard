extends RefCounted
## 所選頁面才 load，不把所有職業或賽季圖集放進 preload。
const ART := "res://r15/art/"
const GRID := {"vanguard":6, "storm":6, "necromancer":6, "impact":6, "ranks":4, "cloaks":2, "gems":7}
const ROWS := {"ranks":3, "cloaks":2, "gems":6}

static func tile(key: String, i: int = -1) -> Texture2D:
	var tex: Texture2D = load(ART + key + ".webp")
	if i < 0:
		return tex
	var cols: int = GRID[key]
	var rows: int = ROWS.get(key, 4)
	var rect := AtlasTexture.new()
	rect.atlas = tex
	var w := float(tex.get_width()) / cols
	var h := float(tex.get_height()) / rows
	var y := floori(float(i) / cols)
	rect.region = Rect2(i % cols * w, y * h, w, h)
	# 原稿的高階冠飾較長，不能按平均列高切。
	if key == "gems":
		var edges := [0, 118, 213, 324, 438, 554, 720]
		rect.region = Rect2(i % cols * w, edges[y], w, edges[y+1]-edges[y])
	elif key == "ranks":
		var edges := [0, 185, 366, 576]
		rect.region = Rect2(i % cols * w, edges[y], w, edges[y+1]-edges[y])
	elif key == "cloaks":
		rect.region = rect.region.grow_individual(0, -3, 0, -5)
	elif key == "impact":
		rect.region = rect.region.grow(-3)
	rect.filter_clip = true
	return rect

static func additive(n: CanvasItem) -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	n.material = mat

## 六張原畫顯示成形、爆發、碎散。戰鬥用一次，圖鑑可循環。
static func strike(parent: Node, where: Vector2, row: int, tint: Color, extent: float, repeat := false) -> AnimatedSprite2D:
	var seq := SpriteFrames.new()
	seq.set_animation_loop("default", repeat)
	seq.set_animation_speed("default", 8.0 if repeat else 15.0)
	for i in 6:
		seq.add_frame("default", tile("impact", row * 6 + i), 2.0 if i == 3 and repeat else 1.0)
	var fx := AnimatedSprite2D.new()
	fx.position = where
	fx.scale = Vector2.ONE * extent / 154.0
	fx.modulate = tint
	additive(fx)
	fx.sprite_frames = seq
	parent.add_child(fx)
	if not repeat:
		fx.animation_finished.connect(fx.queue_free)
	fx.play("default")
	return fx
