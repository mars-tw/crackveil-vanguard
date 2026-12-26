extends Node2D
## 死靈法師的守靈。外觀是逐格手繪圖（assets/art/r111/veil_spirits.webp），掛在守靈的動畫節點底下，
## 負責換上圖集、墊影子、現身時的幽火。出招節奏不變：攻擊六格、每秒 12 格，第三格（索引 2）命中。
const SHEET_PATH := "res://assets/art/r111/veil_spirits.webp"
const FIELD := preload("res://scripts/services/field_art.gd")
const GLOW := preload("res://assets/art/radial_glow.png")
const COLORS := ["76f6ce", "a2bdff", "fed579", "cd9bff", "84f2ff"]
## 順序：守塚刀衛、提燈巫、棺盾重衛、鴉羽術者、冥將。圖上腳底在格子的 (128, 236)。
const SCALES := [0.52, 0.52, 0.52, 0.52, 0.60]
const HIT_POINTS := [Vector2(218, 186), Vector2(206, 140), Vector2(196, 146), Vector2(214, 108), Vector2(226, 176)]
const CELL := 256
const COLUMNS := 10
const FOOT := 236.0
## 每隻佔兩列：待機 4、走路 6；攻擊 6、現身 3。
const POSES := {"idle": [0, 4, 4.0], "walk": [4, 6, 8.0], "attack": [10, 6, 12.0], "rise": [16, 3, 8.0]}
const RISE_SECONDS := 0.7
static var _frames_cache: Dictionary = {}
var index := 0
var actor: AnimatedSprite2D
var birth := 0.0
var tint := Color.WHITE


static func frames_for(look: int) -> SpriteFrames:
	if _frames_cache.has(look):
		return _frames_cache[look]
	var atlas := load(SHEET_PATH) as Texture2D
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for state in POSES:
		var row: Array = POSES[state]
		frames.add_animation(state)
		frames.set_animation_loop(state, state in ["idle", "walk"])
		frames.set_animation_speed(state, row[2])
		for i in int(row[1]):
			var cell: int = look * COLUMNS * 2 + int(row[0]) + i
			var tex := AtlasTexture.new()
			tex.atlas = atlas
			tex.region = Rect2((cell % COLUMNS) * CELL, (cell / COLUMNS) * CELL, CELL, CELL)
			tex.filter_clip = true
			frames.add_frame(state, tex)
	_frames_cache[look] = frames
	return frames


## ground 是守靈原點到腳底的距離（世界單位）。
func bind(unit: AnimatedSprite2D, i: int, ground := 26.0) -> void:
	actor = unit
	index = i
	tint = Color(COLORS[i])
	unit.sprite_frames = frames_for(i)
	unit.scale = Vector2.ONE * float(SCALES[i])
	unit.offset = Vector2(0, CELL * 0.5 - FOOT + ground / unit.scale.y)
	unit.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	unit.add_child(self)
	show_behind_parent = true
	position = Vector2(0, ground / unit.scale.y)
	scale = Vector2.ONE / unit.scale


## 出招點：第三格手上或武器的位置，畫幽火從這裡飛出去。
func hit_point() -> Vector2:
	var at: Vector2 = HIT_POINTS[index] - Vector2(CELL * 0.5, FOOT)
	if actor.flip_h:
		at.x = -at.x
	return global_position + at * actor.scale.y


func _process(delta: float) -> void:
	birth += delta
	queue_redraw()


func _draw() -> void:
	FIELD.shadow(self, Vector2(0, -2), 104.0 if index != 4 else 124.0, 1.35)
	# 腳邊一圈幽火，剛現身時燒得高，之後只剩貼地的微光。
	var rising := clampf(1.0 - birth / RISE_SECONDS, 0.0, 1.0)
	var glow := Color(tint, 0.20 + 0.45 * rising)
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.36))
	draw_texture_rect(GLOW, Rect2(-58, -58, 116, 116), false, glow)
	draw_set_transform(Vector2.ZERO)
