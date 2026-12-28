extends Control

signal close_requested
signal changed
const Art := preload("res://r15/atlas.gd")
const TABS := ["招式", "寶石", "附魔", "巔峰", "難度", "賽季"]
const JOBS := ["vanguard", "necromancer", "storm"]
const TITLES := ["先鋒隊長", "死靈法師", "雷鳴術士"]
const HINTS := ["每系可裝一招。切換配置就能換整套招式。", "兩顆同色同級寶石可以合成。換石會退回原本的寶石。", "重洗只扣一次金幣，換新或保留都不再收費。", "升到 100 級就能累積巔峰經驗。", "每升一階都會保留前面的詞綴。", "六章都能離線完成，換季後仍可穿已取得的披風。"]
const GOLD := Color("ffdb88")
const MILK := Color("fff0d1")
const PALE := Color("c2d1da")
const MINT := Color("8debcd")
const DUSK := Color("291808")
var j := preload("res://r15/journey.gd").new()
var f := j.forge
var t := preload("res://r15/talents.gd").new()
var s: Dictionary
var stats: Dictionary
var page := 0
var job := "vanguard"
var idx := 0
var form := 0
var kind := 0
var grade := 1
var line := 0
var tier := 1
var cape := 0
var dest: Dictionary
var donor: Dictionary
var transaction: Callable
var status := ""
var controls := {}
var stage: Control
var body: Font
var title_font: Font
var revision := 0
var mounted := false
var choices := ""

func open_altar(data: Dictionary, profession: String, target: Dictionary, source: Dictionary, adapter: Callable) -> void:
	s = data
	stats = j.sync(s)
	s.talents = t.restore(s.get("talents", {}), stats.level)
	job = profession if JOBS.has(profession) else JOBS[0]
	tier = stats.tier
	cape = stats.skin_index
	dest = target
	donor = source
	transaction = adapter
	line = int(s.forge.pending.get("index", 0))
	body = load("res://r15/Sans.ttf")
	title_font = load("res://r15/Serif.ttf")
	if not resized.is_connected(_place):
		resized.connect(_place)
	mounted = true
	_focus_branch(0)
	refresh()

func _place() -> void:
	if is_instance_valid(stage):
		stage.position = ((size - Vector2(1280, 720)) * 0.5).round()

func pic(tex: Texture2D, x: float, y: float, w: float, h: float, tint := Color.WHITE, keep := true) -> TextureRect:
	var obj := TextureRect.new()
	obj.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	obj.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if keep else TextureRect.STRETCH_SCALE
	obj.texture = tex
	obj.modulate = tint
	obj.position = Vector2(x,y)
	obj.size = Vector2(w,h)
	stage.add_child(obj)
	return obj

func label(value: String, x: float, y: float, w: float, h: float, pts := 22, tint := MILK, align := 1, serif := false, wrap := false) -> Label:
	var obj := Label.new()
	obj.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj.add_theme_font_override("font", title_font if serif else body)
	obj.add_theme_font_size_override("font_size", pts)
	obj.add_theme_color_override("font_color", tint)
	obj.add_theme_color_override("font_outline_color", Color(0.02,0.025,0.04,0.87) if tint != DUSK else Color.TRANSPARENT)
	obj.add_theme_constant_override("outline_size", 4 if tint != DUSK else 0)
	obj.add_theme_constant_override("line_spacing", 0)
	obj.horizontal_alignment = align
	obj.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj.text = value
	obj.position = Vector2(x,y)
	obj.size = Vector2(w,h)
	stage.add_child(obj)
	return obj

func button(key: String, text: String, x: float, y: float, w: float, h: float, on := false, primary := false, font_size := 21, art: Texture2D = null) -> TextureButton:
	var b := TextureButton.new()
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.texture_normal = art if art != null else Art.tile("go" if primary else "on" if on else "off")
	b.texture_pressed = b.texture_normal
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(x,y)
	b.size = Vector2(w,h)
	b.name = key
	b.button_down.connect(func(): b.modulate = Color(1.25,1.22,1.2))
	b.button_up.connect(func(): b.modulate = Color.WHITE)
	b.pressed.connect(dispatch.bind(key))
	stage.add_child(b)
	controls[key] = b
	if text != "":
		label(text,x,y-1,w,h,font_size,DUSK if primary else GOLD if on else MILK,1,true)
	return b

