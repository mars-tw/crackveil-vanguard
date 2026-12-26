extends RefCounted
## Build UV indices only. All visible pixels come from the original IMG sheet.
## FF=unmodified, FE=transparent; two real source coordinates bridge cloth
## under a blade. Resolve the union first, so no sample can pick up the other
## edge of the same blade, a spear ornament, a tassel or an intersecting shield.
const PASS:=255
const OMIT:=254

static func _edge(path:Array,side:int,width:int,mask:PackedByteArray,x:int,y:int) -> int:
	var dir:=Vector2(path[1]-path[3],path[2]-path[0]).normalized()*side
	# Where the original blade crosses a shin use the axis of the leg.
	# Filtering perpendicular to that blade would sample empty background.
	if path.size()==8:dir=Vector2(path[6],path[7]).normalized()*side
	if dir.is_zero_approx():return -1
	for j in range(1,30):
		var u:=x+roundi(j*dir.x)
		var v:=y+roundi(j*dir.y)
		if u<1 or v<1 or u>=width-1 or v>=width-1:return -1
		if mask[v*width+u]==0:return v*width+u
	return -1

static func compile_pose(width:int,paths:Array) -> Dictionary:
	assert(width<OMIT and paths.size()<255)
	var sources:=PackedByteArray()
	sources.resize(width*width*4)
	sources.fill(PASS)
	var mask:=PackedByteArray()
	mask.resize(width*width)
	var selected:=PackedInt32Array()
	for index in paths.size():
		var z:Array=paths[index]
		var a:=Vector2(z[0],z[1])
		var b:=Vector2(z[2],z[3])
		var line:=b-a
		var denom:=maxf(line.length_squared(),.001)
		var trim:bool=z[5]<0
		var r:=maxf(z[4],absf(z[5]))+2
		for y in range(maxi(0,floori(minf(a.y,b.y)-r)),mini(width,ceili(maxf(a.y,b.y)+r))):
			for x in range(maxi(0,floori(minf(a.x,b.x)-r)),mini(width,ceili(maxf(a.x,b.x)+r))):
				var p:=Vector2(x+.5,y+.5)
				var t:=clampf((p-a).dot(line)/denom,0,1)
				var size:=lerpf(z[4],absf(z[5]),t)+.88
				if p.distance_squared_to(a+t*line)>size*size:continue
				var pixel:=y*width+x
				if mask[pixel]==0:
					selected.append(pixel)
					mask[pixel]=index+1
				elif trim:mask[pixel]=index+1
	# These bytes encode texel indices. They do not contain RGB artwork.
	for pixel in selected:
		var start:=pixel*4
		var path:Array=paths[mask[pixel]-1]
		sources[start]=OMIT
		if path[5]<0:continue
		var x:=pixel%width
		var y:=pixel/width
		var left:=_edge(path,-1,width,mask,x,y)
		var right:=_edge(path,1,width,mask,x,y)
		if left<0 or right<0:continue
		sources[start]=left%width
		sources[start+1]=left/width
		sources[start+2]=right%width
		sources[start+3]=right/width
	var indices:=Image.create_from_data(width,width,false,Image.FORMAT_RGBA8,sources)
	var out:={"texture":ImageTexture.create_from_image(indices),"count":selected.size()}
	# The null rendering driver has no GPU readback. Expose the exact
	# uploaded UVs for offline pixel provenance tests on headless builds.
	if DisplayServer.get_name()=="headless":
		out["indices"]=sources
	return out
