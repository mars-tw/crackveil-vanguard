extends CanvasLayer
## R98. A session is created only on explicit entry, never by a solo run.
const Session := preload("res://scripts/services/online_session.gd")
const Mobile := preload("res://scripts/services/mobile_tuning.gd")
const MODES := {"duo":"雙人遠征","duel":"真人對戰","raid":"世界王團戰","guild":"公會戰績"}
const SIGNS := ["星火","潮盾","雷印"]
const TINT := [Color("fc9466"),Color("64e3e2"),Color("dab0ff")]
const GOLD := Color("ffdc87")
const INK := Color("eff6ff")
const MUTED := Color("b4cfe0")
const ART := {"duo":"banner_dungeon","duel":"banner_tower","raid":"banner_world_boss"}
var service := Session.new()
var page := "entry"
var tab := "duo"
var code_text := ""
var base: Control
var col: VBoxContainer
var title: Label
var back: Button
var scr: ScrollContainer
var footer: HBoxContainer
var stage_timer: Label
var compact := false
var narrow := false
var repaint := false
var message := ""

func _ready() -> void:
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(service)
	service.changed.connect(_refresh)
	service.received.connect(_receive)
	base = ColorRect.new()
	base.color = Color("08162c")
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(base)
	var frame := VBoxContainer.new()
	frame.name = "SafeFrame"
	frame.add_theme_constant_override("separation",8)
	base.add_child(frame)
	var head := HBoxContainer.new()
	frame.add_child(head)
	back = _button(head,"返回",_back)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size = Vector2(82,46)
	title = _label(head,"裂隙連線",21,GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scr = ScrollContainer.new()
	scr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scr.follow_focus = true
	frame.add_child(scr)
	col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",10)
	scr.add_child(col)
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation",8)
	frame.add_child(footer)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var size := Mobile.apply_web_canvas_scale(self,get_viewport().get_visible_rect().size,base)
	var inset := Mobile.safe_insets(size)
	var pad := maxf(10.0, (size.x-760.0)*0.5)
	var frame := base.get_node("SafeFrame") as Control
	frame.position = Vector2(maxf(pad,inset.left+8),inset.top+8)
	frame.size = size-frame.position-Vector2(maxf(pad,inset.right+8),inset.bottom+10)
	compact = frame.size.y < 455
	narrow = frame.size.x < 440
	_refresh()

func _refresh() -> void:
	if not repaint and is_inside_tree():
		repaint = true
		call_deferred("_paint")

func _label(parent: Control, text: String, px: int = 16, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)
	return label

func _skin(c: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = c
	style.set_corner_radius_all(11)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _button(parent: Control, text: String, action: Callable, main := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 48 if compact else 54
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size",16 if narrow or compact else 18)
	for state in ["normal","hover","pressed","disabled"]:
		var c := (Color("ffc96c") if main else Color("1b395a"))
		if state=="disabled":
			c=Color("23334a")
		elif state=="pressed":
			c=Color("93c8ed")
		elif state=="hover":
			c=c.lightened(0.09)
		button.add_theme_stylebox_override(state,_skin(c))
		button.add_theme_color_override("font_"+state+"_color", Color("0b2137") if (main or state=="pressed") and state!="disabled" else INK)
	button.add_theme_color_override("font_color",Color("08162c") if main else INK)
	button.disabled = service.busy
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _grid(parent: Control, count: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = count
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	parent.add_child(grid)
	return grid

func _banner(mode: String) -> void:
	if compact:
		return
	var art := TextureRect.new()
	art.texture = load("res://assets/art/r58/"+str(ART.get(mode,"banner_world_boss"))+".webp")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size.y = 84 if narrow else 120
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(art)

func _open(dest: String) -> void:
	page = dest
	code_text = ""
	message = ""
	service.error = ""
	scr.scroll_vertical = 0
	_refresh()

func _receive(kind: String, _data: Dictionary) -> void:
	if kind=="room":
		if page!="room":
			_open("room")
	elif kind=="erase":
		_open("entry")
	elif kind=="enroll":
		_open("home")
	elif kind=="progress":
		message="已更新你的私人摘要。"
	elif kind=="me" and page=="entry":
		_open("home")
	elif kind.begins_with("guild/"):
		_open("guild")
	elif kind.begins_with("board/"):
		_open("rank")

func _back() -> void:
	if service.busy:
		return
	if page=="entry" or page=="home":
		service.detach(true)
		queue_free()
	elif page=="room":
		if str(service.match_state.get("result",""))=="" and service.match_state.get("active",false):
			service.detach()
		else:
			service.detach(true)
		_open("home")
		service.api("me",{},"GET")
	elif page=="erase":
		_open("profile")
	else:
		_open("home")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()

func _process(_delta: float) -> void:
	if is_instance_valid(stage_timer):
		var seconds := ceili(maxf(0.0,service.local_deadline-Time.get_ticks_msec())/1000.0)
		var value := "選好後同時揭曉　%d 秒" % seconds if service.ready_for_turn() else "已鎖定，等待結算　%d 秒" % seconds
		if stage_timer.text!=value:
			stage_timer.text=value

func _paint() -> void:
	repaint=false
	stage_timer=null
	for parent in [col,footer]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	back.disabled=service.busy
	back.text="回首頁" if page in ["home","entry"] else "返回"
	title.text = {"entry":"裂隙連線","home":"連線大廳","guild":"公會","rank":"本週排行榜","profile":"我的戰績","erase":"刪除線上資料","join":"加入房間","create":"建立房間","room":"連線戰鬥"}.get(page,"連線大廳")
	if service.error!="":
		_label(col,service.error,15,Color("ffa88e"))
	if service.busy or service.connecting:
		_label(col,"連線中…",18,MUTED)
		return
	if message!="":
		_label(col,message,15,GOLD)
	match page:
		"entry":
			_banner("duo")
			_label(col,"只和你邀請的人組隊",21,GOLD)
			_label(col,"加入後，Cloudflare 保存隨機代號、公會和戰績。週榜顯示代號和分數。單機進度只在你按下上傳後才會傳送。")
			_label(col,"這台裝置會保存登入金鑰。刪除 App 可能無法找回代號。可從「我的戰績」刪除線上資料。戰績保留 30 天，90 天未連線會移除帳號。",15,MUTED)
			var enrolled := service.token != ""
			_button(footer,"用這台裝置連線" if enrolled else "建立匿名代號並連線",func():
				if enrolled:
					service.api("me",{},"GET")
				else:
					service.api("enroll")
			,true)
		"home":
			_home()
		"create":
			for mode in ["duo","duel","raid"]:
				var kind := str(mode)
				_button(col,MODES[kind]+("　2–4 人" if kind=="raid" else "　2 人"),func(): service.api("rooms/create",{"mode":kind}),kind=="duo")
			_label(col,"遠征守住三波。對戰同時出招，先歸零的一方落敗。世界王全服共用血量，每一隊都能貢獻傷害。",16,MUTED)
		"join":
			_code("rooms/join")
		"room":
			_room()
		"guild":
			_guild()
		"rank":
			_board()
		"profile":
			_profile()
		"erase":
			_label(col,"確定刪除線上代號、個人摘要、公會資格與戰績？無法復原。單機存檔會保留。")
			_button(footer,"保留",_back)
			_button(footer,"確認刪除",func(): service.api("me",{},"DELETE"))

func _home() -> void:
	var p:=service.profile
	if p.is_empty():
		_open("entry")
		return
	_banner("raid")
	var hp: Dictionary=p.get("boss",{})
	_label(col,"世界王　第 %d 階　生命 %d / %d" % [int(hp.get("tier",1)),int(hp.get("hp",0)),int(hp.get("max",5000))],17,GOLD)
	if service.room_code!="":
		_button(col,"重連 "+service.room_code,func(): service.api("rooms/join",{"code":service.room_code}))
	var choices:=_grid(col,2)
	_button(choices,"建立房間",_open.bind("create"),true)
	_button(choices,"輸入房號",_open.bind("join"))
	_button(choices,"公會",_open.bind("guild"))
	_button(choices,"排行榜",_rank.bind("duo"))
	_button(col,"我的戰績　·　"+str(p.id),_open.bind("profile"))
	_label(col,"用房號邀請朋友。所有人使用同一組招式，單機卡片、升級和廣告不影響連線戰力。",15,MUTED)

func _code(path: String) -> void:
	_label(col,"輸入公會邀請碼" if path.begins_with("guild") else "請房主提供 8 碼房號",18)
	var line:=LineEdit.new()
	line.placeholder_text="8 碼英數字"
	line.custom_minimum_size.y=52
	line.text=code_text
	line.max_length=12
	line.add_theme_font_size_override("font_size",23)
	line.text_changed.connect(func(value: String):code_text=value)
	col.add_child(line)
	var send:=func():
		var key:=code_text.strip_edges().replace("-","").replace(" ","").to_upper()
		if key.length()!=8:
			message="請輸入完整的 8 碼。"
			_refresh()
			return
		service.api(path,{"code":key})
	line.text_submitted.connect(func(_t):send.call())
	_button(col,"加入",send,true)

func _copy(key: String) -> void:
	DisplayServer.clipboard_set(key)
	message="已複製 "+key
	_refresh()

func _guild() -> void:
	var p:=service.profile
	if not p.get("guild") is Dictionary:
		_label(col,"公會週榜累計會員在世界王團戰的傷害。每個公會最多 30 人。",16,MUTED)
		_button(col,"建立新公會",func():service.api("guild/create"),true)
		_code("guild/join")
		return
	_label(col,"公會 "+str(p.guild.id)+"　%d / 30 人" % p.roster.size(),20,GOLD)
	_button(col,"複製邀請碼 "+str(p.guild.invite),_copy.bind(str(p.guild.invite)))
	if p.roster[0]==p.id:
		_button(col,"換新邀請碼",func():service.api("guild/rotate"))
	_label(col,"會長離開時由最早加入的成員接任。",14,MUTED)
	_button(col,"更新名冊",func():service.api("me",{},"GET"))
	for player in p.roster:
		_label(col,("會長　" if player==p.roster[0] else "隊員　")+str(player),16,GOLD if player==p.id else INK)
	_button(col,"退出公會",func():service.api("guild/leave"))

func _rank(mode: String) -> void:
	tab=mode
	service.api("board/"+mode,{},"GET")

func _board() -> void:
	var buttons:=_grid(col,2 if narrow else 4)
	for k in ["duo","duel","raid","guild"]:
		_button(buttons,MODES[k],_rank.bind(k),k==tab)
	_label(col,str(service.board.week)+" 起　台灣時間週一重置",14,MUTED)
	if service.board.rows.is_empty():
		_label(col,"這週還沒有人上榜。完成一場試試看！")
	for i in service.board.rows.size():
		var row: Dictionary=service.board.rows[i]
		_label(col,"%02d　%s　%d %s" % [i+1,str(row.id),int(row.points),"傷害" if tab in ["raid","guild"] else "分"],16,GOLD if i<3 else INK)

func _profile() -> void:
	var p=service.profile
	_label(col,"代號　"+str(p.id),19,GOLD)
	for row in p.scores:
		_label(col,"%s　%d 場　%d 勝　%d 分" % [MODES[row.mode],int(row.games),int(row.wins),int(row.points)])
	if p.scores.is_empty():
		_label(col,"這週還沒結算任何對局。")
	if p.progress is Dictionary:
		var s: Dictionary=p.progress
		_label(col,"私人摘要　通關 %d／10　抽卡 %d 次　收藏 %d 張" % [int(s.clears),int(s.draws),int(s.discoveries)],16,GOLD)
	_label(col,"上傳通關數、星燈進度、抽卡次數、收藏數和擊敗數。摘要不參與排名，也不會覆寫單機存檔。",15,MUTED)
	_button(col,"更新私人摘要",service.sync_progress)
	_button(col,"刪除線上資料",_open.bind("erase"))

func _room() -> void:
	var r := service.match_state
	if service.peer == null and str(r.get("result",""))=="":
		_button(col,"重連 "+service.room_code,func():service.api("rooms/join",{"code":service.room_code}),true)
		return
	if r.is_empty():
		return
	title.text = MODES[r.mode]
	var seats: Array = r.players
	if not r.active:
		_banner(str(r.mode))
		_button(col,"複製房號　"+service.room_code,_copy.bind(service.room_code))
		var all_here := seats.size()>=2
		for i in seats.size():
			var a: Dictionary=seats[i]
			if not a.online:
				all_here=false
			_label(col,("房主 " if i==0 else "隊員 ")+str(a.id)+("　就緒" if a.online else "　離線"),16,GOLD if a.id==service.profile.id else INK)
		if seats[0].id==service.profile.id:
			var go:=_button(footer,"開始戰鬥" if all_here else "等候其他玩家",service.start,true)
			go.disabled=not all_here
		else:
			_label(col,"等待房主開始。",15,MUTED)
		_label(col,"每回合選一次。星火克雷印、雷印克潮盾、潮盾克星火。至少兩人各出招三次才計分。",15)
		return
	var duel:bool=r.mode=="duel"
	var raid:bool=r.mode=="raid"
	var finished:bool=str(r.result)!=""
	var me:=0
	for i in seats.size():
		if seats[i].id==service.profile.id:
			me=i
	var turn_info:="回合 %d" % int(r.turn)
	if duel:
		turn_info+=" / 7　我方 %d　對手 %d" % [int(r.seats[me].hp), int(r.seats[1-me].hp)]
	elif raid:
		turn_info+=" / 9　隊伍 %d　王 %d" % [int(r.team),int(r.world.hp)]
	else:
		turn_info+="　波次 %d/3　隊伍 %d　王 %d" % [int(r.phase),int(r.team),int(r.boss)]
	_label(col,turn_info,16,GOLD)
	if finished:
		var label:="挑戰失敗"
		if duel:
			label="平手" if r.result=="tie" else ("勝利" if r.result=="p"+str(me+1) else "落敗")
		elif r.result=="win":
			label="遠征成功" if not raid else "團戰完成"
		_label(col,label,25,GOLD)
		if r.awards.is_empty():
			_label(col,"有效出招不足，這場不列入週榜。",16)
		for row in r.awards:
			_label(col,str(row.id)+"　+%d %s" % [int(row.points),"傷害" if raid else "分"],16,GOLD if row.id==service.profile.id else INK)
		_button(footer,"返回大廳",_back,true)
		return
	if not duel:
		var omen:=int(r.sign)
		_label(col,"敵方 "+SIGNS[omen]+"　用 "+SIGNS[(omen+1)%3]+" 強攻，或同色防護",16,TINT[omen])
	else:
		_label(col,"星火克雷印　雷印克潮盾　潮盾克星火",15)
	stage_timer=_label(col,"等候選擇",16,MUTED)
	if not compact:
		_banner(str(r.mode))
	var last: Array[String]=[]
	for i in r.seats.size():
		var actor: Dictionary=r.seats[i]
		var who: String="你" if i==me else ("對手" if duel else "隊友"+str(i+1))
		var last_move:=int(actor.last)
		last.append(who+" "+("—" if last_move<0 else SIGNS[last_move])+(" ✓" if seats[i].ready else ("" if seats[i].online else " 離線")))
	_label(col,"上回合　"+"　".join(last),15)
	if not duel:
		_label(col,"同色可蓄力，防護與強攻搭配可觸發合擊。",14,MUTED)
	else:
		_label(col,"出招相同會蓄力，下次勝出多扣對手生命。",14,MUTED)
	for i in 3:
		var action:=_button(footer,SIGNS[i],service.move.bind(i))
		action.add_theme_stylebox_override("normal",_skin(TINT[i]))
		action.add_theme_color_override("font_color",Color("0a1d33"))
		action.disabled=not service.ready_for_turn()
