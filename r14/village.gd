extends CanvasLayer

signal closed
signal changed(gold_delta: int)
signal service_requested(key: String)
signal movie_finished(key: String, skipped: bool)

const GOLD := Color("ffda91")
const PAPER := Color("f7ead5")
const ICE := Color("a3dfeb")
const SIZE := Vector2(1280, 720)
const TITLES := {"chapters":"手記", "bosses":"首領", "bestiary":"怪物", "legends":"村裡的傳說"}
const STATUS := {"locked":"未開放", "available":"可接", "active":"進行中", "ready":"交付", "done":"已領"}
var tale: RefCounted
var jobs: RefCounted
var routes := {}
var page: Control
var view: Control
var scenic: TextureRect
var font: Font
var heading: Font
var _people := []
var _leave: Callable
var _phase := -1
var _elapsed := 0.0
var _safe := Vector2.ZERO
var _turn := 0
var _showing := ""
var _film_return: Callable
var _clock := 0.0
var _auto := false
var _index := 0
var _board_day := 0
var _next: Callable
var _pending: Array[String] = []
var _prefix := "res://"
var _skin := {}
var _light := {}
func _lamplight(amount: float) -> ShaderMaterial:
	if not _light.has(amount):
		var material := ShaderMaterial.new()
		material.shader = preload("res://r14/lamplight.gdshader")
		material.set_shader_parameter("bounce",amount)
		_light[amount] = material
	return _light[amount]


func setup(chronicle: RefCounted, services := {}, margin := Vector2.ZERO, asset_root := "res://") -> void:
	tale = chronicle
	jobs = tale.journal
	routes = services
	_safe = margin
	_skin.clear()
	_prefix = asset_root
	if not is_node_ready():
		return
	_fonts()
	_layout()

func _ready() -> void:
	layer = 16
	page = Control.new()
	view = Control.new()
	scenic = TextureRect.new()
	visible = false
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.add_child(scenic)
	scenic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scenic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scenic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scenic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.add_child(page)
	page.size = SIZE
	get_viewport().size_changed.connect(_layout)
	_layout()
	if tale != null:
		_fonts()

func _fonts() -> void:
	var patch_path := "res://r14/fonts/village_tc.ttf"
	var extra: Font
	if ResourceLoader.exists(patch_path):
		extra = load(patch_path)
	else:
		var raw := FontFile.new()
		raw.load_dynamic_font(patch_path)
		extra = raw
	font = _with_extra(_font("sans"),extra)
	heading = _with_extra(_font("serif"),extra)

func _with_extra(base: Font, extra: Font) -> Font:
	var f := FontVariation.new()
	f.base_font = base
	f.fallbacks = [extra]
	return f

func _font(id: String) -> Font:
	var path := _prefix + "fonts/" + id + ".ttf"
	if _prefix == "res://":
		return load(path)
	var f := FontFile.new()
	f.load_dynamic_font(path)
	return f

func _layout() -> void:
	var space := get_viewport().get_visible_rect().size
	var usable := space - 2.0 * _safe
	var zoom := maxf(0.01, minf(usable.x / SIZE.x, usable.y / SIZE.y))
	page.scale = Vector2.ONE * zoom
	page.position = (space - SIZE * zoom) * 0.5

func _texture(path: String) -> Texture2D:
	if path.begins_with("res://") and ResourceLoader.exists(path):
		return load(path)

	if FileAccess.file_exists(path):
		var bitmap := Image.load_from_file(path)
		if bitmap != null:
			return ImageTexture.create_from_image(bitmap)
	return null

func _ui(key: String) -> Texture2D:
	if not _skin.has(key):
		_skin[key] = _texture(_prefix + "art/ui/" + key + ".png")
	return _skin[key]

func _reset(back: Callable) -> void:
	_turn += 1
	_leave = back
	_people.clear()
	_showing = ""
	_next = Callable()
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()

