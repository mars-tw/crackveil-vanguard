extends RefCounted
## 長衣襬：八條骨鏈在世界座標裡擺，會被腿頂開、碰到地面會攤平，不靠預先算好的動作，所以接招、翻滾、急停都不會穿。
## 骨頭由裝備自己帶（json 的 tail），穿上時才加進骨架。
const STEP:=1.0/90.0
var skel:Skeleton3D
var over:=0.0               # 穿在別的布外面時多離身體多遠（公尺）
var trunk:PackedInt32Array  # 軀幹：披風不會陷進背裡
var chains:Array=[]
var left:=0.0
var wind:=0.0
var fresh:=true
var ground:=0.0             # 腳下這層地板多高
var lantern:=Vector3.INF    # 腰燈在哪；衣襬讓開它，燈才不會埋在布裡
var legs:PackedInt32Array

func setup(s:Skeleton3D,info:Array,own:Skeleton3D) -> void:      # own＝裝備檔自己的骨架，布骨的方向照它
	skel=s
	for x in ["l","r"]:legs.append_array([skel.find_bone("thigh_"+x),skel.find_bone("calf_"+x),skel.find_bone("foot_"+x)])
	trunk=PackedInt32Array([skel.find_bone("spine_03"),skel.find_bone("pelvis")])
	var rests:={}
	for i in skel.get_bone_count():rests[skel.get_bone_name(i)]=i
	for c in info:
		var ids:=PackedInt32Array()
		var pts:=PackedVector3Array()
		for p in c.points:pts.append(Vector3(p[0],p[1],p[2]))
		var parent:int=rests[c.parent]
		for k in pts.size()-1:
			var name:="%s_%d"%[c.name,k+1]
			var i:=skel.find_bone(name)
			if i<0:
				i=skel.add_bone(name)
				skel.set_bone_parent(i,parent)
				skel.set_bone_rest(i,own.get_bone_rest(own.find_bone(name)))
				skel.reset_bone_pose(i)
			ids.append(i)
			parent=i
		var out:Vector3=pts[0]-Vector3(0,pts[0].y,0)
		chains.append({"ids":ids,"rest":pts,"base":rests[c.parent],"out":out.normalized(),"now":PackedVector3Array(),"old":PackedVector3Array()})

func tick(dt:float) -> void:
	if dt<=0 and not fresh:
		_write()
		return
	wind+=dt
	left=minf(left+dt,.1)
	var g:=skel.global_transform
	var size:=g.basis.get_scale().x
	var bones:=PackedVector3Array()
	for i in legs:bones.append(g*skel.get_bone_global_pose(i).origin)
	var back:Vector3=g*skel.get_bone_global_pose(trunk[0]).origin
	var hip:Vector3=g*skel.get_bone_global_pose(trunk[1]).origin
	for c in chains:
		var m:Transform3D=g*skel.get_bone_global_pose(c.base)*skel.get_bone_global_rest(c.base).affine_inverse()
		var goal:=PackedVector3Array()
		for p in c.rest:goal.append(m*p)
		if fresh:
			c.now=goal.duplicate()
			c.old=goal.duplicate()
		c.goal=goal
		c.dir=(m.basis*c.out).normalized()
	fresh=false
	var n:=int(left/STEP)
	left-=n*STEP
	for q in n:
		for ci in chains.size():
			var c:Dictionary=chains[ci]
			var now:PackedVector3Array=c.now
			var old:PackedVector3Array=c.old
			var goal:PackedVector3Array=c.goal
			var a0:=now[0]
			now[0]=now[0].lerp(goal[0],1.0/float(n-q))
			for k in range(1,now.size()):
				var p:=now[k]
				var v:=(p-old[k])*.963
				old[k]=p
				p+=v+Vector3(sin(wind*2.3+ci)*.35,-9.8,cos(wind*1.7+ci*2)*.25)*STEP*STEP
				# 皮衣有自己的形狀：上段硬、下襬軟
				p+=(now[k-1]+(goal[k]-goal[k-1])-p)*[0,.075,.028,.014][mini(k,3)]
				now[k]=p
			for it in 2:
				for k in range(1,now.size()):
					var l:=goal[k].distance_to(goal[k-1])
					now[k]=now[k-1]+(now[k]-now[k-1]).normalized()*l
					for s in 2:
						now[k]=_out(now[k],bones[s*3],bones[s*3+1],(.132+over)*size,c.dir)
						now[k]=_out(now[k],bones[s*3+1],bones[s*3+2],(.108+over)*size,c.dir)
						var mid:Vector3=(now[k]+now[k-1])*.5
						now[k]+=(_out(mid,bones[s*3],bones[s*3+1],(.132+over)*size,c.dir)-mid)*1.4
					if over>0:now[k]=_out(now[k],back,hip,(.17+over)*size,c.dir)
					if lantern.x<1e6:
						var gap:Vector3=now[k]-lantern
						if gap.length()<.15*size:now[k]=lantern+gap.normalized()*.15*size
					now[k].y=maxf(now[k].y,ground+.035)
			c.now=now
			c.old=old
	_write()

## 點在腿的膠囊裡就往外推，方向偏向這條衣襬本來在的那一側，才不會被推到兩腿中間。
func _out(p:Vector3,a:Vector3,b:Vector3,r:float,side:Vector3) -> Vector3:
	var ab:=b-a
	var t:=clampf((p-a).dot(ab)/maxf(ab.length_squared(),1e-6),0,1)
	var d:=p-(a+ab*t)
	var deep:=d.dot(side)
	var flat:=d-side*deep
	if flat.length()>=r:return p
	var need:=sqrt(r*r-flat.length_squared())
	return p if deep>=need else p+side*minf(need-deep,.07)

func _write() -> void:
	var inv:=skel.global_transform.affine_inverse()
	for c in chains:
		var up:Transform3D=skel.get_bone_global_pose(c.base)
		for k in c.ids.size():
			var i:int=c.ids[k]
			var here:Transform3D=up*skel.get_bone_rest(i)
			var want:Vector3=(inv*c.now[k+1]-inv*c.now[k]).normalized()
			var from:Vector3=(here.basis*skel.get_bone_global_rest(i).basis.inverse()*(c.rest[k+1]-c.rest[k])).normalized()
			var turn:=Basis(Quaternion(from,want)) if from.dot(want)>-.999 else Basis()
			var pose:=up.basis.inverse()*turn*here.basis
			skel.set_bone_pose_rotation(i,pose.get_rotation_quaternion())
			up=up*Transform3D(pose.orthonormalized(),skel.get_bone_rest(i).origin)
