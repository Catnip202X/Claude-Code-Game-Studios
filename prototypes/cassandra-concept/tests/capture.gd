# PROTOTYPE - NOT FOR PRODUCTION
# Scripted playthrough that saves screenshots. Run under a display (e.g. xvfb-run), not --headless:
#   xvfb-run -a godot --path . --resolution 1280x720 -s tests/capture.gd -- <out_dir>
extends SceneTree

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/shots"
	DirAccess.make_dir_recursive_absolute(out)
	var main: Control = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(3)
	# Listen to everything.
	for i in main.scenes.size():
		main._select_scene(i)
		for b in main.scenes[i]["beats"].size():
			main._on_advance()
	main._select_scene(0)
	await _frames(2)
	_shot(out + "/01_observe.png")
	# Walk the intended chain through the same UI paths a player uses.
	main._tabs.current_tab = 1
	for id in ["vane", "pier_9", "crates_vx", "halloran", "alder", "ledger", "tell"]:
		main._show_entry(id)
		main.state.toggle_pin(id)
	await _frames(2)
	_shot(out + "/02_cassandra_locked.png")
	main._show_entry("wvx")
	main.state.toggle_pin("wvx")
	main._show_entry("tell")
	await _frames(2)
	_shot(out + "/03_cassandra_unlocked.png")
	main._show_entry("tower")
	main.state.toggle_pin("tower")
	main._tabs.current_tab = 2
	await _frames(3)
	_shot(out + "/04_board.png")
	quit()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved " + path)
