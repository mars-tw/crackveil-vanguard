extends RefCounted
const SETS := [
	[1,21,27,5,23,24], [22,23,38,30,21,47], [4,11,7,12,36,3],
	[54,59,28,9,58,8], [2,25,18,39,5,23], [57,30,40,48,26,19],
	[10,53,32,24,56,55], [8,42,51,45,52,29], [55,56,25,18,4,27],
	[6,34,60,3,31,10]]
const BREAK_SOUND := {"clay":"lamp_burst","wood":"wall_break","stone":"pillar_break","crystal":"bell_break"}
const STEP := .0667
const SLOT_COUNT := 3
static var catalog := {}
var world:Node2D
var active := {}
var spent := {}
var flying := {}

func bind(owner:Node2D) -> void:
	world=owner
	if catalog.is_empty():catalog=JSON.parse_string(FileAccess.get_file_as_string("res://r13/props.json"))
	active.clear()
	flying.clear()
	spent.clear()

func restore(raw:Variant) -> void:
	if not raw is Array:return
	for key:Variant in raw:
		if (key is int or key is float) and key>=0 and key<world.route.nodes.size()*SLOT_COUNT and key==int(key):
			spent[int(key)]=true

func forget(id:int) -> void:
	for slot in SLOT_COUNT:
		var key:=id*SLOT_COUNT+slot
		active.erase(key)
		flying.erase(key)

func place(land:RefCounted,n:Dictionary) -> void:
	if n.kind not in ["spawn","pack","elite","mini","key","chest"]:return
	var id:=int(n.id)
	var kits:Array=SETS[int(world.route.stage)-1]
	var rng:=RandomNumberGenerator.new()
	rng.seed=world.seed_value ^ (id*17041+9907)
	var pivot:Vector2=world.center(n)
	var focus:Vector2=world.point(n)
	var first:=rng.randi_range(0,kits.size()-1)
	var placed:=PackedVector2Array()
	var approach:Vector2=land.AXES[n.exits[rng.randi_range(0,n.exits.length()-1)]] if not n.exits.is_empty() else Vector2.RIGHT
	var flank:=approach.orthogonal()*(1. if rng.randf()<.5 else -1.)
	for slot in SLOT_COUNT:
		var key:=id*SLOT_COUNT+slot
		var which:="p%02d"%kits[(first+slot*5)%kits.size()]
		var pt:=Vector2.INF
		for attempt in 12:
			var q:Vector2
			if attempt<4 and slot==0:
				q=pivot+approach*rng.randf_range(3.,6.4)+flank*rng.randf_range(1.55,3.85)
			elif attempt<4 and slot==1 and not placed.is_empty() and (id+world.seed_value)%3!=0:
				q=placed[0]+Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(2.4,3.85)
			else:
				q=pivot+Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(3.15,8.6)
			if not world.nav.contains(q,.82) or q.distance_to(focus)<2.75:continue
			if n.kind in ["spawn","mini"] and q.distance_to(pivot+Vector2(-4.7,2.8))<2.3:continue
			var clear:=true
			for occupied:Vector2 in placed:
				if occupied.distance_squared_to(q)<2.38*2.38:
					clear=false
					break
			if not clear:continue
			pt=q
			break
		if not pt.is_finite():continue
		placed.append(pt)
		var def:Dictionary=catalog[which]
		var h:=clampf(float(def.size_cm)*.60,45.,84.)
		var shade:Sprite2D=land._put(id,land.FX+"glow.png",pt,world.ground,0,h*1.08)
		shade.scale.y*=.44
		shade.modulate=Color(.02,.02,.06,.93)
		var mat:String=def.material
		var gone:=spent.has(key)
		var asset:String=land.PROPS+("break_"+mat if gone else which)+".webp"
		var body:Sprite2D=land._put(id,asset,pt,world.stage,0,h,true)
		body.set_meta("scenery61",key)
		var piece:={"sprite":body,"shadow":shade,"at":pt,"mat":mat,"h":h,"age":0.}
		if gone:
			_shards(piece,4)
		else:
			piece.ring=land.mark(id,pt,"smash",clampf(h*1.72,92.,139.))
			active[key]=piece

func _shards(piece:Dictionary,frame:int) -> void:
	var s:Sprite2D=piece.sprite
	var file:="res://r13/art/break_%s.webp"%piece.mat
	if s.get_meta("asset")!=file:
		s.texture=world.tex(file)
		s.set_meta("asset",file)
	s.set_meta("foot23",false)
	s.hframes=5
	s.frame=frame
	s.scale=Vector2.ONE*float(piece.h)*1.86/160.
	s.offset=Vector2(0,-45)
	s.modulate=Color.WHITE
	piece.shadow.modulate.a=.38
	if frame==4:_settle(s)

func _settle(s:Sprite2D) -> void:
	s.z_index=-1
	s.modulate=Color(.81,.82,.90,.87)

func _break(key:int,at:Vector2) -> void:
	var piece:Dictionary=active[key]
	active.erase(key)
	spent[key]=true
	flying[key]=piece
	_shards(piece,0)
	var pt:Vector2=piece.at
	var dir:=at.direction_to(pt)
	var field:Node=world.get_parent()
	if field!=null and "game" in field and is_instance_valid(field.game):
		var g:Node2D=field.game
		g.fx.burst(pt,dir,"bronze" if piece.mat in ["wood","clay"] else "stone",7,.94,.22)
		g.fx.puff(pt,dir,2,.66)
		g.hold=maxf(g.hold,.024)
		if g.kick.length()<2.6:g.kick=Vector2(dir.x,-dir.y)*2.6
	AudioDirector.play(BREAK_SOUND[piece.mat],-7.5)

func advance(dt:float) -> void:
	if dt<=0. or flying.is_empty():return
	for key:int in flying.keys():
		var piece:Dictionary=flying[key]
		piece.age+=dt
		var s:Sprite2D=piece.sprite
		s.frame=mini(4,int(piece.age/STEP))
		piece.ring.modulate.a=1.-smoothstep(0.,STEP*3.5,piece.age)
		if s.frame==4:
			piece.ring.hide()
			_settle(s)
			flying.erase(key)

func aim(at:Vector2,stick:Vector2) -> Vector2:
	if stick.length()>.12:return Vector2.ZERO
	var field:Node=world.get_parent()
	if field!=null and "following" in field and field.following:return Vector2.ZERO
	var reach2:=1.55*1.55
	var nearest:=Vector2.ZERO
	for key:int in active:
		var diff:Vector2=active[key].at-at
		if diff.length_squared()>=reach2 or world.nav._hit(at,diff,.05).x<1.:continue
		reach2=diff.length_squared()
		nearest=Vector2.RIGHT if diff.is_zero_approx() else diff.normalized()
	return nearest

func strike(at:Vector2,dir:Vector2,reach:float,cone:float) -> int:
	if reach<=0. or (dir.is_zero_approx() and cone>=-1.):return 0
	var face:=dir.normalized()
	var count:=0
	for key:int in active.keys():
		var diff:Vector2=active[key].at-at
		if diff.length_squared()>reach*reach:continue
		if diff.length_squared()>=.36 and diff.normalized().dot(face)<=cone:continue
		if world.nav._hit(at,diff,.05).x<1.:continue
		_break(key,at)
		count+=1
	return count
