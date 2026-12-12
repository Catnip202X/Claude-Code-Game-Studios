# PROTOTYPE - NOT FOR PRODUCTION
class_name Archive
extends RefCounted
## CASSANDRA's wiki: entries linked with [[id]] or [[id|shown text]] tokens.
## A link can be locked behind facts the player has not learned yet.

var entries: Dictionary = {}
var facts: Dictionary = {}
var _token_re: RegEx


func _init() -> void:
	_token_re = RegEx.new()
	_token_re.compile("\\[\\[([a-z0-9_]+)(?:\\|([^\\]]+))?\\]\\]")


func load_from_dict(data: Dictionary) -> void:
	entries = data.get("entries", {})
	facts = data.get("facts", {})


func has_entry(id: String) -> bool:
	return entries.has(id)


func get_entry(id: String) -> Dictionary:
	return entries.get(id, {})


func title_of(id: String) -> String:
	return str(get_entry(id).get("title", id))


func fact_text(fact_id: String) -> String:
	return str(facts.get(fact_id, fact_id))


## Entry ids mentioned by [[...]] tokens in a piece of text, in order, no repeats.
func keywords_in(text: String) -> Array[String]:
	var out: Array[String] = []
	for m in _token_re.search_all(text):
		var id := m.get_string(1)
		if has_entry(id) and not out.has(id):
			out.append(id)
	return out


func links_in(entry_id: String) -> Array[String]:
	return keywords_in(str(get_entry(entry_id).get("text", "")))


## Facts still needed before the link from_id -> target_id can be followed.
func missing_facts(from_id: String, target_id: String, known: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var locks: Dictionary = get_entry(from_id).get("locks", {})
	for f in locks.get(target_id, []):
		if not known.has(str(f)):
			out.append(str(f))
	return out


func is_link_open(from_id: String, target_id: String, known: Dictionary) -> bool:
	return missing_facts(from_id, target_id, known).is_empty()


## Title/alias/text search over the entries the player has discovered. Best match first.
func search(query: String, discovered: Dictionary) -> Array[String]:
	var q := query.strip_edges().to_lower()
	var out: Array[String] = []
	if q.is_empty():
		return out
	var scored: Array = []
	for id: String in entries:
		if not discovered.has(id):
			continue
		var e: Dictionary = entries[id]
		var score := 0
		var title := str(e.get("title", "")).to_lower()
		if title == q:
			score = 100
		elif title.contains(q):
			score = 80
		else:
			for a in e.get("aliases", []):
				if str(a).to_lower().contains(q) or q.contains(str(a).to_lower()):
					score = maxi(score, 70)
			if score == 0 and _strip_tokens(str(e.get("text", ""))).to_lower().contains(q):
				score = 30
		if score > 0:
			scored.append([score, id])
	scored.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] > b[0] or (a[0] == b[0] and str(a[1]) < str(b[1])))
	for s in scored:
		out.append(str(s[1]))
	return out


## BBCode for an entry body. Open links are clickable, locked ones are redacted.
func render(entry_id: String, known: Dictionary) -> String:
	return _replace_tokens(str(get_entry(entry_id).get("text", "")), entry_id, known)


## BBCode for a transcript line: every keyword is flagged and clickable.
func flag_keywords(text: String) -> String:
	return _replace_tokens(text, "", {}, true)


## One hint line per locked link on an entry.
func locked_hints(entry_id: String, known: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var notes: Dictionary = get_entry(entry_id).get("lock_notes", {})
	for t in links_in(entry_id):
		var missing := missing_facts(entry_id, t, known)
		if missing.is_empty():
			continue
		var names: Array[String] = []
		for f in missing:
			names.append(fact_text(f))
		var line := "Needs: " + "; ".join(names)
		if notes.has(t):
			line += "  (" + str(notes[t]) + ")"
		out.append(line)
	return out


func _replace_tokens(text: String, from_id: String, known: Dictionary, force_open: bool = false) -> String:
	var out := ""
	var pos := 0
	for m in _token_re.search_all(text):
		out += text.substr(pos, m.get_start() - pos)
		var tid := m.get_string(1)
		var label := m.get_string(2)
		if label.is_empty():
			label = title_of(tid)
		if not has_entry(tid):
			out += label
		elif force_open or is_link_open(from_id, tid, known):
			out += "[url=%s][color=#ffcc66]%s[/color][/url]" % [tid, label]
		else:
			out += "[color=#777777][REDACTED][/color]"
		pos = m.get_end()
	out += text.substr(pos)
	return out


func _strip_tokens(text: String) -> String:
	var out := ""
	var pos := 0
	for m in _token_re.search_all(text):
		out += text.substr(pos, m.get_start() - pos)
		var label := m.get_string(2)
		out += label if not label.is_empty() else title_of(m.get_string(1))
		pos = m.get_end()
	return out + text.substr(pos)
