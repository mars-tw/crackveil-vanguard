extends RefCounted
const ART := "res://r13/art/"
const REGION := [
	[[31,33,32,39],[38,37,43,36,45,44,28,42,15],"ffedda"],
	[[38,33,34,40],[31,39,35,52,43,45,44,46,28],"eedfc9"],
	[[32,36,39,15],[38,16,14,13,45,42,43,52,44],"e8e2f9"],
	[[37,35,39,32],[20,55,56,60,17,44,36,28,15],"d1fbee"],
	[[32,36,37,33],[35,45,44,15,17,42,56,52,28],"c2eff9"],
	[[40,46,53,35],[51,49,43,45,39,31,60,34,37],"ffcb98"],
	[[33,51,37,45],[31,34,36,35,38,46,60,43,44],"f5e5ff"],
	[[46,37,53,33],[34,32,35,38,43,15,47,44,42],"e4dcff"],
	[[32,36,37,35],[39,45,33,15,52,17,44,34,54],"d5f4ff"],
	[[33,38,39,32],[36,37,35,43,45,41,46,42,14],"ffe4b6"]]

static func panels(n:Dictionary,level:int) -> Array:
	if level==10 or n.get("below",false):return []
	var lead:=4 if level==1 else posmod(int(n.patch)+int(n.id)+2,6)
	var second:=0 if level==1 else posmod(lead+3,6)
	return ["res://r23/paint/%02d_%d.webp"%[level,lead],"res://r23/paint/%02d_%d.webp"%[level,second]]

static func _underground(n:Dictionary,region:Array) -> Array:
	var landmarks:Array
	match n.kind:
		"ascent","exit":landmarks=[51,52,46,47]
		"elite":landmarks=[40,35,53,36,39]
		"chest":landmarks=[54,59,60]
		_:landmarks=[13,17,19,20]
	var sides:=[41,42,43,44,45,47,48,51,52,54,55,56,57,58,59,60]
	for part:int in landmarks:sides.erase(part)
	for part:int in region[0]+region[1]:
		landmarks.erase(part)
		sides.erase(part)
	return [landmarks,sides,region[2]]

static func _take(options:Array,used:Dictionary,rng:RandomNumberGenerator) -> int:
	var first:=rng.randi_range(0,options.size()-1)
	for i in options.size():
		var part:int=options[(first+i)%options.size()]
		if not used.has(part):
			used[part]=true
			return part
	return -1

static func edge(nav:RefCounted, origin:Vector2, dir:Vector2, limit:float) -> Vector2:
	var axis := 0 if dir.x!=0. else 1
	var along := 1-axis
	var face := -dir[axis]*(axis+1)
	var best := limit
	var result := Vector2.INF
	var step := 3.
	while step-3. < best:
		var walls:PackedVector4Array=nav._near(origin+dir*step,0.).walls
		for w:Vector4 in walls:
			if w.w!=face or origin[along]<w.y or origin[along]>w.z:
				continue
			var distance := (w.x-origin[axis])*dir[axis]
			if distance>.2 and distance<best:
				best=distance
				result=origin+dir*distance
		step+=6.
	return result

static func mount(land:RefCounted,n:Dictionary) -> void:
	var world:Node2D=land.world
	var region:Array=REGION[int(world.route.stage)-1]
	var origin:Vector2=world.center(n)
	var id:=int(n.id)
	var rng:=RandomNumberGenerator.new()
	rng.seed=world.seed_value ^ (id*27361+41951)
	var below:bool=n.get("below",false)
	if below:region=_underground(n,region)
	var light:=Color.from_string(region[2],Color.WHITE)
	var used:Dictionary={}
	var panel:=0
	var leaves:=panels(n,int(world.route.stage))
	var palace:bool=int(world.route.stage)==10 and not below
	var focus:="N" if not n.exits.contains("N") else ""
	if n.exits.length()==1:
		focus={"S":"N","N":"S","W":"E","E":"W"}[n.exits]
	var made_main:=false
	var footprints:=PackedVector2Array()
	for side:String in ["N","S","W","E"]:
		if n.exits.contains(side):continue
		var dir:Vector2=land.AXES[side]
		var span:float=n.width if dir.x!=0 else n.height
		var end:bool=n.exits.length()==1 and dir.dot(land.AXES[n.exits[0]])<0
		var throne:bool=palace and end and side=="S"
		var left:=rng.randf_range(2.45,3.35)
		var right:=rng.randf_range(2.45,3.35)
		var offsets:=[0.,-left,right] if end or side=="N" else [0.,left if rng.randi()%2 else -right]
		if end and dir.x!=0:
			offsets.append(-left-1.93)
			offsets.append(right+1.82)
		var assigned:=false
		for i in offsets.size():
			var lateral:Vector2=dir.orthogonal()*float(offsets[i])
			var boundary:=edge(world.nav,origin+lateral,dir,span*.49)
			if not boundary.is_finite():continue
			var foot:=boundary+dir*rng.randf_range(.32,.65)
			if not world.nav.contains(boundary-dir*.18,0.) or world.nav.contains(boundary+dir*.10,0.) or world.nav.contains(foot,0.):
				continue
			var too_close:=false
			for seen:Vector2 in footprints:
				if seen.distance_squared_to(foot)<3.1:
					too_close=true
					break
			if too_close:continue
			var main:bool=side==focus and side!="S" and not made_main and not assigned
			var strip:bool=not assigned and not main
			if not main and not strip and not throne:
				if i>1 or (not end and (id+int(n.patch)+panel)%3!=0):continue
			assigned=true
			footprints.append(foot)
			var body:Sprite2D
			if throne:
				var prop:String=["throne_boss/throne","throne/brazier_l","throne/brazier_r"][i]
				body=land._relic(id,"res://art/rooms/"+prop+".webp",foot,109. if i==0 else 66.)
				if i==0:body.set_meta("landmark63",true)
			elif strip and not leaves.is_empty():
				var corner:=posmod(panel+id,2)
				var sheet:String=leaves[panel/2]
				var tall:=rng.randf_range(99.,121.) if dir.x!=0 else rng.randf_range(85.,112.)
				if side=="S":tall*=.80
				body=land._edge_strip(id,sheet,corner,foot,tall)
				body.flip_h=(side=="E")!=(corner==1)
				body.modulate=Color(.86,.91,1.,.93) if below else Color.WHITE
				body.set_meta("wallPart63",str(sheet)+":"+str(corner))
				panel+=1
			else:
				var item:=_take(region[0 if main else 1],used,rng)
				if item<0:continue
				var h:=rng.randf_range(118.,147.) if main else rng.randf_range(58.,84.)
				if side=="S":h*=.73
				body=land._relic(id,ART+"p%02d.webp"%item,foot,h)
				body.flip_h=side=="W" if dir.x!=0 else rng.randf()<.5
				body.modulate=Color.WHITE.lerp(light,.51)
				if below:body.modulate=body.modulate*Color(.84,.91,1.)
				if main:
					made_main=true
					body.set_meta("landmark63",true)
			body.set_meta("edge63",boundary)
			body.set_meta("face63",side)
			if end:body.set_meta("end63",true)
