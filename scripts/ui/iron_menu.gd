extends RefCounted
const ART:="res://r13/art/"
const GOLD:=Color("ffdb91")
const EMBER:=Color("ffab87")
const JADE:=Color("a1efce")
const MIST:=Color("c9d4e8")
const JOBS:={"vanguard":"先鋒隊長","necromancer":"死靈法師","storm":"雷鳴術士"}
const MILESTONES:=[[3,"生命 +5%","s03"],[6,"攻擊 +5%","s01"],[10,"技能傷害 +10%","s04"]]

func entry(u:CanvasLayer) -> void:
	var g:Node2D=u.game
	if not g.iron.active and not g.iron.unlocked(g):return
	if u.rect_of("iron_open").has_area():return
	var at:=Vector2(u.view.x-u.pad.x-164,u.view.y-366)
	var b:TextureRect=u.button("iron_open","btn_side",at,Vector2(280,84),u.sheet)
	b.self_modulate=Color(.87,.62,.65)
	u.put(u.pic(ART+"s01.webp",b,Vector2(64,70)),Vector2(43,42))
	var active:bool=g.iron.active
	var resume:bool=g.iron.profile.get("alive",false)
	u.front._line(u,b,"超級地獄級",Vector2(168,28 if active or resume else 41),27,174,GOLD,true)
	if active or resume:
		u.front._line(u,b,"挑戰中・切換角色" if active else "繼續挑戰",Vector2(168,58),20,178,JADE)

func _text(u:CanvasLayer,at:Vector2,line:String,px:int,width:float,tone:Color,serif:=false) -> void:
	u.front._line(u,u.sheet,line,at,px,width,tone,serif)

func _key(u:CanvasLayer,o:Vector2,x:float,id:String,txt:String,main:=false) -> void:
	u.front._key(u,id,txt,o+Vector2(x,232),Vector2(276,88),28,main)

func _art(u:CanvasLayer,at:Vector2,key:String,size:float,glow:Color) -> void:
	var light:TextureRect=u.pic("res://art/fx/glow.png",u.sheet,Vector2.ONE*size*1.48)
	light.modulate=glow
	u.put(light,at)
	u.put(u.pic(ART+key+".webp",u.sheet,Vector2.ONE*size),at)

func _heading(u:CanvasLayer,o:Vector2,title:String) -> void:
	u.put(u.pic("ribbon",u.sheet,Vector2(646,88)),o+Vector2(0,-259))
	_text(u,o+Vector2(0,-262),title,39,505,GOLD,true)

func _medals(u:CanvasLayer,o:Vector2,p:Dictionary) -> void:
	var awards:Dictionary=p.get("medals",{})
	for i in MILESTONES.size():
		var row:Array=MILESTONES[i]
		var on:=bool(awards.get(str(row[0]),false))
		var at:=o+Vector2((i-1)*326,113)
		var panel:TextureRect=u.pic("tab_on" if on else "tab_off",u.sheet,Vector2(312,98))
		panel.stretch_mode=TextureRect.STRETCH_SCALE
		u.put(panel,at)
		var icon:TextureRect=u.pic(ART+str(row[2])+".webp",panel,Vector2.ONE*72)
		u.put(icon,Vector2(51,49))
		if not on:icon.modulate=Color(.66,.68,.74)
		var note:="第 %d 關　%s"%[row[0],"已取得" if on else "過關取得"]
		u.front._line(u,panel,note,Vector2(191,29),20,198,JADE if on else MIST)
		u.front._line(u,panel,row[1],Vector2(191,66),26,199,GOLD,true)

