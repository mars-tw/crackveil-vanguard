extends CanvasLayer
## R100. A session is created only on explicit entry, never by a solo run.
const Session := preload("res://scripts/services/online_session.gd")
const Mobile := preload("res://scripts/services/mobile_tuning.gd")
const MODES := {"duo":"雙人遠征","duel":"真人對戰","raid":"世界王團戰","guild":"公會戰績"}
const TEAL := Color("7ce9df")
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
var skill_clearance:Control
var result_guard:=preload("res://scripts/ui/tap_guard.gd").new()
var result_active:=false
var field: Control
var revision_reviewed: int
var compact := false
var narrow := false
var repaint := false
var message := ""

func _ready() -> void:
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(service)
	service.changed.connect(_refresh)
	CloudSync.changed.connect(_cloud_changed)
	CloudSync.paired.connect(_paired)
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
	skill_clearance=Control.new()
	skill_clearance.name="FormerSkillZone"
	skill_clearance.mouse_filter=Control.MOUSE_FILTER_STOP
	skill_clearance.hide()
	frame.add_child(skill_clearance)
	result_guard.watch=base
	add_child(result_guard)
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
	# LiveArena caps skill radius at 46. Even in landscape, leave both
	# complete control circles and their input margins outside the result row.
	skill_clearance.custom_minimum_size.y=clampf(frame.size.y*0.18,104.0,156.0)
	narrow = frame.size.x < 440
	if is_instance_valid(field):
		_draw_match()
	else:
		_refresh()

func _refresh() -> void:
	if page=="room" and is_instance_valid(field) and service.peer and service.match_state.get("active",false) and service.match_state.get("result","")=="":
		_render_frame()
		return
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
	if service.retry_count>0 and page=="room":
		service.detach()
		_open("home")
		return
	if service.busy or CloudSync.busy:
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
	elif page=="pair":
		_open("entry")
	elif page in ["erase","upload","download","unlink","revoke"]:
		_open("profile")
	else:
		_open("home")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()

