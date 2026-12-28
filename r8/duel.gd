extends RefCounted
## 自動普攻。右手在預兆期間抓時間閃身或用職業技反擊。
const STYLES := {
	"vanguard":{"name":"先鋒隊長","skill":"旋斬","art":"ui/icon_spin","fx":"fx/slash","hp":128,"power":19,"period":0.94,"burst":56,"cd":3.4,"tip":"旋斬擋住下一擊"},
	"necromancer":{"name":"死靈法師","skill":"吸魂","art":"r3/icons/drain","fx":"r3/fx/soul","hp":92,"power":16,"period":0.86,"burst":46,"cd":3.2,"tip":"吸魂命中回復 26 點生命"},
	"storm":{"name":"雷鳴術士","skill":"連鎖","art":"r3/icons/chain","fx":"r3/fx/arc","hp":86,"power":14,"period":0.68,"burst":68,"cd":3.8,"tip":"連鎖命中使下一刀帶雷"}
}
const FOES := ["stone_hound","capital_crab","bell_bearer","lamp_warden","moon_oni"]
const NAMES := ["石犬","碎柱蟹","喪鐘使","守燈人","月鬼"]
const LIMIT := 30.0
var style:Dictionary
var job:String
var info:Dictionary
var boss:bool
var kind:String
var foe_name:String
var hp:int
var dealt := 0
var time := 0.0
var cooldown := 0.0
var dodge_cd := 0.0
var safe := 0.0
var end := ""
var shield := false
var charged := false
var next_attack := 0.12
var contact := -1.0
var recover := -1.0
var special := false
var queued := false
var incoming := 2.1
var phase := ""
var cycle:float
var harm:int

func _init(data:Dictionary, role:String, growth:RefCounted=null) -> void:
	info = data
	job = role
	style = STYLES[job].duplicate()

	if growth:
		style.power = maxi(1,roundi(growth.val("atk.power",style.power)))
		style.burst = maxi(1,roundi(growth.val("skill.power",style.burst)))
		style.hp = maxi(1,roundi(growth.val("hp",style.hp)))
	hp = style.hp
	boss = data.has("tiers")
	var i := FOES.find(data.id) if boss else (int(info.floor)-1) % 5
	kind = FOES[i]
	foe_name = NAMES[i]
	cycle = [2.55,2.95,2.4,3.05,2.65][i]
	harm = (19 + i) if boss else int(info.attack)
	if boss: incoming = 1.9

func cast() -> void:
	if end == "" and cooldown <= 0:
		queued = true

func dodge() -> bool:
	if end != "" or dodge_cd > 0: return false
	safe = 0.62
	dodge_cd = 2.8
	return true

func tick(dt:float) -> Array:
	var events := []
	if end != "": return events
	time += dt
	cooldown = maxf(0,cooldown-dt)
	dodge_cd = maxf(0,dodge_cd-dt)
	safe = maxf(0,safe-dt)
	if incoming - time <= 1.15 and phase == "":
		events.append(["tell",0.87])
		phase = "tell"
	if incoming - time <= 0.28 and phase == "tell":
		events.append(["strike",0.72])
		phase = "strike"
	if contact < 0 and time >= recover and (queued or time >= next_attack):
		special = queued
		queued = false
		var duration:float = 0.76 if special else float(style.period)*0.84
		if special: cooldown = style.cd
		contact = time + duration * 0.4
		recover = time + duration
		next_attack = time + (0.89 if special else float(style.period))
		events.append(["skill" if special else "attack",duration])
	if contact >= 0 and time >= contact:
		contact = -1
		var hit:int = style.burst if special else style.power
		if special:
			match job:
				"vanguard": shield = true
				"necromancer": hp = mini(style.hp,hp+26)
				"storm": charged = true
		elif charged:
			hit += 28
			charged = false
		if not boss: hit = mini(hit,int(info.hp)-dealt)
		dealt += hit
		events.append(["hit",hit,special])
		if not boss and dealt >= int(info.hp):
			end = "win"
			return events
	if time >= incoming:
		var blocked := safe > 0 or shield
		if safe <= 0: shield = false
		if not blocked: hp = maxi(0,hp-harm)
		events.append(["block" if blocked else "hurt",harm])
		if hp <= 0: end = "down"
		phase = ""
		incoming += cycle
	if boss and time >= LIMIT: end = "time"
	return events
