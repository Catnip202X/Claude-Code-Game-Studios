# PROTOTYPE - NOT FOR PRODUCTION
# Hypothesis: observe -> flagged keyword -> wiki search -> clue board is fun on its own,
# and anchor power drain under heavy CASSANDRA use makes each search a real decision.
extends Control

const ARCHIVE_PATH := "res://data/archive.json"
const SCENES_PATH := "res://data/scenes.json"
const TUNING_PATH := "res://data/tuning.json"
const KIND_COLORS := {
	"conversation": Color("#3a2e24"),
	"newspaper": Color("#4a4a44"),
	"radio": Color("#1f3b44"),
}

var state: GameState
var scenes: Array = []
var scene_progress: Dictionary = {}
var current_scene: int = 0
var history: Array[String] = []
var current_entry: String = ""

var _tabs: TabContainer
var _power_bar: ProgressBar
var _power_label: Label
var _status: Label
var _scene_buttons: Array[Button] = []
var _banner: PanelContainer
var _banner_label: Label
var _transcript: RichTextLabel
var _advance: Button
var _search: LineEdit
var _search_btn: Button
var _results: ItemList
var _entry_view: RichTextLabel
var _back_btn: Button
var _pin_btn: Button
var _facts_view: RichTextLabel
var _board: Board


func _ready() -> void:
	var archive := Archive.new()
	var archive_data := _read_json(ARCHIVE_PATH)
	archive.load_from_dict(archive_data)
	var power := AnchorPower.new()
	power.configure(_read_json(TUNING_PATH))
	state = GameState.new(archive, power)
	state.lead_id = str(archive_data.get("lead_id", "tower"))
	scenes = _read_json(SCENES_PATH).get("scenes", [])
	_build_ui()
	state.changed.connect(_refresh_all)
	_select_scene(0)
	_refresh_all()


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


# ---------- UI construction ----------

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#14110f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var root := VBoxContainer.new()
	margin.add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)
	var title := Label.new()
	title.text = "ANCHOR"
	title.add_theme_color_override("font_color", Color("#ffcc66"))
	top.add_child(title)
	_power_bar = ProgressBar.new()
	_power_bar.custom_minimum_size = Vector2(320, 22)
	_power_bar.show_percentage = false
	_power_bar.max_value = state.power.max_power
	top.add_child(_power_bar)
	_power_label = Label.new()
	top.add_child(_power_label)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_status)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	_tabs.add_child(_build_observe_tab())
	_tabs.add_child(_build_cassandra_tab())
	_tabs.add_child(_build_board_tab())


func _build_observe_tab() -> Control:
	var tab := HBoxContainer.new()
	tab.name = "Observe"
	tab.add_theme_constant_override("separation", 12)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(260, 0)
	tab.add_child(left)
	var hdr := Label.new()
	hdr.text = "Where are you listening?"
	left.add_child(hdr)
	for i in scenes.size():
		var b := Button.new()
		b.text = str(scenes[i].get("title", "?"))
		b.toggle_mode = true
		b.pressed.connect(_select_scene.bind(i))
		left.add_child(b)
		_scene_buttons.append(b)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_child(right)
	_banner = PanelContainer.new()
	_banner.custom_minimum_size = Vector2(0, 150)
	_banner_label = Label.new()
	_banner_label.add_theme_font_size_override("font_size", 22)
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_label)
	right.add_child(_banner)
	_transcript = RichTextLabel.new()
	_transcript.bbcode_enabled = true
	_transcript.scroll_following = true
	_transcript.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_transcript.meta_clicked.connect(_on_keyword_clicked)
	right.add_child(_transcript)
	_advance = Button.new()
	_advance.pressed.connect(_on_advance)
	right.add_child(_advance)
	return tab


func _build_cassandra_tab() -> Control:
	var tab := VBoxContainer.new()
	tab.name = "CASSANDRA"
	var row := HBoxContainer.new()
	tab.add_child(row)
	_search = LineEdit.new()
	_search.placeholder_text = "Search a name, place or thing you've heard (each query costs power)"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_submitted.connect(func(_t: String) -> void: _on_search())
	row.add_child(_search)
	_search_btn = Button.new()
	_search_btn.text = "Search"
	_search_btn.pressed.connect(_on_search)
	row.add_child(_search_btn)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	tab.add_child(split)
	_results = ItemList.new()
	_results.custom_minimum_size = Vector2(260, 0)
	_results.item_selected.connect(func(i: int) -> void: _show_entry(str(_results.get_item_metadata(i))))
	split.add_child(_results)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_entry_view = RichTextLabel.new()
	_entry_view.bbcode_enabled = true
	_entry_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_entry_view.meta_clicked.connect(func(m: Variant) -> void: _show_entry(str(m), true))
	right.add_child(_entry_view)
	var btns := HBoxContainer.new()
	right.add_child(btns)
	_back_btn = Button.new()
	_back_btn.text = "< Back"
	_back_btn.pressed.connect(_on_back)
	btns.add_child(_back_btn)
	_pin_btn = Button.new()
	_pin_btn.text = "Pin to board"
	_pin_btn.pressed.connect(func() -> void: state.toggle_pin(current_entry))
	btns.add_child(_pin_btn)
	_facts_view = RichTextLabel.new()
	_facts_view.bbcode_enabled = true
	_facts_view.custom_minimum_size = Vector2(0, 110)
	right.add_child(_facts_view)
	return tab