func _strip(key: String, tex: Texture2D, x: float, y: float, size_px: int, selected: bool, inactive := false) -> void:
	if selected:
		pic(Art.tile("pick"), x-6, y-6, size_px+12, size_px+12)
	var b := button(key,"",x,y,size_px,size_px,false,false,20,tex)
	if inactive:
		b.self_modulate = Color(0.57,0.61,0.65)
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED

func _navigation() -> void:
	label("裂隙鍛堂",40,10,270,56,37,GOLD,0,true)
	label("等級 %d    /    巔峰 %d" % [stats.level, stats.rank],312,17,300,46,23,MILK,0)
	if stats.worn_index >= 0:
		pic(Art.tile("cloaks",stats.worn_index),631,7,53,61)
		label(stats.worn+"披風",696,15,155,49,21,MINT,0)
	pic(Art.tile("coin"),873,19,38,38)
	label(str(int(s.gold)),920,14,160,48,24,GOLD,0)
	button("back","返回",1100,10,142,56)
	for k in TABS.size():
		button("tab%d"%k,TABS[k],38+202*k,76,193,56,k==page,false,25)
	for box in [Rect2(32,143,725,492),Rect2(769,143,479,492)]:
		pic(Art.tile("slate"),box.position.x,box.position.y,box.size.x,box.size.y,Color(0.79,0.73,0.64,0.94),false)
	footer()

func footer() -> void:
	label(status if status != "" else HINTS[page],44,648,1180,56,22,MINT if status != "" else MILK,0,false,true)

func refresh() -> void:
	if not mounted:
		return
	if is_instance_valid(stage):
		stage.hide()
		stage.queue_free()
	else:
		var back := TextureRect.new()
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.texture = Art.tile("hall")
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		back.modulate = Color(0.78,0.79,0.78)
		add_child(back)
	stage = Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size = Vector2(1280,720)
	add_child(stage)
	_place()
	controls = {}
	stats = j.view(s)
	_navigation()
	match page:
		0: _talents()
		1: _gems()
		2: _enchant()
		3: _peak()
		4: _difficulty()
		5: _season()
	revision += 1

func _focus_node(i: int) -> void:
	idx = i
	form = maxi(0,t.selected(s.talents,job,i))

## 同一系只會啟動一招。每次進入都先顯示這份配置正在使用的招式。
func _equipped(branch: int) -> int:
	for i in range(branch * 6, branch * 6 + 6):
		if t.selected(s.talents, job, i) >= 0:
			return i
	return -1

func _focus_branch(branch: int) -> void:
	var worn := _equipped(branch)
	_focus_node(worn if worn >= 0 else branch * 6)

func _sample(id: int, variant: int) -> String:
	if id < 0 or variant < 0: return "這一系還沒裝招式"
	var skill: Dictionary = t.nodes(job)[id]
	var picked: Dictionary = skill.variants[variant]
	var trial: Dictionary = t.preview(job,id,variant)
	return "%s・%s　%.1f 公尺　命中 %d 名　傷害 %d"%[skill.name,picked.name,picked.range,trial.get("targets",0),trial.get("damage",0)]

