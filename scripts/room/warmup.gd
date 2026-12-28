extends RefCounted
## 場上只保留即將進入的單一房間。手機同時只讀一檔，無執行緒的預覽版逐格讀。
const ART:=preload("res://scripts/room/art.gd")
var target:=""
var queue:Array[String]=[]
var held:Dictionary={}
var inflight:=""
var cost_us:=0

func _add(path:String) -> void:
	if path not in queue and ResourceLoader.exists(path):queue.append(path)

func _sheet(folder:String) -> void:
	if folder.is_empty():return
	var path:=folder+"/sheet.json"
	if not FileAccess.file_exists(path):return
	var sheet:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	for page in sheet.pages:_add(folder+"/"+str(page))

func prepare(plan:Dictionary,index:int,foes:Dictionary,expanded:bool) -> void:
	cost_us=0
	held.clear()
	queue.clear()
	var boss:bool=index==plan.rooms.size()
	var desc:Dictionary=plan.final if boss else plan.rooms[index]
	target=desc.room
	var folder:="res://art/rooms/"+target+"/"
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder+"room.json"))
	_add(folder+"base.webp")
	if boss:
		_sheet(desc.get("guardian",{}).get("folder",""))
	else:
		var opening:Dictionary=desc.waves[0]
		if expanded:
			var roster:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/r11/stages.json"))
			var rooms:Array=roster.get(str(int(plan.get("id",0))),{}).get("rooms",[])
			var src:=int(desc.get("source_index",index))
			if src>=0 and src<rooms.size() and rooms[src].room==target:
				opening=rooms[src].waves[0]
		var book:Dictionary=foes if not foes.is_empty() else JSON.parse_string(FileAccess.get_file_as_string("res://data/foes.json"))
		for k in opening:
			if k=="at" or int(opening[k])<=0:continue
			var d:Dictionary=book.get(k,{})
			var local:Dictionary=d.get("rooms",{}).get(target,{})
			_sheet(local.get("art",d.get("art","")))
	for n in ["moon.png","pano.png","light.png"]:_add(folder+n)
	for n in data.occ:_add(folder+str(n)+".webp")

func _retain(path:String,resource:Resource) -> void:
	if resource==null:return
	held[path]=resource if path.ends_with(".png") else ART.tex(path)

func pump() -> void:
	if inflight.is_empty() and queue.is_empty():return
	var start:=Time.get_ticks_usec()
	if not inflight.is_empty():
		var status:=ResourceLoader.load_threaded_get_status(inflight)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			var res:=ResourceLoader.load_threaded_get(inflight)
			if queue.has(inflight):
				queue.erase(inflight)
				_retain(inflight,res)
		else:
			queue.erase(inflight)
		inflight=""
	elif not queue.is_empty():
		var path:String=queue.front()
		if OS.has_feature("web") or OS.has_feature("ios") or ResourceLoader.has_cached(path):
			queue.pop_front()
			_retain(path,load(path))
		elif ResourceLoader.load_threaded_request(path)==OK:
			inflight=path
		else:
			# 預讀失敗不在戰鬥中重試，入場時沿用正常的載入路徑。
			queue.pop_front()
	cost_us+=Time.get_ticks_usec()-start
