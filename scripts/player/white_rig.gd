extends Node2D
## Modular two-dimensional rig. No weapon is part of a body cel. The two-link
## chains, moving feet, shoulders and grip are sampled from one pose clock.
## This Node2D has no collider and never applies damage in a preview.
signal impact(job:String,frame:int,grip:Transform2D)
signal motion_finished(clip:String)
const LIBRARY:=preload("res://scripts/player/rig_library.gd")
const PRESET:=preload("res://scripts/player/rig_preset.gd")
@export var preset:PRESET
const MOTIONS:=["idle","walk","attack","hurt","death"]
const WALK:=[[13,0,0],[6.5,0,0],[0,0,0],[-6.5,0,0],[-13,0,0],[-10,-5,21],[0,-9,3],[11,-6,-13]]
const MOTION:=preload("res://scripts/player/rig_motion.gd")
var _keys:Dictionary={}
var _display:=PackedFloat32Array()
var _incoming:=PackedFloat32Array()
var _transition_seconds:=0.0
var _transition_duration:=0.1
const HURT:=[[-2,1,-10,-16,-6,12,-9,8,0],[-6,6,-20,-12,-17,5,-17,27,0],[-3,3,-8,-15,-10,12,-14,15,0],[0,0,0,-12,0,18,-10,0,0]]
const FALL:=[[0,2,-4,-13,-7,14,-11,0,0],[-2,10,-13,-12,-11,9,-14,11,0],[-5,21,-32,-14,-10,3,-17,38,0],[-5,32,-53,-23,2,-6,-8,58,0],[-4,43,-78,-20,5,-26,0,87,0],[0,49,-88,-18,5,-32,2,95,0]]
const LOOK:=LIBRARY.LOOK
const SWING:=LIBRARY.SWING
const DYES:=preload("res://scripts/services/oath_book.gd").DYES
const Z:={"mainhand":13,"offhand":6,"helm":9,"guard":3,"gloves":12,"belt":4,"boots":0,"amulet":4,"ring1":16,"ring2":7,"core":5,"cloak":-12,"ear_near":10,"ear_far":1,"shoulder_near":11,"shoulder_far":0,"back_high":-10,"scabbard":2,"aura":-18,"trail":-13,"tip":13}
var _dressed:=false
var _style:=""
var _off:=""
var _variant:=0
var _phase:=-1.0
var _book_open:Texture2D
var _book_cover:Texture2D
var _role_tint:=Color.WHITE
var library:=LIBRARY.new()
var body_id:="broad"
var job_id:="captain"
var gear:Dictionary={}
var action:="idle"
var frame_index:=0
var attachments:Dictionary={}
var sockets:Dictionary={}
var parts:Dictionary={}
var joints:Dictionary={}
var flipped:=false
var running:=true
var elapsed:=0.0
var _cast:=false
var _ready_once:=false
var _body:Dictionary
var _job:Dictionary
var _rig:=Node2D.new()
var _layer:=Node2D.new()
var _marks:=Node2D.new()

func _ready() -> void:
	if not _ready_once and preset and not preset.install(self):
		push_error("Invalid mannequin preset. Using the default unarmed body.")
	if not _ready_once:configure(body_id,job_id,gear)

func _setup() -> void:
	_ready_once=true
	_rig.name="Facing"
	_layer.name="Mannequin"
	_marks.name="Mounts"
	add_child(_rig)
	_rig.add_child(_layer)
	_rig.add_child(_marks)
	_rig.scale.x=-1.0 if flipped else 1.0
	for slot in LIBRARY.ATTACHMENTS.values():
		for target in slot:_socket(target)
	for target in LIBRARY.EXTRA:_socket(target)
	for p in ["head","torso","hips"]:
		_piece(p,p,8 if p=="head" else 1 if p=="torso" else 0)
	for kind in ["shoulder","flow","cape"]:_piece(kind,kind,11 if kind=="shoulder" else -9 if kind=="flow" else -12)
	for side in ["near","far"]:
		var near:bool=side=="near"
		for p in ["arm","forearm","thigh","shin","foot","fist","palm"]:
			var depth:int={"arm":10,"forearm":11,"thigh":-2,"shin":-2,"foot":-1,"fist":15,"palm":15}[p]
			if not near:depth=-5 if p in ["arm","forearm","thigh","shin","foot"] else 5
			_piece(p+"_"+side,p,depth)