func _talents() -> void:
	var group := t.nodes(job)
	var slot := t.slot(s.talents,job)
	var branch := floori(idx/6.0)
	var worn := _equipped(branch)
	var equipped_form := t.selected(s.talents,job,worn) if worn >= 0 else -1
	button("jobs_menu",TITLES[JOBS.find(job)]+"　換職業",63,168,319,58,choices=="jobs")
	button("sets_menu","配置 %d　切換"%(slot+1),399,168,319,58,choices=="sets")
	if choices != "":
		label("選擇職業" if choices=="jobs" else "切換整套招式",67,273,650,52,28,GOLD,1,true)
		for k in 3:
			var x := 70+218*k
			if choices=="jobs":
				button("job%d"%k,TITLES[k],x,357,202,74,job==JOBS[k],false,24)
			else:
				button("slot%d"%k,"配置 %d"%(k+1),x,357,202,74,k==slot,false,24)
		button("fold","收起",262,499,255,63)
	else:
		for row in 4:
			button("branch%d"%row,group[row*6].branch,62+168*row,244,154,57,row==branch,false,24)
		for k in 6:
			var i := branch*6+k
			var a: Dictionary = group[i]
			var x := 78+109*k
			_strip("node%d"%i,Art.tile(job,i),x,325,82,idx==i,int(a.level)>stats.level)
			label(a.name+("・裝" if i==worn else ""),x-12,414,106,35,21,MINT if i==worn else GOLD if idx==i else MILK)
		label("目前",67,472,80,45,22,MINT,0,true)
		label(_sample(worn,equipped_form),151,472,573,45,21,MILK,0)
		var same := idx==worn and form==equipped_form
		label("試招" if same else "換成",67,535,80,45,22,GOLD,0,true)
		label("選另一招或招式變化，就能比較木樁傷害。" if same else _sample(idx,form),151,535,573,45,21,GOLD,0)
	var node: Dictionary = group[idx]
	var rune: Dictionary = node.variants[form]
	var color := Color.from_string(rune.color,MILK)
	pic(Art.tile(job,idx),803,177,106,106)
	label(node.name+" · "+rune.name,929,175,295,47,32,GOLD,0,true)
	label(node.when,930,223,289,35,20,MILK,0)
	label("冷卻 %.1f 秒    %d 級解鎖"%[node.cd,node.level],930,257,288,32,18,PALE,0)
	for k in 4:
		button("var%d"%k,node.variants[k].form,798+k*107,304,100,56,form==k,false,21)
	Art.strike(stage,Vector2(870,434),form,color,144,true)
	label(rune.desc,951,364,264,137,22,MILK,0,false,true)
	label("木樁  ·  "+t.preview(job,idx,form).summary,789,504,438,42,18,color.lightened(0.42))
	var active := t.selected(s.talents,job,idx) == form
	var action := "已裝在配置 %d"%(slot+1) if active else "裝到配置 %d"%(slot+1)
	if stats.level < node.level:
		action = "%d 級開放"%node.level
	var usable: bool = not active and stats.level>=node.level and choices==""
	var equip_key := button("equip",action,840,550,340,60,false,usable,23)
	equip_key.disabled = not usable

func _equipment(key: String, equip: Dictionary, x: int, y: int, span: int) -> void:
	var stone := f.glow(s,key)
	if not stone.is_empty():
		var c := Color.from_string(stone.color,MILK)
		var halo := pic(Art.tile("glow"),x-30,y-30,span+60,span+60,c*(0.64+stone.power*0.55))
		Art.additive(halo)
	pic(equip.icon,x,y,span,span)
	if not stone.is_empty():
		var light := pic(equip.icon,x,y,span,span,Color.from_string(stone.color,MILK)*stone.power)
		Art.additive(light)
		var gem_id := int(stone.kind) + (int(stone.rank)-1)*7
		Art.additive(pic(Art.tile("gems",gem_id),x+span-45,y+span-45,56,56))