func _paint() -> void:
	repaint=false
	skill_clearance.hide()
	if page!="room" or str(service.match_state.get("result","")).is_empty():
		result_active=false
		result_guard.disarm()
	if is_instance_valid(field):
		field.queue_free()
		field=null
	scr.show()
	footer.show()
	for parent in [col,footer]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	back.disabled=(service.busy and service.retry_count==0) or CloudSync.busy
	back.text="回首頁" if page in ["home","entry"] else "返回"
	title.text = {"entry":"裂隙連線","home":"連線大廳","guild":"公會","rank":"本週排行榜","profile":"存檔與戰績","erase":"刪除線上資料","join":"加入房間","create":"建立房間","room":"連線戰鬥"}.get(page,"連線大廳")
	if service.error!="":
		_label(col,service.error,15,Color("ffa88e"))
	if service.busy or service.connecting or (CloudSync.busy and page in ["profile","pair"]):
		if service.retry_count>0:
			back.text="取消"
			_label(col,"正在重連原房間　%d / 3" % service.retry_count,18,TEAL)
			_label(col,"連上後會回到同一場戰鬥。",15,MUTED)
		else:
			_label(col,"連線中…",18,MUTED)
		return
	if message!="":
		_label(col,message,15,GOLD)
	match page:
		"entry":
			_banner("duo")
			_label(col,"只和你邀請的人組隊",21,GOLD)
			_label(col,"加入後，Cloudflare 保存隨機代號、公會和戰績。週榜顯示代號和分數。啟用同步後，單機完整存檔會加密上傳。")
			_label(col,"這台裝置會保存登入金鑰。刪除 App 可能無法找回代號。可從「存檔與戰績」刪除線上資料。戰績保留 30 天，90 天未連線會移除帳號。",15,MUTED)
			_button(col,"資料與隱私",func(): OS.shell_open("https://crackveil-live.digimkt.workers.dev/privacy.html"))
			var enrolled := service.token != ""
			if not enrolled:
				_button(col,"新裝置　輸入配對碼",_open.bind("pair"))
			_button(footer,"用這台裝置連線" if enrolled else "建立匿名代號並連線",func():
				if enrolled:
					service.api("me",{},"GET")
				else:
					service.api("enroll")
			,true)
		"home":
			_home()
		"create":
			var tips:={"duo":"合作守三波。隊友倒下時，靠近綠圈加快復活。","duel":"閃開對手攻擊，近身放震波。時間到比生命。","raid":"分開站位，避開紅圈。全服累計各隊傷害。"}
			for mode in ["duo","duel","raid"]:
				var kind := str(mode)
				_button(col,MODES[kind]+("　2–4 人" if kind=="raid" else "　2 人"),func(): service.api("rooms/create",{"mode":kind}),kind=="duo")
				_label(col,tips[kind],15,MUTED)
		"join":
			_code("rooms/join")
		"room":
			_room()
		"guild":
			_guild()
		"rank":
			_board()
		"profile":
			title.text="存檔與戰績"
			_profile()
		"pair","upload","download","revoke","unlink":
			title.text="跨裝置存檔"
			_sync_view()
		"erase":
			_label(col,"確定刪除線上代號、雲端存檔、公會資格與戰績？無法復原。單機存檔會保留。")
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
	_button(col,"存檔與戰績　·　"+str(p.id),_open_profile)
	if CloudSync.conflict:
		_label(col,"有兩份不同的進度，請到「存檔與戰績」選擇。",15,GOLD)
	elif CloudSync.info.get("auto",false):
		_label(col,"自動同步已開啟　上次同步版號 %d" % int(CloudSync.info.get("rev",0)),15,TEAL)
	_label(col,"建立房間後，把 8 碼房號傳給朋友。單機卡片、升級和廣告不影響連線戰力。",15,MUTED)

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
	if not p.has("id"):
		_button(col,"重連",service.reconnect_identity)
		return
	_label(col,"代號　"+str(p.id),18,GOLD)
	for row in p.get("scores",[]):
		_label(col,"%s　%d 場　%d 勝　%d 分" % [MODES[row.mode],int(row.games),int(row.wins),int(row.points)])
	_label(col,"跨裝置存檔",20,TEAL)
	_label(col,"保存主線、戰役檢查點、角色、抽卡、裝備、寵物、成就及設定。單人進度不計入線上排名。",15,MUTED)
	if CloudSync.note!="":
		_label(col,CloudSync.note,16,GOLD)
	if CloudSync.busy:
		return
	var rev:=CloudSync.revision
	var paired_device:=not bool(CloudSync.info.get("primary",true))
	if rev>=0:
		_label(col,"本機同步版 %d　雲端版 %d" % [int(CloudSync.info.get("rev",0)),rev],15)
		if CloudSync.remote_time>0:
			var offset:=int(Time.get_time_zone_from_system().bias)*60
			var stamp:=Time.get_datetime_string_from_unix_time(int(CloudSync.remote_time/1000.0)+offset,true)
			_label(col,"上次備份　"+stamp.left(16)+"（本機時間）",14,MUTED)
		var buttons:=_grid(col,2)
		_button(buttons,"上傳本機",_confirm_save.bind("upload"),rev==0)
		if rev>0:
			_button(buttons,"下載雲端",_confirm_save.bind("download"),CloudSync.conflict)
		if rev>0 and not CloudSync.info.is_empty() and not CloudSync.conflict:
			var auto_on:=bool(CloudSync.info.get("auto",false))
			_button(col,"自動同步　"+("開" if auto_on else "關"),CloudSync.set_auto.bind(not auto_on))
			_label(col,"啟用後回到主畫面會自動比對。兩台都有新進度時會暫停，讓你決定要用哪份。",14,MUTED)
			if CloudSync.pair_code!="":
				_label(col,"配對碼　"+CloudSync.pair_code,16,TEAL)
				_button(col,"複製配對碼",func():
					DisplayServer.clipboard_set(CloudSync.pair_code)
					message="已複製，請只在自己的新裝置使用。"
					_refresh())
			_button(col,"產生新裝置配對碼",CloudSync.create_pair)
			if not paired_device:
				_button(col,"解除其他裝置",_open.bind("revoke"))
	_button(col,"重新比對版本",CloudSync.check_cloud.bind(false))
	_button(col,"遊戲支援",func(): OS.shell_open("https://crackveil-live.digimkt.workers.dev/support.html"))
	if paired_device:
		_button(col,"解除本機配對",_open.bind("unlink"))
	else:
		_button(col,"刪除線上資料",_open.bind("erase"))

func _confirm_save(action: String) -> void:
	revision_reviewed=CloudSync.revision
	_open(action)

func _sync_view() -> void:
	if page=="pair":
		_label(col,"在原裝置先上傳存檔，再產生配對碼。配對後選「下載雲端」，才會取代本機資料。")
		var line:=LineEdit.new()
		line.placeholder_text="24 碼一次性配對碼"
		line.text=code_text
		line.secret=true
		line.max_length=32
		line.custom_minimum_size.y=52
		line.text_changed.connect(func(v: String):code_text=v)
		col.add_child(line)
		_button(col,"配對這台裝置",func():CloudSync.claim(code_text),true)
		_label(col,CloudSync.note,15,GOLD)
		return
	var labels:={"upload":"使用這台裝置的進度更新雲端版 %d。若另一台也有進度，請先確認要保留本機這份。" % revision_reviewed,
		"download":"使用雲端版 %d 取代本機單人進度和設定。尚未同步的本機變更會消失。" % revision_reviewed,
		"revoke":"其他裝置需要重新配對，原裝置的雲端存檔會保留。",
		"unlink":"移除本機登入金鑰，保留本機遊戲存檔。"}
	_label(col,labels[page],18)
	_button(footer,"取消",_open.bind("profile"))
	_button(footer,"確認",_apply_save,true)

func _apply_save() -> void:
	var which:=page
	_open("profile")
	match which:
		"upload":CloudSync.upload(revision_reviewed)
		"download":CloudSync.download(revision_reviewed)
		"revoke":CloudSync.revoke()
		"unlink":
			service.unlink()
			_open("entry")

