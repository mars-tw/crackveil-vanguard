extends Node2D
## 星契戰寵。衣櫃預覽和單人戰場共用這一支，外觀是逐格手繪圖（assets/art/r111/oath_pets.webp）。
## 攻擊的前兩格各 0.1 秒，第三格（索引 2）碰到敵人才算傷害，和舊版時間相同。
const BOOK := preload("res://scripts/services/oath_book.gd")
const SHEET_PATH := "res://assets/art/r111/oath_pets.webp"
const SHADOW := preload("res://assets/art/ellipse_shadow.png")
const GLOW := preload("res://assets/art/radial_glow.png")
const CELL := 256
const COLUMNS := 6
## 每隻佔三列：待機 4 格加受擊、休息；走或飛 6 格；攻擊 6 格。
const POSES := {"idle": [0, 1, 2, 3], "walk": [6, 7, 8, 9, 10, 11], "attack": [12, 13, 14, 15, 16, 17]}
const SPEED := {"idle": 5.0, "walk": 10.0, "attack": 10.0}
## 圖上的對齊點（雪狼、靈火貓是腳底，鳳凰是身體中心）要放在哪裡、縮多少、影子多寬多淡。
const LOOKS := [
	{"offset": Vector2(0, -116), "scale": 0.44, "ground": 30.0, "body": 30.0, "shadow": 96.0, "depth": 0.85},
	{"offset": Vector2(-18, 10), "scale": 0.56, "ground": 34.0, "body": -4.0, "shadow": 62.0, "depth": 0.5},
	{"offset": Vector2(-8, -116), "scale": 0.42, "ground": 30.0, "body": 30.0, "shadow": 76.0, "depth": 0.85},
]
## 出招後原地停留多久（舊版攻擊動作的長度），之後就跟上隊長，收招動作照樣播完。
const STANCE_SECONDS := 0.4
static var _frames_cache: Dictionary = {}
var leader: Node2D
var hero := -1
var pet := -1
var body: AnimatedSprite2D
var skill_cd := 0.0
var pet_cd := 0.3
var lock: WeakRef
var token := -1
var hits := 0
var procs := 0
var preview := false
var gait := 0.0
var stance := 0.0
var ground: Sprite2D

func setup(actor: Node2D, style: Dictionary) -> void:
	leader=actor
	hero=style.hero
	preview=actor==null
	if not preview:
		global_position=leader.global_position+Vector2(0,-92)
		if hero>=0:
			leader.get("visual").attack_impact.connect(_strike)
	pet=style.pet
	if pet<3:
		return
	var look:Dictionary=LOOKS[pet-3]
	ground=Sprite2D.new()
	ground.texture=SHADOW
	ground.scale=Vector2(look.shadow/100.0,look.shadow/125.0)
	ground.position=Vector2(0,look.ground-16.0*ground.scale.y)
	ground.modulate=Color(1,1,1,look.depth*1.9)
	add_child(ground)
	# 身後一圈淡淡的星契光，黑貓站在暗地圖上才不會融進去。
	var halo:=Sprite2D.new()
	halo.texture=GLOW
	halo.scale=Vector2(0.62,0.50)
	halo.position=Vector2(0,-14)
	halo.modulate=Color(BOOK.COLORS[pet-3],0.34)
	add_child(halo)
	body=AnimatedSprite2D.new()
	body.sprite_frames=frames_for(pet-3)
	body.offset=look.offset
	body.scale=Vector2.ONE*look.scale
	body.position=Vector2(0,look.body)
	body.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(body)
	body.frame_changed.connect(_impact)
	body.animation_finished.connect(_recover)
	body.play(&"idle")

## 三隻共用一張圖集，只在有人帶星契戰寵時才載入。
static func frames_for(index: int) -> SpriteFrames:
	if _frames_cache.has(index):
		return _frames_cache[index]
	var atlas := load(SHEET_PATH) as Texture2D
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for state in POSES:
		frames.add_animation(state)
		frames.set_animation_loop(state, state!="attack")
		frames.set_animation_speed(state, SPEED[state])
		for pose in POSES[state]:
			var cell: int = index * COLUMNS * 3 + int(pose)
			var tex := AtlasTexture.new()
			tex.atlas = atlas
			tex.region = Rect2((cell % COLUMNS) * CELL, (cell / COLUMNS) * CELL, CELL, CELL)
			tex.filter_clip = true
			frames.add_frame(state, tex)
	_frames_cache[index] = frames
	return frames