func _gems() -> void:
	var g := f.gem(kind,grade)
	var current := f.glow(s,dest.key)
	var stored := f.count(s,kind,grade)
	for k in 7:
		label(f.gems[k].name,102+k*90,160,87,37,20,GOLD if k == kind else MILK,1,true)
	for r in 6:
		label(str(r+1)+" 級",47,204+r*69,63,61,18,PALE)
		for k in 7:
			var id := 7*r+k
			var x := 117+k*90
			var y := 204+r*69
			var total := f.count(s,k,r+1)
			_strip("gem%d"%id,Art.tile("gems",id),x,y,59,k==kind and grade==r+1,total==0)
			if total>0:
				label("%d"%total,x+40,y+32,49,28,17,MINT)
	# holes 保留舊版的 [符文代號, 級別]。只有 r15_ 開頭的那一格由鍛堂管理。
	var legacy: Array[String] = []
	var item: Dictionary = s.forge.items.get(dest.key,{})
	for hole in item.get("holes",[]):
		if hole is Array and hole.size()>=2 and not str(hole[0]).begins_with("r15_"):
			legacy.append("%s %d 級"%[hole[0],int(hole[1])])
	label(dest.name+"  ·  鑲孔",793,161,430,43,26,GOLD,1,true)
	_equipment(dest.key,dest,956,204,101)
	var summary := "舊符文　"+("無" if legacy.is_empty() else "　".join(legacy))
	label(summary,790,302,436,55,20,MILK,1,false,true)
	var now := "鍛堂新孔　空" if current.is_empty() else "鍛堂新孔　%s %d 級　%s"%[current.name,current.rank,current.desc]
	label(now,786,357,444,36,20,MINT if not current.is_empty() else PALE)
	label("%s %d 級　%d 顆"%[g.name,grade,stored],796,398,422,39,25,GOLD,1,true)
	label(g.desc,788,437,440,36,22,MILK)
	button("fuse","兩顆合成" if grade < 6 else "已滿級",805,487,190,56)
	var remove_key := button("remove","新孔未鑲嵌" if current.is_empty() else "拆下新寶石",1014,487,193,56)
	remove_key.disabled = current.is_empty()
	if remove_key.disabled: remove_key.self_modulate=Color(.48,.48,.48)
	button("socket","換上寶石" if not current.is_empty() else "鑲嵌寶石",842,552,335,58,false,true,23)

func _enchant() -> void:
	var p: Dictionary = s.forge.pending
	var d: Dictionary = s.forge.items.get(dest.key,{})
	var stored: Dictionary = s.forge.library.get(donor.id,{})
	var applied := f.power(s,dest.key)
	var transferred: bool = applied.get("id","") == donor.id
	_equipment(dest.key,dest,96,180,145)
	label(dest.name,268,189,425,47,31,GOLD,0,true)
	label("重洗後，這件裝備只能再洗同一條。",269,246,429,58,21,MILK,0,false,true)
	if p.is_empty():
		var count: int = d.get("aff",[]).size()
		if count > 0:
			line = clampi(int(d.get("r15_line",line)),0,count-1)
			label("詞綴  %d / %d"%[line+1,count],80,332,635,43,23,PALE)
			label(f.affix(s,dest.key,line),78,375,632,55,29,MINT,1,true)
			if count > 1 and not d.has("r15_line"):
				button("nextline","下一條",275,443,238,56)
			button("roll","花 %d 金幣重洗"%f.cost.reroll,190,531,410,65,false,true,24)
		else:
			label("這件裝備還沒有詞綴。",90,363,609,64,25,PALE)
	else:
		label("原詞綴",89,335,168,56,22,PALE,0)
		label(p.before,262,335,443,56,25,MILK,0)
		label("新詞綴",89,405,168,56,22,GOLD,0)
		label(p.after,262,405,443,56,25,MINT,0)
		button("keep","保留原詞綴",88,528,285,67)
		button("accept","換成新詞綴",404,528,293,67,false,true,23)
	label("傳說能力",794,165,426,46,28,GOLD,1,true)
	if donor.id == "":
		Art.additive(pic(Art.tile("ranks",11),904,242,210,185))
		label("從背包選一件已卸下的傳說裝備，\n就能查看可以萃取的能力。",790,449,440,112,21,PALE,1,false,true)
		return
	_equipment(donor.key,donor,936,213,135)
	label(donor.name,790,352,438,43,25,GOLD,1,true)
	label(donor.desc,814,396,390,82,20,MILK,1,false,true)
	var where := "萃取會移走能力，原裝備會留下。"
	if not stored.is_empty():
		where = "已刻在"+dest.name if transferred else "能力已收藏，可刻在另一件裝備。"
	label(where,797,480,423,56,20,MINT,1,false,true)
	if p.is_empty():
		if stored.is_empty():
			button("extract","花 %d 金幣萃取"%f.cost.extract,837,544,344,59,false,true)
		elif transferred:
			button("release","免費收回能力",837,544,344,59)
		else:
			button("imprint","花 %d 金幣刻印"%f.cost.imprint,837,544,344,59,false,true)
	else:
		label("先選擇要留下的詞綴",796,547,426,55,21,PALE)

