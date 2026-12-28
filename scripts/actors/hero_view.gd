extends "res://scripts/actors/view3d.gd"
## 隊長長什麼樣：模型、換裝、動作。規則都在 hero.gd。
## 之後新長相做好，只換 art/hero 裡的模型和這支的 LOOK 對照表，其他人的程式不用改。
## 接口在 actor_view.gd。備案（固定方向 2D 分層換裝）另寫一支繼承同一個接口，再改 data/classes.json 的 view 就換過去。
const AVATAR:=preload("res://scripts/actors/avatar.gd")
const BIG:=1.16
var avatar:Node3D=AVATAR.new()
var clips:Dictionary={}
var last_yaw:=0.0
var spin:=0.0
var core_tone:=Color.BLACK
var ab_tone:=Color.BLACK
var ab_energy:=0.0
var shell:=0.0
var oil:=OmniLight3D.new()
var aura_light:=OmniLight3D.new()      # 能力變色身邊燈光

func setup(owner_room:Node2D,_hero:Node2D) -> void:
	build(owner_room)
	clips=JSON.parse_string(FileAccess.get_file_as_string(job.anims))
	run_clip=float(clips.run.ground_speed)*BIG
	avatar.shared=shared
	view.add_child(avatar)
	avatar.base_path=job.get("body",avatar.BASE)
	avatar.build()
	avatar.scale=Vector3.ONE*BIG
	for k in job.get("own",{}):avatar.equip(job.own[k])      # 他自己的穿著
	var lc:Array=job.get("lamp_col",[1.0,.56,.22])
	oil.light_color=Color(lc[0],lc[1],lc[2])
	oil.omni_range=1.35
	oil.omni_attenuation=1.3
	view.add_child(oil)
	aura_light.omni_range=2.2
	aura_light.omni_attenuation=1.4
	aura_light.light_energy=0.0
	view.add_child(aura_light)
	mats=avatar.mats
	avatar.play("stand",0.0)

func apply_job(new_job:Dictionary) -> void:
	var old_own:Dictionary=job.get("own",{})
	job=new_job
	for k in old_own:
		if avatar.worn.has(k) and avatar.worn[k].id==old_own[k]:
			avatar.strip(k)
	for k in job.get("own",{}):
		if not avatar.worn.has(k):avatar.equip(job.own[k])
	var lc:Array=job.get("lamp_col",[1.0,.56,.22])
	if core_tone==Color.BLACK:oil.light_color=Color(lc[0],lc[1],lc[2])

func enter(r:Node2D) -> void:
	super(r)
	avatar.shared=shared

## look 空字串＝脫掉，露出他自己那件。胸前小燈和肩帶是縫在大衣上的，換了別的上衣就收起來，不然會浮著
func wear(slot:String,look:String) -> void:
	if look!="":avatar.equip(look)
	elif job.get("own",{}).has(slot):avatar.equip(job.own[slot])
	else:avatar.strip(slot)
	if slot=="core":      # 燈芯自己帶光色，腰燈跟著換
		var t:Array=avatar.worn.core.info.get("light",[]) if avatar.worn.has("core") else []
		core_tone=Color(t[0],t[1],t[2]) if t.size()==3 else Color.BLACK
		oil.light_color=core_tone if t.size()==3 else Color(1.0,.56,.22)
	var coat:bool=avatar.worn.has("top") and avatar.worn.top.id==job.get("own",{}).get("top","")
	for k in ["belt","back"]:
		var mine:String=job.get("own",{}).get(k,"")
		if mine=="":continue
		if avatar.worn.has(k) and avatar.worn[k].id==mine and not coat:avatar.strip(k)
		elif not avatar.worn.has(k) and coat:avatar.equip(mine)

func worn(slot:String) -> String:
	return avatar.worn[slot].id if avatar.worn.has(slot) else ""

func play(clip:String,speed:=1.0,blend:=.12) -> void:
	avatar.play(clip,blend,speed)

func length(clip:String) -> float:
	return float(clips[clip].seconds)

## 動作自己帶的步伐（公尺，前後、左右），規則那邊照著推人，腳才不會滑。
func step(clip:String,from:float,to:float) -> Vector2:
	var line:Array=clips.get(clip,{}).get("root",[])
	if line.size()<2:return Vector2.ZERO
	var at:=func(t:float) -> Vector2:
		var f:=clampf(t*30.0,0,line.size()-1.001)
		var i:=int(f)
		return Vector2(line[i][0],line[i][1]).lerp(Vector2(line[i+1][0],line[i+1][1]),f-i)
	var d:Vector2=at.call(to)-at.call(from)
	return Vector2(-d.y,d.x)*BIG