func _socket(id:String) -> void:
	var mark:=Marker2D.new()
	mark.name=id
	sockets[id]=mark
	_marks.add_child(mark)

func _piece(id:String,kind:String,depth:int) -> void:
	var part:=Sprite2D.new()
	part.name=id
	part.z_index=depth
	part.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	part.set_meta("part",kind)
	if id.ends_with("_far"):part.self_modulate=Color(.80,.84,.91)
	parts[id]=part
	_layer.add_child(part)

func configure_character(job:String,loadout:Dictionary,skin:Dictionary={}) -> bool:
	if not LOOK.CUTS.has(job):return false
	var selected:=loadout.duplicate()
	var legacy:Dictionary=skin.get("legacy",{})
	if skin.get("hidden_helm",false):selected.erase("helm")
	var code:=int(skin.get("legacy_weapon",0))
	for channel in ["guard","boots","core","mainhand","helm","cloak"]:
		if selected.has(channel):continue
		var tex:Texture2D=legacy.get(channel)
		if channel=="helm":tex=null if skin.get("hidden_helm",false) else skin.get("crown")
		if channel=="cloak":tex=skin.get("wing")
		if not tex:continue
		var key:="_legacy"+(str(code) if channel=="mainhand" else str(channel))
		var size:=Vector2(8,8)
		var pin:=Vector2(.5,.5)
		match channel:
			"mainhand":
				var h:float=SWING.ITEMS.get(key,["",50.0])[1]
				size=Vector2(h*tex.get_width()/tex.get_height(),h)
				pin=Vector2(.5,.75 if code in [2,3] else .82)
			"helm":size=Vector2(24,23);pin=Vector2(.52,.77)
			"cloak":size=Vector2(88,75);pin=Vector2(.5,.42)
			"guard":size=Vector2(16,15)
			"boots":size=Vector2(18,22);pin=Vector2(.36,.75)
		library.additions[key]={"slot":channel,"texture":tex,"size":size,"pivot":pin,"offset":Vector2.ZERO,"rotation":0.0}
		selected[channel]=key
	# A starter weapon represents the existing basic action even with no
	# loot. The visibility fallback never enters inventory or changes stats.
	if not selected.has("mainhand"):
		selected.mainhand={"captain":"base01","necromancer":"base02","storm":"base03"}[job]
		if not selected.has("offhand"):selected.offhand={"captain":"base05","necromancer":"base06","storm":"base04"}[job]
	return _configure("broad" if job=="captain" else "lean",job,selected,true,skin)

func configure(body:String,job:String,loadout:Dictionary) -> bool:
	return _configure(body,job,loadout,false,{})