func _peak() -> void:
	label("巔峰  %d"%stats.rank,67,168,650,68,43,GOLD,1,true)
	var glow := pic(Art.tile("glow"),190,195,410,362,Color("ae7545"))
	Art.additive(glow)
	Art.additive(pic(Art.tile("ranks",10),250,248,290,275))
	label("巔峰經驗    %d  /  %d"%[stats.xp,stats.xp_needed],69,540,650,51,26,MILK)
	label("常駐加成",795,183,426,56,30,GOLD,1,true)
	var attrs := ["普攻傷害","招式傷害","生命上限"]
	for k in 3:
		label(attrs[k],822,254+k*65,190,56,25,MILK,0)
		label("+%.2f%%"%(stats.hp if k==2 else stats.attack),997,254+k*65,189,56,27,MINT,2,true)
	label("角色等級和餘光會帶入巔峰。\n原本配好的點數都會保留。",803,452,408,82,21,PALE,1,false,true)
	button("nexttier","選擇難度",851,548,314,57,false,true,24)

func _difficulty() -> void:
	label("目前第 %d 階    /    已開放 %d 階"%[stats.tier,stats.unlocked],56,164,683,49,27,GOLD,1,true)
	for k in 10:
		var x := 78+(k%5)*130
		var y := 239+floori(k/5.0)*163
		_strip("tier%d"%(k+1),Art.tile("ranks",k),x,y,111,tier==k+1,k+1>stats.unlocked)
		label("%d  %s"%[k+1,j.tier(k+1).name],x-7,y+113,126,37,20,GOLD if k+1==tier else MILK)
	var target := "下一階需要 %d 戰功"%stats.next_cost if stats.next_cost else "十階全開"
	label("戰功  %d      %s"%[stats.merit,target],65,561,660,51,22,MINT)
	var d := j.tier(tier)
	label("第 %d 階  ·  %s"%[tier,d.name],786,171,443,49,29,GOLD,1,true)
	Art.additive(pic(Art.tile("ranks",tier-1),927,217,160,141))
	label("新增  "+d.affix,796,356,422,39,23,GOLD)
	label(d.desc,804,394,405,66,21,MILK,1,false,true)
	label("通關  %d 金幣    %d 巔峰經驗"%[d.gold,d.xp],790,462,435,36,20,MINT)
	label("%d 級寶石 %d 顆"%[d.gem_rank,d.amount],802,501,414,34,20,MINT)
	var allowed: bool = stats.unlocked >= tier
	button("choose","選定此階" if allowed else "需要 %d 戰功"%d.need,850,548,316,57,false,allowed,23)

func _season() -> void:
	var season: Dictionary = j.rules.seasons[stats.skin_index]
	label(stats.season,78,167,352,55,31,GOLD,0,true)
	label("第 %d 天  /  90 天"%stats.day,415,172,290,44,23,MILK,2)
	for k in 6:
		var r: Array = season.chapters[k]
		var y := 240+58*k
		var cur: bool = stats.step == k+1 and not stats.complete
		var done: bool = stats.complete or k+1 < stats.step
		var ink := MINT if done else GOLD if cur else PALE
		label("%02d   %s"%[k+1,r[0]],83,y,149,44,22,ink,0,true)
		label("%s   %d"%[j.rules.objectives[r[1]],r[2]],247,y,234,44,21,ink,0)
		var tag := "已領取" if done else "%d / %d"%[stats.done,stats.need] if cur else "未開放"
		label(tag,478,y,108,44,19,ink)
		label("+%d 金幣"%r[3],588,y,119,44,19,ink,2)
	var skin: String = j.skins()[cape]
	var worn: bool = stats.worn == skin
	var owned: bool = stats.owned.has(skin)
	var msg := "已穿上" if worn else "已收藏" if owned else "當季獎勵" if cape==stats.skin_index else "外觀預覽"
	label(skin+"  ·  "+msg,793,166,428,56,26,GOLD,1,true)
	pic(Art.tile("cloaks",cape),867,214,283,259)
	for k in 4:
		button("cape%d"%k,j.skins()[k],804+104*k,478,96,56,cape==k,false,19)
	if owned:
		button("wear","卸下披風" if worn else "穿上披風",860,545,300,59,false,true)
	else:
		label("完成「%s」六章即可取得"%j.rules.seasons[cape].name,788,547,442,56,20,MINT)

