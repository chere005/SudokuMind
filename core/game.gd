## One play session: the puzzle's givens, the player's grid and pencil marks, undo, clock, save/load.
## Owns every change to play state; each change that alters something emits `changed` and saves.
## Must not know about nodes, drawing or input: views read it, Main calls it.
## To extend: a new move builds fresh grid/notes arrays and hands them to _apply(), which owns
## the undo snapshot, the signal and the save. A new persisted field goes in save() and _load().
class_name Game
extends RefCounted

signal changed

## Where the session is saved; an empty string disables saving (tests).
static var save_path: String = "user://game.json"

var level := "Easy"
var givens := PackedInt32Array()
var grid := PackedInt32Array()
var notes := PackedInt32Array()  # bit d set = pencil mark d
var seconds := 0.0
var _undo: Array = []  # [grid, notes] snapshots; arrays are replaced, never edited in place

## The saved game if the file is valid, else a new Easy game.
static func restore() -> Game:
	var game := Game.new()
	if not game._load():
		game.new_game("Easy")
	return game

## Starts a new puzzle of the given level; blocks while it is generated.
func new_game(lv: String) -> void:
	level = lv
	givens = Puzzle.generate(Puzzle.LEVELS[lv])
	grid = givens.duplicate()
	notes = givens.duplicate()
	notes.fill(0)
	seconds = 0.0
	_undo.clear()
	changed.emit()
	save()

## Places digit d in cell i; placing the digit already there clears it. Ignores givens.
func place(i: int, d: int) -> void:
	if is_given(i):
		return
	var g := grid.duplicate()
	var n := notes.duplicate()
	g[i] = 0 if g[i] == d else d
	n[i] = 0
	if g[i] != 0:
		for p in Puzzle.peers(i):
			n[p] &= ~(1 << d)
	_apply(g, n)

## Toggles pencil mark d in an empty cell that is not a given.
func note(i: int, d: int) -> void:
	if grid[i] == 0:
		var n := notes.duplicate()
		n[i] ^= 1 << d
		_apply(grid, n)

## Clears the player's digit and pencil marks from cell i (placing a cell's own digit clears it).
func erase(i: int) -> void:
	place(i, grid[i])

## Reverts the last change (the undo stack is not saved).
func undo() -> void:
	if _undo.is_empty():
		return
	var snapshot: Array = _undo.pop_back()
	grid = snapshot[0]
	notes = snapshot[1]
	changed.emit()
	save()

## True if cell i is part of the puzzle and cannot be changed.
func is_given(i: int) -> bool:
	return givens[i] != 0

## True if the grid is complete and correct.
func solved() -> bool:
	return Puzzle.solved(grid)

## True if the player has entered a digit or a pencil mark and the puzzle is not yet solved.
func in_progress() -> bool:
	return (grid != givens or notes.count(0) != 81) and not solved()

## Writes the session to save_path.
func save() -> void:
	if save_path.is_empty():
		return
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file:  # write aside and rename, so a kill mid-write cannot leave a truncated save
		file.store_string(JSON.stringify({
			"level": level, "givens": Array(givens), "grid": Array(grid),
			"notes": Array(notes), "seconds": seconds,
		}))
		file.close()
		DirAccess.rename_absolute(save_path + ".tmp", save_path)

func _apply(g: PackedInt32Array, n: PackedInt32Array) -> void:
	if g == grid and n == notes:
		return
	_undo.append([grid, notes])
	grid = g
	notes = n
	changed.emit()
	save()

func _load() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not d is Dictionary or not Puzzle.LEVELS.has(d.get("level")) or not d.get("seconds") is float or d["seconds"] < 0:
		return false
	var parts: Array[PackedInt32Array] = []
	for key in ["givens", "grid", "notes"]:
		if not d.get(key) is Array or d[key].size() != 81:
			return false
		parts.append(PackedInt32Array(d[key]))
	for i in 81:
		var g := parts[0][i]
		if g < 0 or g > 9 or parts[1][i] < 0 or parts[1][i] > 9 or parts[2][i] < 0 or parts[2][i] > 1022 or (g != 0 and parts[1][i] != g):
			return false
	level = d["level"]
	givens = parts[0]
	grid = parts[1]
	notes = parts[2]
	seconds = d["seconds"]
	return true
