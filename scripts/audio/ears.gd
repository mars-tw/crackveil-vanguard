extends Node
const MUSIC:={"village":-5.0,"explore":-9.0,"battle":-6.0,"boss":-4.5,"win":-3.0}
var hero_at:=Vector2.ZERO
var decks:=[AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var live:=0
var want:=""
var hum:=AudioStreamPlayer.new()
var steps:=0.0
var extra
var job_id:="vanguard"
var cast_action:=""
var boss_id:=""
var foe_ids:Dictionary={}
var nearest:Dictionary={}
var _set_drop:=false

func _ready() -> void:
	E.boot_mark("A00")
	AudioDirector.load_set("res://audio/sfx")
	extra=preload("res://scripts/audio/r17_bank.gd").new(AudioDirector)
	_register_set_cue()
	for d in decks:
		d.bus="Music"
		d.volume_db=-60
		add_child(d)
	hum.bus="SFX"
	hum.volume_db=-60
	add_child(hum)
	E.boot_mark("A01")
	E.swing.connect(_swing)
	E.hit.connect(_hit)
	E.blocked.connect(func(_a):AudioDirector.play("block"))
	E.died.connect(func(a,k,s,_f):_enemy(k,a,"died",s))
	E.tell.connect(_enemy.bind("tell"))
	E.struck.connect(_enemy.bind("struck"))
	E.hero_hurt.connect(func(_a):AudioDirector.play("hero_hurt"))
	E.hero_down.connect(func():AudioDirector.play("hero_down"))
	E.stepped.connect(func(_a):AudioDirector.play("step_stone"))
	E.seal_lit.connect(func(_a):
		if AudioDirector.tape_t<0:
			if not hum.stream:hum.stream=AudioDirector.ambient_stream("seal_hum")
			hum.play())
	E.seal_near.connect(func(v):
		if AudioDirector.tape_t>=0:AudioDirector.tape.append([AudioDirector.tape_t,"hum",lerpf(-34,-8,v)])
		hum.volume_db=lerpf(hum.volume_db,lerpf(-34,-8,v),.1))
	E.sealed.connect(func(_a):
		hum.stop()
		AudioDirector.play("seal_done"))
	E.door_opened.connect(func(_a):AudioDirector.play("door_open"))
	E.bell_hit.connect(func(_a):AudioDirector.play("bell_big"))
	E.bell_broken.connect(func(_a):AudioDirector.play("bell_break"))
	E.pillar_broken.connect(func(_a):AudioDirector.play("pillar_break"))
	E.loot_dropped.connect(_loot)
	E.worn.connect(func(_i):AudioDirector.play("equip"))
	E.boss_phase.connect(func(_n):_boss("phase","oni_roar"))
	E.boss_down.connect(func(_a):_boss("down","oni_down"))
	E.ui.connect(func(k):AudioDirector.play("loot_drop" if k=="coin" else k,-14.0 if k=="coin" else 0.0))
	E.place.connect(_place)

func enter_room(job:String,battle:=true) -> void:
	extra.release_room()
	boss_id=""
	foe_ids.clear()
	nearest.clear()
	cast_action=""
	job_id=job
	if not battle:return
	extra.warm("hero",job)
	extra.warm("item","drop_darkgold")

func prepare_foe(kind:String,art:String) -> void:
	if foe_ids.has(kind):return
	var id:=art.get_file()
	if extra.resolve("foe",id,"tell")=="":id=kind
	foe_ids[kind]=id
	extra.warm("foe",id)

func prepare_boss(id:String) -> void:
	boss_id=id
	extra.warm("boss",id)

func _swing(kind:String,_at:Vector2) -> void:
	var action:=cast_action if kind=="skill" and cast_action!="" else kind
	cast_action=""
	if not extra.play("hero",job_id,action):
		AudioDirector.play({"atk1":"swing_light","atk2":"swing_light","atk3":"swing_heavy","skill":"spin_start","dodge":"dodge"}[kind])

func _boss(action:String,fallback:String,db:=0.0) -> void:
	if not extra.play("boss",boss_id,action,db):AudioDirector.play(fallback,db)

func _enemy(kind:String,at:Vector2,action:String,stuff:="") -> void:
	var dist:=hero_at.distance_squared_to(at)
	if kind in ["oni","warden"]:
		_boss(action,"oni_tell" if action=="tell" else "oni_slam",-minf(sqrt(dist)*1.3,12.0))
		return
	if not nearest.has(action) or dist<nearest[action].dist:
		nearest[action]={"dist":dist,"kind":kind,"at":at,"stuff":stuff}

func flush_foes() -> void:
	for action in nearest:
		var pick:Dictionary=nearest[action]
		var k:String=pick.kind
		if extra.play("foe",foe_ids.get(k,k),action,-minf(sqrt(pick.dist)*1.3,12.0)):continue
		match action:
			"tell":_near("hound_tell" if k=="hound" else "puppet_tell",pick.at)
			"struck":
				if k=="puppet":_near("puppet_slam",pick.at)
			"died":
				AudioDirector.play("kill_"+pick.stuff)
				_near("puppet_die" if k in ["puppet","crow"] else "hound_die",pick.at)
	nearest.clear()

func _register_set_cue() -> void:
	var cue:=AudioStreamSynchronized.new()
	cue.stream_count=2
	cue.set_sync_stream(0,preload("res://audio/sfx/r17/shrine_s07_2.ogg"))
	cue.set_sync_stream_volume(0,-1.0)
	cue.set_sync_stream(1,preload("res://audio/sfx/r17/chest_cleared_1.ogg"))
	cue.set_sync_stream_volume(1,-2.5)
	AudioDirector._streams["u61_set_drop"]=[cue]
	AudioDirector._set.sfx["u61_set_drop"]={"gap":.58,"voices":1,"gain":0.,"pitch":0.,"duck":8.}

func report_loot(at:Vector2,tier:int,suit:bool) -> void:
	_set_drop=suit
	E.loot_dropped.emit(at,tier>=6,tier)
	_set_drop=false

func _loot(_at:Vector2,legend:bool,tier:int) -> void:
	if _set_drop:
		AudioDirector.play("u61_set_drop",-3.5 if tier>=7 else 0.)
		if tier<7:return
	if tier>=7 and extra.play("item","drop_darkgold"):return
	AudioDirector.play("loot_legend" if legend else "loot_drop")

func _hit(_at:Vector2,_from:Vector2,stuff:String,level:int,count:int) -> void:
	for i in mini(count,3):
		if i==0:AudioDirector.play(("heavy_" if level>1 else "hit_")+stuff)
		else:get_tree().create_timer(.02*i).timeout.connect(func():AudioDirector.play("hit_"+stuff,-3.0*i))

func _near(name:String,at:Vector2) -> void:
	var d:=at-hero_at
	AudioDirector.play(name,-minf(d.length()*1.3,12.0))

func _place(name:String,mood:String) -> void:
	AudioDirector.ambience({"village":"amb_village","terrace":"amb_summit","ruin":"amb_summit"}.get(name,"amb_courtyard"))
	music(mood)

func music(mood:String) -> void:
	if mood==want:return
	want=mood
	if AudioDirector.tape_t>=0:
		AudioDirector.tape.append([AudioDirector.tape_t,"music:"+mood,0])
		return
	if mood=="":      # 停掉
		for d in decks:d.stop()
		return
	# 配樂是可選資源，沒有曲目的開源包只保留場景音效。
	var path:="res://audio/music/%s.ogg"%mood
	var song:AudioStreamOggVorbis=load(path) as AudioStreamOggVorbis if ResourceLoader.exists(path) else null
	if song==null:
		for deck in decks:deck.stop()
		return
	live=1-live
	var d:AudioStreamPlayer=decks[live]
	song.loop=mood!="win"
	d.stream=song
	var at:=0.0
	if mood in ["battle","explore"] and decks[1-live].playing:at=fposmod(decks[1-live].get_playback_position(),2.0)
	d.volume_db=-40
	d.play(at)

func _process(dt:float) -> void:
	for i in 2:
		var goal:float=MUSIC.get(want,-6.0) if i==live else -60.0
		decks[i].volume_db=move_toward(decks[i].volume_db,goal,dt*(60 if i==live else 38))
		if i!=live and decks[i].volume_db<=-55 and decks[i].playing:decks[i].stop()