func _build_board_tab() -> Control:
	var tab := VBoxContainer.new()
	tab.name = "Clue Board"
	var hint := Label.new()
	hint.text = "Drag cards. Double-click a card to reopen it in CASSANDRA."
	tab.add_child(hint)
	_board = Board.new()
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.bind(state)
	_board.card_activated.connect(func(id: String) -> void:
		_tabs.current_tab = 1
		_show_entry(id))
	tab.add_child(_board)
	return tab


# ---------- Observe ----------

func _select_scene(i: int) -> void:
	current_scene = i
	for j in _scene_buttons.size():
		_scene_buttons[j].set_pressed_no_signal(j == i)
	var sc: Dictionary = scenes[i]
	var sb := StyleBoxFlat.new()
	sb.bg_color = KIND_COLORS.get(str(sc.get("kind", "")), Color("#222222"))
	_banner.add_theme_stylebox_override("panel", sb)
	_banner_label.text = "[ %s ]\n%s - %s" % [str(sc.get("kind", "")).to_upper(), str(sc.get("title", "")), str(sc.get("place", ""))]
	_refresh_observe()


func _beats_shown() -> int:
	return int(scene_progress.get(str(scenes[current_scene].get("id", "")), 0))


func _on_advance() -> void:
	var sc: Dictionary = scenes[current_scene]
	var beats: Array = sc.get("beats", [])
	var n := _beats_shown()
	if n >= beats.size():
		return
	if state.observe_beat(str(beats[n].get("text", ""))):
		scene_progress[str(sc.get("id", ""))] = n + 1


func _on_keyword_clicked(meta: Variant) -> void:
	_tabs.current_tab = 1
	_show_entry(str(meta), true)


func _refresh_observe() -> void:
	if scenes.is_empty():
		return
	var sc: Dictionary = scenes[current_scene]
	var beats: Array = sc.get("beats", [])
	var n := _beats_shown()
	var bb := "[color=#888888]CASSANDRA transcription. Flagged keywords are clickable.[/color]\n\n"
	for i in n:
		bb += "[b]%s:[/b] %s\n\n" % [str(beats[i].get("speaker", "")), state.archive.flag_keywords(str(beats[i].get("text", "")))]
	_transcript.text = bb
	if n >= beats.size():
		_advance.text = "Nothing more to hear here"
		_advance.disabled = true
	else:
		_advance.text = "Keep listening  (time passes, drains %.2f power)" % state.power.beat_drain()
		_advance.disabled = state.is_anchor_failed()


# ---------- CASSANDRA ----------

func _on_search() -> void:
	var q := _search.text
	var found := state.search(q)
	_results.clear()
	for id in found:
		var i := _results.add_item(state.archive.title_of(id))
		_results.set_item_metadata(i, id)
	if found.is_empty() and not q.strip_edges().is_empty():
		_status.text = "CASSANDRA: no record for '%s'" % q.strip_edges()
	if found.size() == 1:
		_show_entry(found[0])


func _show_entry(id: String, push_history: bool = false) -> void:
	var previous := current_entry
	if not state.open_entry(id):
		_status.text = "CASSANDRA: record unavailable"
		return
	if push_history and not previous.is_empty() and previous != id:
		history.append(previous)
	current_entry = id
	_refresh_entry()


func _on_back() -> void:
	if history.is_empty():
		return
	var id: String = history.pop_back()
	current_entry = id
	_refresh_entry()


func _refresh_entry() -> void:
	_back_btn.disabled = history.is_empty()
	if current_entry.is_empty():
		_entry_view.text = "[color=#888888]Search the archive, or click a flagged keyword in a transcript.[/color]"
		_pin_btn.disabled = true
		return
	var arc := state.archive
	var e := arc.get_entry(current_entry)
	var bb := "[font_size=24][b]%s[/b][/font_size]\n[color=#888888]%s[/color]\n\n" % [arc.title_of(current_entry), str(e.get("kind", "")).to_upper()]
	bb += arc.render(current_entry, state.facts) + "\n"
	var hints := arc.locked_hints(current_entry, state.facts)
	if not hints.is_empty():
		bb += "\n[color=#cc6666]Redacted links:[/color]\n"
		for h in hints:
			bb += "[color=#cc6666]  %s[/color]\n" % h
	_entry_view.text = bb
	_pin_btn.disabled = false
	_pin_btn.text = "Unpin from board" if state.pinned.has(current_entry) else "Pin to board"


# ---------- Shared refresh ----------

func _refresh_all() -> void:
	_power_bar.value = state.power.current
	_power_label.text = "%.1f / %.0f   load %.0f" % [state.power.current, state.power.max_power, state.power.load]
	var failed := state.is_anchor_failed()
	_search.editable = not failed
	_search_btn.disabled = failed
	if failed:
		_status.text = "ANCHOR FAILED - spacetime reclaims you."
		_status.add_theme_color_override("font_color", Color("#ff5544"))
	elif state.is_lead_found():
		_status.text = "LEAD FOUND: Orient Point Tower. End of slice."
		_status.add_theme_color_override("font_color", Color("#88dd88"))
	else:
		_status.add_theme_color_override("font_color", Color("#cccccc"))
	_refresh_observe()
	_refresh_entry()
	var fb := "[color=#88cc88]Facts learned (%d):[/color]\n" % state.facts.size()
	for f: String in state.facts:
		fb += "  - %s\n" % state.archive.fact_text(f)
	_facts_view.text = fb
	_board.refresh()
