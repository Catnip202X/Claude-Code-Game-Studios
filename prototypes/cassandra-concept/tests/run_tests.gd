# PROTOTYPE - NOT FOR PRODUCTION
# Run: godot --headless --path . --import   (once, registers class_names)
#      godot --headless --path . -s tests/run_tests.gd
extends SceneTree

var _failures: int = 0
var _count: int = 0


func _init() -> void:
	_test_power()
	_test_archive_search_and_locks()
	_test_state_flow()
	_test_full_solution()
	print("%d checks, %d failed" % [_count, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, label: String) -> void:
	_count += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + label)


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _make_state() -> GameState:
	var a := Archive.new()
	a.load_from_dict(_read("res://data/archive.json"))
	var p := AnchorPower.new()
	p.configure(_read("res://data/tuning.json"))
	var s := GameState.new(a, p)
	s.lead_id = str(_read("res://data/archive.json").get("lead_id", "tower"))
	return s


func _test_power() -> void:
	var p := AnchorPower.new()
	p.configure({"max_power": 10.0, "base_beat_drain": 1.0, "load_drain_factor": 0.25, "load_cap": 4.0, "load_decay": 1.0, "load_per_query": 1.0, "query_cost": 1.0})
	_check(is_equal_approx(p.beat_drain(), 1.0), "idle beat drains base")
	p.spend_query()
	p.spend_query()
	_check(is_equal_approx(p.current, 8.0), "two queries cost 2")
	_check(is_equal_approx(p.beat_drain(), 1.5), "load 2 raises drain to 1.5")
	p.tick_beat()
	_check(is_equal_approx(p.current, 6.5), "beat under load drains 1.5")
	_check(is_equal_approx(p.load, 1.0), "load decays by 1 per beat")
	for i in 10:
		p.spend_query()
	_check(is_equal_approx(p.load, 4.0), "load is capped")
	_check(p.is_depleted(), "power hits zero and stays clamped")
	_check(p.current == 0.0, "power never negative")


func _test_archive_search_and_locks() -> void:
	var s := _make_state()
	var a := s.archive
	_check(a.search("vane", {}).is_empty(), "undiscovered entries are not searchable")
	_check(a.search("vane", {"vane": true}) == ["vane"], "discovered entry found by alias")
	var order := a.search("tell", {"tell": true, "wvx": true})
	_check(order[0] == "tell", "title match outranks text match")
	_check(a.missing_facts("tell", "tower", {}).size() == 2, "tower link needs two facts")
	_check(a.missing_facts("tell", "tower", {"tell_paid_freight": true, "wvx_hum": true}).is_empty(), "tower unlocks with both facts")
	_check(a.render("tell", {}).contains("[REDACTED]"), "locked link is redacted")
	_check(not a.render("tell", {}).contains("url=tower"), "locked link is not clickable")
	_check(a.render("tell", {"tell_paid_freight": true, "wvx_hum": true}).contains("url=tower"), "unlocked link clickable")
	_check(a.locked_hints("tell", {}).size() == 1, "one hint for the locked link")
	for id: String in a.entries:
		for t in a.links_in(id):
			_check(a.has_entry(t), "link target exists: %s -> %s" % [id, t])
		for f in a.get_entry(id).get("grants", []):
			_check(a.facts.has(str(f)), "granted fact is defined: " + str(f))


func _test_state_flow() -> void:
	var s := _make_state()
	_check(not s.open_entry("vane"), "cannot open an undiscovered record")
	s.observe_beat("Marcus [[vane]] was in again.")
	_check(s.discovered.has("vane"), "transcribed keyword is discovered")
	var before := s.power.current
	_check(s.open_entry("vane"), "open discovered record")
	_check(s.power.current < before, "first open costs power")
	var mid := s.power.current
	s.open_entry("vane")
	_check(is_equal_approx(s.power.current, mid), "revisit is free")
	_check(s.facts.has("vane_signs_blind"), "opening teaches its fact")
	_check(s.discovered.has("pier_9") and s.discovered.has("halloran"), "open links become discoverable")
	s.toggle_pin("vane")
	_check(s.pinned == ["vane"], "pin an opened entry")
	s.toggle_pin("alder")
	_check(s.pinned == ["vane"], "cannot pin an unopened entry")
	# Heavy use drains faster than idle time.
	var idle := _make_state()
	var busy := _make_state()
	busy.discovered["vane"] = true
	for i in 6:
		busy.search("vane")
	var idle_cost := idle.power.beat_drain()
	var busy_cost := busy.power.beat_drain()
	_check(busy_cost > idle_cost, "heavy CASSANDRA use raises beat drain")


func _test_full_solution() -> void:
	var s := _make_state()
	var scenes: Array = _read("res://data/scenes.json")["scenes"]
	for sc: Dictionary in scenes:
		for b: Dictionary in sc["beats"]:
			s.observe_beat(str(b["text"]))
	_check(not s.is_anchor_failed(), "all scenes observable within budget")
	# Walk the intended chain; tower must stay locked until both facts are known.
	for id in ["vane", "pier_9", "crates_vx", "halloran", "alder", "ledger", "tell"]:
		_check(s.open_entry(id), "open " + id)
	_check(not s.discovered.has("tower") or not s.archive.is_link_open("tell", "tower", s.facts), "tower locked before wvx_hum")
	_check(s.open_entry("wvx"), "open wvx")
	s.open_entry("tell")
	_check(s.discovered.has("tower"), "tower discovered after both facts")
	_check(s.open_entry("tower"), "open tower")
	s.toggle_pin("tower")
	_check(s.is_lead_found(), "lead found when tower pinned")
	_check(not s.is_anchor_failed(), "solution completes before power runs out")
	print("power left after intended solution: %.1f" % s.power.current)
