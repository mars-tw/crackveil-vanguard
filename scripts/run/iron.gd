extends RefCounted
const PATH:="user://v2_iron_"
const MENU:=preload("res://scripts/ui/iron_menu.gd")
const CLOAK:=preload("res://scripts/fx/iron_cloak.gd")
var menu:=MENU.new()
var cloak:=CLOAK.new()
var active:=false
var broken:=false
var switching:=false
var confirmed:=false
var locked_death:=false
var rolled:=false
var hunted:=0.
var ember_left:=0.
var ember_spot:=Vector2.ZERO
var ember_stage:=-1
var serial:=0
var retry:=0.0
var profile:={"scores":[],"last":{},"honor":0,"medals":{},"dead":false,"alive":false,"unlocked":false}
var body:Dictionary={}
var run:={"stage":1,"seconds":0.0,"kills":0,"clears":0,"honor":0}
var return_page:="home"

func _file(id:int) -> String:
	return PATH+str(id%2)+".json"

func read() -> Dictionary:
	var found:=false
	for id in 2:
		var path:=_file(id)
		if not FileAccess.file_exists(path):continue
		found=true
		var j:=JSON.new()
		if j.parse(FileAccess.get_file_as_string(path))!=OK or not j.data is Dictionary:continue
		var row:Dictionary=j.data
		if not row.get("profile") is Dictionary or not row.get("run") is Dictionary or not row.get("character") is Dictionary:continue
		if not row.profile.get("scores") is Array or not row.profile.get("medals") is Dictionary:continue
		if int(row.get("serial",0))<=serial:continue
		serial=int(row.serial)
		profile.merge(row.profile,true)
		run.merge(row.run,true)
		body=row.character
	broken=found and serial==0
	active=E.iron_active and not broken and profile.alive
	E.iron_active=active
	return body if active else {}

func _commit(character:Dictionary) -> bool:
	if broken:return false
	var candidate:=serial+1
	var payload:=JSON.stringify({"serial":candidate,"profile":profile,"run":run,"character":character})
	var path:=_file(candidate)
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:return false
	f.store_string(payload)
	f.flush()
	f.close()
	if FileAccess.get_file_as_string(path)!=payload:return false
	serial=candidate
	body=character
	return true

func save(data:Dictionary) -> bool:
	if switching or not active or not profile.alive:return false
	return _commit(data)

func unlocked(g:Node2D) -> bool:
	return active or bool(profile.get("unlocked",false)) or bool(g.keep.get("cleared_ten",false)) or int(g.keep.get("r14",{}).get("story",{}).get("cleared",0))>=10

func apply(g:Node2D) -> void:
	if not active:return
	g.growth.put("iron:threat",{"take":["x",1.3]})
	var awards:Dictionary=profile.medals
	var mods:={}
	if awards.has("3"):mods.hp=["x",1.05]
	if awards.has("6"):mods["atk.power"]=["x",1.05]
	if awards.has("10"):mods["skill.power"]=["x",1.1]
	g.growth.put("iron:honor",mods)

func _reload(g:Node2D,on:bool) -> void:
	switching=true
	E.iron_active=on
	g.set_process(false)
	g.ui.set_process_input(false)
	g.get_tree().call_deferred("reload_current_scene")

func press(g:Node2D,id:String) -> bool:
	if switching:return true
	if active and (id.begins_with("ad_") or id.begins_with("cloud_") or id.begins_with("reid_ad:") or id in ["watch","go_daily","expeditions","go_next","again"]):return true
	if not id.begins_with("iron_"):return active and not profile.alive
	if not unlocked(g) or g.next.is_valid() or g.ad_on or g.cloud.busy:return true
	var page:String=g.ui.page
	match id:
		"iron_open":
			if not ((page=="home" and g.mode=="village") or page=="iron_dead"):return true
			confirmed=false
			g.ui.open("iron")
		"iron_confirm":
			if page!="iron" or profile.alive or broken or g.save_locked:return true
			confirmed=true
			g.ui.open("iron_confirm")
		"iron_start":
			if page!="iron_confirm" or not confirmed or profile.alive or broken or g.save_locked:return true
			confirmed=false
			if not active and not g._save():
				g.ui.open("iron")
				return true
			var old:=profile.duplicate(true)
			profile.alive=true
			profile.unlocked=true
			profile.dead=false
			run={"stage":1,"seconds":0.0,"kills":0,"clears":0,"honor":0}
			if not _commit({}):
				profile=old
				g.ui.open("iron")
				g.ui.tip("gem_on","挑戰檔沒有寫入，請確認空間。",true)
				return true
			_reload(g,true)
		"iron_continue":
			if page!="iron" or not profile.alive:return true
			if active:g.ui.open("home")
			elif g._save():_reload(g,true)
		"iron_normal":
			if active and not locked_death and (not profile.alive or g._save()):_reload(g,false)
		"iron_scores":
			return_page=page
			g.ui.open("iron_scores")
		"iron_back":
			confirmed=false
			if page=="iron_scores":g.ui.open(return_page)
			elif page=="iron_confirm":g.ui.open("iron")
			elif active and not profile.alive:
				if not locked_death:_reload(g,false)
			elif page=="iron":g.ui.open("home")
	return true

