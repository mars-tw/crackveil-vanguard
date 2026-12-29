extends RefCounted
const PATHS := preload("res://r25/paths.gd")
const OPEN := [1,3,6,10]
var tree := PATHS.new()
var data := {}
var level := 1
var job := ""

func setup(saved: Dictionary, legacy_talents: Dictionary, job_id: String, current_level: int) -> void:
	data = saved.duplicate(true)
	if not data.get("jobs") is Dictionary:
		data.jobs = {}
	data.version = 2
	job = ""
	sync(job_id, current_level, legacy_talents)

func _blank() -> Dictionary:
	return {"ranks":{}, "forms":{}, "bar":["","","",""]}

func state() -> Dictionary:
	return data.jobs[job]

func plan() -> Dictionary:
	return state().sets[int(state().slot)]

func _valid_num(value: Variant, fallback: int, hi: int) -> int:
	if value is int or value is float:
		return clampi(int(value),0,hi)
	return fallback

func _repair(raw: Variant) -> Dictionary:
	var out := _blank()
	if not raw is Dictionary:
		return out
	var taken := false
	var ranks: Dictionary = raw.ranks if raw.get("ranks") is Dictionary else {}
	var forms: Dictionary = raw.forms if raw.get("forms") is Dictionary else {}
	for id in tree.nodes:
		var node: Dictionary = tree.nodes[id]
		var rank_ := _valid_num(ranks.get(id),0,42 if node.kind == "passive" else 1)
		if rank_ < 1:
			continue
		if node.kind == "key":
			if taken:
				continue
			taken = true
		out.ranks[id] = rank_
		if node.kind == "skill":
			out.forms[id] = _valid_num(forms.get(id),0,3)
	if raw.get("bar") is Array:
		for i in mini(4,raw.bar.size()):
			var id: Variant = raw.bar[i]
			if out.forms.has(id) and id not in out.bar:
				out.bar[i] = id
	return out

func sync(job_id: String, current_level: int, legacy_talents: Dictionary = {}) -> void:
	if not PATHS.JOBS.has(job_id):
		return
	var init := job != job_id
	level = clampi(current_level,1,150)
	if init:
		job = job_id
		tree.build(job)
	var old := {}
	if legacy_talents.get("jobs") is Dictionary and legacy_talents.jobs.get(job) is Dictionary:
		old = legacy_talents.jobs[job]
	var fresh := not data.jobs.get(job) is Dictionary
	if fresh:
		data.jobs[job] = {"slot":_valid_num(old.get("slot"),0,2)}
	var s := state()
	if init or fresh:
		var sets: Array = s.sets if s.get("sets") is Array else []
		s.sets = []
		for k in 3:
			s.sets.append(_repair(sets[k] if sets.size()>k else {}))
		s.slot = _valid_num(s.get("slot"),0,2)
		s.extra = _valid_num(s.get("extra"),0,150)
		if not s.get("migrated") is Dictionary:
			s.migrated = {}
	var learned: Dictionary = old.learned if old.get("learned") is Dictionary else {}
	var added := []
	for id in learned:
		if not tree.nodes.has(id) or tree.nodes[id].kind != "skill" or s.migrated.has(id):
			continue
		if not (learned[id] is bool and learned[id]):
			continue
		s.migrated[id] = true
		added.append(id)
	var starter: String = tree.lanes[0][0]
	for k in 3:
		var sheet: Dictionary = s.sets[k]
		for id in added:
			sheet.ranks[id] = 1
			if not sheet.forms.has(id):
				sheet.forms[id] = 0
		if fresh:
			var picks := {}
			if old.get("sets") is Array and old.sets.size() > k and old.sets[k] is Dictionary:
				picks = old.sets[k]
			var next := 0
			for event in picks:
				var pick: Variant = picks[event]
				if not pick is Dictionary or not sheet.forms.has(pick.get("id")):
					continue
				if tree.nodes[pick.id].event != event:
					continue
				sheet.forms[pick.id] = _valid_num(pick.get("v"),0,3)
				if next<4 and not sheet.bar.has(pick.id):
					sheet.bar[next] = pick.id
					next += 1
		if sheet.forms.is_empty():
			sheet.ranks[starter] = 1
			sheet.forms[starter] = 0
		_fill(sheet)
		if fresh or not added.is_empty():
			var spare := _valid_num(old.get("unused",old.get("points",0)),0,150) if fresh else 0
			s.extra = maxi(s.extra,_spent(sheet)+spare-level)

