## Headless checks for the rules, the session and a smoke test of the UI driven through the engine.
## Run: Godot --headless --path . -s tests/test.gd   (exit code 0 only if every check passes)
## Never touches the real save file: Game.save_path is emptied or pointed into the cache folder.
extends SceneTree

var _failed := 0
var _frames := 0
var _path := OS.get_cache_dir().path_join("sudokumind-test.json")

func _initialize() -> void:
	Game.save_path = ""
	_puzzle()
	_game()
	for size in [Vector2i(393, 852), Vector2i(1920, 1080)]:
		await _ui(size)
	print("%d failed" % _failed)
	quit(1 if _failed else 0)

# Watchdog: a script error inside an await would otherwise hang the run.
func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 600:
		print("FAIL  timeout")
		quit(2)
	return false

func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failed += 1

func _puzzle() -> void:
	for level: String in Puzzle.LEVELS:
		var target: int = Puzzle.LEVELS[level]
		var ok := true
		var start := Time.get_ticks_msec()
		for n in 5:
			var p := Puzzle.generate(target)
			var givens := 81 - p.count(0)
			ok = ok and Puzzle.count_solutions(p) == 1 and givens >= target and givens <= target + 4
			ok = ok and Puzzle.solved(Puzzle.solve(p))
			for i in 81:
				ok = ok and (p[i] == 0) == (p[80 - i] == 0)
		_check("%s: unique, symmetric, solvable, givens in [%d, %d]" % [level, target, target + 4], ok)
		print("      %s: %.0f ms average to generate" % [level, (Time.get_ticks_msec() - start) / 5.0])
	var full := Puzzle.solve(Puzzle.generate(40))
	_check("a solution is solved", Puzzle.solved(full))
	full[1] = full[0]
	_check("a planted duplicate is a conflict", Puzzle.conflict(full, 0) and Puzzle.conflict(full, 1))
	_check("a grid with two equal givens has no solution", Puzzle.solve(full).is_empty())

func _game() -> void:
	var g := Game.new()
	g.new_game("Easy")
	var e := g.givens.find(0)
	var given := 0
	while g.givens[given] == 0:
		given += 1
	g.place(given, 9 if g.givens[given] != 9 else 1)
	_check("givens cannot change", g.grid == g.givens and not g.in_progress())
	g.place(e, 5)
	_check("place sets the digit", g.grid[e] == 5 and g.grid.count(5) == g.givens.count(5) + 1 and g.in_progress())
	g.place(e, 5)
	_check("placing the same digit clears it", g.grid[e] == 0)
	g.note(e, 3)
	_check("note sets a pencil mark", g.notes[e] == 1 << 3)
	_check("pencil marks alone are in progress", g.in_progress())
	g.place(e, 5)
	_check("placing clears the cell's notes", g.notes[e] == 0)
	g.erase(e)
	_check("erase empties the cell", g.grid[e] == 0)
	for n in 5:
		g.undo()
	_check("undo walks back to the start", g.grid == g.givens and g.notes.count(0) == 81 and not g.in_progress())
	var peer := -1
	for p in Puzzle.peers(e):
		if g.grid[p] == 0:
			peer = p
	g.note(peer, 5)
	g.place(e, 5)
	_check("placing removes the mark from peers", g.notes[peer] == 0)
	g.undo()
	_check("undo restores the peer's mark", g.notes[peer] == 1 << 5 and g.grid[e] == 0)
	var solution := Puzzle.solve(g.givens)
	for i in 81:
		g.place(i, solution[i])
	_check("filling in the solution solves it", g.solved() and not g.in_progress())
	Game.save_path = _path
	g.seconds = 123.5
	g.save()
	var r := Game.restore()
	_check("save and restore round trip", r.level == g.level and r.givens == g.givens and r.grid == g.grid and r.notes == g.notes and r.seconds == 123.5)
	_check("a valid file is accepted", not _rejects(g, func(_d: Dictionary) -> void: pass))
	_check("a wrong-size array is rejected", _rejects(g, func(d: Dictionary) -> void: d["grid"].pop_back()))
	_check("an unknown level is rejected", _rejects(g, func(d: Dictionary) -> void: d["level"] = "Nope"))
	_check("an out-of-range digit is rejected", _rejects(g, func(d: Dictionary) -> void: d["grid"][e] = 10))
	_check("a grid that contradicts a given is rejected", _rejects(g, func(d: Dictionary) -> void: d["grid"][given] = 10 - g.givens[given]))
	DirAccess.remove_absolute(_path)
	Game.save_path = ""