func tick(g:Node2D,dt:float) -> void:
	if not active or switching:return
	if locked_death:
		retry-=dt
		if retry<=0:
			retry=1.0
			_finish_write()
		return
	if not profile.alive:
		cloak.draw(g,dt)
		return
	if g.mode in ["room","boss"] and g.ui.page=="" and not g.hero.dead() and not g.won:
		run.seconds+=dt
		run.stage=maxi(int(run.stage),g.run_n)
	if g.mode!="room" or not is_instance_valid(g.trail.field) or g.journey.inside() or g.won or g.hero.dead() or g.next.is_valid():
		hunted=0.
		ember_left=0.
	elif dt>0 and g.ui.page=="":
		_embers(g,dt)
	cloak.draw(g,dt)

func _embers(g:Node2D,dt:float) -> void:
	if ember_left>0:
		ember_left=maxf(0.,ember_left-dt)
		if ember_left<=0 and ember_stage==g.run_n:
			g.fx.slam(ember_spot,1.65)
			if not g.hero.safe() and g.hero.spot.distance_squared_to(ember_spot)<2.56:
				g.hero.hurt(g.hero.hp_max*.095,ember_spot,null,"追火")
		return
	var fight:=false
	for unit in g.foes:
		if unit.alive and g.hero.spot.distance_squared_to(unit.spot)<81.:
			fight=true
			break
	if not fight:
		hunted=maxf(0.,hunted-dt*1.8)
		return
	hunted+=dt
	if hunted<9.-minf(g.run_n*.28,2.8):return
	hunted=0.
	ember_spot=g.hero.spot
	ember_stage=g.run_n
	ember_left=1.45
	g.fx.crack(ember_spot,1.8,ember_left)
	g.fx.pool(ember_spot,1.6,Color(1,.36,.08),ember_left)
	g.fervor.warn("追火！離開腳下的裂紋",1.24)

func cleared(g:Node2D) -> void:
	if not active or not profile.alive:return
	var level:int=g.run_n
	if level!=int(run.clears)+1:return
	run.clears=level
	if level in [3,6,10] and not profile.medals.has(str(level)):
		profile.medals[str(level)]=true
		apply(g)
	if level==10:finish(g,true)

func _finish_write() -> bool:
	locked_death=not _commit({})
	if locked_death:return false
	if not _commit({}):
		var stale:=_file(serial-1)
		if FileAccess.file_exists(stale):DirAccess.remove_absolute(ProjectSettings.globalize_path(stale))
	return true

func finish(g:Node2D,completed:=false) -> void:
	if not active or not profile.alive or rolled:return
	rolled=true
	g.trail.active=false
	profile.alive=false
	profile.dead=not completed
	var score:=run.duplicate(true)
	score.job=str(g.hero.job.name)
	score.when=Time.get_date_string_from_system()
	score.stage=maxi(int(score.stage),g.run_n)
	score.honor=maxi(1,int(score.kills)+100*int(score.clears)+(500 if completed else 0))
	profile.last=score
	profile.honor+=score.honor
	profile.scores.append(score)
	profile.scores.sort_custom(func(x:Dictionary,y:Dictionary):
		if (x.get("clears",0)==10)!=(y.get("clears",0)==10):return x.get("clears",0)==10
		if x.stage!=y.stage:return x.stage>y.stage
		if x.seconds!=y.seconds:return x.seconds>y.seconds
		return x.kills>y.kills)
	_finish_write()
