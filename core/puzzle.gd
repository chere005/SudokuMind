## Sudoku rules as pure static functions: generate, solve, count solutions, peers, conflicts.
## Owns the grid format (PackedInt32Array of 81 digits, row-major, 0 = empty) and the level table.
## Must not know about Game, nodes, drawing or input.
## To extend: a level is one entry in LEVELS. A rule variant (say, diagonals) is another unit
## per cell in _build(); peers, conflicts and the solver then follow from the unit table alone.
class_name Puzzle

## Level name -> target number of givens. The only place levels are listed.
const LEVELS: Dictionary = {"Easy": 40, "Medium": 34, "Hard": 29, "Expert": 24}
const _DIGITS: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9]

static var _peers: Array[PackedInt32Array] = []
static var _units := PackedInt32Array()  # per cell: row, column and box index into the 27 masks
static var _pop := PackedByteArray()  # number of set bits for every 10-bit candidate mask

## The 20 cells sharing a row, column or box with cell i.
static func peers(i: int) -> PackedInt32Array:
	_build()
	return _peers[i]

## A solution of the grid, or an empty array if there is none.
static func solve(grid: PackedInt32Array) -> PackedInt32Array:
	var g := grid.duplicate()
	return g if _fill(g, 1, false) == 1 else PackedInt32Array()

## The number of solutions, counting no further than limit.
static func count_solutions(grid: PackedInt32Array, limit: int = 2) -> int:
	return _fill(grid.duplicate(), limit, false)

## A puzzle with a unique solution and 180-degree symmetry, dug down to `givens` clues or, when
## nothing more can be removed, a clue or two above. A stuck dig is retried (up to 8) for the best.
static func generate(givens: int) -> PackedInt32Array:
	var best := _dig(givens)
	for attempt in 7:
		if best.count(0) >= 81 - givens - 2:
			break
		var g := _dig(givens)
		if g.count(0) > best.count(0):
			best = g
	return best

static func _dig(givens: int) -> PackedInt32Array:
	var g := PackedInt32Array()
	g.resize(81)
	_fill(g, 1, true)
	var left := 81
	var pairs := range(41)  # cell i and its mirror 80 - i; 40 is its own mirror
	pairs.shuffle()
	for i: int in pairs:
		var cost := 1 if i == 40 else 2
		if left - cost < givens:  # never dig below the target
			continue
		var a := g[i]
		var b := g[80 - i]
		g[i] = 0
		g[80 - i] = 0
		if count_solutions(g) == 1:
			left -= cost
		else:
			g[i] = a
			g[80 - i] = b
	return g

## True if cell i holds a digit that one of its peers also holds.
static func conflict(grid: PackedInt32Array, i: int) -> bool:
	if grid[i] == 0:
		return false
	for p in peers(i):
		if grid[p] == grid[i]:
			return true
	return false

## True if the grid is full and has no conflicts.
static func solved(grid: PackedInt32Array) -> bool:
	for i in 81:
		if grid[i] == 0 or conflict(grid, i):
			return false
	return true

@warning_ignore("integer_division")
static func _build() -> void:
	if not _peers.is_empty():
		return
	_pop.resize(1024)
	for m in range(1, 1024):
		_pop[m] = _pop[m >> 1] + (m & 1)
	for i in 81:
		_units.append_array(PackedInt32Array([i / 9, 9 + i % 9, 18 + i / 27 * 3 + i % 9 / 3]))
	for i in 81:
		var p := PackedInt32Array()
		for j in 81:
			for u in 3:
				if j != i and _units[i * 3 + u] == _units[j * 3 + u]:
					p.append(j)
					break
		_peers.append(p)

static func _toggle(used: PackedInt32Array, cell: int, bit: int) -> void:
	for u in 3:
		used[_units[cell * 3 + u]] ^= bit

# Fills g in place with up to `limit` solutions and returns how many exist (capped at limit).
# When the limit is reached g keeps the last solution found. Digit order is random only when
# `shuffle` is set, which is how a full random grid is made from an empty one.
static func _fill(g: PackedInt32Array, limit: int, shuffle: bool) -> int:
	_build()
	var used := PackedInt32Array()
	used.resize(27)
	for i in 81:
		if g[i] != 0:
			var bit := 1 << g[i]
			for u in 3:
				if used[_units[i * 3 + u]] & bit:
					return 0
			_toggle(used, i, bit)
	return _search(g, used, limit, shuffle)

# Depth-first search that always branches on the empty cell with the fewest candidates.
static func _search(g: PackedInt32Array, used: PackedInt32Array, limit: int, shuffle: bool) -> int:
	var cell := -1
	var mask := 0
	var fewest := 10
	for i in 81:
		if g[i] == 0:
			var m := ~(used[_units[i * 3]] | used[_units[i * 3 + 1]] | used[_units[i * 3 + 2]]) & 0x3FE
			if _pop[m] < fewest:
				cell = i
				mask = m
				fewest = _pop[m]
				if fewest < 2:
					break
	if cell < 0:
		return 1
	var order := _DIGITS
	if shuffle:
		order = _DIGITS.duplicate()
		order.shuffle()
	var found := 0
	for d: int in order:
		var bit := 1 << d
		if mask & bit:
			g[cell] = d
			_toggle(used, cell, bit)
			found += _search(g, used, limit - found, shuffle)
			if found >= limit:
				return found
			g[cell] = 0
			_toggle(used, cell, bit)
	return found