# Writes g's save with `edit` applied and reports whether restore() refused it (a new game has 0 seconds).
func _rejects(g: Game, edit: Callable) -> bool:
	var d := {"level": g.level, "givens": Array(g.givens), "grid": Array(g.grid), "notes": Array(g.notes), "seconds": 5.0}
	edit.call(d)
	var file := FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(d))
	file.close()
	return Game.restore().seconds != 5.0

func _click(view: Control, at: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = view.global_position + at
		e.global_position = e.position
		root.push_input(e)

func _key(code: Key, echo := false, command := false) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.unicode = code if code >= KEY_0 and code <= KEY_9 else 0
		e.pressed = pressed
		e.echo = echo and pressed
		e.command_or_control_autoremap = command
		root.push_input(e)

func _ui(size: Vector2i) -> void:
	root.size = size
	var main: Control = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var views: Array[Control] = [main.get_node("TopBar"), main.get_node("Board"), main.get_node("Keypad")]
	var where := "at %dx%d: " % [size.x, size.y]
	var rects: Array[Rect2] = []
	for v in views:
		rects.append(Rect2(v.position, v.size))
	var inside := true
	for r in rects:
		inside = inside and Rect2(Vector2.ZERO, Vector2(size)).encloses(r)
	_check(where + "views lie inside the window", inside)
	_check(where + "views do not overlap", not (rects[0].intersects(rects[1]) or rects[1].intersects(rects[2]) or rects[0].intersects(rects[2])))
	var board := views[1]
	var keys: Array[Rect2] = views[2].key_rects()
	var game: Game = main.game
	var cell := game.givens.find(0)
	var centre := Vector2(cell % 9 + 0.5, floori(cell / 9.0) + 0.5) * board.size.x / 9
	_click(board, centre)
	_check(where + "pressing a cell selects it", main.selected == cell)
	_click(views[2], keys[4].get_center())
	_check(where + "key 5 places 5", game.grid[cell] == 5)
	_click(views[2], keys[9].get_center())
	_check(where + "Undo empties it", game.grid[cell] == 0)
	_click(board, centre)
	_check(where + "pressing the cell again deselects it", main.selected == -1)
	_click(views[2], keys[6].get_center())
	_check(where + "key 7 with no selection locks 7", main.selected == -1 and main.locked == 7)
	_click(board, centre)
	_check(where + "pressing a cell places the locked digit", game.grid[cell] == 7)
	_click(board, centre, MOUSE_BUTTON_RIGHT)
	_check(where + "right press erases", game.grid[cell] == 0)
	_key(KEY_ESCAPE)
	_check(where + "Escape clears the lock", main.locked == 0)
	_click(board, centre)
	_click(views[2], keys[11].get_center())
	_click(views[2], keys[4].get_center())
	_check(where + "notes mode through the keypad puts a mark, not a digit", game.notes[cell] == 1 << 5 and game.grid[cell] == 0 and main.notes_mode)
	_click(views[2], keys[11].get_center())
	_key(KEY_BACKSPACE)
	_check(where + "Backspace erases the marks", game.notes[cell] == 0)
	_key(KEY_5)
	_check(where + "a digit key places", game.grid[cell] == 5)
	_key(KEY_6, true)
	_check(where + "an echo digit does nothing", game.grid[cell] == 5)
	_key(KEY_6, false, true)
	_check(where + "Cmd+digit does nothing", game.grid[cell] == 5)
	_key(KEY_BACKSPACE)
	_check(where + "Backspace erases the digit", game.grid[cell] == 0)
	_key(KEY_5)
	_key(KEY_ESCAPE)
	_check(where + "Escape clears the selection", main.selected == -1)
	var before := game.givens
	var tap := Vector2(2, views[0].size.y / 2)
	_click(views[0], tap)
	_check(where + "first tap on a level mid-game only arms it", game.givens == before)
	_click(views[0], tap)
	_check(where + "second tap starts a new puzzle", game.givens != before and not game.in_progress())
	main.queue_free()
	await process_frame