func _rules(u:CanvasLayer,o:Vector2,p:Dictionary) -> void:
	var active:bool=u.game.iron.active
	var alive:=bool(p.get("alive",false))
	_heading(u,o,"超級地獄級")
	_art(u,o+Vector2(-396,-92),"p38",204,Color(1,.34,.16,.44))
	_text(u,o+Vector2(112,-179),"倒下就失去這趟的裝備，十關從頭來。",30,752,EMBER,true)
	_text(u,o+Vector2(112,-132),"一般角色和裝備照常保留。挑戰另存本機，不能復活或看廣告加強。",23,770,u.CREAM)
	_text(u,o+Vector2(112,-87),"敵人追得更快，生命 +40%　傷害 +30%　金幣和鍛砂 +50%",26,748,GOLD)
	_text(u,o+Vector2(112,-40),"躲開腳下的追火　專屬稱號「孤燈守誓者」與餘燼披風",25,740,MIST)
	_text(u,o+Vector2(0,24),"挑戰榮譽 %d　以下加成只限超級地獄級，死亡後仍保留。"%int(p.get("honor",0)),24,974,JADE)
	_medals(u,o,p)
	if active:_key(u,o,-312,"iron_normal","回一般角色")
	else:_key(u,o,-312,"iron_back","回村口")
	_key(u,o,0,"iron_scores","本機排行")
	if not alive and (u.game.iron.broken or u.game.save_locked):
		_text(u,o+Vector2(312,232),"存檔待復原",24,246,EMBER)
	elif not alive:_key(u,o,312,"iron_confirm","我接受規則",true)
	elif active:_key(u,o,312,"iron_back","回挑戰村口",true)
	else:_key(u,o,312,"iron_continue","繼續挑戰",true)

func _confirm(u:CanvasLayer,o:Vector2) -> void:
	_heading(u,o,"確定開始挑戰？")
	_art(u,o+Vector2(0,-118),"s01",137,Color(1,.35,.13,.52))
	_text(u,o+Vector2(0,-7),"死亡後，這名角色的裝備和十關進度都會消失。",32,990,EMBER,true)
	_text(u,o+Vector2(0,54),"墓碑、戰績、榮譽和已取得的永久加成會保留。",26,946,u.CREAM)
	_text(u,o+Vector2(0,110),"新角色從第 1 關開始。一般角色的進度不受影響。",24,970,MIST)
	_key(u,o,-192,"iron_start","確定開始",true)
	_key(u,o,192,"iron_back","先不要")

func _time(seconds:float) -> String:
	var n:=maxi(0,floori(seconds))
	return "%d:%02d:%02d"%[n/3600,n/60%60,n%60]

func _job(row:Dictionary) -> String:
	return str(JOBS.get(row.get("job",""),row.get("job","未記錄")))

func _date(row:Dictionary) -> String:
	return str(row.get("when","")).replace("T"," ").left(16)

func _memorial(u:CanvasLayer,o:Vector2,p:Dictionary) -> void:
	var last:Dictionary=p.get("last",{})
	var won:=int(last.get("clears",0))>=10
	_heading(u,o,"孤燈守誓者　凱旋" if won else "孤燈守誓者之墓")
	_art(u,o+Vector2(-333,-56),"s06" if won else "p32",254,Color(.95,.66,.23,.42) if won else Color(.48,.75,1,.39))
	if not last.is_empty():
		var line:="守住十關，凱旋歸來" if won else "倒在第 %d 關"%int(last.get("stage",1))
		_text(u,o+Vector2(130,-163),_job(last)+"　"+line,34,640,GOLD if won else EMBER,true)
		_text(u,o+Vector2(130,-104),"存活 %s　擊殺 %d 隻"%[_time(float(last.get("seconds",0))),int(last.get("kills",0))],28,640,u.CREAM)
		_text(u,o+Vector2(130,-46),"本次榮譽 +%d　累積榮譽 %d"%[int(last.get("honor",0)),int(p.get("honor",0))],29,640,JADE,true)
		_text(u,o+Vector2(130,13),_date(last),24,640,MIST)
	else:
		_text(u,o+Vector2(130,-88),"未找到這次挑戰的紀錄",29,622,MIST)
	var status:="本次挑戰已完成，成績已列入本機排行。" if won else "這趟冒險結束了。裝備與關卡進度已清除，榮譽和永久加成仍在。"
	_text(u,o+Vector2(0,114),status,25,1000,u.CREAM)
	_key(u,o,-312,"iron_normal","回一般角色")
	_key(u,o,0,"iron_scores","本機排行")
	_key(u,o,312,"iron_open","再挑戰一次",true)