func _base(back: Callable, title := "") -> void:
	visible = true
	_reset(back)
	var now: int = tale.phase()
	if _phase != now or not scenic.texture:
		_phase = now
		scenic.texture = _texture(tale.village.phases[now].background)
	scenic.self_modulate = Color(0.33, 0.33, 0.38)
	_image(scenic.texture, Rect2(-20,-128,1320,976))
	if not title.is_empty():
		_plate(Rect2(50,84,1180,604))
		_label(title, Rect2(224,8,832,70),36,GOLD,true,true)
	_button("返回",Rect2(36,14,162,62),back)

func _image(tex: Texture2D, box: Rect2) -> TextureRect:
	var item := TextureRect.new()
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.texture = tex
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.position = box.position
	item.size = box.size
	page.add_child(item)
	return item

func _plate(area: Rect2) -> void:
	var n := NinePatchRect.new()
	n.texture = _ui("panel")
	for side in 4:
		n.set_patch_margin(side, 50)
	n.position = area.position
	n.size = area.size * 2.0
	n.scale = Vector2.ONE * 0.5
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(n)

func _label(txt: String, box: Rect2, px: int, tone := PAPER, center := true, title := false) -> Label:
	var obj := Label.new()
	obj.add_theme_font_override("font", heading if title else font)
	obj.add_theme_font_size_override("font_size", px)
	obj.add_theme_color_override("font_color",tone)
	obj.add_theme_color_override("font_outline_color",Color("141018"))
	obj.add_theme_constant_override("outline_size",5 if title else 3)
	obj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	obj.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj.position = box.position
	obj.size = box.size
	obj.set_meta("area",box)
	obj.text = txt
	page.add_child(obj)
	return obj

func _button(txt: String, box: Rect2, action: Callable, primary := false, px := 24) -> void:
	var b := TextureButton.new()
	var key := "btn_main" if primary else "btn_side"
	b.texture_normal = _ui(key)
	b.texture_pressed = _ui(key + "_down")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.position = box.position
	b.size = box.size
	b.focus_mode = Control.FOCUS_NONE
	b.accessibility_name = txt
	b.pressed.connect(_fire.bind(_turn,action))
	page.add_child(b)
	_label(txt,box.grow_individual(-10,-2,-10,-2),px,GOLD if primary else PAPER)

func _fire(token: int, callback: Callable) -> void:
	if token == _turn and callback.is_valid():
		callback.call()

func close() -> void:
	_reset(Callable())
	visible = false
	scenic.texture = null
	_phase = -1
	_skin.clear()
	closed.emit()

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and _leave.is_valid():
		get_viewport().set_input_as_handled()
		_leave.call()

func open() -> void:
	visible = true
	jobs.refresh(tale.cleared)
	_base(close)
	var data: Dictionary = tale.village
	var phase: Dictionary = data.phases[_phase]
	_label(phase.name,Rect2(226,6,828,62),40,GOLD,true,true)
	_label(data.epilogue if tale.cleared == 10 else phase.notice,Rect2(210,68,860,46),23)
	for p in tale.crowd():
		if ResourceLoader.exists(p.idle) or FileAccess.file_exists(p.idle):
			_stand(p)
	_button("今日委託",Rect2(76,624,248,76),_daily,true,27)
	_button("村民名冊",Rect2(368,624,248,76),_roster,false,27)
	_button("旅途手記",Rect2(660,624,248,76),_library.bind("chapters",0),false,27)
	_button("怪物圖鑑",Rect2(952,624,248,76),_library.bind("bestiary",0),false,27)

func _stand(person: Dictionary) -> void:
	var anchor := Vector2(person.feet[0]-20,person.feet[1]-128)
	var pose := Sprite2D.new()
	pose.texture = _texture(person.idle)
	pose.material = _lamplight(0.60)
	pose.hframes = 4
	pose.vframes = 2
	pose.scale = Vector2.ONE * 0.61
	pose.position = anchor - Vector2(0,56)
	page.add_child(pose)
	_people.append([pose,person.timing, 0.27 * _people.size(), float(person.timing.reduce(func(a,b): return a+b))])
	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.accessibility_name = person.role + person.name
	hit.position = anchor - Vector2(47,112)
	hit.size = Vector2(94,139)
	hit.pressed.connect(_fire.bind(_turn,_talk.bind(person.id)))
	page.add_child(hit)
	_label(person.name, Rect2(anchor.x - 55,anchor.y - 6,110,34),21,GOLD)

