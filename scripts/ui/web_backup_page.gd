extends RefCounted
const Backup := preload("res://scripts/run/web_backup.gd")
var pending:Dictionary = {}

func show_page(u:CanvasLayer, data:Dictionary) -> void:
	pending = data
	var o:Vector2 = u.view * .5
	var sheet:Control = u.sheet
	u.put(u.plate("panel",sheet,Vector2(1000,584)),o)
	u.put(u.word("網頁版備份",sheet,38,u.serif,u.GOLD),o+Vector2(0,-222))
	if pending.has("save"):
		var save:Dictionary = pending.save
		var undo:bool = pending.get("undo",false)
		var title := "換回匯入前的進度？" if undo else "要用這份備份取代目前的進度嗎？"
		u.put(u.word(title,sheet,29,u.serif),o+Vector2(0,-150))
		var stats := "%d 級　已過 %d 關　金幣 %s" % [int(save.points.level),int(save.get("lamps",0)),u.comma(int(save.purse.gold))]
		u.put(u.word(stats,sheet,28,u.sans,u.GOLD),o+Vector2(0,-90))
		var warning:String = pending.get("partial","")
		if not save.keep.get("unmatched",[]).is_empty():warning += "　有 %d 件裝備無法轉換。"%save.keep.unmatched.size()
		if warning!="":u.put(u.word(warning,sheet,23,u.sans,Color("ffbb91")),o+Vector2(0,-40))
		var detail := "匯入後的新進度會消失。請保留原本的備份碼。" if undo else "目前的進度會留一份，之後可在這裡換回來。"
		if not undo and FileAccess.file_exists(Backup.BEFORE):
			detail = "只留最近一份。先前保留的進度會換成現在這份。"
		u.put(u.word(detail,sheet,23,u.sans),o+Vector2(0,24))
		u.put(u.word("雲端的進度不會變。自動備份會先暫停。",sheet,22,u.sans),o+Vector2(0,68))
		u.button("web_open","btn_side",o+Vector2(-194,177),Vector2(300,80),sheet,"取消",28)
		u.button("web_accept","btn_main",o+Vector2(194,177),Vector2(300,80),sheet,"確定換回" if undo else "確定匯入",28)
		return
	u.put(u.word("先在裂隙先鋒介紹頁複製以 CV1. 開頭的備份碼。",sheet,25,u.sans),o+Vector2(0,-146))
	u.put(u.word("貼上後會先顯示等級和進度，確認後才會換檔。",sheet,23,u.sans),o+Vector2(0,-102))
	var native := DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)
	u.button("web_paste","btn_main",o+Vector2(-183 if native else 0,-16),Vector2(326,78),sheet,"貼上備份碼",28)
	if native:
		u.button("web_file","btn_side",o+Vector2(183,-16),Vector2(326,78),sheet,"選擇文字檔",27)
	if FileAccess.file_exists(Backup.BEFORE):
		u.button("web_undo","btn_side",o+Vector2(0,70),Vector2(410,68),sheet,"換回匯入前的進度",25)
	if data.has("error"):u.put(u.word(str(data.error),sheet,22,u.sans,Color("ffbb91")),o+Vector2(0,133))
	u.button("web_back","btn_side",o+Vector2(0,209),Vector2(286,66),sheet,"回設定",25)

func press(u:CanvasLayer, id:String) -> void:
	var g:Node2D = u.game
	if g.iron.active:return
	if id=="web_open" and u.page in ["set","web_backup"]:
		u.open("web_backup")
		return
	if u.page!="web_backup":return
	match id:
		"web_back":
			g._set_page()
		"web_paste":
			u.open("web_backup",Backup.preview(DisplayServer.clipboard_get()))
		"web_file":
			if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):return
			var dialog := FileDialog.new()
			dialog.use_native_dialog = true
			dialog.access = FileDialog.ACCESS_FILESYSTEM
			dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
			dialog.filters = PackedStringArray(["*.txt,*.cv1 ; 備份碼","* ; 所有檔案"])
			dialog.title = "選擇存有備份碼的文字檔"
			dialog.file_selected.connect(_file.bind(u))
			dialog.canceled.connect(dialog.queue_free)
			u.sheet.add_child(dialog)
			dialog.popup_centered_ratio(.85)
		"web_undo":
			var save:Dictionary = g._read_progress(Backup.BEFORE)
			if save.is_empty() or not save.get("points",{}).has("level") or not save.get("purse",{}).has("gold"):
				u.open("web_backup",{"error":"讀不到匯入前的進度，目前的進度沒有變。"})
			else:u.open("web_backup",{"save":save,"undo":true})
		"web_accept":
			if not pending.has("save"):return
			var error := Backup.commit(g,pending.save,pending.get("undo",false))
			if error!="":u.open("web_backup",{"error":error})

func _file(path:String,u:CanvasLayer) -> void:
	if not is_instance_valid(u) or u.page!="web_backup":return
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length() > Backup.MAX_CODE:
		u.open("web_backup",{"error":"讀不到這份文字檔，請改貼備份碼。"})
		return
	var text := file.get_as_text()
	file.close()
	u.open("web_backup",Backup.preview(text))
