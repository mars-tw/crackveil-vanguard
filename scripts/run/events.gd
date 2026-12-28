extends Node
## 事件總線。聲音、特效、介面只聽這裡，不互相呼叫。at 都是房間平面公尺。
signal swing(kind:String,at:Vector2)
signal hit(at:Vector2,from:Vector2,stuff:String,level:int,count:int)
signal blocked(at:Vector2)
signal died(at:Vector2,kind:String,stuff:String,from:Vector2)
signal tell(kind:String,at:Vector2)
signal struck(kind:String,at:Vector2)
signal hero_hurt(at:Vector2)
signal hero_down
signal stepped(at:Vector2)
signal seal_lit(at:Vector2)
signal seal_near(amount:float)
signal sealed(at:Vector2)
signal door_opened(at:Vector2)
signal bell_hit(at:Vector2)
signal bell_broken(at:Vector2)
signal pillar_broken(at:Vector2)
signal loot_dropped(at:Vector2,legend:bool,tier:int)
signal worn(id:String)
signal boss_phase(n:int)
signal boss_down(at:Vector2)
signal place(name:String,mood:String)
signal ui(kind:String)
signal say(id:String)

# 只記本次開機的短碼、引擎毫秒與引擎配置峰值，不記帳號或存檔。
var _boot_log:FileAccess
func _enter_tree() -> void:
	_boot_log=FileAccess.open("user://cvstart.log",FileAccess.WRITE)
	boot_mark("B00")

func boot_mark(code:String) -> void:
	if not _boot_log:return
	var row:="%s %d %d"%[code,Time.get_ticks_msec(),OS.get_static_memory_peak_usage()]
	_boot_log.store_line(row)
	_boot_log.flush()
	if OS.is_debug_build():print("E1 ",row)
	if code in ["H90","H91","X01","X02"]:
		_boot_log.close()
		_boot_log=null

# 切換獨立角色只跨場景留在記憶體，冷啟動仍先開原角色。
var iron_active:=false
