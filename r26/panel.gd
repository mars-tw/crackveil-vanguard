extends Control
signal dismissed
signal change_room(kind: String, snapshot: Dictionary)
const UI := "res://art/ui/"
const DESIGN := Vector2(960,580)
var campaign: RefCounted
var game
var assets: Callable
var _sheet := Control.new()
var _margin := Vector2(24,16)
var _serial := 0
var _cancel: Callable

func setup(current, flow, safe:=Vector2(24,16), loader:=Callable()) -> void:
	game = current
	campaign = flow
	assets = loader if loader.is_valid() else func(file):return load(file)
	_margin = safe
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	_sheet.size = DESIGN
	resized.connect(_layout)
	_layout()
	hide()

func _layout() -> void:
	var area := size-_margin*2.0
	_sheet.scale = Vector2.ONE*maxf(.01,minf(1.10,minf(area.x/DESIGN.x,area.y/DESIGN.y)))
	_sheet.position = (size-DESIGN*_sheet.scale)*.5

func _label(parent: Control, text: String, box: Rect2, px: int, ink: Color, wrap:=false) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",assets.call("res://fonts/sans.ttf"))
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",ink)
	l.add_theme_constant_override("line_spacing",3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = text
	l.position = box.position
	l.size = box.size
	parent.add_child(l)
	return l

func _button(txt: String, box: Rect2, act: Callable) -> void:
	var b := TextureButton.new()
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.texture_normal = assets.call(UI+"btn_side.png")
	b.texture_pressed = assets.call(UI+"btn_side_down.png")
	b.position = box.position
	b.size = box.size
	_sheet.add_child(b)
	var px := clampi(floori((box.size.x-44)/maxi(1,txt.length())),18,27)
	_label(b,txt,Rect2(Vector2.ZERO,b.size),px,Color("fff3d4"),true)
	var ticket := _serial
	b.pressed.connect(func():
		if visible and ticket==_serial and act.is_valid(): act.call())

func _show(title: String, body: String, choices: Array, on_cancel:=Callable(), leave: Array=[]) -> void:
	_serial += 1
	_cancel = on_cancel
	for node in _sheet.get_children():
		_sheet.remove_child(node)
		node.queue_free()
	var bg := NinePatchRect.new()
	bg.texture = assets.call(UI+"panel.png")
	bg.patch_margin_left=46
	bg.patch_margin_right=46
	bg.patch_margin_top=46
	bg.patch_margin_bottom=46
	bg.size = DESIGN
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(bg)
	_label(_sheet,title,Rect2(62,38,620 if leave.is_empty() else 380,70),34,Color("ffdc93"))
	if not leave.is_empty():
		_button(leave[0],Rect2(457,35,239,80),leave[1])
	_label(_sheet,body,Rect2(62,115,836,226),25,Color("fff7e8"),true)
	_button("返回",Rect2(711,35,180,80),close)
	var count := choices.size()
	for i in count:
		var full := count==1 or (count==3 and i==2)
		var box := Rect2(68 if full or i%2==0 else 490,351+94*floori(i/2.),824 if full else 402,85)
		_button(choices[i][0],box,choices[i][1])
	_layout()
	show()

func close() -> void:
	_serial += 1
	hide()
	if _cancel.is_valid(): _cancel.call()
	_cancel = Callable()
	dismissed.emit()

func _scene(kind: String, snapshot: Dictionary) -> void:
	_serial += 1
	hide()
	_cancel = Callable()
	change_room.emit(kind,snapshot)

func site(feedback:="") -> void:
	var card: Dictionary = campaign.nearby()
	if card.is_empty():
		if feedback!="": game.fervor.message(feedback,2.)
		close()
		return
	var choices := []
	for text in card.options: choices.append([text,_pick.bind(text)])
	_show("仔細看看",feedback+"\n"+card.text if feedback!="" else card.text,choices)

func _pick(text: String) -> void:
	var result: Dictionary = campaign.press(game,text)
	if result.has("exit"):
		_scene(result.exit,result.room)
	elif result.has("encounter"):
		close()
	else:
		site(str(result.get("text","")))

func gate(feet: Vector2) -> void:
	var door: Dictionary = campaign.inspect_gate(feet)
	if door.is_empty(): return
	var lines := PackedStringArray()
	for part in door.progress:
		lines.append("第 %d 關　%s"%[int(part.stage),part.text])
	lines.append("灰燼門方　持有 %d 份"%int(door.recipe))
	lines.append(door.confirm if door.ready else "石縫裡壓著一張紙，上頭只看得清「紫晶洞口」四個字。")
	var choices := []
	if door.ready: choices.append(["繼續挑戰" if door.resume else "確認開門",_enter_gate])
	_show(door.name,"\n".join(lines),choices)

func _enter_gate() -> void:
	if game.mode!="village": return
	var result: Dictionary = campaign.hell.open(true,game.hero.hp)
	if result.get("ok",false): _scene("hell",result)
	else: _show("門還沒開",result.reason,[])

func traveller(index:=0) -> void:
	var pages: Array = campaign.explore.puzzles.traveller()
	if pages.is_empty():
		_show("神秘旅人","「今天只打聽到菜價。你呢，有什麼新鮮事？」",[])
		return
	var i := posmod(index,pages.size())
	var entry: Dictionary = pages[i]
	var buttons := []
	if entry.offer.available: buttons.append(["花 %d 金幣聽線索"%entry.offer.price,_buy.bind(entry.id)])
	if pages.size()>1: buttons.append(["換個話題",traveller.bind(i+1)])
	_show("神秘旅人　%d／%d"%[i+1,pages.size()],entry.topic+"\n"+entry.offer.text,buttons)

func _buy(id: String) -> void:
	var receipt: Dictionary = campaign.buy_clue(id,game.mode=="village")
	_show("神秘旅人",receipt.get("text","先回村裡談吧。"),[])

func village_story(id: String) -> void:
	_dialog(campaign.story.view(id))

func _dialog(v: Dictionary) -> void:
	if v.is_empty(): return
	var choices := []
	for o in v.options:
		choices.append([o.label,_branch.bind(v.id,o.id,int(v.get("token",0)))])
	_show(v.name,v.text,choices,campaign.story.cancel.bind(v.id) if v.phase=="confirm" else Callable())

func _branch(id: String, action: String, token: int) -> void:
	if game.mode!="village": return
	if action=="cancel": _dialog(campaign.story.cancel(id))
	elif action=="confirm":
		var result: Dictionary = campaign.confirm_story(id,token)
		if result.has("name"): _dialog(result)
		else: _show("先等一下",result.text,[])
	else: _dialog(campaign.story.choose(id,action))
