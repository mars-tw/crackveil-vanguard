extends RefCounted
## 速度倍率依三段動作排列。頓格、衝量及鏡頭分別以秒、公尺／秒和畫素表示。
## 換裝看實裝主手，幻化只改造型。普攻與骨架使用同一時間軸。
const FEEL:={
	"blade":[[1.09,1.05,1.14],.030,.066,1.65,7.4,2.4,6.0],
	"sabre":[[1.18,1.12,1.05],.022,.058,1.45,6.6,2.0,5.2],
	"twin":[[1.28,1.23,1.18],.016,.044,1.05,5.3,1.4,4.3],
	"heavy":[[.98,1.04,.94],.045,.090,2.1,9.6,3.4,8.4],
	"hammer":[[.94,.98,.91],.052,.099,2.35,10.8,4.0,9.0],
	"glaive":[[1.12,.98,1.06],.034,.076,2.25,8.8,2.7,7.1],
	"bone":[[1.05,1.16,1.01],.025,.057,1.28,4.7,1.5,4.2],
	"storm":[[1.22,1.15,1.16],.014,.041,1.18,4.1,1.4,3.8]
}
const FAMILIES:={
	"blade":["r12_w01","r12_w02","r12_w03","base37","gold_01","evo_aurora_blade","drop_wb_eclipse_blade","moon_7","frost_7","tide_7"],
	"sabre":["r12_w11","r12_w12","base01","proto_captain_mainhand","set_01_1","junk_weapon","uniq_13","limit_01","garden_7"],
	"twin":["uniq_01","evo_crimson_reaper","drop_wb_abyss_fang","dusk_7","storm_7"],
	"heavy":["r12_w04","r12_w05","r12_w06","red_01","leg_01","ember_7","cinder_7","set_02_9","chrono_7"],
	"hammer":["r12_w07","r12_w08","bell_01","bell_02","bell_05","bell_13"],
	"glaive":["r12_w09","r12_w10","watch_01","watch_02","watch_05","watch_13"],
	"bone":["base02","base38","leg_02","set_03_1","proto_necromancer_mainhand","gold_02"],
	"storm":["base03","base39","leg_03","proto_storm_mainhand","drop_wb_astral_scepter"]
}
static func family(key:String,job:String) -> String:
	if job=="necromancer":return "bone"
	if job=="storm":return "storm"
	var id:=key.get_slice("#",0)
	for kind in FAMILIES:
		if id in FAMILIES[kind]:return kind
	return "blade"

