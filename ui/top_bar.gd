## View: the level picker on the left, the clock (or the solved time) on the right.
## Owns the confirm-before-abandoning rule for changing level. Reads Main, Game (read-only), Style
## and Puzzle.LEVELS; must not know about the Board or Keypad and never changes the Game: it
## emits `level_chosen` and Main decides.
## To extend: levels are listed from Puzzle.LEVELS, but the bar fits about five short names at a
## phone's width; more need a smaller font (the 0.40 in _draw() and _spans()). Another readout on
## the right is another Style.text call in _draw().
extends Control

signal level_chosen(level: String)

const Main := preload("res://ui/main.gd")

var main: Main
var _armed := ""  # level awaiting its confirming second tap
var _timer := Timer.new()  # disarms after 3 seconds

func _ready() -> void:
	_timer.one_shot = true
	_timer.wait_time = 3.0
	_timer.timeout.connect(_disarm)
	add_child(_timer)

func _draw() -> void:
	var px := 0.40 * size.y
	var spans := _spans()
	for level: String in spans:
		var current := level == _armed or level == main.game.level
		Style.text(self, Vector2(spans[level].position.x + Style.width(level, px) / 2, size.y / 2), level, px, Style.color(&"entry" if current else &"dim"))
	var solved := main.game.solved()
	var clock := _clock(main.game.seconds)
	var right := "New game?" if _armed != "" else ("Solved " + clock if solved else clock)
	Style.text(self, Vector2(size.x - Style.width(right, px) / 2, size.y / 2), right, px, Style.color(&"entry" if solved or _armed != "" else &"dim"))

func _gui_input(event: InputEvent) -> void:
	var b := event as InputEventMouseButton
	if b == null or not b.pressed or b.button_index != MOUSE_BUTTON_LEFT:
		return
	var spans := _spans()
	for level: String in spans:
		if spans[level].has_point(b.position):
			var confirmed := _armed == level or not main.game.in_progress()
			_disarm()
			if confirmed:
				level_chosen.emit(level)
			else:
				_armed = level
				_timer.start()
			return
	_disarm()

func _disarm() -> void:
	_armed = ""
	_timer.stop()
	queue_redraw()

# Level -> hit rectangle, full bar height; the 0.6 em gap belongs to the name before it.
func _spans() -> Dictionary:
	var px := 0.40 * size.y
	var out := {}
	var x := 0.0
	for level: String in Puzzle.LEVELS:
		var w := Style.width(level, px) + 0.6 * px
		out[level] = Rect2(x, 0, w, size.y)
		x += w
	return out

static func _clock(seconds: float) -> String:
	var t := int(seconds)
	var minutes := floori(t / 60.0)
	if minutes >= 60:
		return "%d:%02d:%02d" % [floori(minutes / 60.0), minutes % 60, t % 60]
	return "%d:%02d" % [minutes, t % 60]
