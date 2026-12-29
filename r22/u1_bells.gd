extends RefCounted
const THREAD:=[
	[1,"smith","少了一只鈴","你帶回來那把劍，柄尾原本有只銅鈴。蒲伯叫我鋸掉，怕它一路響，招來石犬。","我想聽聽","那就拆吧"],
	[2,"appraiser","布包裡的回音","剛鐵拿來的布包，我一直沒解開。","搖給阿硯聽","先看繩結","你聽，兩聲。裡頭還藏著一只。","鈴是拆了，紅繩上怎麼還有兩個結？"],
	[3,"merchant","一對平安鈴","阿葵買這對鈴時，連買湯的錢都掏出來了。","補他一碗湯","他欠多少？","一人一只。他說隔著霧，也聽得見你回來。","兩個結是我打的。他學了半天，鬆手就散。"],
	[4,"innkeeper","靠窗那碗","你來得剛好。我有件事想請你幫忙。","掛在窗邊","縫進披風","湯我熱著。你挑個地方掛鈴，讓他認得路。","他欠我一碗湯。等他親口來問，我再報價。"],
	[5,"keeper","牠在等誰","昨晚我家的狗沒睡，一直盯著橋那頭。","讓牠聞聞","陪牠等吧","窗邊那只響了。屋裡沒風，怪了。","你把披風解下來看看，鈴上沾了點泥。"],
	[6,"jeweler","缺了一角","這塊碎銅能補。不過，聲音會不一樣。","留下缺口","替它補好","牠一路聞到河邊，把這個刨出來給我。","天快亮時，橋下傳來半聲鈴響。這是我撿的。"],
	[7,"seer","風裡那一聲","把鈴靠過來一點。我老了，耳朵挑聲音。","再搖一回","安靜聽聽","嗯，沙沙的。跟小時候偷摘我家棗子那個一樣。","清亮多了。小琢這手，連裂紋都藏得住。"],
	[9,"officer","值夜簿","昨晚值夜的人都聽見了。你看，這裡有六個手印。","把燈點亮","把名字添上","每響兩聲，那頭就回一聲。","大家屏住氣才聽清。橋那頭有人喊你的名字。"],
	[10,"collector","第三只鈴","阿葵把兩只都掛回來了。他自己又敲了一只，歪的。","送給蒲伯","掛在村口","燈一亮，他就跑。鞋都跑掉一隻。","他第一件事就去翻簿子。看到名字才敢坐下。"]
]
static func current(h) -> Dictionary:
	if int(h.state.step)<6 or h.meadow:return {}
	var replies:Array=h.state.get("bell_story",[])
	var i:=replies.size()
	if i>=THREAD.size():return {}
	var a:Array=THREAD[i]
	if h.clears<int(a[0]) or not h.people.has(a[1]):return {}
	var line:String=a[3]
	if i>0:line+="\n"+str(a[6+clampi(int(replies[i-1]),0,1)])
	return {"npc":a[1],"title":a[2],"message":line,"a":a[4],"b":a[5],"step":i}

static func visit(h,id:String) -> bool:
	var q:=current(h)
	if q.get("npc","")!=id:return false
	h.story.tell(q.title,q.message,[["bell_later","先辦正事"],["bell_left",q.a],["bell_right",q.b]],id,2)
	return true

static func answer(h,choice:String) -> void:
	var id:String=h.story.current
	if choice=="bell_later":
		h.story.visit(id,true,false)
		return
	var q:=current(h)
	if q.get("npc","")!=id:return
	if not h.state.has("bell_story"):h.state.bell_story=[]
	h.state.bell_story.append(0 if choice=="bell_left" else 1)
	var ending:String="蒲伯把鈴藏進袖子。才走兩步，他就笑出來了。" if choice=="bell_left" else "晚歸的人一拉，整條街就知道該多擺一雙筷子了。"
	h.story._write("story","手記已更新")
	if h.dirty!="":return
	if h.state.bell_story.size()==THREAD.size():
		h.story.tell("回家的聲音",ending,[["close","回村走走"],["bell_later","再聊聊"]],id,1)
		return
	var next:=current(h)
	var follow:="下次回村，再聽聽大家怎麼說。"
	if not next.is_empty():follow="接下來去找%s，問問「%s」。"%[h.people[next.npc].name,next.title]
	h.story.tell("回家的聲音",follow,[["close","我去看看"],["bell_later","先辦正事"]],id,1)