func _configure(body:String,job:String,loadout:Dictionary,dressed:bool,skin:Dictionary) -> bool:
	if not library.profiles.has(body) or not library.jobs.has(job):return false
	var incoming:={}
	for key in loadout:
		var worn:Variant=loadout[key]
		if worn is Dictionary and worn.get("prototype",false):continue
		var id:String=str(worn.get("definition_id","")) if worn is Dictionary else str(worn)
		if not library.accepts(key,id):return false
		incoming[key]=id
	if not _ready_once:_setup()
	body_id=body
	job_id=job
	_body=library.profiles[body]
	_job=library.jobs[job]
	_keys.clear()
	gear=incoming
	_dressed=dressed
	_phase=-1
	_incoming.clear()
	_display.clear()
	_style=SWING.style_for(gear.get("mainhand","")) if job in LIBRARY.JOBS else ""
	_off=SWING.support_for(gear.get("offhand",""),_style)
	_role_tint=DYES[clampi(int(skin.get("dye",0)),0,DYES.size()-1)]
	_rig.modulate=skin.get("tint",Color.WHITE)
	parts.head.z_index=2 if _dressed else 8
	for part in parts.values():
		var kind:String=part.get_meta("part")
		part.visible=_dressed or kind in LIBRARY.PARTS
		if not part.visible:continue
		part.texture=LOOK.part(job,kind) if _dressed else library.get_part(body,kind)
		part.modulate=_role_tint if kind not in ["head","flow","palm"] else Color.WHITE
	if _dressed:
		parts.flow.visible=job!="captain"
		parts.cape.visible=not gear.has("cloak")
		parts.torso.visible=not gear.has("guard") or gear.guard=="_legacyguard"
	_book_open=LOOK.cut(LOOK.GRIMOIRE) if _off=="book" else null
	_book_cover=library.art(gear.offhand) if _off=="book" else null
	for slot in attachments:
		for node in attachments[slot]:
			node.get_parent().remove_child(node)
			node.queue_free()
	attachments.clear()
	for channel in gear:
		var id:String=gear[channel]
		var bp:=library.preset(channel,id,_body)
		var mount_list:Array=LIBRARY.ATTACHMENTS.get(channel,[channel])
		attachments[channel]=[]
		if id=="_legacyguard":mount_list=["shoulder_near","shoulder_far"]
		for target in mount_list:
			var z:int=Z.get(channel,3)
			if target=="ankle_far":z=-4
			if target=="shoulder_near":z=11
			if target=="shoulder_far":z=-4
			if target=="wrist_far":z=-3
			if target=="finger_far":z=5
			if channel=="helm" and id in LOOK.HOODS:z=1 if _dressed else 7
			var art:=library.glove_cuff(id) if channel=="gloves" and not library.additions.has(id) else library.art(id)
			_attach(channel,id,target,art,bp,z)
			if channel=="helm" and id in LOOK.HOODS:_drape_hood(id,art,bp)
		if id=="uniq_01":
			var sheath:=gear.has("offhand")
			_attach(channel,id,"scabbard" if sheath else "support",LIBRARY.ART.dagger(true),
				{"size":Vector2(9,32) if sheath else Vector2(11,37),"pivot":Vector2(.44,.75),"rotation":0.0,"offset":Vector2.ZERO},2 if sheath else 4)
	frame_index=clampi(frame_index,0,frame_count(action)-1)
	_pose()
	return true

func _drape_hood(id:String,art:AtlasTexture,bp:Dictionary) -> void:
	# One continuous UV crop of the existing fabric. The rear sprite and
	# this front flap share the exact same atlas, scale and brow anchor.
	var source:=art.region
	var pin:Vector2=source.position+source.size*bp.pivot
	var contour:=PackedVector2Array([source.position,Vector2(source.end.x,source.position.y)])
	for row in LOOK.BRIMS[id]:contour.append(Vector2(row[1],row[0]))
	contour.append(source.end-Vector2(source.size.x,0))
	var flap:=Polygon2D.new()
	flap.name="Brim"
	flap.polygon=Transform2D(0.0,-pin)*contour
	flap.uv=contour
	flap.texture=art.atlas
	flap.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var rear:Sprite2D=attachments.helm[0]
	flap.z_index=(2 if _dressed else 9)-rear.z_index
	rear.add_child(flap)

func _attach(slot:String,id:String,target:String,art:Texture2D,profile:Dictionary,depth:int) -> void:
	var node:=Sprite2D.new()
	node.name=slot+"_"+id
	node.texture=art
	node.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.z_index=depth
	node.position=profile.offset
	node.rotation=profile.rotation
	node.offset=(Vector2(.5,.5)-profile.pivot)*art.get_size()
	node.scale=profile.size/art.get_size()
	node.set_meta("definition_id",id)
	node.set_meta("anchor",target)
	sockets[target].add_child(node)
	attachments[slot].append(node)

func face_left(value:bool) -> void:
	flipped=value
	_rig.scale.x=-1.0 if value else 1.0

func frame_count(clip:String) -> int:
	if clip=="attack":return library.jobs[job_id].attack.size()
	return {"idle":6,"walk":WALK.size(),"hurt":HURT.size(),"death":FALL.size()}.get(clip,0)

func play_motion(clip:String) -> void:
	if not clip in MOTIONS:return
	if not _ready_once:_setup_default()
	_incoming=_display.duplicate()
	_transition_seconds=0
	_transition_duration=minf(.12,.90/float(_job.fps)) if clip=="attack" else .065 if clip=="hurt" else .115
	action=clip
	running=true
	_cast=false
	frame_index=0
	elapsed=0
	_pose()

func _setup_default() -> void:
	configure(body_id,job_id,gear)

