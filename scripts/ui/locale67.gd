extends Node
const OPTIONS := ["auto","zh_Hant","en","ja","ko","zh_Hans"]
const TITLES := ["跟隨裝置","繁體中文","English","日本語","한국어","简体中文"]
const PREF := "user://language.cfg"
const FONTS := ["fonts/sans.ttf","fonts/serif.ttf","fonts/digits.ttf","r8/Sans.ttf","r8/Serif.ttf","r15/Sans.ttf","r15/Serif.ttf","r14/fonts/village_tc.ttf","r22/text.ttf","r25/type.ttf"]
var active := ""
var preference := "auto"
var _faces: Array[Font] = []
var book: Table

class Table extends Translation:
	var words: Dictionary
	var phrases: Dictionary
	var templates: Dictionary
	var _kanji := RegEx.new()
	var _runs := RegEx.new()
	var _memo := {}
	func _init():
		_kanji.compile("[\\x{3400}-\\x{9FFF}]")
		_runs.compile("[\\x{3400}-\\x{9FFF}]+")
	func add_form(source: String, target: String, pattern: String, slots: int):
		var re := RegEx.new()
		if re.compile(pattern) == OK:
			var start := source.left(1) if not source.begins_with("%") else "*"
			if not templates.has(start): templates[start]=[]
			templates[start].append([re,target,slots])

	func _get_message(src_message: StringName, _context: StringName) -> StringName:
		var src:=str(src_message)
		if words.has(src):return StringName(words[src])
		if _memo.has(src):return _memo[src]
		if src.is_empty() or not _kanji.search(src):return &""
		var answer:=StringName(render_text(src))
		if _memo.size()>950:_memo.clear()
		_memo[src]=answer
		return answer

	func render_text(src:String, depth:=0)->String:
		if src.is_empty() or depth>3:return src
		if words.has(src):return words[src]
		var trimmed:=src.strip_edges()
		if trimmed!="" and trimmed!=src:
			return src.replace(trimmed,render_text(trimmed,depth+1))
		if phrases.has(src):return phrases[src]
		for key in [src.left(1),"*"]:
			for form:Array in templates.get(key,[]):
				var m:RegExMatch=form[0].search(src)
				if m==null:continue
				var formatted:String=form[1]
				for i in form[2]:
					var piece:=m.get_string(i+1)
					formatted=formatted.replace("{"+str(i)+"}",render_text(piece,depth+1) if _kanji.search(piece) else piece)
				return formatted
		for sep in ["\n","　","・","  ","｜"," → "," · ","／","："]:
			if src.contains(sep):
				var parts:=src.split(sep)
				for i in parts.size():
					if not parts[i].is_empty():parts[i]=render_text(parts[i],depth+1)
				return sep.join(parts)
		var out:=""
		var pos:=0
		for m in _runs.search_all(src):
			var piece:=m.get_string()
			out+=src.substr(pos,m.get_start()-pos)
			out+=str(words.get(piece,phrases.get(piece,piece)))
			pos=m.get_end()
		return out+src.substr(pos)

func choose(locale_name:String)->String:
	var tag:=locale_name.to_lower().replace("-","_").split(".")[0]
	var base:=tag.get_slice("_",0)
	if base=="zh" or base=="yue":
		if "hant" in tag or base=="yue" or tag.ends_with("_tw") or tag.ends_with("_hk") or tag.ends_with("_mo"):
			return "zh_Hant"
		return "zh_Hans"
	if base in ["ja","ko"]:return base
	return "en"

func _enter_tree()->void:
	var extra:Font=load("res://fonts/Noto.otf")
	for path in FONTS:
		var f:Font=load("res://"+path)
		if f and extra and not f.fallbacks.has(extra):
			var list:Array[Font]=f.fallbacks.duplicate()
			list.append(extra)
			f.fallbacks=list
			_faces.append(f)
	var c:=ConfigFile.new()
	if c.load(PREF)==OK:
		var wanted:=str(c.get_value("ui","locale","auto"))
		if OPTIONS.has(wanted):preference=wanted
	apply_language(preference)

func _exit_tree()->void:
	if book:TranslationServer.remove_translation(book)

func apply_language(choice:String, remember:=false)->bool:
	if not OPTIONS.has(choice):return false
	var code:=choose(OS.get_locale()) if choice=="auto" else choice
	var next:=Table.new()
	next.locale=code
	if code!="zh_Hant":
		var path:="res://data/locale67/"+code+".json"
		if not FileAccess.file_exists(path):return false
		var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
		if not data is Dictionary or not data.has("words"):return false
		next.words=data.words
		next.phrases=data.phrases
		for form:Array in data.forms:next.add_form(form[0],form[1],form[2],int(form[3]))
	if remember:
		var c:=ConfigFile.new()
		c.set_value("ui","locale",choice)
		if c.save(PREF)!=OK:return false
	preference=choice
	active=code
	if book:TranslationServer.remove_translation(book)
	book=next
	TranslationServer.add_translation(book)
	TranslationServer.set_locale(active)
	return true

func show_word(s:String)->String:
	return s if active=="zh_Hant" or not book else book.render_text(s)
