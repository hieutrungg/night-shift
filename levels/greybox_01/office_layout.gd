class_name OfficeLayout
extends RefCounted
## Three hand-authored connector and loot pairs share the office shell.

const VERSION: int = 1
const BASE_ROWS: PackedStringArray = [
	"#####################################",
	"#i......#.......#...#.......#......i#",
	"#.B.....#...i...#.L.#.......#...M...#",
	"#...L...#...L...D...D...L...#...L...#",
	"#.......D.......#...#....i..D.......#",
	"#..iB...#.......#...#.......#....i..#",
	"#.......#......i#...#.......#.......#",
	"####D############...############D####",
	"#.......#.......#...#.......#.......#",
	"#...L...#..i....#.L.#...L...#..ML...#",
	"#....i..D...L...D...D.......D.......#",
	"#.......#.......#...#..i....#..i....#",
	"#.......#.M.....#...#.......#.......#",
	"############D####...####D############",
	"#.......#.......#...#.......#.......#",
	"#...L...#.......#.L.#...L...#...L...#",
	"#i......D...L...#...#.......D......i#",
	"#.......#.......D...D.......#.......#",
	"#.......#..i....#...#....i..#.......#",
	"#.......#.......#...#.......#.......#",
	"##################D##################",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,PP,PP,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,VVVV,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
]

# Each pair starts with the position in the static map.
const DOOR_OPTIONS: Array[Array] = [
	[Vector2i(4, 7), Vector2i(3, 7), Vector2i(5, 7)],
	[Vector2i(32, 7), Vector2i(31, 7), Vector2i(33, 7)],
	[Vector2i(12, 13), Vector2i(11, 13), Vector2i(13, 13)],
]
const LOOT_OPTIONS: Array[Array] = [
	[Vector2i(4, 5), Vector2i(4, 4), Vector2i(6, 3)],
	[Vector2i(33, 5), Vector2i(32, 5), Vector2i(34, 4)],
	[Vector2i(11, 18), Vector2i(10, 17), Vector2i(10, 19)],
]
const SHORTCUTS: Array[Vector2i] = [Vector2i(4, 13), Vector2i(31, 13)]
const ENTRY: Vector2i = Vector2i(18, 20)
const TRUCK: Vector2i = Vector2i(26, 24)
const BULKY_COUNT: int = 2
const REGULAR_COUNT: int = 15
const WALKABLE: String = ".,DLiMPBVO"
const NEIGHBORS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


## The packed plan carries stable variant IDs, then shortcut ID and open state.
## An empty plan explicitly selects the static fallback.
static func choose(seed_value: int, previous: PackedInt32Array = PackedInt32Array()) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var modules := PackedInt32Array()
	for options in DOOR_OPTIONS:
		modules.append(rng.randi_range(0, options.size() - 1))
	var shortcut_index := modules.size()
	modules.append(rng.randi_range(0, SHORTCUTS.size() - 1))
	modules.append(rng.randi_range(0, 1))
	if modules == previous:
		modules[shortcut_index] = (modules[shortcut_index] + 1) % SHORTCUTS.size()
	return modules if is_playable(assemble(modules)) else PackedInt32Array()


static func assemble(modules: PackedInt32Array) -> PackedStringArray:
	if modules.is_empty():
		return BASE_ROWS.duplicate()
	if not _valid_plan(modules):
		return PackedStringArray()
	var rows := BASE_ROWS.duplicate()
	for index in DOOR_OPTIONS.size():
		var doors: Array = DOOR_OPTIONS[index]
		var loot: Array = LOOT_OPTIONS[index]
		var choice := modules[index]
		var previous_door: Vector2i = doors[0]
		var next_door: Vector2i = doors[choice]
		var previous_loot: Vector2i = loot[0]
		var next_loot: Vector2i = loot[choice]
		var marker := cell_at(rows, previous_loot)
		_write_cell(rows, previous_door, "#")
		_write_cell(rows, next_door, "D")
		_write_cell(rows, previous_loot, ".")
		_write_cell(rows, next_loot, marker)
	var shortcut := SHORTCUTS[modules[DOOR_OPTIONS.size()]]
	_write_cell(rows, shortcut, "O" if modules[-1] == 1 else "D")
	return rows


static func fingerprint(rows: PackedStringArray) -> String:
	return "\n".join(rows).sha256_text()


static func is_playable(rows: PackedStringArray) -> bool:
	if rows.size() != BASE_ROWS.size() or cell_at(rows, ENTRY) != "D" or cell_at(rows, TRUCK) != "V":
		return false
	var reachable := _flood_from_truck(rows)
	var regular := 0
	var bulky := 0
	for y in rows.size():
		if rows[y].length() != BASE_ROWS[y].length():
			return false
		for x in rows[y].length():
			var at := Vector2i(x, y)
			var marker := cell_at(rows, at)
			if marker == "#":
				continue
			if not WALKABLE.contains(marker) or not reachable.has(at):
				return false
			if marker == "D" or marker == "O":
				if not _door_has_approaches(rows, at):
					return false
			elif marker == "i":
				regular += 1
			elif marker == "B":
				bulky += 1
	return regular == REGULAR_COUNT and bulky == BULKY_COUNT


static func cell_at(rows: PackedStringArray, at: Vector2i) -> String:
	if at.y < 0 or at.y >= rows.size() or at.x < 0 or at.x >= rows[at.y].length():
		return "#"
	return rows[at.y][at.x]


## Reserve the floor around a newly authored connector as well as the loot marker.
static func needs_clearance(rows: PackedStringArray, at: Vector2i) -> bool:
	if cell_at(rows, at) != cell_at(BASE_ROWS, at):
		return true
	for direction in NEIGHBORS:
		var neighbor := at + direction
		var marker := cell_at(rows, neighbor)
		if (marker == "D" or marker == "O") and marker != cell_at(BASE_ROWS, neighbor):
			return true
	return false


static func _write_cell(rows: PackedStringArray, at: Vector2i, marker: String) -> void:
	var row := rows[at.y]
	rows[at.y] = row.substr(0, at.x) + marker + row.substr(at.x + 1)


static func _valid_plan(modules: PackedInt32Array) -> bool:
	if modules.size() != DOOR_OPTIONS.size() + 2:
		return false
	for index in DOOR_OPTIONS.size():
		if modules[index] < 0 or modules[index] >= DOOR_OPTIONS[index].size():
			return false
	return modules[-2] >= 0 and modules[-2] < SHORTCUTS.size() and (modules[-1] == 0 or modules[-1] == 1)


static func _flood_from_truck(rows: PackedStringArray) -> Dictionary[Vector2i, bool]:
	var reached: Dictionary[Vector2i, bool] = {TRUCK: true}
	var queue: Array[Vector2i] = [TRUCK]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for direction in NEIGHBORS:
			var neighbor := cell + direction
			if not reached.has(neighbor) and cell_at(rows, neighbor) != "#":
				reached[neighbor] = true
				queue.append(neighbor)
	return reached


static func _door_has_approaches(rows: PackedStringArray, at: Vector2i) -> bool:
	var west := cell_at(rows, at + Vector2i.LEFT) == "#"
	var east := cell_at(rows, at + Vector2i.RIGHT) == "#"
	var north := cell_at(rows, at + Vector2i.UP) == "#"
	var south := cell_at(rows, at + Vector2i.DOWN) == "#"
	return (west and east and not north and not south) or (north and south and not west and not east)
