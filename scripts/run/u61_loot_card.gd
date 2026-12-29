extends RefCounted
const TURN:=.69
const SIDE:=148.
const FRAME:=204.
var view:SubViewport
var card:Node3D
var back:Node3D
var face:Node3D
var picture:TextureRect
var fixed:Array[Control]=[]

func _layer(parent:Node3D,texture:Texture2D,width:float,z:float,order:int) -> Sprite3D:
	var sprite:=Sprite3D.new()
	sprite.texture=texture
	sprite.pixel_size=width/float(texture.get_width())
	sprite.position.z=z
	sprite.render_priority=order
	sprite.shaded=false
	sprite.double_sided=false
	sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(sprite)
	return sprite

func build(u:CanvasLayer,origin:Vector2,border:Control,gear:Control,icon:Texture2D,suit:bool) -> void:
	fixed=[border,gear]
	for node in fixed:node.hide()
	picture=TextureRect.new()
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	picture.size=Vector2.ONE*FRAME
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	u.sheet.add_child(picture)
	u.put(picture,origin)
	view=SubViewport.new()
	view.size=Vector2i(352,352)
	view.transparent_bg=true
	view.own_world_3d=true
	view.gui_disable_input=true
	view.positional_shadow_atlas_size=0
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	picture.add_child(view)
	picture.texture=view.get_texture()
	var lens:=Camera3D.new()
	lens.position.z=5.
	lens.fov=rad_to_deg(2.*atan(FRAME*.005/lens.position.z))
	view.add_child(lens)
	lens.make_current()
	card=Node3D.new()
	view.add_child(card)
	back=Node3D.new()
	back.rotation.y=PI
	card.add_child(back)
	face=Node3D.new()
	card.add_child(face)
	for part in [back,face]:
		for i in 4:
			var edge:=_layer(part,preload("res://art/ui/slot_pick.png"),SIDE*.00994,.009*i,i)
			edge.modulate=Color("deaf68")
	_layer(back,preload("res://art/ui/slot_3.png"),SIDE*.01,.033,4)
	_layer(back,preload("res://art/ui/ic_lock.png"),.68,.055,5)
	var rim:=_layer(face,preload("res://art/ui/slot_pick.png"),SIDE*.01,.033,4)
	if suit:rim.modulate=Color("b7ffdd")
	_layer(face,icon,1.22,.057,5)
	advance(0.)

func advance(t:float) -> void:
	if not is_instance_valid(picture):return
	if t>=TURN:
		for node in fixed:node.show()
		picture.hide()
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		picture.queue_free()
		picture=null
		return
	var p:=smoothstep(.10,TURN,t)
	var arc:=sin(p*PI)
	card.rotation=Vector3(.17*arc,PI*(1.-p),-.085*arc)
	card.position.z=.52*arc-.033
	back.visible=p<.5
	face.visible=not back.visible