func _better(a:Dictionary,b:Dictionary) -> bool:
	if (int(a.get("clears",0))==10)!=(int(b.get("clears",0))==10):return int(a.get("clears",0))==10
	for field in ["stage","seconds","kills"]:
		var x:=float(a.get(field,0))
		var y:=float(b.get(field,0))
		if x!=y:return x>y
	return false

func _scores(u:CanvasLayer,o:Vector2,p:Dictionary) -> void:
	_heading(u,o,"超級地獄級　本機排行")
	_text(u,o+Vector2(0,-194),"榮譽 %d　通關優先，再依關卡、存活時間、擊殺數取前五名。"%int(p.get("honor",0)),23,970,MIST)
	var scores:Array=p.get("scores",[]).duplicate()
	scores.sort_custom(_better)
	var columns:=[[-451,74,"排名"],[-328,154,"職業"],[-185,108,"最高關"],[-41,156,"存活"],[94,102,"擊殺"],[215,105,"榮譽"],[382,218,"日期"]]
	for col in columns:
		_text(u,o+Vector2(col[0],-140),col[2],22,col[1],GOLD,true)
	if scores.is_empty():_text(u,o+Vector2(0,12),"第一趟挑戰結束後，就能在這裡查看戰績。",27,920,u.CREAM)
	for i in mini(5,scores.size()):
		var row:Dictionary=scores[i]
		var rank:String="第 %d"%(i+1)
		var stage:="凱旋" if int(row.get("clears",0))>=10 else str(int(row.get("stage",1)))
		var cells:=[rank,_job(row),stage,_time(float(row.get("seconds",0))),str(int(row.get("kills",0))),str(int(row.get("honor",0))),_date(row)]
		for j in columns.size():
			var col:Array=columns[j]
			_text(u,o+Vector2(col[0],-84+i*54),cells[j],22 if j==6 else 25,col[1],GOLD if i==0 else u.CREAM)
	_key(u,o,0,"iron_back","返回",true)

func show_page(u:CanvasLayer,page:String) -> void:
	var p:Dictionary=u.game.iron.profile
	var o:=Vector2(u.view.x*.5,maxf(332,(u.view.y-u.pad.y)*.5))
	u.front._plate(u,o,Vector2(1100,654),42)
	match page:
		"iron_dead":_memorial(u,o,p)
		"iron_scores":_scores(u,o,p)
		"iron_confirm":
			if p.get("alive",false):_rules(u,o,p)
			else:
				u.guard_t=.6
				_confirm(u,o)
		_:_rules(u,o,p)

func stage(u:CanvasLayer,d:Dictionary,o:Vector2) -> void:
	var g:Node2D=u.game
	var current:int=g.next_stage()
	var stages:Array=d.get("stages",g.stage_catalog())
	var name_:String=stages[clampi(current-1,0,stages.size()-1)].name
	_art(u,o+Vector2(0,-98),"s01",124,Color(.97,.27,.12,.48))
	_text(u,o+Vector2(0,16),"第 %d 關　%s"%[current,name_],32,620,GOLD,true)
	_text(u,o+Vector2(0,76),"只有一條命。腳下冒出裂紋，立刻走開！",25,616,u.CREAM)
	_text(u,o+Vector2(0,128),"已過 %d 關　擊殺 %d 隻"%[int(g.iron.run.clears),int(g.iron.run.kills)],25,610,MIST)
	_text(u,o+Vector2(0,181),str(d.get("note","")),22,630,JADE)
	_key(u,o+Vector2(0,12),0,"go","出擊第 %d 關"%current,true)