func _process(delta: float) -> void:
	if not visible:
		return
	if not _showing.is_empty() and _auto:
		_clock -= delta
		if _clock <= 0.0:
			_next.call()
		return
	if _people.is_empty():
		return
	_elapsed = fmod(_elapsed + delta, 211.0)
	for track in _people:
		var timings: Array = track[1]
		var t := fmod((_elapsed + float(track[2])) * 1000.0, track[3])
		for i in timings.size():
			t -= float(timings[i])
			if t < 0:
				track[0].frame = i
				break

func _roster() -> void:
	_base(open, "村民名冊")
	_label("找人聊聊，也能順道打聽委託。", Rect2(134,126,1012,52),26)
	_names(248)

func _names(top: int) -> void:
	var people: Array = tale.crowd()
	for i in people.size():
		var p: Dictionary = people[i]
		var y := top + floori(i/5.0) * 142
		var x := 90 + i%5 * 222
		var role: String = p.role
		if p.id == "smith":
			role += "・炭叔"
		_label(role,Rect2(x,y-46,204,40),22,ICE)
		_button(p.name, Rect2(x,y,204,80),_talk.bind(p.id),false,28)

func _face(id: String, mood: int) -> void:
	var p: Dictionary = tale.people[id]
	var tex := _texture(p.faces)
	if tex == null:
		_label(p.role, Rect2(104,256,320,80),37,GOLD,true,true)
		_label(p.name, Rect2(104,326,320,86),42,PAPER,true,true)
		return
	var frame := AtlasTexture.new()
	frame.atlas = tex
	frame.region = Rect2(352*(mood%2),400*floori(mood/2.0),352,400)
	frame.filter_clip = true
	_image(frame,Rect2(92,166,352,400)).material = _lamplight(0.20)

func _talk(id: String) -> void:
	_pending = jobs.visit(id)
	if not _pending.is_empty():
		changed.emit(0)
	_chat(id)

func _chat(id: String) -> void:
	var p: Dictionary = tale.people[id]
	_base(open, p.role + "　" + p.name)
	if not _pending.is_empty():
		_face(id,3)
		_label(_pending.pop_front(),Rect2(478,164,646,206),30,PAPER,false)
		_button("繼續聊",Rect2(700,500,288,76),_chat.bind(id),true)
		return
	_face(id,1 if tale.cleared == 10 else 0)
	_label(p.catchphrase,Rect2(475,140,666,58),32,GOLD,false,true)
	_label(tale.greeting(id),Rect2(475,203,662,135),28,PAPER,false)
	_label(p.personality,Rect2(475,353,652,125),24,ICE,false)
	_button("看看委託",Rect2(465,523,288,84),_jobs.bind(id),true,27)
	if routes.has(p.service):
		_button(str(routes[p.service]),Rect2(790,523,288,84),_route.bind(p.service))
	else:
		_button("回廣場",Rect2(790,523,288,84),open)

func _route(key: String) -> void:
	close()
	service_requested.emit(key)

func _daily() -> void:
	_base(open, "今日委託")
	jobs.refresh(tale.cleared)
	_board_day = int(jobs.state.day)
	_label("每天換三張。過了午夜，還沒領的酬勞也會跟著換掉。",Rect2(126,122,1028,62),24,ICE)
	_cards(jobs.list_daily(),_daily)

func _jobs(id: String) -> void:
	_base(_chat.bind(id), tale.people[id].name + "的委託")
	_label("前一件交了差，後一件才會開放。",Rect2(120,122,1040,60),24,ICE)
	_cards(jobs.list_side(id),_jobs.bind(id))

func _cards(rows: Array, back: Callable) -> void:
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y := 206 + i*105
		if row.status == "locked":
			var rule := "先完成上一件委託"
			if tale.cleared < int(row.after):
				rule = "通過第 %d 關後再來" % int(row.after)
			_label("第 %d 件　　%s" % [i+1,rule],Rect2(145,y,816,84),24,ICE,false)
			continue
		_label(tale.people[row.npc].name+"　"+row.title,Rect2(139,y,764,46),27,GOLD,false,true)
		_label(row.goal+"　  %d / %d" % [row.progress,row.count],Rect2(139,y+44,780,44),23,PAPER,false)
		_button(STATUS[row.status],Rect2(920,y+4,206,78),_job.bind(row.id,back),row.status=="ready")

