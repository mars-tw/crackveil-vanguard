extends Node2D

## 以腳底為原點。每個詞綴共用一張四格 WebP，粒子在啟用時建好，戰鬥中重用。
const ART := preload("res://scripts/room/art.gd")
const BASE := "res://art/affixes/r11/"
const IDS := {
	"冰封": "frost", "雷環": "storm", "分裂": "split", "吸血": "leech",
	"隱形": "veil", "熔岩": "lava", "護盾": "shield", "瞬移": "blink",
	"毒雲": "poison", "狂暴": "rage", "連結": "link", "鏡像": "mirror",
}
# 粒子數及一輪秒數。連結會依距離使用其中一部分。
const PROFILE := {
	"frost": [3, 1.68], "storm": [4, 0.72], "split": [2, 1.85],
	"leech": [3, 1.16], "veil": [3, 2.10], "lava": [3, 1.38],
	"shield": [2, 2.12], "blink": [2, 1.44], "poison": [3, 2.52],
	"rage": [2, 0.94], "link": [8, 0.84], "mirror": [2, 1.76],
}
const FLASH_TIME := 0.48
var kind := ""
var _sprites: Array[Sprite2D] = []
var _elapsed := 0.0
var _flash := FLASH_TIME

func configure(id: String) -> bool:
	var key: String = IDS.get(id, id)
	if not PROFILE.has(key):
		return false
	if key == kind:
		return true
	var strip: Texture2D = ART.tex(BASE + key + ".webp")
	if strip == null:
		return false
	clear()
	kind = key
	for i in int(PROFILE[kind][0]):
		var sprite := Sprite2D.new()
		sprite.texture = strip
		sprite.hframes = 4
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.visible = false
		add_child(sprite)
		_sprites.append(sprite)
	return true

func clear() -> void:
	for sprite in _sprites:
		sprite.free()
	_sprites.clear()
	kind = ""
	_elapsed = 0.0
	_flash = FLASH_TIME

## 在碎盾、吸取、瞬移或其他詞綴真正發動時呼叫。護盾閒置時只亮起，不顯示破碎。
func pulse() -> void:
	_flash = 0.0

## 回傳本體應乘上的透明度。隱形仍保留起手警示，不更動原有凍傷色或死亡淡出。
## peer 是目標胸口在本節點下的局部座標，未配對時只留一截鎖鏈。
func tick(dt: float, height_px: float, tell := false, fade := 1.0, peer := Vector2.INF) -> float:
	if kind.is_empty():
		return 1.0
	var cycle: float = PROFILE[kind][1]
	_elapsed = fposmod(_elapsed + maxf(dt, 0.0), cycle)
	_flash = minf(_flash + maxf(dt, 0.0), FLASH_TIME)
	var h := clampf(height_px, 36.0, 138.0)
	var active := _flash < FLASH_TIME
	var time := _flash / FLASH_TIME if active else _elapsed / cycle
	var opacity := clampf(fade, 0.0, 1.0) * (0.48 if tell else 1.0)
	for i in _sprites.size():
		var sprite := _sprites[i]
		var p := time if active else fposmod(time + float(i) / _sprites.size(), 1.0)
		var side := -1.0 if (i % 2) == 0 else 1.0
		var at := Vector2.ZERO
		var diameter := 0.50
		var angle := 0.0
		var frame := mini(int(p * 4.0), 3)
		var alpha := 1.0
		var stretch_x := 1.0
		match kind:
			"frost":
				at = Vector2((i - 1) * 0.41, -0.09 if i == 1 else -0.14)
				diameter = 0.45 if i == 1 else 0.62
				angle = (i - 1) * 0.34
			"storm":
				# 四束各自分岔的雷，左右兩束沿腳邊向後收。沒有圓形底圖。
				at = [Vector2(-0.53,-0.27), Vector2(0.53,-0.27), Vector2(0,-0.07), Vector2(0,-0.49)][i]
				angle = side * 0.98 if i < 2 else 0.0
				diameter = 0.64 if i < 2 else 0.96
				sprite.z_index = -1 if i == 3 else 0
				alpha = 0.90 if frame < 3 else 0.62
			"split":
				at = Vector2(side * (0.44 + p * 0.15), -0.48 - p * 0.12)
				angle = side * 0.13
				diameter = 0.48
			"leech":
				at = Vector2(side * lerpf(0.68, 0.22, p), lerpf(-0.04, -0.72, p))
				if i == 2:
					at = Vector2(-0.13, lerpf(-0.01, -0.39, p))
				diameter = 0.44
				angle = side * -0.38
			"veil":
				at = Vector2((i - 1) * 0.32, -0.26 - p * 0.58)
				diameter = 0.86
				alpha = 0.67
			"lava":
				at = Vector2((i - 1) * 0.43, -0.07 if i == 1 else -0.12)
				diameter = 0.49
			"shield":
				at = Vector2(side * 0.42, -0.42)
				diameter = 0.56
				angle = side * 0.19
				if not active:
					frame = 1 if p > 0.70 else 0
			"blink":
				at = Vector2(side * (0.45 + 0.11 * p), -0.50)
				diameter = 1.07
				stretch_x = 0.46
				alpha = 0.90
			"poison":
				at = Vector2((i - 1) * 0.40, -0.03 - p * 0.33)
				diameter = 0.77
				alpha = 0.68
			"rage":
				at = Vector2(side * 0.40, -0.75 - p * 0.15)
				diameter = 0.65
				sprite.flip_h = i == 0
			"link":
				var start := Vector2(0.0, -0.48)
				var span := peer / h - start if peer.is_finite() else Vector2.ZERO
				var n := clampi(ceili(span.length() / 0.65), 1, _sprites.size())
				if i >= n:
					sprite.visible = false
					continue
				if span.length() >= 0.35:
					at = start + span * ((float(i) + 0.5) / n)
					angle = span.angle()
					diameter = 0.56
					stretch_x = span.length() / n * 1.1 / diameter
				else:
					at = Vector2(0.39, -0.73)
					diameter = 0.62
					angle = -0.4
				frame = posmod(int(time * 4.0) - i, 4)
			"mirror":
				at = Vector2(side * (0.54 - absf(p - 0.5) * 0.22), -0.63)
				diameter = 0.62
				sprite.flip_h = i == 0
				angle = side * 0.14
		sprite.frame = frame
		sprite.position = at * h
		sprite.scale = Vector2(stretch_x, 1.0) * (diameter * h / sprite.texture.get_height())
		sprite.rotation = angle
		sprite.self_modulate.a = opacity * alpha
		sprite.visible = opacity > 0.0
	if kind == "veil" and not tell and fade >= 0.99:
		return lerpf(0.28, 0.56, absf(time - 0.5) * 2.0)
	return 1.0
