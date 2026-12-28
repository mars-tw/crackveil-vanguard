extends RefCounted
## ID 由職業、欄位、階級和款式組成。列內順序是存檔契約，新增款式請排在末尾。
## 各組四列依序為廢物、普通、精良、稀有。每列第二欄是原圖示，兩碼數字代表 baseXX。
## 防具依原七階圖錄配色。法杖、魂冊、法球保留職業造型，避免術士平白拿刀盾。
const JOBS:={"all":"通用","guard":"拾燈人","bone":"皮影師","storm":"引雷人","watch":"守夜人","bell":"鐘匠"}
const TIERS:=["","junk","common","fine","rare"]
const PARTS:={"helm":"head","guard":"top","gloves":"gloves","boots":"shoes","cloak":"back"}
const SERIES:=[
	["all","helm",
		["漏風皮帽 裂口麻兜 鏽鍋盔 缺耳罩","07 44 43 08"],
		["石牆衛帽 迎風布兜 哨兵鐵帽 黑鐵鉢盔","07 44 09 43"],
		["百戰斑盔 山犬面甲 銀邊斥候盔 霧夜護額","43 08 09 44"],
		["重簷鐵衛盔 藍鵲冠 燼羽戰盔 風翼騎盔","09 45 45 09"]],
	["all","guard",
		["百補短衫 少一片的背甲 脫袖皮衣 破尾大氅","10 11 47 10"],
		["搬石工的厚襖 渡口皮衣 舊巷長衣 站哨胸甲","10 47 10 12"],
		["青岩背心 連片鋼甲 燈塔鎖甲 白鋼護肩衣","11 12 46 48"],
		["雪嶺鱗甲 爐心祭袍 城垛重甲 黑潮疊肩甲","48 10 46 12"]],
	["all","gloves",
		["散線纏手布 半截腕帶 漏指手套 刺手鐵絲","13 50 13 15"],
		["抓繩手套 輕騎腕帶 獵戶皮手套 鐵節護指","13 50 13 49"],
		["隼羽護腕 銀線纏手 碼頭鐵拳 鋼扣護手","14 15 49 51"],
		["隕鐵拳甲 寒泉晶腕 銀月臂甲 雙棘重拳","51 14 49 51"]],
	["all","belt",
		["磨穿的腰包 斷扣綁腿帶 散邊褲頭繩 鏽鉤護腿帶","16 17 52 18"],
		["路燈匠的工具袋 行軍布腰帶 山獵皮束帶 鐵扣工兵帶","16 52 17 18"],
		["巡城束腰 甲片軍帶 騎隊雙環帶 傳令旗腰帶","53 18 17 54"],
		["重裙護腰 環鎖腰甲 雙旗騎兵帶 鋸牙戰裙帶","54 18 53 54"]],
	["all","boots",
		["散底草履 張嘴短靴 左右兩家鞋 斷釘礦鞋","19 20 56 55"],
		["巷口布鞋 沙行皮靴 舊軍長靴 皮底戰靴","19 20 56 20"],
		["抓地釘靴 鐵頭坑道靴 順風快靴 精鋼護脛靴","21 55 56 57"],
		["踏雲戰靴 穿霧長靴 狼蹤獵靴 雙刺騎靴","57 56 20 55"]],
	["all","cloak",
		["蟲蛀麻披 半肩布 補丁裹布 斷扣燈帶","70 34 71 70"],
		["背燈皮帶 舊城布披 行軍短斗篷 長路皮披風","70 71 34 72"],
		["夜巡短披 沙海旅披 迎霜斗篷 銀扣長披","34 71 72 36"],
		["灰鴞羽披 逆風銀織袍 雙鎖披肩 雁尾戰旗","35 36 72 34"]],
	["all","lamp",
		["焦芯豆燈 漏油巡燈 凹底油盞 沒字的燈牌","lamp_01 lamp_02 lamp_03 lamp_05"],
		["渡船燈 巷尾長明燈 堤岸風燈 鑄坊提燈","lamp_01 lamp_02 lamp_03 lamp_04"],
		["銀線滾邊燈 瞭望臺巡燈 青瓦雨燈 鐘樓暖燈","lamp_01 lamp_02 lamp_03 lamp_04"],
		["破曉引路燈 夜渡雙芯燈 小滿花燈 遺名者的歸燈","lamp_01 lamp_02 lamp_03 lamp_05"]],
	["all","amulet",
		["裂紋木牌 破口螺殼 打轉的羅盤 磨平的獸牙","22 23 58 59"],
		["家門木墜 漁網螺墜 小鐵護心片 獵犬牙墜","22 23 24 59"],
		["南行指針 聽浪螺墜 銀匠護心鏡 山狼長牙","58 23 24 59"],
		["藏潮水滴墜 望星羅盤 月影護心墜 白牙首領墜","60 58 24 59"]],
	["all","ring1",
		["歪銅圈 枯藤指環 磨手鐵環 掉瓣花戒","25 26 27 62"],
		["打鐵鋪銅戒 嫩芽戒 三刻鐵環 春芽花戒","25 26 27 62"],
		["刻字銀戒 纏枝青戒 盾紋鋼戒 琥珀梅戒","61 26 27 62"],
		["霜枝戒 伏雨銀環 石榴花戒 冰棘指環","63 61 62 63"]],
	["all","ring2",
		["薄錫圈 缺羽戒 燻黑銀環 裂木戒","28 29 30 65"],
		["歸客錫環 火鳥尾戒 細砂銀戒 松木指環","28 29 30 65"],
		["狼爪印戒 丹羽護戒 雙股銀環 柏木年輪","64 29 30 65"],
		["北辰舵戒 狼群誓印 長青古木戒 領航星環","66 64 65 66"]],
	["all","core",
		["暗淡石芯 半塊螢石 裂口石英 夾砂琥珀","31 32 67 68"],
		["小夜燈芯 礦工螢石芯 黃銅燈座 栗色琥珀芯","31 32 33 68"],
		["積光石英 洞底流螢 雙環蓄光芯 松脂晶魄","67 32 33 68"],
		["寒潭稜晶 白晝石英核 雷鳴銅環芯 凍雨晶柱","69 67 33 69"]],
	["all","relic",
		["停擺懷羅盤 裂角小鏡 生鏽胸針 掉毛羽飾","strider_compass focus_lens iron_brooch gale_feather"],
		["過路人的羅盤 舊藥壺 退潮海螺 斥候透鏡","strider_compass jade_flask tide_conch focus_lens"],
		["碎星晶片 堅盾胸針 夜鷹羽飾 望塔單鏡","glint_shard iron_brooch gale_feather focus_lens"],
		["驚雷徽記 溫玉藥瓶 晚鐘銀符 深潮號角","thunder_crest jade_flask silver_charm tide_conch"]],

	["guard","mainhand",
		["斷柄柴刀 鏽齒衛劍","01 37","w_t1_a w_t1_c"],
		["操場鈍刀 碼頭彎刀","proto_captain_mainhand 01","w_protomain w_t2_b"],
		["石門直劍 護拳戰刀","37 01","w_base37 w_t3_a"],
		["斬甲長刀 雙月戟","01 37","w_t4_a w_t4_b"]],
	["guard","offhand",
		["漏箭木板 鏽鍋蓋","proto_captain_offhand 05","s_t1_a s_t1_b"],
		["松木小盾 前哨圓盾","proto_captain_offhand 05","s_protooff s_base05"],
		["城衛扣盾 厚釘戰盾","40 05","s_base40 s_t3_a"],
		["拒馬刺盾 白翼護壁","40 05","s_t4_a s_t4_b"]],
	["bone","mainhand",
		["蛀空杖柄 布纏斷杖","02 38","w_t1_d w_t1_d"],
		["拾荒骨棒 渡魂木杖","02 38"],
		["灰骨招魂杖 白鹿節杖","02 38"],
		["指路人骨杖 返魂鹿角","02 38"]],
	["bone","offhand",
		["缺頁帳本 受潮魂冊","06 41","s_t1_d s_t1_d"],
		["守靈名冊 紙紮師的手記","06 41"],
		["銀邊送魂冊 無主祈禱書","06 41"],
		["歸骨銘冊 渡河禁典","06 41"]],
	["storm","mainhand",
		["焦黑樹枝 鬆線木杖","03 39","w_t1_d w_t1_d"],
		["測風短杖 青石雨杖","03 39"],
		["蓄電銅杖 寒雲法杖","03 39"],
		["落雷長針 飛霜電杖","03 39"]],
	["storm","offhand",
		["霧面玻璃珠 缺角星盤","04 42"],
		["小石英球 看雲珠","04 42"],
		["聚雷法球 繪星儀","04 42"],
		["白電凝珠 七曜星球","04 42"]],
	["watch","mainhand",
		["缺齒巡刀 斷尖門衛劍","01 37","w_t1_b w_t1_c"],
		["更夫長刀 街巡短劍","01 37","w_base01 w_t2_a"],
		["封街刀 雙環夜巡劍","01 37","w_t3_a w_t3_b"],
		["破曉鋸刃 最後一更","01 37","w_t4_a w_t4_b"]],
	["watch","offhand",
		["散架門板 豁口臂盾","05 40","s_t1_a s_t1_c"],
		["街角圓盾 白楊手盾","05 40","s_t2_a s_t2_b"],
		["夜梟釘盾 路口衛盾","05 40","s_t3_a s_t3_b"],
		["關城鐵棘 不眠之翼","05 40","s_t4_a s_t4_b"]],
	["bell","mainhand",
		["捲刃刻刀 裂鋼短劍","01 37","w_t1_a w_t1_c"],
		["鑄坊切刀 鐵胚劍","01 37","w_base01 w_t2_a"],
		["重柄開爐刀 雙環定音劍","01 37","w_t3_a w_t3_b"],
		["熔爐齒刃 吊鐘長鉤","01 37","w_t4_a w_t4_b"]],
	["bell","offhand",
		["破爐門 裂邊銅盤","05 40","s_t1_c s_t1_b"],
		["鑄工圓盾 厚木爐擋","05 40","s_t2_a s_t2_b"],
		["鉚釘鐘盾 四方定音盾","05 40","s_t3_a s_t3_b"],
		["鐘乳棘盾 報時銀翼","05 40","s_t4_a s_t4_b"]],
]

