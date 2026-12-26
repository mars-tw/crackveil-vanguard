extends RefCounted
## Interpolate the joint angles of articulated IMG parts, never the pixels.
## Every channel is a shape-preserving Hermite curve. Flat feet, turning
## points and non-looping ends have zero overshoot.
const ANGLES:=[2,3,4,5,6,7,12,15,16,17]

static func tangent(left:float,right:float) -> float:
	if left*right<=0.0:return 0.0
	return 2.0*left*right/(left+right)

static func read(keys:Array,n:int,sub:float,loop:bool) -> PackedFloat32Array:
	var count:=keys.size()
	var b:PackedFloat32Array=keys[n]
	if sub<=0.000001 or (not loop and n==count-1):return b
	var a:PackedFloat32Array=keys[posmod(n-1,count) if loop else maxi(0,n-1)]
	var c:PackedFloat32Array=keys[(n+1)%count]
	var d:PackedFloat32Array=keys[(n+2)%count if loop else mini(n+2,count-1)]
	var data:=b.duplicate()
	var t:=clampf(sub,0,1)
	var t2:=t*t
	var t3:=t*t2
	for i in b.size():
		var l:=b[i]-a[i]
		var m:=c[i]-b[i]
		var r:=d[i]-c[i]
		if i in ANGLES:
			l=wrapf(l,-PI,PI)
			m=wrapf(m,-PI,PI)
			r=wrapf(r,-PI,PI)
		data[i]=b[i]+(3*t2-2*t3)*m+(t3-2*t2+t)*tangent(l,m)+(t3-t2)*tangent(m,r)
	return data

static func transition(a:PackedFloat32Array,b:PackedFloat32Array,t:float) -> PackedFloat32Array:
	if a.is_empty() or t>=1:return b
	var u:=smoothstep(0,1,t)
	var result:=b.duplicate()
	for i in b.size():
		result[i]=lerp_angle(a[i],b[i],u) if i in ANGLES else lerpf(a[i],b[i],u)
	return result
