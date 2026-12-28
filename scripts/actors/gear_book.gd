extends RefCounted
## 裝備清單。一件＝一個 glb、三四張貼圖、一份 json，丟進資料夾就會出現在換裝介面。
const DIR:="res://art/hero/gear/"
const SLOTS:=["head","top","gloves","bottom","shoes","back","weapon","offhand"]
const SLOT_NAMES:={"head":"頭盔","top":"上衣","gloves":"護手","bottom":"下裝","shoes":"鞋靴","back":"背飾","weapon":"武器","offhand":"副手"}
const SETS:={"cloth":"行腳布衣","iron":"鐵衛板甲","star":"晨星傳說"}
var items:Dictionary={}

func scan() -> void:
	for f in DirAccess.get_files_at(DIR):
		if not f.ends_with(".json"):continue
		var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIR+f))
		items[d.id]=d

func of_slot(slot:String) -> Array:
	var out:=[]
	for id in items:
		if items[id].slot==slot:out.append(id)
	out.sort_custom(func(a,b):return SETS.keys().find(items[a].set)<SETS.keys().find(items[b].set))
	return out

## 整套穿法。布甲沒有自己的武器，拿戰斧；星甲不戴盔。
func outfit(name:String) -> Dictionary:
	var out:={}
	for id in items:
		if items[id].set==name and not items[id].get("loose",false):out[items[id].slot]=id
	return out
