extends Node2D
## 讀取 2.0 既有逐格動作，腳底為錨點。每張圖按原時間表切格。
var book: Dictionary
var pages: Array[Texture2D] = []
var body := Sprite2D.new()
var action := ""
var elapsed := 0.0
var span := 1.0
var last := -1

func setup(kind:String, height:float) -> void:
	var base := "res://art/monsters/" + kind + "/"
	book = JSON.parse_string(FileAccess.get_file_as_string(base + "sheet.json"))
	for page in book.pages:
		pages.append(load(base + page))
	body.region_enabled = true
	body.centered = false
	body.region_filter_clip_enabled = true
	body.scale = Vector2.ONE * height / (float(book.ppm) * float(book.tall))
	add_child(body)
	pose("idle")

func pose(key:String, duration:=0.0) -> void:
	match key:
		"attack": key = "slam" if book.clips.has("slam") else "strike"
		"death": key = "down" if book.clips.has("down") else "death"
		"tell": key = "ready" if book.clips.has("ready") else "tell"
	if not book.clips.has(key): key = "idle"
	action = key
	var clip:Dictionary = book.clips[action]
	span = duration if duration > 0 else (float(clip.len) if clip.has("at") else float(clip.n)/float(clip.fps))
	elapsed = 0
	last = -1
	advance(0)

func advance(dt:float) -> void:
	elapsed += dt
	var clip:Dictionary = book.clips[action]
	var f := elapsed / span
	f = fmod(f,1.0) if clip.get("loop",false) else minf(f,0.99999)
	var i := int(f*int(clip.n))
	if clip.has("at"):
		i = 0
		while i+1 < clip.at.size() and float(clip.at[i+1]) <= f * float(clip.len):
			i += 1
	if i == last: return
	last = i
	var cell:Array = book.cells[action][0][i]
	body.texture = pages[int(cell[0])]
	body.region_rect = Rect2(cell[1],cell[2],cell[3],cell[4])
	body.position = -Vector2(cell[5],cell[6]) * body.scale
