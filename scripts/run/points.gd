extends RefCounted
## 等級和配點。等級曲線照企劃 6.2：第 L 級升下一級要 0.35＋0.016×L 趟，上限 150。純資料，不碰畫面。
const TOP:=150
signal changed
var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/growth.json"))
var level:=1
var glow:=0                   # 150 級以後的餘光，每一點攻擊、生命各 +0.2%
var part:=0.0                 # 這一級走了幾趟
var spent:Dictionary={}
var growth:RefCounted

func _init(g:RefCounted) -> void:
	growth=g

func unused() -> int:
	var n:=level-1
	for k in spent:n-=int(spent[k])
	return n

func attr(id:String) -> Dictionary:
	return book.attrs.filter(func(a):return a.id==id)[0]

## 打完一趟（打輸照進度給幾成），回傳升了幾級
func trip(share:=1.0) -> int:
	var was:=level
	part+=share
	while level>=TOP and part>=.35+.016*TOP:
		part-=.35+.016*TOP
		glow+=1
	while level<TOP and part>=.35+.016*level:
		part-=.35+.016*level
		level+=1
	apply()
	return level-was

func add(id:String,n:=1) -> int:
	var k:=mini(mini(n,unused()),int(book.cap)-int(spent.get(id,0)))
	if k<=0:return 0
	spent[id]=int(spent.get(id,0))+k
	apply()
	return k

func reset() -> void:
	spent={}
	apply()

## 下一個看得見的變化：{n 還差幾點, text}，全拿到了回空的
func next_of(id:String) -> Dictionary:
	var have:=int(spent.get(id,0))
	for m in attr(id).at:
		if have<int(m.n):return {"n":int(m.n)-have,"text":m.text}
	return {}

func got(id:String) -> Array:
	var have:=int(spent.get(id,0))
	return attr(id).at.filter(func(m):return have>=int(m.n))

## 流派：主要、次要 2 比 1，把剩下的點全部分掉
func plan(style:Dictionary) -> Dictionary:
	var out:={}
	var left:=level-1
	var a:=mini(int(book.cap),ceili(left*2/3.0))
	out[style.main]=a
	out[style.sub]=mini(int(book.cap),left-a)
	return out

func take(style:Dictionary) -> void:
	spent=plan(style)
	apply()

func apply() -> void:
	growth.drop("lv:")
	growth.put("lv:base",{"atk.power":["x",1.0+.005*(level-1)+.002*glow],"skill.power":["x",1.0+.005*(level-1)+.002*glow],"hp":["x",1.0+.005*(level-1)+.002*glow]} if level>1 else {})
	for a in book.attrs:
		var n:=int(spent.get(a.id,0))
		if n<=0:continue
		var m:={}
		for k in a.each:m[k]=["x",1.0+float(a.each[k][1])*n] if a.each[k][0]=="x" else [a.each[k][0],float(a.each[k][1])*n]
		growth.put("lv:"+a.id,m)
		for q in got(a.id):growth.put("lv:%s%d"%[a.id,int(q.n)],q.mods)
	changed.emit()

func dump() -> Dictionary:
	return {"level":level,"part":part,"spent":spent,"glow":glow}

func load_from(d:Dictionary) -> void:
	level=clampi(int(d.get("level",1)),1,TOP)
	part=float(d.get("part",0))
	glow=int(d.get("glow",0))
	spent={}
	var s:Dictionary=d.get("spent",{})
	for a in book.attrs:
		if int(s.get(a.id,0))>0:spent[a.id]=int(s[a.id])
	if unused()<0:spent={}      # 對不起來就退還，讓他重配
	apply()
