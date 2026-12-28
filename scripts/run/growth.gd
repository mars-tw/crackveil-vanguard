extends RefCounted
## 數值總匯：裝備、配點、強化卡都用同一種 mods 寫法，加總後給招式查。
## 配點不只加數字，range、strikes、charges、wave、trail 這些會改變招式打出來的樣子。
var sources:Dictionary={}      # 名稱 → mods

func put(name_:String,mods:Dictionary) -> void:
	if mods.is_empty():sources.erase(name_)
	else:sources[name_]=mods

func drop(prefix:String) -> void:
	for k in sources.keys():
		if str(k).begins_with(prefix):sources.erase(k)

func has(name_:String) -> bool:
	return sources.has(name_)

## atk3.range 也會吃到 atk.range（三刀共用的加成）
func val(key:String,base:Variant) -> float:
	var add:=0.0
	var mul:=1.0
	var keys:=[key]
	if key.begins_with("atk") and key.length()>4 and key[3]!=".":keys.append("atk."+key.get_slice(".",1))
	for m:Dictionary in sources.values():
		for k in keys:
			if not m.has(k):continue
			match m[k][0]:
				"+":add+=float(m[k][1])
				"x":mul*=float(m[k][1])
				"=":add+=float(m[k][1])
	return (float(base)+add)*mul
