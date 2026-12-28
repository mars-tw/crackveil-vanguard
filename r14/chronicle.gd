extends RefCounted

const BASE := "res://r14/data/"
var journal: RefCounted
var village: Dictionary
var story: Dictionary
var people: Dictionary = {}
var cleared := 0
var _books := {}

func bind(book: RefCounted, completed := -1) -> void:
	journal = book
	village = _read("village")
	story = _read("story")
	people.clear()
	for person in village.villagers:
		people[person.id] = person
	var s: Dictionary = book.state.story
	if not s.get("seen") is Dictionary:
		s.seen = {}
	if not s.get("read") is Dictionary:
		s.read = {}
	var value: Variant = s.get("cleared", 0)
	var old := int(value) if value is int or value is float else 0
	cleared = clampi(maxi(old, completed), 0, 10)
	s.cleared = cleared
	book.refresh(cleared)

func win(stage: int) -> bool:
	if stage <= cleared or stage > 10:
		return false
	cleared = stage
	journal.state.story.cleared = stage
	journal.refresh(cleared)
	return true

func encounter(id: String) -> void:
	if not id.is_empty():
		journal.state.story.seen[id] = true

func phase() -> int:
	var index := 0
	for i in village.phases.size():
		if cleared >= int(village.phases[i].after):
			index = i
	return index

func crowd() -> Array:
	return village.villagers.filter(func(p): return int(p.after) <= cleared)

func greeting(id: String) -> String:
	if not people.has(id) or int(people[id].after) > cleared:
		return ""
	return people[id].lines[3 if cleared == 10 else phase()]

func library(key: String) -> Array:
	if key == "chapters":
		return story.chapters.slice(0, cleared)
	if key not in ["bestiary", "bosses", "legends"]:
		return []
	if not _books.has(key):
		_books[key] = _read(key)
	var rows := []
	var seen: Dictionary = journal.state.story.seen
	for row in _books[key]:
		var met := seen.has(row.id) or seen.has(row.get("name", ""))
		for alt in row.get("aliases", []):
			if seen.has(alt):
				met = true
		if met or (int(row.stage) <= cleared and row.get("kind", "") not in ["hidden","legacy","world","challenge","elite"]):
			rows.append(row)
	return rows

func _read(key: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(BASE + key + ".json"))

