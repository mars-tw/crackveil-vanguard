extends Node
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

class BootWriter extends RefCounted:
	var thread := Thread.new()
	var mutex := Mutex.new()
	var ready := Semaphore.new()
	var pending: Array[String] = []

	func post(row: String) -> void:
		mutex.lock()
		pending.append(row)
		mutex.unlock()
		ready.post()

	func write_rows() -> void:
		var file := FileAccess.open("user://cvstart.log", FileAccess.WRITE)
		if not file:
			return
		while true:
			ready.wait()
			mutex.lock()
			var row: String = pending.pop_front()
			mutex.unlock()
			if row.is_empty():
				break
			file.store_line(row)
			file.flush()
		file.close()

var _boot_writer: BootWriter
var _boot_log: FileAccess
var _boot_closed := false

func _enter_tree() -> void:
	_boot_closed = false
	if OS.has_feature("ios"):
		_boot_writer = BootWriter.new()
		if _boot_writer.thread.start(_boot_writer.write_rows) != OK:
			_boot_writer = null
	else:
		_boot_log = FileAccess.open("user://cvstart.log", FileAccess.WRITE)
	boot_mark("B00")

func boot_mark(code: String) -> void:
	if _boot_closed or (not _boot_writer and not _boot_log):
		return
	var row := "%s %d %d" % [code, Time.get_ticks_msec(), OS.get_static_memory_peak_usage()]
	if _boot_writer:
		_boot_writer.post(row)
	else:
		_boot_log.store_line(row)
		_boot_log.flush()
	if OS.is_debug_build():
		print("E1 ", row)
	if code in ["H90", "H91", "X01", "X02"]:
		_close_boot_log()

func _close_boot_log() -> void:
	if _boot_closed:
		return
	_boot_closed = true
	if _boot_writer:
		_boot_writer.post("")
	if _boot_log:
		_boot_log.close()
		_boot_log = null

func _exit_tree() -> void:
	_close_boot_log()
	if _boot_writer:
		_boot_writer.thread.wait_to_finish()
		_boot_writer = null

var iron_active:=false
