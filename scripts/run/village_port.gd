extends "res://r14/village.gd"

var game:Node2D
var retry:=false
var _before_back:=true
var greet_on_chat:=false

func _talk(id:String) -> void:
	greet_on_chat=true
	super._talk(id)

func _chat(id:String) -> void:
	if greet_on_chat and _pending.is_empty():
		greet_on_chat=false
		Ears.extra.play("villager",id,"greet")
	super._chat(id)

var _walk_in:=false
func enter(owner_game:Node2D,key:="",npc:="") -> void:
	game=owner_game
	_before_back=get_tree().quit_on_go_back
	get_tree().quit_on_go_back=false
	game.ui.hot.clear()
	game.ui.stick_id=-99
	game.ui.stick=Vector2.ZERO
	game.ui.set_process_input(false)
	game.ui.hide()
	var links:={"board":"今日委託","identify":"整理裝備","forge":"指定打造","tavern":"旅途手記","story":"旅途手記","archive":"套裝與樣式"}
	if game.summon_open():links.fortune="召喚"
	if game.points.level>=10 or not game.mates.own.is_empty() or not game.mates.small.is_empty() or game.mates.coats.size()>=2:
		links.pets="戰寵"
	setup(game.tale14,links,game.ui.pad)
	changed.connect(_store)
	service_requested.connect(_service)
	closed.connect(_return_home)
	refresh_day()
	_walk_in=key!=""
	if _walk_in:
		if retry:return
		if key=="talk" and tale.people.has(npc):_talk(npc)
		elif key=="board":_daily()
		else:_library("chapters",0)
		return
	if not jobs.state.story.read.get("opening",false):
		if play("opening",open,false):return
	open()

func _exit_tree() -> void:
	if is_inside_tree():get_tree().quit_on_go_back=_before_back

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and visible and _leave.is_valid():
		_leave.call()

func _return_home() -> void:
	get_tree().quit_on_go_back=_before_back
	game.village14=null
	game.ui.set_process_input(true)
	game.ui.show()
	game.ui.open("home")
	queue_free()

func refresh_day() -> void:
	var old_day:int=jobs.state.day
	jobs.refresh(tale.cleared)
	if jobs.state.day!=old_day:
		_store(0)
		if _board_day==old_day and not retry:_daily()

func _store(gold:int) -> void:
	game.wardrobe.purse.gold=int(game.wardrobe.purse.gold)+gold
	if game._save():return
	retry=true
	# changed 訊號後，原頁會再換一次。等它處理完才覆上重試頁。
	_warn.call_deferred()

func _warn() -> void:
	if not retry:return
	_base(_retry,"進度還沒存好")
	_label("請確認手機還有可用空間，再試一次。",Rect2(140,230,1000,118),32)
	_button("重試存檔",Rect2(470,450,340,84),_retry,true,30)

func _retry() -> void:
	# 同一筆金幣和已領旗標還在記憶體中，只重試寫入。
	if game._save():
		retry=false
		open()
	else:_warn()

func open() -> void:
	if _walk_in:
		close()
		return
	super.open()
	_board_day=0
	if game.feature_open(2):
		_button("套裝與樣式",Rect2(1026,14,218,62),_route.bind("archive"))
	var n:int=tale.cleared
	if n>0 and not jobs.state.story.read.get(tale.story.chapters[n-1].run,false):
		_button("讀第 %d 章"%n,Rect2(1026,90,218,66),read_stage.bind(n),true,26)

func _button(txt:String,box:Rect2,action:Callable,primary:=false,px:=24) -> void:
	super._button(txt,box,action,primary,px)
	if primary:
		var label:Label=page.get_child(-1)
		label.add_theme_color_override("font_color",Color("311b08"))
		label.add_theme_constant_override("outline_size",0)

func _face(id:String,mood:int) -> void:
	super._face(id,mood)
	var who:Dictionary=tale.people[id]
	if not ResourceLoader.exists(who.faces) and not FileAccess.file_exists(who.faces):
		_label("村民來信",Rect2(104,195,320,56),25,ICE)

func _route(key:String) -> void:
	match key:
		"board":_daily()
		"tavern","story":_library("chapters",0)
		_:super._route(key)

func _service(key:String) -> void:
	match key:
		"archive":game._press("codex")
		"identify","forge":
			game._press("gear")
			if key=="forge" and game.ui.page=="gear":game._press("forge")
		"pets":game._press("mates")
		"fortune":game._press("summon")