func dispatch(key: String) -> void:
	var dirty := false
	status = ""
	if key == "back":
		close_requested.emit()
		return
	if key in ["jobs_menu","sets_menu","fold"]:
		var which := key.get_slice("_",0)
		choices = "" if which==choices or key=="fold" else which
		refresh()
		return
	choices = ""
	if key.begins_with("tab"):
		page = int(key.substr(3))
		if page==0:_focus_branch(floori(idx/6.0))
	elif key.begins_with("branch"):
		_focus_branch(int(key.substr(6)))
	elif key.begins_with("job"):
		job = JOBS[int(key.substr(3))]
		_focus_branch(0)
	elif key.begins_with("slot"):
		dirty = t.select(s.talents,job,int(key.substr(4)))
		_focus_branch(floori(idx/6.0))
		status = "已切換到%s的配置 %d。"%[TITLES[JOBS.find(job)], t.slot(s.talents,job)+1]
	elif key.begins_with("node"):
		_focus_node(int(key.substr(4)))
	elif key.begins_with("var"):
		form = int(key.substr(3))
	elif key == "equip":
		if t.learn(s.talents,job,idx,stats.level) and t.equip(s.talents,job,idx,form):
			dirty = true
			var a: Dictionary = t.nodes(job)[idx]
			status = "配置 %d 已記住「%s · %s」。同系只會觸發這一招。"%[t.slot(s.talents,job)+1,a.name,a.variants[form].name]
		else:
			status = "等級還不夠，先試試其他招式。"
	elif key.begins_with("gem"):
		var id := int(key.substr(3))
		kind = id % 7
		grade = floori(id/7.0)+1
	elif key == "fuse":
		var result := f.fuse(s,kind,grade)
		status = result.msg
		if result.ok:
			dirty = true
			grade += 1
	elif key == "nextline":
		line = (line+1) % s.forge.items[dest.key].aff.size()
	elif key in ["socket","remove","roll","accept","keep","extract","imprint","release"]:
		var params := {"socket":[kind,grade],"roll":[line],"accept":[true],"keep":[false],"imprint":[donor.id]}
		var action: String = {"roll":"reroll","accept":"choose","keep":"choose"}.get(key,key)
		var item_key: String = donor.key if key=="extract" else dest.key
		var response: Dictionary = transaction.call(item_key,action,params.get(key,[]))
		status = response.msg
		dirty = response.ok
	elif key == "nexttier":
		page = 4
	elif key.begins_with("tier"):
		tier = int(key.substr(4))
	elif key == "choose":
		dirty = j.choose(s,tier)
		status = "下一場將挑戰第 %d 階「%s」。"%[tier,j.tier(tier).name] if dirty else "戰功還不夠，可以先挑戰較低的階級。"
	elif key.begins_with("cape"):
		cape = int(key.substr(4))
	elif key == "wear":
		var skin: String = j.skins()[cape]
		if j.wear(s,"" if stats.worn == skin else skin):
			status = "已卸下披風。" if stats.worn == skin else "已穿上%s披風。"%skin
			dirty = true
	if dirty:
		changed.emit()
	refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and mounted and visible:
		close_requested.emit()