func _job(id: String, back: Callable) -> void:
	if not _day_ok(id):
		return
	var r: Dictionary = jobs.get_task(id)
	if r.is_empty():
		back.call()
		return
	_base(back,r.title+"　・　"+tale.people[r.npc].name)
	var done: bool = r.status == "done"
	_face(r.npc,1 if done else (3 if r.status == "ready" else 2))
	_label(r.finish if done else r.request,Rect2(474,130,664,198),27,PAPER,false)
	_label(r.goal,Rect2(474,337,656,80),24,ICE,false)
	_label("%d / %d　　　%d 金幣%s" % [r.progress,r.count,r.reward,"　已領" if done else ""],Rect2(474,420,648,62),26,GOLD,false)
	match r.status:
		"available":
			_button("接下委託",Rect2(620,526,300,84),_accept.bind(id,back),true,28)
		"ready":
			_button("交付並領取",Rect2(620,526,300,84),_claim.bind(id,back),true,28)
		"active":
			if r.metric == "visit":
				_button("去找"+tale.people[r.target].name,Rect2(620,526,300,84),_talk.bind(r.target),true)
			else:
				_button("回廣場",Rect2(620,526,300,84),open)
		_:
			_button("看其他委託",Rect2(620,526,300,84),back)

func _day_ok(id: String) -> bool:
	if not id.begins_with("d"):
		return true
	jobs.refresh(tale.cleared)
	if _board_day != int(jobs.state.day):
		_daily()
		return false
	return true

func _accept(id: String, back: Callable) -> void:
	if not _day_ok(id):
		return
	if jobs.accept(id):
		changed.emit(0)
	_job(id,back)

func _claim(id: String, back: Callable) -> void:
	if not _day_ok(id):
		return
	var amount: int = jobs.claim(id)
	if amount > 0:
		changed.emit(amount)
	_job(id,back)

func _library(key: String, offset: int) -> void:
	_base(open,"燈下拾遺")
	var rows: Array = tale.library(key)
	var actions: Array = TITLES.keys()
	for i in actions.size():
		var tab: String = actions[i]
		_button(TITLES[tab], Rect2(110+266*i,110,252,66),_library.bind(tab,0),tab==key)
	var here := _library.bind(key,offset)
	if key == "chapters":
		rows.push_front({"title":"序幕　空位","movie":"opening"})
		if tale.cleared == 10:
			rows.append({"title":"終幕　應聲","movie":"ending"})
	if rows.is_empty():
		_label("通過關卡後，回來翻翻看。",Rect2(140,300,1000,96),29)
	for i in mini(8,rows.size()-offset):
		var item: Dictionary = rows[i+offset]
		var title: String = item.get("title",item.get("name",""))
		if key == "chapters" and item.has("stage"):
			title = "%02d　%s" % [int(item.stage),title]
		var action := _read.bind(key,item,here)
		if item.has("movie"):
			action = play.bind(item.movie,here,false)
		elif key == "chapters":
			action = _chapter.bind(item,0,here)
		_button(title,Rect2(116+534*(i%2),195+92*floori(i/2.0),510,78),action,false,26)
	if offset > 0:
		_button("上一頁",Rect2(148,575,220,66),_library.bind(key,offset-8))
	if offset+8 < rows.size():
		_button("下一頁",Rect2(912,575,220,66),_library.bind(key,offset+8))
	_label("%d / %d" % [1+floori(offset/8.0),maxi(1,ceili(rows.size()/8.0))],Rect2(450,574,380,66),24,ICE)