func _cloud_changed() -> void:
	if page in ["profile","pair","upload","download","revoke","unlink","home"]:
		_refresh()

func _paired() -> void:
	code_text=""
	_open("profile")
	service.reconnect_identity()

func _open_profile() -> void:
	_open("profile")
	CloudSync.check_cloud()

func _room() -> void:
	var r := service.match_state
	if service.peer == null and str(r.get("result",""))=="":
		if not service.room_code.is_empty():
			_button(col,"重連 "+service.room_code,func():service.api("rooms/join",{"code":service.room_code}),true)
		_button(footer,"返回大廳",_back)
		return
	if r.is_empty():
		return
	title.text = MODES[r.mode]
	var seats: Array = r.players
	if not r.active:
		_banner(str(r.mode))
		var room_number:=_button(col,"複製房號　"+service.room_code,_copy.bind(service.room_code))
		room_number.add_theme_font_size_override("font_size",19 if narrow else 22)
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
		_label(col,"左手拖動，靠近敵人自動攻擊。右手用衝刺閃避，貼近再放震波。",15)
		if r.mode!="duel":
			_label(col,"隊友倒下後 5 秒復活。守在綠圈內可縮短至 2.5 秒。",15,TEAL)
		_label(col,"至少兩人各操作 4 秒才計分。",15,MUTED)
		return
	if str(r.result)=="":
		_draw_match()
		return
	var duel:bool=r.mode=="duel"
	var raid:bool=r.mode=="raid"
	var me:=0
	for i in seats.size():
		if seats[i].id==service.profile.id:
			me=i
	var label:="守住三波" if r.result=="win" else "挑戰失敗"
	if duel:
		label="平手" if r.result=="tie" else ("勝利" if r.result=="p"+str(me+1) else "落敗")
	elif raid:
		label="世界王討伐成功" if r.result=="win" else "傷害已結算"
	_label(col,label,24,GOLD)
	var elapsed:=int(float(r.get("t",0))/1000.0)
	_label(col,("%d 分 %02d 秒" % [int(elapsed/60.0),elapsed%60])+("　・　第 %d 波" % int(r.wave) if r.mode=="duo" else ""),16,MUTED)
	for actor in r.actors:
		if int(actor[5])<4:
			_label(col,("你" if actor[0]==service.profile.id else str(actor[0]))+"　傷害 %d" % int(actor[11]),16)
	if r.awards.is_empty():
		_label(col,"至少兩人各操作 4 秒才列入週榜，這場未計分。",16)
	for row in r.awards:
		_label(col,str(row.id)+"　+%d %s" % [int(row.points),"傷害" if raid else "分"],16,GOLD if row.id==service.profile.id else INK)
	if r.result=="lost":
		_label(col,"下一場試試分開走。隊友倒下時，守在綠圈內幫他復活。",15,TEAL)
	elif duel and label=="落敗":
		_label(col,"看見對手靠近時，橫向衝刺閃開，再回身放震波。",15,TEAL)
	# Do not let a late packet, held finger or repeated skill tap start a room.
	skill_clearance.show()
	if not result_active:
		result_active=true
		result_guard.arm(1.2)
	var lobby_button:=_button(footer,"返回大廳",_back)
	var play_again:=_button(footer,"再開新房",_new_room.bind(str(r.mode)),true)
	lobby_button.disabled=true
	play_again.disabled=true
	set_process(true)

func _process(_delta:float) -> void:
	if result_active and result_guard.is_time_guard_active():
		return
	if result_active:
		for button in footer.get_children():
			if button is Button and not button.is_queued_for_deletion():
				button.disabled=false
	set_process(false)

func _new_room(mode:String) -> void:
	if service.busy or not mode in ["duo","duel","raid"]:
		return
	service.detach(true)
	_open("create")
	service.api("rooms/create",{"mode":mode})

func _draw_match() -> void:
	if not is_instance_valid(field):
		field=preload("res://scripts/ui/live_arena.gd").new()
		field.name="LiveArena"
		field.service=service
		base.add_child(field)
		field.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var frame:=base.get_node("SafeFrame") as Control
	var y:=maxf(52.0,back.size.y+5.0)
	field.position=frame.position+Vector2(0,y)
	field.size=frame.size-Vector2(0,y)
	scr.hide()
	footer.hide()
	back.text="離開"
	_render_frame()

func _render_frame() -> void:
	var s:=service.match_state
	if s.is_empty() or not s.has("actors"):
		return
	field.take_frame(s)
	var seconds:=ceili(float(s.left)/1000.0)
	var clock:="%d:%02d" % [floori(seconds/60.0),seconds%60]
	var kind:=str(s.mode)
	if kind=="duo":
		title.text="第 %d / 3 波　%s" % [int(s.wave),clock]
	elif kind=="duel":
		title.text="即時對戰　"+clock
	else:
		var hp:=0
		for a in s.actors:
			if int(a[5])==16:
				hp=int(a[3])
		title.text="王 %d　%s" % [hp,clock]
