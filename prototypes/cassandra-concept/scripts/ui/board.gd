# PROTOTYPE - NOT FOR PRODUCTION
class_name Board
extends Control
## Corkboard of pinned records. Red thread joins two pinned records when one links to the other
## and that link is unlocked.

signal card_activated(entry_id: String)

var state: GameState
var _cards: Dictionary = {}


func bind(s: GameState) -> void:
	state = s
	clip_contents = true


func refresh() -> void:
	for id: String in _cards.keys():
		if not state.pinned.has(id):
			(_cards[id] as ClueCard).queue_free()
			_cards.erase(id)
	for id in state.pinned:
		if _cards.has(id):
			continue
		var card := ClueCard.new()
		add_child(card)
		var e := state.archive.get_entry(id)
		card.setup(id, str(e.get("title", id)), str(e.get("kind", "")))
		var i := _cards.size()
		card.position = Vector2(40 + (i % 4) * 210, 40 + (i / 4) * 130)
		card.moved.connect(queue_redraw)
		card.resized.connect(queue_redraw)
		card.activated.connect(func(eid: String) -> void: card_activated.emit(eid))
		_cards[id] = card
	queue_redraw()


## Pairs of entry ids currently joined by thread (each pair once).
func threads() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for a in state.pinned:
		for b in state.archive.links_in(a):
			if not state.pinned.has(b) or not state.archive.is_link_open(a, b, state.facts):
				continue
			var key := "|".join(PackedStringArray([a, b] if a < b else [b, a]))
			if seen.has(key):
				continue
			seen[key] = true
			out.append([a, b])
	return out


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#6b4f33"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#3b2a18"), false, 6.0)
	if state == null:
		return
	if state.pinned.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(40, 60), "Pin records from CASSANDRA. Linked records get joined by thread.", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#d8c9a8"))
	for pair: Array in threads():
		var ca := _cards.get(pair[0]) as ClueCard
		var cb := _cards.get(pair[1]) as ClueCard
		if ca == null or cb == null:
			continue
		draw_line(ca.center_point(), cb.center_point(), Color("#b3261e"), 3.0, true)
		draw_circle(ca.center_point(), 5.0, Color("#d94a3a"))
		draw_circle(cb.center_point(), 5.0, Color("#d94a3a"))