func _recover() -> void:
	lock=null
	stance=0.0
	body.play(&"idle")

func _strike() -> void:
	if skill_cd>0 or not get_parent()._active():
		return
	var origin := leader.global_position
	var enemy: Node2D=get_parent()._nearest(origin,310.0 if hero!=1 else 148.0)
	if not is_instance_valid(enemy):
		return
	skill_cd=3.0 if hero==0 else 4.0
	procs+=1
	match hero:
		0:
			var direction:=origin.direction_to(enemy.global_position)
			var end:=origin+direction*315
			get_parent()._flash(origin,end,false,BOOK.COLORS[0])
			var count:=0
			for unit in EntityFactory.get_enemies_in_radius(origin,315):
				if is_instance_valid(unit) and unit.is_active:
					var offset: Vector2=unit.global_position-origin
					if offset.dot(direction)>=0 and absf(offset.cross(direction))<27:
						_damage(unit,origin,24.0)
						count+=1
						if count==4:
							break
		1:
			get_parent()._burst(origin,148.0,19.0,BOOK.COLORS[1],"soul")
		2:
			get_parent()._flash(enemy.global_position,origin,false,BOOK.COLORS[2])
			leader.call("heal",float(leader.get("max_hp"))*0.02)

func _damage(unit: Node2D, origin: Vector2, power: float, is_pet := false) -> void:
	var fx := GameManager.gear_effects
	var hit := fx.begin("pet" if is_pet else "oath") if fx.enabled else {}
	var dealt := fx.strike(hit,unit,power*GameManager.get_outgoing_damage_multiplier(leader,false),origin)
	GameManager.record_weapon_damage(leader,"oath",dealt,"",unit)

func _impact() -> void:
	if preview or body.animation!=&"attack" or body.frame!=2 or lock==null:
		return
	var unit: Node2D=lock.get_ref()
	lock=null
	if not get_parent()._active() or not is_instance_valid(unit) or not unit.is_active or unit.spawn_token!=token:
		return
	var end:=unit.global_position
	if global_position.distance_to(end)>360*GameManager.gear_effects.companion_range(false):
		return
	if pet==3:
		global_position=global_position.move_toward(end,minf(95,global_position.distance_to(end)))
	get_parent()._flash(global_position,end,true,BOOK.COLORS[pet-3])
	hits+=1
	_damage(unit,global_position,22.0 if pet==3 else 14.0,true)
	if pet==4:
		get_parent()._burst(end,96.0,10.0,BOOK.COLORS[1],"soul",unit)
	elif pet==5 and hits%3==0:
		leader.call("add_temporary_shield",12.0,2.2)
		get_parent()._flash(global_position,leader.global_position,true,BOOK.COLORS[2])

func _process(delta: float) -> void:
	if not preview and not get_parent()._active():
		return
	skill_cd=maxf(0.0,skill_cd-delta)
	if pet<3:
		return
	pet_cd-=delta
	gait+=delta*6.0
	stance=maxf(0.0,stance-delta)
	if pet==4:
		body.position.y=float(LOOKS[1].body)+3.0*sin(gait*0.5)
	if preview:
		if body.animation==&"attack":
			return
		if pet_cd<=0:
			pet_cd=2.4
			body.play(&"attack")
		return
	if stance>0.0:
		return
	var home:=leader.global_position+Vector2(32*sin(gait*0.18),-92)
	var distance:=global_position.distance_to(home)
	if distance>6:
		scale.x=-absf(scale.x) if home.x<global_position.x else absf(scale.x)
		global_position=global_position.move_toward(home,delta*maxf(280,distance*5.0))
	if body.animation!=&"attack":
		body.play(&"walk" if distance>12 else &"idle")
	if pet_cd>0:
		return
	pet_cd=0.18
	var target: Node2D
	var best:=-INF
	for unit in EntityFactory.get_enemies_in_radius(global_position,306*GameManager.gear_effects.companion_range(false)):
		if not is_instance_valid(unit) or not unit.is_active:
			continue
		var score:=-global_position.distance_to(unit.global_position)
		if pet==3 and (unit.is_elite or unit.is_boss):
			score+=400.0
		if score>best:
			best=score
			target=unit
	if target!=null:
		scale.x=-absf(scale.x) if target.global_position.x<global_position.x else absf(scale.x)
		lock=weakref(target)
		token=target.spawn_token
		pet_cd=1.55
		stance=STANCE_SECONDS
		body.play(&"attack")