func place(at:Vector2,facing:Vector2,dt:float,quick:=false,speed:=0.0,low:=false) -> void:
	var goal:=atan2(facing.x,-facing.y)
	yaw=wrapf(yaw+wrapf(goal-yaw,-PI,PI)*(1-exp(-dt*(20 if quick else 15))),-PI,PI)
	if dt>0:
		spin=lerpf(spin,clampf(wrapf(yaw-last_yaw,-PI,PI)/dt,-9,9),1-exp(-dt*9))
		avatar.sway=avatar.sway.lerp(Vector2(clampf(spin*.055,-.5,.5),clampf(speed*.030,0,.16)),1-exp(-dt*7))
		avatar.lean=lerpf(avatar.lean,clampf(spin*.018,-.14,.14)*speed/4.6,1-exp(-dt*10))
	last_yaw=yaw
	avatar.guard=lerpf(avatar.guard,(0.0 if low else guard) if avatar.worn.has("offhand") else 0.0,1-exp(-dt*10))
	avatar.rotation.y=yaw
	avatar.position=v3(at,room.floor_h(at))
	avatar.tick(dt)
	oil.visible=avatar.worn.has("lamp")
	oil.position=_wick()+Vector3(.05,.02,.06).rotated(Vector3.UP,yaw)
	moonlight.light_color=Color(.58,.74,1.0) if room.key==Color.WHITE else Color(1.0,.66,.42)      # 暮色的房間主光是暖的
	moonlight.light_energy=6.4/PI*(1.0-.75*room.dark)
	var lc:Array=job.get("lamp_col",[1.0,.56,.22])
	var def_col:=Color(lc[0],lc[1],lc[2])
	oil.light_color=ab_tone if ab_energy>.15 else (core_tone if core_tone!=Color.BLACK else (def_col if job.get("id","vanguard")!="vanguard" else avatar.flame() if oil.visible else def_col))
	oil.light_energy=1.7+.20*sin(clock*11.3)+.13*sin(clock*23.1)
	aura_light.visible=ab_energy>.05
	if aura_light.visible:
		aura_light.position=avatar.at_bone("spine_03")+Vector3(0,.15,-.35).rotated(Vector3.UP,yaw)
		aura_light.light_color=ab_tone
		aura_light.light_energy=ab_energy*(.88+.16*sin(clock*6.5))
	frame(at,dt)

## 燈芯在哪（3D）。燈掛在左腰，不在骨頭原點上
func _wick() -> Vector3:
	return avatar.wick()

## 燈在地上的正下方（公尺），場地用它照亮石頭
func lamp_at() -> Vector2:
	var p:=_wick()
	return Vector2(p.x,-p.z)

## weapon_tip weapon_root chest head lamp → 底圖座標
func point(name_:String) -> Vector2:
	var p:Vector3
	match name_:
		"weapon_tip":p=avatar.at_bone("prop_r",Vector3(0,blade(),0))
		"weapon_root":p=avatar.at_bone("prop_r",Vector3(0,blade()*.34,0))
		"head":p=avatar.at_bone("head")
		"lamp":p=_wick()
		_:p=avatar.at_bone("spine_03")
	return room.plane.to_px(Vector2(p.x,-p.z),p.y)

func blade() -> float:
	return float(avatar.worn.weapon.info.get("blade",1.0)) if avatar.worn.has("weapon") else 1.0

## 護盾：身上罩一層冷光，薄了就淡
func guard_glow(v:float) -> void:
	if absf(v-shell)<.02:return
	shell=v
	card.set_shader_parameter("shell",v)

## 造型：頭冠、披風、全身。空字串是不戴
func style(head:String,back_:String,suit:String) -> void:
	for q in [["head_look",head],["back_look",back_],["suit_top",suit+"_top" if suit!="" else ""],["suit_gloves",suit+"_gloves" if suit!="" else ""],["suit_shoes",suit+"_shoes" if suit!="" else ""]]:
		if q[1]=="":avatar.strip(q[0])
		elif not avatar.worn.has(q[0]) or avatar.worn[q[0]].id!=q[1]:avatar.equip(q[1])

func set_ability_visual(primary_name:String,accent_name:String,power:float,bright:=0.85) -> void:
	avatar.set_ability_visual(primary_name,accent_name,power,bright)
	if avatar.AB_COLORS.has(primary_name) and power>0.05:
		ab_tone=avatar.AB_COLORS[primary_name][0]
		ab_energy=clampf(power*2.1*bright,0.0,3.2)
	else:
		ab_tone=Color.BLACK
		ab_energy=0.0

func dye(c:Color) -> void:
	avatar.dye(c)

func halo(c:Color) -> void:
	card.set_shader_parameter("halo",Vector3(c.r,c.g,c.b))

func flash(v:float) -> void:
	card.set_shader_parameter("flash",v)

func stats() -> Dictionary:
	return {"view":view.size.x}
