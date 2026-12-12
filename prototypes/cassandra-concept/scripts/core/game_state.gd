# PROTOTYPE - NOT FOR PRODUCTION
class_name GameState
extends RefCounted
## Everything the player has seen, learned and pinned, plus the power budget.

signal changed

var archive: Archive
var power: AnchorPower
var lead_id: String = "tower"
## Learned fact ids.
var facts: Dictionary = {}
## Entry ids the player has heard or been linked to. Only these are searchable.
var discovered: Dictionary = {}
## Entry ids opened at least once (opening costs power the first time).
var opened: Dictionary = {}
var pinned: Array[String] = []


func _init(a: Archive, p: AnchorPower) -> void:
	archive = a
	power = p


func is_anchor_failed() -> bool:
	return power.is_depleted()


func is_lead_found() -> bool:
	return pinned.has(lead_id)


## Time passes while the player listens. CASSANDRA transcribes and flags keywords.
func observe_beat(text: String) -> bool:
	if is_anchor_failed():
		return false
	power.tick_beat()
	for id in archive.keywords_in(text):
		discovered[id] = true
	changed.emit()
	return true


func search(query: String) -> Array[String]:
	if is_anchor_failed() or query.strip_edges().is_empty():
		return []
	power.spend_query()
	changed.emit()
	return archive.search(query, discovered)


## Opens a record. First open costs power and teaches the entry's facts.
## Every open (including revisits) discovers links that are currently unlocked.
func open_entry(id: String) -> bool:
	if not archive.has_entry(id) or not discovered.has(id):
		return false
	if not opened.has(id):
		if is_anchor_failed():
			return false
		power.spend_query()
		opened[id] = true
		for f in archive.get_entry(id).get("grants", []):
			facts[str(f)] = true
	for t in archive.links_in(id):
		if archive.is_link_open(id, t, facts):
			discovered[t] = true
	changed.emit()
	return true


func toggle_pin(id: String) -> void:
	if not opened.has(id):
		return
	if pinned.has(id):
		pinned.erase(id)
	else:
		pinned.append(id)
	changed.emit()
