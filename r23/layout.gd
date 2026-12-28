extends RefCounted
## 每種路線的通行帶、鏡像及迴環都與手繪路面對齊。插圖依本趟種子做一對一置換，
## 重開不改景。側邊相接的底圖不同，連角落相接的地標也不會重複。
const TINT := ["ffd4ae","bfcaff","cbf4ef","eec8f4","ffd198","bdc9db"]

static func arrange(route:Dictionary,run_seed:int) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=run_seed ^ 23321
	var tag:="%02d"%int(route.stage)
	var path:="res://r23/paint/"+tag+"_streets.json"
	var plans:Array=JSON.parse_string(FileAccess.get_file_as_string(path))
	var plan:Dictionary=plans[int(route.variant)]
	route.rects=plan.rects
	route.edges.append_array(plan.links)
	if not plan.water.is_empty():route.water=plan.water
	var accents:=[0,1,2,3,4,5]
	for i in range(5,0,-1):
		var j:=rng.randi_range(0,i)
		var prior:int=accents[i]
		accents[i]=accents[j]
		accents[j]=prior
	for n:Dictionary in route.nodes:
		var choice:Array=plan.rooms[int(n.id)]
		n.template=choice[0]
		n.tile="res://r21/paint/"+tag+n.template+".webp"
		n.mirror=choice[2]
		n.exits=choice[3]
		n.layout=n.template+"-"+n.exits
		n.patch=accents[int(choice[1])]
		n.tint=TINT[n.patch]
		n.overlay="res://r23/paint/"+tag+"_%d.webp"%int(n.patch)
		if n.kind=="pack" and not n.has("slots"):
			n.count=clampi(int(n.count)+int(n.zone),4,6)
		if n.kind=="mini":n.count=2
