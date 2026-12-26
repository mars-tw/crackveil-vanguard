extends RefCounted

# R79: Main Story Campaign — 6 Sequential Story Chapters with Dialogue, Choices, and Progression Rewards.

const CHAPTERS: Array[Dictionary] = [
	{
		"id": "ch1_moon_alert",
		"index": 1,
		"name": "第一章・裂隙初開",
		"stage_id": "moon",
		"target_kills": 25,
		"enemy_hp_mult": 1.0,
		"shards": 300,
		"tickets": 3,
		"cores": 2,
		"ad_tokens": 0,
		"lines": [
			{"speaker": "先鋒隊長", "text": "月亮旁邊那道縫，昨天還沒有。晚餐先放著，回來再熱。"},
			{"speaker": "迴響歌者", "text": "欸隊長，縫裡一直掉怪出來，帶頭那隻還是石頭做的！我昨天才睡兩小時，先不要啦。"},
			{"speaker": "先鋒隊長", "text": "石鬼的子彈走十字，站斜角比較安全。點名……還是少一個。走吧。"},
		],
		"choice_a": {"label": "先下手，別讓石鬼進村（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "先顧人，慢慢往前推（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
	{
		"id": "ch2_bloom_mist",
		"index": 2,
		"name": "第二章・翠晶花園",
		"stage_id": "garden",
		"target_kills": 35,
		"enemy_hp_mult": 1.18,
		"shards": 400,
		"tickets": 4,
		"cores": 3,
		"ad_tokens": 0,
		"lines": [
			{"speaker": "裂隙牧者", "text": "小聲一點。這些狼以前看到人會先躲。霧進來以後，牠們就不躲了。"},
			{"speaker": "先鋒隊長", "text": "你不會又想養吧。"},
			{"speaker": "裂隙牧者", "text": "……三隻就好。啊，地上冒荊棘就走開，那個藤會纏腳。"},
			{"speaker": "先鋒隊長", "text": "零隻。散開走，先找狼王。"},
		],
		"choice_a": {"label": "衝進霧裡找狼王（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "一格一格把花圃清乾淨（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
	{
		"id": "ch3_forge_oath",
		"index": 3,
		"name": "第三章・緋星熔庭",
		"stage_id": "ember",
		"target_kills": 45,
		"enemy_hp_mult": 1.35,
		"shards": 550,
		"tickets": 5,
		"cores": 4,
		"ad_tokens": 0,
		"lines": [
			{"speaker": "燼焰擲彈兵", "text": "爐門我估過了，兩包就開。爐心不能炸，鐵匠還要用，這個我會……盡量。"},
			{"speaker": "先鋒隊長", "text": "「盡量」是什麼意思。"},
			{"speaker": "燼焰擲彈兵", "text": "就是你們再退十步的意思。對了，周圍燒起來別慌，中間不會燒，站那裡就沒事。"},
		],
		"choice_a": {"label": "趁爐子還熱，直接殺進去（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "先守爐心，順便看住他（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
	{
		"id": "ch4_storm_tower",
		"index": 4,
		"name": "第四章・雷暴高塔",
		"stage_id": "storm",
		"target_kills": 55,
		"enemy_hp_mult": 1.55,
		"shards": 700,
		"tickets": 6,
		"cores": 5,
		"ad_tokens": 1,
		"lines": [
			{"speaker": "裂光狙擊手", "text": "我在上面。風偏左，看得到塔頂。它每打一次雷，底下的怪就壯一圈。"},
			{"speaker": "先鋒隊長", "text": "你什麼時候爬上去的。"},
			{"speaker": "裂光狙擊手", "text": "你們開會的時候。雷柱一次落兩根，雷只往中間劈，別站在兩根中間就沒事。完畢。"},
		],
		"choice_a": {"label": "一口氣衝上塔頂（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "躲開落雷，一層一層上（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
	{
		"id": "ch5_frost_light",
		"index": 5,
		"name": "第五章・極寒聖光",
		"stage_id": "frost",
		"target_kills": 65,
		"enemy_hp_mult": 1.75,
		"shards": 900,
		"tickets": 8,
		"cores": 6,
		"ad_tokens": 1,
		"lines": [
			{"speaker": "虛空織網者", "text": "……到了。這片冰不是凍出來的，是織出來的。線頭在最裡面，那道大縫也是。"},
			{"speaker": "先鋒隊長", "text": "你手在抖。"},
			{"speaker": "虛空織網者", "text": "冷。……也不全是冷。這個織法，跟我小時候學的一樣。"},
			{"speaker": "先鋒隊長", "text": "那你走中間。冰牆推過來，對準中間的缺口一起過，誰都不要脫隊。"},
		],
		"choice_a": {"label": "趁冰牆還沒來，先衝一段（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "靠緊一點，一個帶一個過（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
	{
		"id": "ch6_final_dawn",
		"index": 6,
		"name": "第六章・帷幕王庭",
		"stage_id": "veil",
		"target_kills": 80,
		"enemy_hp_mult": 2.0,
		"shards": 1500,
		"tickets": 12,
		"cores": 10,
		"ad_tokens": 2,
		"lines": [
			{"speaker": "迴響歌者", "text": "隊長，我問你喔。我們明明都在，你每次點名都說少一個。那個是誰？"},
			{"speaker": "先鋒隊長", "text": "上次沒回來的。講習慣了，改不掉。"},
			{"speaker": "迴響歌者", "text": "喔。那我等一下唱大聲一點，看他聽不聽得到。"},
			{"speaker": "先鋒隊長", "text": "地上一發紫光，長槍就往那裡刺。看到就散開，然後專心打君主。"},
		],
		"choice_a": {"label": "全力打君主，不讓他喘（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "閃過長槍，全員帶回家（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
	{
		"id": "ch7_dunes_tomb",
		"index": 7,
		"name": "第七章・曜砂王陵",
		"stage_id": "dunes",
		"target_kills": 85,
		"enemy_hp_mult": 2.2,
		"shards": 900,
		"tickets": 6,
		"cores": 5,
		"ad_tokens": 0,
		"lines": [
			{"speaker": "裂光狙擊手", "text": "距離四百，甲蟲十二。更正，十五。沙子底下還有東西在爬，我不喜歡。完畢。"},
			{"speaker": "燼焰擲彈兵", "text": "不用數啦，整片算你五包，含清運。"},
			{"speaker": "先鋒隊長", "text": "王陵不准炸。地上那兩塊石印燒紅了會噴砂，看到就離開。"},
		],
		"choice_a": {"label": "挑甲蟲的殼縫打（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "背靠背，沙子一動就喊（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
	{
		"id": "ch8_tide_ruin",
		"index": 8,
		"name": "第八章・珊潮遺都",
		"stage_id": "tide",
		"target_kills": 90,
		"enemy_hp_mult": 2.4,
		"shards": 1100,
		"tickets": 8,
		"cores": 6,
		"ad_tokens": 0,
		"lines": [
			{"speaker": "迴響歌者", "text": "傻眼，整座城都泡在水裡，那個歌后還在開演唱會？"},
			{"speaker": "先鋒隊長", "text": "唱得滿準的。"},
			{"speaker": "迴響歌者", "text": "你站哪邊的啊！浪只會直直衝，往上或往下跑兩步就閃掉啦。"},
			{"speaker": "先鋒隊長", "text": "站乾的那邊。大家聽歌者喊，浪來就往上或往下跑。"},
		],
		"choice_a": {"label": "搶在下一波浪前衝上去（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "聽歌者打拍子，穩穩推（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
	{
		"id": "ch9_bloom_forest",
		"index": 9,
		"name": "第九章・月華靈森",
		"stage_id": "bloom",
		"target_kills": 95,
		"enemy_hp_mult": 2.6,
		"shards": 1300,
		"tickets": 8,
		"cores": 7,
		"ad_tokens": 0,
		"lines": [
			{"speaker": "裂隙牧者", "text": "花一開，牠們的傷就好了。其實很漂亮，對吧。"},
			{"speaker": "先鋒隊長", "text": "你下不了手的話，我來。"},
			{"speaker": "裂隙牧者", "text": "我帶的那幾隻，出來幾秒就散了，也沒有花救牠們。……沒關係，我帶路。"},
			{"speaker": "先鋒隊長", "text": "花苞冒出來就喊我。我過去旋斬，趕在開花前砍掉，牠們就補不了血。"},
		],
		"choice_a": {"label": "看到花苞就先砍（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "跟著牧者慢慢走（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
	{
		"id": "ch10_forge_heart",
		"index": 10,
		"name": "第十章・時輪工坊",
		"stage_id": "forge",
		"target_kills": 100,
		"enemy_hp_mult": 2.9,
		"shards": 2000,
		"tickets": 15,
		"cores": 10,
		"ad_tokens": 3,
		"lines": [
			{"speaker": "燼焰擲彈兵", "text": "這間我會省著丟。鐘全停在同一分鐘，齒核再碎，就真的修不回來了。"},
			{"speaker": "虛空織網者", "text": "那些縫，都是從這口鐘後面拉出來的。線我來收。"},
			{"speaker": "迴響歌者", "text": "隊長，點名啊。"},
			{"speaker": "先鋒隊長", "text": "齒輪掉下來我去撿，撿到牠們就慢了。……還是少一個。位子留著，走。"},
		],
		"choice_a": {"label": "打到鐘重新走為止（本局傷害 +15%）", "buff": "dmg"},
		"choice_b": {"label": "慢慢修，人比鐘重要（生命 +25%・封隙 +20%）", "buff": "hp"},
	},
]

static func chapter_for_stage(stage_id: String) -> Dictionary:
	for c in CHAPTERS:
		if str(c.stage_id) == stage_id:
			return c.duplicate(true)
	return {}

static func all_chapters() -> Array[Dictionary]:
	return CHAPTERS.duplicate(true)

static func chapter_by_id(cid: String) -> Dictionary:
	for c in CHAPTERS:
		if str(c.id) == cid:
			return c.duplicate(true)
	return CHAPTERS[0].duplicate(true)

static func is_chapter_unlocked(cid: String, cleared: Array) -> bool:
	var ch := chapter_by_id(cid)
	var idx := int(ch.get("index", 1))
	if idx <= 1:
		return true
	for prev in CHAPTERS:
		if int(prev.index) == idx - 1:
			return cleared.has(str(prev.id))
	return false

static func next_chapter_id(cid: String) -> String:
	var ch := chapter_by_id(cid)
	var idx := int(ch.get("index", 1))
	for nxt in CHAPTERS:
		if int(nxt.index) == idx + 1:
			return str(nxt.id)
	return ""
