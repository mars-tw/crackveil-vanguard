extends RefCounted
## 地面座標（公尺）和房間圖像素的換算。規則一律在平面上算，畫面才套投影，
## 所以圓形範圍、距離和碰撞都不必遷就斜視角。
var parallel:=false
var origin:=Vector2.ZERO
var size:=Vector2.ZERO
var half:=Vector2.ZERO
var h:=PackedFloat64Array()
var meta:={}
const TILT:=.695   # cos(46°)：高度在畫面上佔的比例
var eye:=Vector3.ZERO
var lens:=1.0
var turn:=Vector2.ONE

func load_room(path:String) -> void:
	meta=JSON.parse_string(FileAccess.get_file_as_string(path))
	size=Vector2(meta.size[0],meta.size[1])
	half=Vector2(meta.half[0],meta.half[1])
	for v in meta.h:h.append(float(v))
	eye=Vector3(meta.cam.pos[0],meta.cam.pos[1],meta.cam.pos[2])
	lens=float(meta.cam.k)
	turn=Vector2(cos(float(meta.cam.pitch)),sin(float(meta.cam.pitch)))

## 離地的點用真正的鏡頭算，高處才會往外側偏。
func to_px(p:Vector2,z:=0.0) -> Vector2:
	if parallel:return origin+p*Vector2(40,-29)-Vector2(0,z*27.5499546)
	if z!=0.0:
		var d:=Vector3(p.x,p.y,z)-eye
		var deep:=d.y*turn.x-d.z*turn.y
		return Vector2(size.x*(.5+lens*d.x/deep),size.y*.5-size.x*lens*(d.y*turn.y+d.z*turn.x)/deep)
	var w:=h[6]*p.x+h[7]*p.y+h[8]
	return Vector2((h[0]*p.x+h[1]*p.y+h[2])/w,(h[3]*p.x+h[4]*p.y+h[5])/w)

## 這個位置一公尺等於幾個像素，越靠近鏡頭越大。
func metre(p:Vector2) -> float:
	if parallel:return 40.0
	var w:=h[6]*p.x+h[7]*p.y+h[8]
	return absf((h[0]*w-h[6]*(h[0]*p.x+h[1]*p.y+h[2]))/(w*w))

## 平面方向轉成畫面方向（給特效旋轉用）。
func bearing(p:Vector2,dir:Vector2) -> float:
	return (to_px(p+dir*.2)-to_px(p)).angle()
