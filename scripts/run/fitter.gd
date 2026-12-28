extends RefCounted
## 配裝計算。純函式：給清單、背包、偏好，回傳每個部位該穿哪件。不碰畫面、不改任何狀態，方便測。
## weights：招式鍵 → 重要程度，例如 {"atk.power":1.0,"hp":.02}。實際偏好表等企劃。
static func score(item:Dictionary,weights:Dictionary) -> float:
	var s:=float(item.get("rank",0))*10.0+float(item.get("main",0))*60.0+float(item.get("aff",[]).size())*.5
	var m:Dictionary=item.get("mods",{})
	for k in m:
		var v:=float(m[k][1])
		s+=float(weights.get(k,1.0))*((v-1.0)*40.0 if m[k][0]=="x" else (8.0 if m[k][0]=="=" else v*.2))
	return s

static func best(items:Dictionary,owned:Array,slots:Array,weights:Dictionary={},locked:Dictionary={}) -> Dictionary:
	var out:={}
	for slot in slots:
		if locked.has(slot):
			out[slot]=locked[slot]
			continue
		var top:=-INF
		for id in owned:
			if not items.has(id) or items[id].slot!=slot:continue
			var v:=score(items[id],weights)
			if v>top:
				top=v
				out[slot]=id
	return out

## 兩種偏好：打得快、撐得住。數字是起始值，等企劃的正式權重
const TASTE:={"fast":{"hp":.25},"tough":{"hp":3.0,"atk.power":.4,"atk1.power":.4,"atk2.power":.4,"atk3.power":.4,"skill.power":.4}}

## 要換哪幾件：[{slot, from, to}]。只列真的比較好的，空陣列＝已經最好了
static func plan(items:Dictionary,owned:Array,worn:Dictionary,slots:Array,weights:Dictionary={},locked:Dictionary={}) -> Array:
	var keep:={}
	for s in slots:
		if locked.has(worn.get(s,"")):keep[s]=worn[s]
	var top:=best(items,owned,slots,weights,keep)
	var out:=[]
	for s in slots:
		if top.has(s) and top[s]!=worn.get(s,"") and versus(items,top[s],worn.get(s,""),weights)>0:out.append({"slot":s,"from":worn.get(s,""),"to":top[s]})
	return out

## 1 比身上好、0 差不多、-1 比較差
static func versus(items:Dictionary,id:String,worn:String,weights:Dictionary={}) -> int:
	if worn=="" or not items.has(worn):return 1
	var d:=score(items[id],weights)-score(items[worn],weights)
	return 1 if d>1.0 else -1 if d<-1.0 else 0
