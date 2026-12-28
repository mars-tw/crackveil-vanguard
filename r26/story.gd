extends RefCounted


const SCENES := {
	"rescue/ready": ["籠裡的人捏著小鑰匙。「石犬守得比我家那兩隻還勤。」", {"start":"把石犬引開"}],
	"rescue/key": ["小鑰匙落在腳邊。那人伸出手，抖得連鎖孔都摸不著。", {"free":"我來開鎖"}],
	"escort/ready": ["「橋再 15 秒就收了！跟車走滿 8 秒，別挨到第 3 下。」", {"start":"跟上燈車"}],
	"trial/ready": ["「砂漏完就收工。12 秒，4 隻，你來嗎？」", {"start":"翻沙漏"}],
	"merchant/ready": ["「只換一回，成交就不退囉。你缺什麼？」",
		{"sand":"花 30 金幣換 2 鍛砂", "gold":"用 1 鍛砂換 12 金幣"}],
	"gambler/ready": ["「不用押錢，就猜一回，喊了不能改。」他把骰盅扣在橋墩上。", {"odd":"我猜單", "even":"我猜雙"}],
	"altar/ready": ["左盤有 28 金幣，右盤有 2 鍛砂。只能拿一盤，另一盤會沉下去。", {"coins":"拿左盤", "ore":"拿右盤"}],
	"meteor/ready": ["坑底熱得燙腳。守坑人喊：「看見火尾，3 秒內就得跑開！」", {"start":"引流星下來"}],
	"meteor/cooled": ["煙裡透著一點紅，隕鐵快跟岩壁黏在一起了。", {"pick":"撿隕鐵"}],
	"ghost/ready": ["「鴉叼走了我的燈芯。這條路，我摸黑走了好久。」", {"start":"我去找那隻鴉"}],
	"ghost/wick": ["燈芯還有點暖。提燈人把燈罩掀開了。", {"light":"接上燈芯"}],
	"well/ready": ["井繩繃得死緊。得一口氣拉滿 3 秒，挨打就得重拉。", {"start":"捲起袖子"}],
	"nest/ready": ["藤殼裡悉悉窣窣的，縫裡還卡著一撮狗毛。", {"start":"敲敲看"}],
	"nest/choose": ["殼邊有幾枚金幣，底下又抓了兩聲。巢快塌了，只能選一次。", {"leave":"撿了就走", "deeper":"扒開下一層"}],
	"nest/inner": ["巢底的爪子全伸出來了。", {}],
	"bell/ready": ["守鐘人記了三筆。「頭尾像雨點，中間那聲把我碗都震翻了。」", {"soft":"輕敲", "loud":"重敲"}],
	"bell/second": ["碗沿的水開始晃了。", {"soft2":"輕敲", "loud2":"重敲"}],
	"bell/third": ["鐘樓還留著一點尾音。", {"soft3":"輕敲", "loud3":"重敲"}],
	"forge/ready": ["師傅在砧上擱了片橘子皮。「挑個跟它一樣的顏色。」", {"start":"添炭"}],
	"forge/heating": ["鐵胚還是暗紅的。", {"strike":"下槌"}],
	"forge/hot": ["鐵胚透著橘紅色。", {"strike":"下槌"}],
	"roots/ready": ["兩股藤蔓繃著，中間那顆心跳得老快。", {"start":"砍左藤"}],
	"roots/right": ["左邊的斷口又冒芽了。", {"cut":"砍右藤"}],
	"roots/heart": ["藤蔓鬆了，藤心露出半截。", {"pluck":"取出藤心"}],
	"archive/ready": ["書角只剩一句謎面。「有口不吃飯，挨一下，全村都醒了。」只能答一次。", {"well":"古井", "bell":"銅鐘", "lamp":"油燈"}],
	"beacon/ready": ["「守著火盆 6 秒，別離開，也別挨第 2 下。對岸在等。」", {"start":"點烽火"}],
}

static func present(v: Dictionary) -> Dictionary:
	var out := v.duplicate(true)
	if out.get("status", "") not in ["ready", "active"]:
		return out
	var key := "%s/%s" % [v.id, v.phase]
	if not SCENES.has(key):
		return out
	# 若傳的是 act() 的拒絕結果，也要保留「金幣不夠」等實際回覆。
	if key == "merchant/ready" and v.has("delta") and "不夠" in v.text:
		return out
	var row: Array = SCENES[key]
	out.text = row[0]
	for option: Dictionary in out.options:
		option.label = row[1].get(option.id, option.label)
	return out