func _read(key: String, item: Dictionary, back: Callable) -> void:
	_base(back, item.get("title",item.get("name","")))
	var line: String = item.get("text",item.get("story",item.get("legend","")))
	var sub: String = item.get("tip",item.get("observation",""))
	var label := "第 %d 關　・　%s" % [item.stage,item.get("speaker",TITLES[key])]
	match item.get("kind",""):
		"legacy": label = "舊卷　・　首領"
		"world": label = "世界王"
		"hidden": label = "隱藏首領"
		"elite": label = "菁英怪"
		"challenge": label = "挑戰"
	_label(label,Rect2(152,138,984,66),27,GOLD,false,true)
	_label(line,Rect2(152,213,966,217),30,PAPER,false)
	if not sub.is_empty():
		_label("交手筆記　"+sub,Rect2(152,446,966,136),26,ICE,false)

func read_stage(stage: int) -> bool:
	if stage < 1 or stage > tale.cleared:
		return false
	var chapter: Dictionary = tale.story.chapters[stage-1]
	_chapter(chapter,0,open)
	return true

func _chapter(chapter: Dictionary, index: int, back: Callable) -> void:
	_base(back,chapter.place+"　・　"+chapter.title)
	var l: Dictionary = chapter.lines[index]
	var id := ""
	for p in tale.crowd():
		if p.name == l.speaker:
			id = p.id
	var x := 162
	if not id.is_empty():
		_face(id,3 if index == 0 else 2)
		x = 484
	_label(l.speaker,Rect2(x,169,1104-x,62),34,GOLD,false,true)
	_label(l.text,Rect2(x,248,1104-x,174),30,PAPER,false)
	_label("%d / %d" % [index+1,chapter.lines.size()],Rect2(478,513,164,76),24,ICE)
	if index > 0:
		_button("上一句",Rect2(650,513,212,76),_chapter.bind(chapter,index-1,back))
	if index+1 < chapter.lines.size():
		_button("下一句",Rect2(892,513,212,76),_chapter.bind(chapter,index+1,back),true)
	else:
		_button("讀完了",Rect2(892,513,212,76),_mark.bind(chapter,back),true)

func _mark(chapter: Dictionary, back: Callable) -> void:
	jobs.state.story.read[chapter.run] = true
	changed.emit(0)
	if int(chapter.stage) == 10 and not jobs.state.story.read.get("ending",false):
		play("ending",back)
	else:
		back.call()


func play(key: String, on_end := Callable(), autoplay := true) -> bool:
	if key not in ["opening","ending"] or (key == "ending" and tale.cleared < 10):
		return false
	visible = true
	_auto = autoplay
	_film_return = on_end
	_frame(key,0)
	return true

func _frame(key: String, number: int) -> void:
	var shots: Array = tale.story[key]
	if number >= shots.size():
		_end_film(key,false)
		return
	_reset(_end_film.bind(key,true))
	_phase = -1
	_showing = key
	_index = number
	var shot: Dictionary = shots[number]
	scenic.texture = _texture(shot.image)
	scenic.self_modulate = Color(0.24,0.24,0.30)
	_image(scenic.texture,Rect2(0,0,1280,720))
	_plate(Rect2(54,509,1172,178))
	_label(shot.speaker,Rect2(104,531,694,54),28,GOLD,false,true)
	_label(shot.text,Rect2(104,580,872,80),26,PAPER,false)
	_label("%d / %d" % [number+1,shots.size()],Rect2(828,528,148,52),21,ICE)
	_next = _frame.bind(key,number+1)
	_button("略過", Rect2(1050,26,184,64),_leave)
	_button("暫停" if _auto else "自動",Rect2(44,26,184,64),_toggle)
	_button("下一幕" if number+1 < shots.size() else "看完了",Rect2(990,564,202,78),_next,true)
	_clock = maxf(3.2,1.6+0.15*str(shot.text).length())

func _toggle() -> void:
	_auto = not _auto
	var remaining := _clock
	_frame(_showing,_index)
	_clock = remaining

func _end_film(key: String, skipped: bool) -> void:
	if _showing != key:
		return
	jobs.state.story.read[key] = true
	changed.emit(0)
	var done := _film_return
	_film_return = Callable()
	if done.is_valid():
		_reset(Callable())
		visible = false
		scenic.texture = null
		done.call()
	else:
		close()
	movie_finished.emit(key,skipped)