func _fill(sheet: Dictionary) -> void:
	for i in 4:
		if level < OPEN[i] or sheet.bar[i] != "":
			continue
		for id in sheet.forms:
			if not id in sheet.bar:
				sheet.bar[i] = id
				break

func _spent(sheet: Dictionary) -> int:
	var total := 0
	for rank_ in sheet.ranks.values():
		total += int(rank_)
	return total

func left() -> int:
	return maxi(0,level+int(state().extra)-_spent(plan()))

func rank_of(id: String) -> int:
	return int(plan().ranks.get(id,0))

func form(id: String) -> int:
	return int(plan().forms.get(id,0))

func mods() -> Dictionary:
	var key := -1
	var ranks := []
	for i in 3:
		ranks.append(rank_of(tree.lanes[i][4]))
		if rank_of(tree.lanes[i][9])>0:
			key = i
	return {"power":1.0+ranks[0]*0.02, "regen":1.0+ranks[1]*0.03,
		"cooldown":1.0-ranks[2]*0.01, "key":key}

func reason(id: String) -> String:
	if not tree.nodes.has(id):
		return "找不到這招"
	var n: Dictionary = tree.nodes[id]
	var rank_ := rank_of(id)
	if rank_>=1 and n.kind!="passive":
		return "已學會"
	if rank_>=42:
		return "已滿級"
	if n.kind=="key" and mods().key!=-1:
		return "已選其他終點，可免費重置"
	var need := PackedStringArray()
	for parent in n.parents:
		if rank_of(parent)==0:
			need.append(tree.nodes[parent].name)
	if need.size()>0:
		return "先學"+"、".join(need)
	if level < n.level:
		return "%d 級開放" % n.level
	if left()<1:
		return "升級可再拿 1 點"
	return ""

func learn(id: String, variant: int = 0) -> bool:
	if reason(id)!="" or variant<0 or variant>3:
		return false
	plan().ranks[id] = rank_of(id)+1
	if tree.nodes[id].kind == "skill":
		plan().forms[id] = variant
		_fill(plan())
	return true

func switch(k: int) -> bool:
	if k<0 or k>2:
		return false
	state().slot = k
	return true

func change(id: String, v: int) -> bool:
	if not plan().forms.has(id) or v<0 or v>3:
		return false
	plan().forms[id] = v
	return true

func equip(id: String, to: int) -> bool:
	if to<0 or to>3 or level<OPEN[to] or not plan().forms.has(id):
		return false
	var slots: Array = plan().bar
	var src := slots.find(id)
	if src>=0:
		slots[src] = slots[to]
	slots[to] = id
	return true

func reset(branch: int = 0) -> void:
	branch = clampi(branch,0,2)
	state().sets[int(state().slot)] = _blank()
	learn(tree.lanes[branch][0])

func recommend(branch: int) -> void:
	if branch<0 or branch>2:
		return
	reset(branch)
	var lane: Array = tree.lanes[branch]
	var build: Array = tree.builds[branch]
	var forms: Array = build[3]
	change(lane[0], forms[0])
	for r in range(1,10):
		learn(lane[r],forms[r])
	for i in 4:
		var id: String = lane[build[2][i]]
		if rank_of(id)>0:
			equip(id,i)
	var secondary: int = [1,2,1][branch]
	var branches := [branch,secondary,3-branch-secondary]
	for b in branches:
		if b==branch or left()<3:
			continue
		for row in [0,2,4]:
			learn(tree.lanes[b][row],tree.builds[b][3][row])
	while left()>0:
		var before := left()
		for b in [branch,secondary,branch,branches[2]]:
			if left()>0:
				learn(tree.lanes[b][4])
		if before==left():
			break
	for b in branches.slice(1):
		for row in tree.ACTIVE:
			if left()>0:
				learn(tree.lanes[b][row],tree.builds[b][3][row])
