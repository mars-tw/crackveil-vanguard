extends RefCounted
## 同一趟探索中的獨立地下層。沒有通往地表的碰撞走道，進出只經樓梯和回程門。
## 地表節點編號不變，兩層共享寶箱、討伐與存檔交易。
static func append_to(r:Dictionary,seed_value:int) -> void:
	var entrance:Dictionary={}
	var models:={}
	var east:=-INF
	var monster:="hound"
	var elite:="r9_e03_monk"
	for n:Dictionary in r.nodes:
		east=maxf(east,n.x+n.width*.5)
		if n.kind=="pack":monster=n.foe
		if n.kind=="elite":elite=n.foe
		if n.kind=="event" and entrance.is_empty():entrance=n
		if not models.has(n.template):models[n.template]=n
	entrance.kind="stairs"
	entrance.erase("event")
	var base:int=r.nodes.size()
	r.under=base
	r.stairs=int(entrance.id)
	r.depth_x=east+50
	var shapes:=[
		[Vector2i.ZERO,Vector2i.UP,Vector2i(1,-1),Vector2i(2,-1),Vector2i(2,0),Vector2i(1,0),Vector2i(1,-2),Vector2i(3,0)],
		[Vector2i.ZERO,Vector2i.RIGHT,Vector2i(1,1),Vector2i(1,2),Vector2i(2,2),Vector2i(2,1),Vector2i(0,1),Vector2i(3,2)]]
	var grid:Array=shapes[(seed_value+int(r.stage))&1]
	var kinds:=["ascent","pack","pack","pack","elite","chest","chest","exit"]
	var parents:=[-1,0,1,2,3,4,2,4]
	var tiles:=models.keys()
	var pos:=[]
	for i in grid.size():
		var cell:Vector2i=grid[i]
		var p:=Vector2(east+112,0)+Vector2(cell)*Vector2(44,33)
		pos.append(p)
		var idx:=posmod(cell.x+cell.y+int(r.stage),tiles.size())
		var model:Dictionary=models[tiles[idx]]
		var patch:=posmod(cell.x+2*cell.y+int(r.stage),6)
		var node:={"id":base+i,"kind":kinds[i],"below":true,"x":p.x,"y":p.y,
			"width":46,"height":35,"at":[p.x,p.y],"parent":base+parents[i] if i>0 else -1,
			"tile":model.tile,"template":model.template,"zone":1,"exits":"","mirror":i%2==1,
			"patch":patch,"tint":"7799cf","overlay":"res://r23/paint/%02d_%d.webp"%[r.stage,patch]}
		if node.kind in ["elite","pack"]:
			node.foe=elite if i==4 else monster
			node.count=4 if i==4 else 9
		if node.kind=="chest":node.loot="c03" if i==5 else "c01"
		r.nodes.append(node)
		var w:float=[5,7,8,6,12,6,4,5][i]
		var h:=w*.79
		r.rects.append([p.x-w,p.x+w,p.y-h,p.y+h])
		r.lights.append({"id":base+i,"at":[p.x+2.7,p.y+2.3],"tone":"7dbdfa" if i!=4 else "fa955d","size":279})
		if i in [2,4]:
			r.blocks.append([p.x-3.7,p.y+2.6,1.1])
			r.occlusion.append({"id":base+i,"at":[p.x-3.7,p.y+2.6],"asset":"res://art/rooms/court/pillar_bl.webp","height":169})
	for i in range(1,grid.size()+1):
		var a:int=parents[i] if i<grid.size() else 2
		var b:=i if i<grid.size() else 5
		var u:Vector2=pos[a]
		var v:Vector2=pos[b]
		var c:=(u+v)*.5
		var width:=1.75 if i%2 else 2.65
		var axis:="NS" if u.y<v.y else "SN"
		if u.x!=v.x:axis="EW" if u.x<v.x else "WE"
		r.nodes[base+a].exits+=axis[0]
		r.nodes[base+b].exits+=axis[1]
		r.rects.append([minf(u.x,v.x)-width,maxf(u.x,v.x)+width,minf(u.y,v.y)-width,maxf(u.y,v.y)+width])
		r.edges.append({"a":base+a,"b":base+b,"x":c.x,"y":c.y,"gate":false})
