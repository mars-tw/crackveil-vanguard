extends RefCounted

# R33: with ?cv_r19_test=1&cv_start_stage=<id> the review bot opens a later
# stage directly. Without the test flag the parameter is ignored.
# R94.1：?cv_r19_test=1&cv_outline=off|all，量外框著色器對效能的影響用。
static func outline_mode() -> String:
	var value: Variant = JavaScriptBridge.eval("(()=>{const q=new URLSearchParams(location.search);return q.get('cv_r19_test')==='1'?(q.get('cv_outline')||''):''})()", true)
	return value if value is String else ""

static func requested() -> String:
	var value: Variant = JavaScriptBridge.eval("(()=>{const q=new URLSearchParams(location.search);return q.get('cv_r19_test')==='1'?(q.get('cv_start_stage')||''):''})()", true)
	return value if value is String else ""