# 金額與數量同時用來生成確認文字、檢查餘額和結算，結果只會在確認後讀出。
const THREAD := "霧銀線"
const STORIES := {
	"supper": {
		"name":"多一雙筷子",
		"text":"麵攤要收了，還留著一碗麵。「守夜的小子月底才領錢，你認識他嗎？」",
		"choices":{
			"treat":{"label":"算我的", "gold":-12, "sand":1,
				"end":"他追來塞給你 1 份鍛砂。「麵錢下回還，這是加蛋的。」"},
			"cook":{"label":"我來洗碗", "gold":6,
				"end":"老闆把 6 枚金幣塞進你袖口。「洗得挺乾淨。明天也來？」"},
		},
	},
	"mend": {
		"name":"補一片星空",
		"text":"裁縫把斗篷攤開。「這個洞剛好在北星旁邊。要補起來，還是再添一顆？」",
		"choices":{
			"star":{"label":"再繡一顆星", "thread":-1, "sand":3,
				"end":"小學徒一眼就認出那是他家的燈。裁縫送你 3 份鍛砂，說是巡夜的謝禮。"},
			"patch":{"label":"用舊布補吧", "gold":9,
				"end":"那塊布是舊口袋，裡頭居然還有 9 枚金幣。"},
		},
	},
	"manifest": {
		"name":"末班船的名冊",
		"text":"兩個老朋友搶著要付船錢。船夫翻開名冊。「都付過啦，我問的是誰掌舵。」",
		"choices":{
			"pilot":{"label":"讓熟水路的阿川來", "gold":15,
				"end":"阿川抄近路，早到半個鐘頭。船夫退了 15 枚金幣，說省了燈油。"},
			"watch":{"label":"讓眼尖的阿晴來", "sand":2,
				"end":"阿晴在暗礁邊撈起一袋貨。失主分了你 2 份鍛砂。"},
		},
	},
}

var _state: Dictionary
var _book: Dictionary

func _init(state: Dictionary) -> void:
	_state = state
	if not state.get("story") is Dictionary:
		state.story = {}
	_book = state.story
	_book.merge({"serial":0, "pending":{}, "done":{}})

static func ids() -> Array:
	return STORIES.keys()

static func _label(choice: Dictionary) -> String:
	var label: String = choice.label
	if int(choice.get("gold", 0)) < 0:
		label += "（花 %d 金幣）" % -int(choice.gold)
	if int(choice.get("thread", 0)) < 0:
		label += "（用掉 %d 份稀有的%s）" % [-int(choice.thread), THREAD]
	return label

func view(id: String) -> Dictionary:
	if not STORIES.has(id):
		return {}
	var event: Dictionary = STORIES[id]
	var result := {"id":id, "name":event.name, "status":"ready", "phase":"ready",
		"text":event.text + "　這件事只能選一次，確認後不能改。", "options":[], "applied":false}
	if _book.done.has(id):
		var branch: String = _book.done[id]
		result.phase = branch
		result.status = "won"
		result.text = event.choices[branch].end
	elif _book.pending.has(id):
		var pending: Dictionary = _book.pending[id]
		result.phase = "confirm"
		result.token = int(pending.token)
		result.text = "「%s」確認後不能改。" % _label(event.choices[pending.branch])
		result.options = [{"id":"confirm", "label":"確定"}, {"id":"cancel", "label":"再想想"}]
	else:
		for branch in event.choices:
			result.options.append({"id":branch, "label":_label(event.choices[branch])})
	return result

func choose(id: String, option_id: String) -> Dictionary:
	if not STORIES.has(id) or not STORIES[id].choices.has(option_id):
		return {}
	if not _book.done.has(id) and not _book.pending.has(id):
		_book.serial = int(_book.serial) + 1
		_book.pending[id] = {"branch":option_id, "token":_book.serial}
	return view(id)

func cancel(id: String) -> Dictionary:
	_book.pending.erase(id)
	return view(id)

## 同一筆 keep 與 purse 一起存。只在 applied 為 true 時刷新餘額，不要再加一次獎金。
func confirm(id: String, token: int, purse: Dictionary) -> Dictionary:
	var prompt := view(id)
	if prompt.get("phase") != "confirm" or int(prompt.token) != token:
		return prompt
	var branch: String = _book.pending[id].branch
	var choice: Dictionary = STORIES[id].choices[branch]
	var gold := int(purse.get("gold", 0)) + int(choice.get("gold", 0))
	var sand := int(purse.get("sand", 0)) + int(choice.get("sand", 0))
	var thread := int(choice.get("thread", 0))
	var items: Dictionary = _state.get("items", {})
	if gold < 0 or int(items.get(THREAD, 0)) + thread < 0:
		prompt.text = ("金幣不夠。" if gold < 0 else "還缺一份%s。" % THREAD) + prompt.text
		return prompt
	if thread < 0:
		items[THREAD] = int(items[THREAD]) + thread
	purse.gold = gold
	purse.sand = sand
	_book.done[id] = branch
	_book.pending.erase(id)
	var result := view(id)
	result.applied = true
	return result
