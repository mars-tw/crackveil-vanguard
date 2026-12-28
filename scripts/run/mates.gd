extends RefCounted
## 戰寵和造型。戰寵不加戰力（1.x 的能力已經算進老隊長的底子）；帶一隻出門：幫忙撿東西、你倒下時守在旁邊。
## 清單在 data/mates.json。art/pets/<編號>/sheet.json 還沒有的就是還在重畫，頁面照實寫，不拿別的圖頂替。
var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/mates.json"))
var own:Array=[]               # 會跟著走的
var small:Dictionary={}        # 小寵物：種類→幾隻
var out:=""                    # 現在帶誰
var coats:Array=["skin_default"]
var coat:="skin_default"
var dye:=0
var looks:Dictionary={"head":[],"back":[],"suit":[]}      # 有哪幾款：0 銀月、1 燼火、2 夜羽
var on:Dictionary={"head":-1,"back":-1,"suit":-1}
const SUITS:=["suit_luna","suit_lava","suit_crow"]

static func ready(id:String) -> bool:
	return id!="" and FileAccess.file_exists("res://art/pets/%s/sheet.json"%id)

## 1.x 的小寵物編號→哪一種動物（跟舊版同一條公式）
static func kind(id:String) -> String:
	var i:=id.right(3).to_int()-1
	return "pn_%02d"%((i/20+i*3)%20) if id.begins_with("junk_pet_n_") else "pr_%02d"%(i%15) if id.begins_with("junk_pet_r_") else ""

## o 是 old_save 讀好的舊檔
func adopt(o:RefCounted) -> void:
	var cards:Dictionary=o.get_("r56.relic_levels",{})
	for id in book.pets:
		if int(cards.get(id,0))>0 or int(o.coins.get(id,0))>0:own.append(id)
	var w:Dictionary=o.get_("oath.wardrobe",{})
	var had:Array=w.get("owned",[]) if w.get("owned") is Array else []
	for i in [3,4,5]:
		if i in had:own.append("oath_%d"%i)
	for id in cards:
		var k:=kind(str(id))
		if k!="" and int(cards[id])>0:small[k]=int(small.get(k,0))+1
	var path:=str(o.get_("captain.path","captain"))
	var team:Variant=(o.get_("pet_party.teams",{}) as Dictionary).get(path)
	for id in (team if team is Array else [])+own:
		if out=="" and str(id) in own:out=str(id)
	for s in o.get_("r58.skins_owned",[]):
		if book.coats.has(str(s)) and not str(s) in coats:coats.append(str(s))
	var c:=str(o.get_("r58.skin_equipped","skin_default"))
	if c in coats:coat=c
	var st:Variant=(w.get("styles",{}) as Dictionary).get(path) if w.get("styles",{}) is Dictionary else null
	for n in 3:      # 1.x 的規則：有那一款的英雄或戰寵，就有同款的冠和翼
		if n in had or n+3 in had:
			looks.head.append(n)
			looks.back.append(n)
		if n in had:looks.suit.append(n)
	if st is Dictionary:
		for q in [["head","crown"],["back","wings"],["suit","hero"]]:
			if int(st.get(q[1],-1)) in looks[q[0]]:on[q[0]]=int(st[q[1]])
	if st is Dictionary:dye=clampi(int(st.get("dye",0)),0,book.dyes.size()-1)

func data() -> Dictionary:
	return {"own":own,"small":small,"out":out,"coats":coats,"coat":coat,"dye":dye,"looks":looks,"on":on}

func restore(d:Dictionary) -> void:
	own=(d.get("own",[]) as Array).filter(func(i):return book.pets.has(i))
	small=d.get("small",{})
	out=str(d.get("out","")) if str(d.get("out","")) in own else ""
	coats=(d.get("coats",["skin_default"]) as Array).filter(func(i):return book.coats.has(i))
	if not "skin_default" in coats:coats.append("skin_default")
	coat=str(d.get("coat","skin_default")) if str(d.get("coat","")) in coats else "skin_default"
	dye=clampi(int(d.get("dye",0)),0,book.dyes.size()-1)
	for k in looks:
		looks[k]=((d.get("looks",{}) as Dictionary).get(k,[]) as Array).map(func(v):return int(v))
		var n:=int((d.get("on",{}) as Dictionary).get(k,-1))
		on[k]=n if n in looks[k] else -1

func part(k:String) -> String:
	var n:int=on[k]
	return "" if n<0 else SUITS[n] if k=="suit" else ("oath_crown_%d" if k=="head" else "oath_wings_%d")%n

## 衣服的顏色：有挑染色用染色，沒有就用塗裝的
func cloth() -> Color:
	return Color(book.dyes[dye].c) if dye>0 else Color(book.coats[coat].c)

func glow() -> Color:
	return Color(book.coats[coat].glow) if coat!="skin_default" else Color.BLACK