func sync_character(clip:String,frame:int,progress:float,count:int,facing_left:bool,variant:int) -> void:
	# The battle sprite alone owns time, impact and completion signals.
	if not _ready_once or count<=0 or clip not in MOTIONS:return
	set_process(false)
	face_left(facing_left)
	var cursor:=clampf(frame+progress,0,float(count)-.00001)*frame_count(clip)/float(count)
	var previous:=_phase
	var switched:=action!=clip or (clip=="attack" and (_variant!=variant or cursor+.001<_phase))
	if switched:
		_incoming=_display.duplicate()
		_transition_duration=.072 if clip=="attack" else .085
		_transition_seconds=0
		previous=0
	if _variant!=variant:
		_keys.erase("attack")
		_variant=clampi(variant,0,4)
	action=clip
	running=true
	_phase=cursor
	var fps:float=_job.fps if clip=="attack" else 5.0 if clip=="idle" else 11.0
	if previous<0:_incoming.clear()
	elif not _incoming.is_empty():
		_transition_seconds+=fposmod(cursor-previous,frame_count(clip))/fps
		if _transition_seconds>=_transition_duration:_incoming.clear()
	frame_index=floori(cursor)
	elapsed=(cursor-frame_index)/fps
	_pose()

func seek_motion(clip:String,index:int) -> void:
	if not clip in MOTIONS:return
	if not _ready_once:_setup_default()
	running=false
	_incoming.clear()
	action=clip
	elapsed=0
	frame_index=clampi(index,0,frame_count(clip)-1)
	_pose()

func _process(delta:float) -> void:
	if not running or not _ready_once or not visible:return
	elapsed+=delta
	_transition_seconds+=delta
	if _transition_seconds>=_transition_duration:_incoming.clear()
	var fps:float=_job.fps if action=="attack" else 5.0 if action=="idle" else 11.0
	var duration:=1.0/fps
	while elapsed+0.0000001>=duration and running:
		elapsed=maxf(0,elapsed-duration)
		if frame_index>=frame_count(action)-1:
			if action in ["idle","walk"]:frame_index=0
			else:
				var finished:=action
				if action=="death":running=false
				else:play_motion("idle")
				motion_finished.emit(finished)
				return
		else:frame_index+=1
		if action=="attack" and frame_index==_job.impact and not _cast:
			# Even when a long frame spans the impact, listeners receive
			# exactly the authored grip pose and only a single notification.
			_pose(true)
			_cast=true
			impact.emit(job_id,frame_index,sockets.grip.global_transform)
	_pose()

func _mount(id:String,pos:Vector2,angle:=0.0) -> void:
	var joint:Node2D=sockets[id]
	joint.position=pos
	joint.rotation=angle

func _show(id:String,at:Vector2,size:Vector2,pivot:=Vector2(.5,.5),rot:=0.0) -> void:
	var part:Sprite2D=parts[id]
	var d:=part.texture.get_size()
	part.offset=(Vector2(.5,.5)-pivot)*d
	part.scale=size/d
	part.rotation=rot
	part.position=at

func _link(id:String,a:Vector2,b:Vector2,across:float,p1:Vector2,p2:Vector2) -> void:
	var axis:=b-a
	var h:=maxf(1.0,axis.length()/(p2.y-p1.y))
	var span:=(p2-p1)*Vector2(across,h)
	h*=axis.length()/maxf(.1,span.length())
	_show(id,a,Vector2(across,h),p1,axis.angle()-((p2-p1)*Vector2(across,h)).angle())

# Analytic two-bone IK. Reach clamps to the limb instead of stretching the
# art. The hand, grip, glove, ring and weapon share the solved end point.
func solve(a:Vector2,target:Vector2,upper:float,lower:float,bend:float) -> Array:
	var length:=clampf(a.distance_to(target),absf(upper-lower)+.2,upper+lower-.08)
	var axis:=(target-a).normalized() if a!=target else Vector2.DOWN
	var reach:=(upper*upper-lower*lower+length*length)/(2*length)
	var height:=sqrt(maxf(0,upper*upper-reach*reach))
	return [a+axis*reach+Vector2(-axis.y,axis.x)*height*bend,a+axis*length]

