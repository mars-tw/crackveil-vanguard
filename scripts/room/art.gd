extends RefCounted
## 全部貼圖走這裡載。手機顯示卡不吃 ASTC 時，從檔案裡現成的縮圖層取半尺寸，解開成一般貼圖；安裝包不另外放一套。
## 測試時加 noastc=1 強制走退路。
static var _plain:=-1
static var _kept:Dictionary={}
static var forced:=false

static func plain() -> bool:
	if _plain<0:_plain=0 if (not forced and (RenderingServer.has_os_feature("astc") or not OS.has_feature("mobile"))) else 1
	return _plain==1

static func tex(path:String) -> Texture2D:
	if plain():
		var ref:WeakRef=_kept.get(path)
		if ref and ref.get_ref():return ref.get_ref()
	var t:Resource=load(path)
	if t is Image:t=ImageTexture.create_from_image(t)
	if not plain() or not t is Texture2D:return t
	var i:Image=t.get_image()
	if i==null or not i.is_compressed():return t
	var mips:=i.has_mipmaps()
	i.decompress()
	if mips and mini(i.get_width(),i.get_height())>=256:
		var w:=i.get_width()/2
		var h:=i.get_height()/2
		var from:=i.get_mipmap_offset(1)
		i=Image.create_from_data(w,h,false,i.get_format(),i.get_data().slice(from,i.get_mipmap_offset(2)))
	if mips:i.generate_mipmaps()
	var out:=ImageTexture.create_from_image(i)
	out.set_size_override(Vector2i(t.get_size()))      # 外面照原尺寸算位置
	_kept[path]=weakref(out)
	return out
