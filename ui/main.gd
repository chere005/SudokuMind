## Root of the scene: owns the Game and the selection, lays out the three views, handles the
## keyboard and the clock, and routes every view signal into Game calls. The only node that
## changes the Game. Views read Main, Game (read-only), Style and Puzzle's read-only queries and
## level table, and emit signals; they never know each other.
## To extend: a new view is a child Control with a `main` reference and a signal connected in
## _ready() and added to the list there that hands out `main`, a slot in _layout() and a redraw
## in refresh(); a new key is a case in _key_pressed().
extends Control

var game: Game
var selected := -1  ## selected cell, -1 for none
var locked := 0  ## digit locked for digit-first entry, 0 for none
var notes_mode := false

@onready var _top_bar: Control = $TopBar
@onready var _board: Control = $Board
@onready var _keypad: Control = $Keypad

func _ready() -> void:
	game = Game.restore()
	game.changed.connect(_on_changed)
	for view: Control in [_top_bar, _board, _keypad]:
		view.main = self
	_top_bar.level_chosen.connect(_new_game)
	_board.cell_pressed.connect(_cell_pressed)
	_keypad.key_pressed.connect(_key_pressed)
	if not (OS.has_feature("mobile") or OS.has_feature("web")):
		var w := get_window()  # window sizes are in pixels of the largest display scale
		var scale := DisplayServer.screen_get_max_scale()
		w.size = Vector2i(Vector2(w.size) * scale)
		w.min_size = Vector2i(Vector2(320, 400) * scale)
		w.move_to_center()
	_layout()
	refresh()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			if is_node_ready():
				_layout()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			set_process(false)
			game.save()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			refresh()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Style.color(&"bg"))

func _process(delta: float) -> void:
	var before := int(game.seconds)
	game.seconds += minf(delta, 1.0)  # a long frame after a resume must not add the time away
	if int(game.seconds) != before:
		refresh()  # once a second: the clock, and a changed system theme

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.alt_pressed or (k.is_command_or_control_pressed() and k.keycode != KEY_Z):
		return
	if k.echo and k.keycode not in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		return  # held digits and N must not repeat
	match k.keycode:
		KEY_LEFT: _move(-1, 0)
		KEY_RIGHT: _move(1, 0)
		KEY_UP: _move(0, -1)
		KEY_DOWN: _move(0, 1)
		KEY_ESCAPE:
			selected = -1
			locked = 0
			refresh()
		KEY_BACKSPACE, KEY_DELETE: _key_pressed(&"erase")
		KEY_N: _key_pressed(&"notes")
		KEY_Z: _key_pressed(&"undo")
		_:  # top row and keypad digits alike; 0 erases
			var d := k.unicode - KEY_0
			if d == 0:
				_key_pressed(&"erase")
			elif d > 0 and d < 10:
				_key_pressed(d)

## Redraws Main and all three views after any state change.
func refresh() -> void:
	Style.sync()
	set_process(_live())
	for item: Control in [self, _top_bar, _board, _keypad]:
		item.queue_redraw()

## The digit the board highlights: the locked digit, else the digit in the selected cell.
func focus_digit() -> int:
	if locked > 0:
		return locked
	return game.grid[selected] if selected >= 0 else 0

func _live() -> bool:
	return not game.solved()

func _apply(i: int, d: int) -> void:
	if notes_mode:
		game.note(i, d)
	else:
		game.place(i, d)

func _on_changed() -> void:
	if game.solved():
		selected = -1
		locked = 0
	refresh()

func _new_game(level: String) -> void:
	selected = -1
	locked = 0
	game.new_game(level)

func _cell_pressed(i: int, erase: bool) -> void:
	if not _live():
		return
	if erase:
		game.erase(i)
	elif locked > 0:
		_apply(i, locked)
	else:
		selected = -1 if selected == i else i
	refresh()

func _key_pressed(id: Variant) -> void:
	if not _live():
		return
	match id:
		&"undo": game.undo()
		&"erase":
			if selected >= 0:
				game.erase(selected)
		&"notes": notes_mode = not notes_mode
		_:
			if selected >= 0:
				_apply(selected, id)
			else:
				locked = 0 if locked == id else id
	refresh()

func _move(dx: int, dy: int) -> void:
	if _live():
		var i := selected if selected >= 0 else 40
		selected = clampi(i % 9 + dx, 0, 8) + 9 * clampi(floori(i / 9.0) + dy, 0, 8)
		locked = 0
		refresh()

func _layout() -> void:
	var area := Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):  # keep clear of the Dynamic Island and home indicator
		area = area.intersection(Rect2(DisplayServer.get_display_safe_area()))
	var m := 0.03 * minf(area.size.x, area.size.y)
	var c: float
	var origin: Vector2
	var pad: Rect2
	if area.size.y >= area.size.x * 1.15:
		c = minf((area.size.x - 2 * m) / 9, (area.size.y - 2 * m) / 13.4)
		var kh := minf(area.size.y - 2 * m - 10.4 * c, 3.2 * c)
		var leftover := area.size.y - 2 * m - 10.4 * c - kh
		origin = area.position + Vector2((area.size.x - 9 * c) / 2, m + 0.5 * leftover)
		pad = Rect2(origin + Vector2(0, 10.4 * c), Vector2(9 * c, kh))
	else:
		c = minf((area.size.y - 2 * m) / 10, (area.size.x - 3 * m) / 13.2)
		var kw := 4.2 * c
		origin = area.position + (area.size - Vector2(9 * c + m + kw, 10 * c)) / 2
		pad = Rect2(origin + Vector2(9 * c + m, c + (9 * c - kw * 4 / 3) / 2), Vector2(kw, kw * 4 / 3))
	_place(_top_bar, Rect2(origin, Vector2(9 * c, c)))
	_place(_board, Rect2(origin + Vector2(0, c), Vector2(9 * c, 9 * c)))
	_place(_keypad, pad)

func _place(view: Control, r: Rect2) -> void:
	view.position = r.position
	view.size = r.size
