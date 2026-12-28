extends Node
## 月夜標題先送出一幀，再一次載入首頁。戰鬥資源由出擊和各房間負責。
const MAIN:="res://scenes/Main.tscn"
var layer:=CanvasLayer.new()
var pictures:=Control.new()
var web_step:=false

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(.012,.018,.05))
	if OS.has_feature("web"):web_step=str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('step')||''",true))!=""
	if web_step and OS.is_debug_build():      # 逐格錄影：不要開機畫面，格數才對得起來
		E.boot_mark("H91")
		get_tree().change_scene_to_file.call_deferred("res://web/review/Review.tscn")
		return
	E.boot_mark("B10")
	layer.layer=100
	add_child(layer)
	layer.add_child(pictures)
	pictures.set_anchors_preset(Control.PRESET_FULL_RECT)
	var view:=get_viewport().get_visible_rect().size
	var back:=TextureRect.new()
	back.texture=load("res://art/ui/boot_back.png")
	back.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.size=view
	pictures.add_child(back)
	var name_:=Label.new()
	name_.text="裂隙先鋒"
	name_.add_theme_font_override("font",load("res://fonts/serif.ttf"))
	name_.add_theme_font_size_override("font_size",64)
	name_.add_theme_color_override("font_color",Color(1,.82,.50))
	pictures.add_child(name_)
	name_.reset_size()
	name_.position=Vector2(view.x*.5-name_.get_minimum_size().x*.5,view.y*.74)

	E.boot_mark("B11")
	# 引擎的前一幀已經送出才開始。不要在渲染回呼裡建立場景。
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	_open_home.call_deferred()

func _open_home() -> void:
	E.boot_mark("B20")
	var packed:=load(MAIN) as PackedScene
	if not packed:
		E.boot_mark("X01")
		return
	E.boot_mark("B21")
	var game:=packed.instantiate()
	if game==null:
		E.boot_mark("X02")
		return
	E.boot_mark("B22")
	var tree:=get_tree()
	tree.root.add_child(game)
	tree.current_scene=game
	layer.hide()
	E.boot_mark("H80")
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	var home:bool=game.get("mode")=="village" and game.ui.page in ["home","welcome"]
	E.boot_mark("H90" if home and not game.ui.buttons.is_empty() else "H91")
	queue_free()