func _rest_angle() -> float:
	return SWING.POSES[_style][0][7] if not _style.is_empty() else _job.rest

func _key(frame:int) -> PackedFloat32Array:
	var cast:=action=="attack"
	var walk:=action=="walk"
	var dead:=action=="death"
	var reading:=float(frame)
	var swing:=cos(reading*TAU/8) if walk else 0.0
	var bob:=cos(reading*TAU/6) if action=="idle" else 0.0
	var k:Array
	if dead or action=="hurt":
		k=FALL[frame].duplicate() if dead else HURT[frame].duplicate()
		k[7]+=_rest_angle()
	elif not _style.is_empty():
		if cast:k=SWING.attack(_style,job_id,_off,frame,_variant)
		else:k=SWING.ready(_style,job_id,_off,swing,walk,bob)
	elif cast:k=_job.attack[frame]
	else:
		k=[0,absf(swing)*2+bob*.75,6 if walk else bob*1.2,-12-10*swing,-3-absf(swing)*3,19+swing*7,-13+bob,_job.rest+swing*8,0]
	var root:=Vector2(k[0],1+k[1])
	var lean:=deg_to_rad(k[2])
	var targets:=[Vector2(k[3],k[4]),Vector2(k[5],k[6])]
	var cloth:=.16+lean*.56-bob*.04
	if walk:cloth+=.23+sin(reading*TAU/8)*.09
	if cast:cloth+=[.02,.09,.34,.37,.2,.05][frame] if frame<6 else 0.0
	var second:float=k[9] if k.size()>9 else 0.0
	var pose:=PackedFloat32Array([root.x,root.y,lean,0,0,0,0,deg_to_rad(k[7]),float(k[8]),0,0,0,0,0,0,0,deg_to_rad(second),cloth,bob+swing])
	var fall:=clampf((reading-1.0)/4.0,0,1) if dead else 0.0
	var length:float=_body.reach
	for i in 2:
		var sign_x:=-1.0 if i==0 else 1.0
		var shoulder:=root+Vector2(sign_x*float(_body.chest)*.38,-28).rotated(lean)
		var arm:=solve(shoulder,root+targets[i],16.5*length,17.7*length,1.0)
		pose[3+2*i]=(arm[0]-shoulder).angle()
		pose[4+2*i]=(arm[1]-arm[0]).angle()
		var foot:=Vector2(sign_x*13,52)
		var toe:=0.0
		if walk:
			var stride:Array=WALK[(frame+4*i)%8]
			foot=Vector2(stride[0]+sign_x*3.5,52+stride[1])
			toe=deg_to_rad(stride[2])
		if cast:
			var advance:=clampf(.25+root.x*.07,0,1)
			if i==1:foot.x+=8*advance
			else:foot.x-=2.0
		if dead:
			foot=foot.lerp(Vector2(45+i*9,51-i*4),fall)
			toe=-1.25*fall
		pose[10+3*i]=foot.x
		pose[11+3*i]=foot.y
		pose[12+3*i]=toe
	return pose

