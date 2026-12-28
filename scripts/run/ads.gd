extends RefCounted
## 獎勵廣告的接口。真的服務在 scripts/net/admob.gd；不是手機原生版時 ready() 是 false，畫面就不給按。
## earned 只有「看完而且收到確認」才會叫，先入帳；closed 是廣告關掉（不管有沒有看完），這時才換畫面。
var suppressed:=false
var fake:=false                # 測試用：網址或指令帶 ads=fake 才有，正式包帶不進來
var node:Node

func ready() -> bool:
	return not suppressed and (fake or node!=null and node.is_native_mobile_enabled())

func show(offer:String,earned:Callable,closed:Callable) -> void:
	if suppressed:
		closed.call()
	elif fake:
		earned.call()
		closed.call()
	elif not ready() or not node.show_rewarded(offer,func(_id:String):earned.call(),closed):closed.call()

func cancel() -> void:
	if node:node.cancel_waiting()