# 這些小幅固定加成和隨機詞綴分開，沿用 growth 已支援的數值。
const BONUS:=[
	["hp","生命上限 +%d 點。","holy"], ["run","移動速度提高 %d%%。","ice"],
	["atk.power","普攻傷害提高 %d%%。","fire"], ["skill.power","技能傷害提高 %d%%。","electric"],
]
const DETAILS:={
	"helm":"帽沿歪了，得不時往上推。",
	"guard":"裡頭還縫著前一任主人的姓。",
	"gloves":"握拳前記得把線頭塞好。",
	"belt":"多打個結，至少能撐到回村。",
	"boots":"兩腳踩出來的聲音不一樣。",
	"cloak":"磨薄的地方，對著燈能看見手指。",
	"amulet":"繩子比墜子新得多。",
	"ring1":"戒面有一排細小的磨痕。",
	"ring2":"得繞兩圈線，才不會滑出指節。",
	"core":"拿到燈下，還能看見一點亮光。",
	"mainhand":"握把纏了好幾層舊布。",
	"offhand":"邊角裂開了，拿的時候當心。"
}

static func rows() -> Array:
	var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/gear_catalog.json"))
	var looks:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/gear_looks_manifest.json"))
	var by_id:Dictionary={}
	for item in book.items:by_id[item.id]=item
	var result:Array=[]
	for group in SERIES:
		var role:String=group[0]
		var slot:String=group[1]
		for t in range(1,5):
			var entry:Array=group[t+1]
			var names:PackedStringArray=entry[0].split(" ")
			var icons:PackedStringArray=entry[1].split(" ")
			var shapes:PackedStringArray=entry[2].split(" ") if entry.size()>2 else PackedStringArray()
			for i in names.size():
				var icon:String="base"+icons[i] if icons[i].is_valid_int() else icons[i]
				# 非七階欄位借同部位的原造型，不複製原裝備的技能、強化、套裝或隱藏效果。
				var look:String=by_id[icon].look
				if PARTS.has(slot):look=looks.tiers[PARTS[slot]][str(t)][i]
				elif not shapes.is_empty():look=shapes[i]
				var id:="r24_%s_%s_%d_%d"%[role,slot,t,i+1]
				var gear:={"id":id,"name":names[i],"slot":slot,"job":JOBS[role],"drop":true,
					"tier_num":t,"tier_key":TIERS[t],"rank":int(t==4),"look":look,"icon_ref":icon}
				if slot=="belt":gear.pants_look=looks.tiers.bottom[str(t)][i]
				var effect:Array=BONUS[(i+t+slot.length())%BONUS.size()]
				if t>=3:gear.ability=effect[2]
				if t==1 and DETAILS.has(slot):
					gear.text=DETAILS[slot]
				else:
					var amount:=maxi(1,t-1)
					var flat:bool=effect[0]=="hp"
					gear.mods={effect[0]:["+",amount] if flat else ["x",1.0+amount*.01]}
					gear.text=effect[1]%amount
				result.append(gear)
	return result