func _pose(exact:=false) -> void:
	if not _keys.has(action):
		var keys:=[]
		for frame in frame_count(action):keys.append(_key(frame))
		_keys[action]=keys
	var fps:float=_job.fps if action=="attack" else 5.0 if action=="idle" else 11.0
	var sub:=0.0 if exact or not running else clampf(elapsed*fps,0,1)
	var pose:=MOTION.read(_keys[action],frame_index,sub,action in ["walk","idle"])
	if action=="walk":
		# Four support keys cover 26 units at a constant ground speed.
		# The other half lifts, swings through, then lands heel first.
		for i in 2:
			var phase:=fmod(frame_index+sub+i*4,8)
			if phase<=4:
				pose[10+3*i]=13.0-6.5*phase+(-3.5 if i==0 else 3.5)
				pose[11+3*i]=52
	if not exact and not _incoming.is_empty():
		pose=MOTION.transition(_incoming,pose,_transition_seconds/_transition_duration)
	_display=pose
	var root:=Vector2(pose[0],pose[1])
	var lean:=float(pose[2])
	var blade:=rad_to_deg(pose[7])
	var magic:=pose[8]>=.5
	var dead:=action=="death"
	var walk:=action=="walk"
	var chest:float=_body.chest
	var hip:float=_body.hip
	var muscle:float=_body.limb
	var length:float=_body.reach
	var head:float=_body.head
	var torso:=root+Vector2(0,-3).rotated(lean)
	var neck:=torso+Vector2(1,-33).rotated(lean)
	var skull:=neck+Vector2(2,-7).rotated(lean*.76)
	var roll:=lean if dead else lean*.6
	var face_size:=Vector2(22,23)*head if _dressed else Vector2(16,21)*head
	var eye_pos:=skull+Vector2(3.7,.6).rotated(roll)*head
	var head_angle:=roll
	if _dressed:
		head_angle+=float(LOOK.CANT[job_id])
		var gaze:Vector2=LOOK.EYES[job_id]
		skull=eye_pos-((gaze-Vector2(.5,.5))*face_size).rotated(head_angle)
		_show("hips",root+Vector2(0,-5),Vector2(hip*1.58,23 if job_id=="captain" else 28),Vector2(.55,.1),lean*.4+pose[17]*.17)
		if parts.cape.visible:
			_show("cape",neck+Vector2(-6,2).rotated(lean),Vector2(39,67),Vector2(.71,.09),pose[17])
		if parts.flow.visible:
			var tie:=skull+Vector2(-4,-3.1 if job_id=="storm" else 0).rotated(head_angle)
			_show("flow",tie,LOOK.HAIR[job_id][0],LOOK.HAIR[job_id][1],pose[17]*.64)
	else:_show("hips",root,Vector2(hip,14),Vector2(.5,.5),lean*.5)
	_show("torso",torso,Vector2(chest,36),Vector2(.51,.94),lean)
	_show("head",skull,face_size,Vector2(.5,.5),head_angle)
	joints={"hip":root,"neck":neck,"head":skull}
	var spine:=root+Vector2(0,-20).rotated(lean)
	_mount("chest",spine,lean)
	_mount("waist",root+Vector2(0,-5).rotated(lean),lean*.65)
	_mount("crown",eye_pos+Vector2(0,-2.05).rotated(roll)*head,roll)
	_mount("neck",neck+Vector2(1,4).rotated(lean),lean)
	_mount("heart",spine+Vector2(2,3).rotated(lean),lean)
	_mount("back",neck+Vector2(-6,3).rotated(lean),pose[17])
	_mount("back_high",neck+Vector2(-5,-3).rotated(lean),lean)
	_mount("scabbard",root+Vector2(-8,0).rotated(lean),-2.62+lean*.6)
	_mount("aura",root)
	_mount("ear_near",skull+Vector2(-5,1).rotated(roll),roll)
	_mount("ear_far",skull+Vector2(6,1).rotated(roll),roll)
	for i in 2:
		var side:="near" if i==0 else "far"
		var sign_x:=-1.0 if i==0 else 1.0
		var hip_pos:=root+Vector2(sign_x*hip*.286,2).rotated(lean*.5)
		var target:=Vector2(pose[10+3*i],pose[11+3*i])
		var toe:=pose[12+3*i]
		var reach:=maxf(49.7,hip_pos.distance_to(target)+.12) if not dead else 52.0
		var leg:=solve(hip_pos,target,reach*.50,reach*.50,-1.0)
		var knee:Vector2=leg[0]
		var ankle:Vector2=leg[1]
		joints["hip_"+side]=hip_pos
		joints["knee_"+side]=knee
		joints["ankle_"+side]=ankle
		_link("thigh_"+side,hip_pos,knee,13.5*muscle,Vector2(.58,.13),Vector2(.43,.91))
		var booted:=gear.has("boots")
		# Both ends share the boot's true upper opening. A planted sole can
		# stay level even when the knee travels forward in a deep lunge.
		var boot_angle:=lerp_angle((ankle-knee).angle()-PI/2,toe,.62)
		var lower:=ankle+Vector2(-.6,-10).rotated(boot_angle) if booted else ankle
		_link("shin_"+side,knee,lower,11.3*muscle,Vector2(.58,.12),Vector2(.44,.92))
		_show("foot_"+side,ankle,Vector2(14,10),Vector2(.27,.32),toe)
		parts["foot_"+side].visible=not booted
		_mount("ankle_"+side,ankle,boot_angle)
		var shoulder:=root+Vector2(sign_x*chest*.38,-28).rotated(lean)
		var elbow:=shoulder+Vector2.from_angle(pose[3+2*i])*16.5*length
		var palm:=elbow+Vector2.from_angle(pose[4+2*i])*17.7*length
		var toward:=(palm-elbow).normalized()
		var wrist:=palm-toward*3
		var angle:=toward.angle()-PI/2
		joints["shoulder_"+side]=shoulder
		joints["elbow_"+side]=elbow
		joints["hand_"+side]=palm
		_link("arm_"+side,shoulder,elbow,10.8*muscle,Vector2(.48,.17),Vector2(.46,.88))
		_link("forearm_"+side,elbow,wrist,9.6*muscle,Vector2(.53,.13),Vector2(.43,.90))
		if _dressed and i==0:
			parts.shoulder.visible=gear.get("guard","")!="_legacyguard"
			var pauldron:=Vector2(16,16) if job_id=="captain" else Vector2(19,16)
			var joint_angle:=wrapf((elbow-shoulder).angle()-PI/2,-PI,PI)
			_show("shoulder",shoulder,pauldron*muscle,Vector2(.61,.35),sin(joint_angle)*.5+lean*.3)
		var open:bool=i==1 and (_off in ["orb","book"] or (_off=="free" and magic))
		var kind:="palm" if open else "fist"
		parts["fist_"+side].visible=not open
		parts["palm_"+side].visible=open
		var bend:=clampf(wrapf(toward.angle()+.94,-PI,PI),-1.7,1.8)
		if _dressed:
			# The grip is inside the curled fingers. Keep the metacarpals
			# between wrist and knuckles and let the wrist follow the edge.
			var edge:=pose[7] if i==0 else pose[16]
			# Periodic deflection avoids a 90-degree branch flip when a
			# sword crosses the forearm normal or a shield turns inward.
			bend=toward.angle()+.58+sin(2.0*(edge-toward.angle()))*.22
			if open:bend=clampf(toward.angle()+.47,-.52,.48)
			var hand_size:=Vector2(13,8) if open else Vector2(12.4,11.5)
			var hand_pin:=Vector2(.55,.48) if open else Vector2(.72,.35)
			_show(kind+"_"+side,palm,hand_size*muscle,hand_pin,bend)
		else:
			if open:bend=toward.angle()+1.1
			_show(kind+"_"+side,palm,Vector2(9,12)*muscle if open else Vector2(7.6,8.5)*muscle,Vector2(.5,.56),bend)
		_mount("shoulder_"+side,shoulder,lean)
		_mount("wrist_"+side,wrist,angle)
		_mount("finger_"+side,palm+Vector2(1,0).rotated(bend),bend)
		if i==0:
			var rot:=deg_to_rad(blade)
			_mount("grip",palm,rot)
			var end:=palm+Vector2(0,-48).rotated(rot)
			if gear.has("mainhand"):
				var sprite:Sprite2D=attachments.mainhand[0]
				var length_to_tip:=sprite.texture.get_height()*.5-sprite.offset.y
				if LIBRARY.ART.blade_rotation(gear.mainhand)!=0.0:
					length_to_tip-=sprite.texture.get_height()
				end=palm+(sprite.position+Vector2(0,-length_to_tip*sprite.scale.y).rotated(sprite.rotation)).rotated(rot)
			_mount("tip",end,rot)
			_mount("trail",end,rot)
		else:
			var position_in_hand:=palm
			var support_angle:=pose[16]
			if _off=="book":
				var book:Sprite2D=attachments.offhand[0]
				var spread:=action=="attack" and frame_index in [1,2,3,4]
				var page:=_book_open if spread else _book_cover
				if book.texture!=page:
					book.texture=page
					book.scale=(Vector2(23,14) if spread else Vector2(17,15))/page.get_size()
					book.offset=Vector2(0,-.35)*page.get_size()
				position_in_hand+=Vector2(.35,.25 if spread else -.9).rotated(bend)
			elif _off=="orb":
				position_in_hand+=Vector2(1.5,-4.7-pose[18]*1.05)
			elif _off=="shield":
				position_in_hand-=toward*2.2
			_mount("support",position_in_hand,support_angle)
