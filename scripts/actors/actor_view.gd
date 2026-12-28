extends Node2D
## 角色「長什麼樣」的共用接口。規則（hero.gd、foe.gd、boss.gd）只認這裡列的東西，
## 不管背後是即時 3D、固定方向分層圖，還是逐格圖集。換做法只換繼承這支的那個檔。
var room:Node2D
var pixel_scale:=1.0
var run_clip:=5.3          # 跑步動作原速時每秒幾公尺，走多快就用幾倍速播
var guard:=0.0
var yaw:=0.0
var job:Dictionary={}

func setup(_room:Node2D,_owner:Node2D) -> void:pass
func enter(_room:Node2D) -> void:pass
func wear(_slot:String,_look:String) -> void:pass          # look 空字串＝脫掉
func worn(_slot:String) -> String:return ""
func play(_clip:String,_speed:=1.0,_blend:=.12) -> void:pass
func length(_clip:String) -> float:return 1.0
func step(_clip:String,_from:float,_to:float) -> Vector2:return Vector2.ZERO      # 動作自己帶的步伐：前後、左右公尺
func place(_at:Vector2,_facing:Vector2,_dt:float,_quick:=false,_speed:=0.0,_low:=false) -> void:pass
func point(_name:String) -> Vector2:return position        # weapon_tip weapon_root chest head lamp → 底圖座標
func lamp_at() -> Vector2:return Vector2(0,-99)            # 身上的燈照在地上哪裡（公尺）
func guard_glow(_v:float) -> void:pass                      # 護盾還剩多少，0 到 1
func style(_head:String,_back:String,_suit:String) -> void:pass   # 1.x 造型：頭冠、披風、全身
func dye(_c:Color) -> void:pass                             # 衣服染色
func halo(_c:Color) -> void:pass                            # 高等級身上的光
func flash(_v:float) -> void:pass
func stats() -> Dictionary:return {}
