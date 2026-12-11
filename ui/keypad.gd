## View: the digit keys 1-9 and the Undo / Erase / Notes keys.
## Owns the key arrangement (one row of nine when wide, a 3x3 block otherwise) and key
## hit-testing, both from key_rects(). Reads Main, Game (read-only) and Style; must not know about
## the Board or TopBar and never changes
## the Game: it emits `key_pressed` and Main decides.
## To extend: a new action key is an id appended to _IDS plus its case in Main._key_pressed();
## key_rects() lays out the digits first and then three action keys, so change it for a fourth.
extends Control

signal key_pressed(id: Variant)  ## an int 1-9, or &"undo", &"erase", &"notes"

const Main := preload("res://ui/main.gd")
const _IDS: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, &"undo", &"erase", &"notes"]

var main: Main
var _down := -1  # index of the key under a held pointer

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_down = -1
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	_down = _hit(button.position) if button.pressed else -1
	queue_redraw()
	if _down >= 0:
		key_pressed.emit(_IDS[_down])

func _draw() -> void:
	var rects := key_rects()
	for k in _IDS.size():
		var r := rects[k]
		var d := k + 1 if k < 9 else 0
		var on := (d > 0 and d == main.locked) or (k == 11 and main.notes_mode)
		var used_up := d > 0 and main.game.grid.count(d) >= 9
		var fill := Color.TRANSPARENT if used_up else Style.color(&"key")
		if on:
			fill = Style.color(&"entry")
		elif k == _down:
			fill = Style.color(&"key_down")
		var ink := &"bg" if on else (&"dim" if used_up else &"text")
		var side := minf(r.size.x, r.size.y)
		Style.box(self, r, fill, 0.18 * side, Color.TRANSPARENT if used_up else Style.color(&"line"), 1)
		Style.text(self, r.get_center(), str(_IDS[k]).capitalize(), 0.62 * side if d > 0 else 0.3 * r.size.y, Style.color(ink))

## The rectangle of each key, in _IDS order; used for both drawing and hit-testing.
func key_rects() -> Array[Rect2]:
	var wide := size.x > size.y * 1.8
	var per := 9 if wide else 3  # digits per row
	var split := size.y * (0.56 if wide else 0.75)  # where the action row starts
	var out: Array[Rect2] = []
	for k in _IDS.size():
		var digit := k < 9
		var cell := Vector2(size.x / (per if digit else 3), split * per / 9 if digit else size.y - split)
		var at := Vector2((k % per if digit else k - 9) * cell.x, floori(k / float(per)) * cell.y if digit else split)
		out.append(Rect2(at, cell).grow(-0.04 * minf(cell.x, cell.y)))
	return out

func _hit(p: Vector2) -> int:
	var rects := key_rects()
	for k in rects.size():
		if rects[k].has_point(p):
			return k
	return -1
