class_name ShiftSites
extends RefCounted
## Stable identifiers are sent through Net before any scene nodes replicate.

enum Site { OFFICE, WAREHOUSE, MILL, PUMP, SCRAP, SUBSTATION, COLD_STORAGE }

const VERSION: int = 7
const SCENES: PackedStringArray = [
	"res://levels/greybox_01/greybox_01.tscn",
	"res://levels/warehouse/warehouse.tscn",
	"res://levels/sewing_mill/sewing_mill.tscn",
	"res://levels/pump_station/pump_station.tscn",
	"res://levels/scrap_yard/scrap_yard.tscn",
	"res://levels/substation/substation.tscn",
	"res://levels/cold_storage/cold_storage.tscn",
]
const TITLES: PackedStringArray = ["WORLD_OFFICE", "WORLD_WAREHOUSE", "WORLD_MILL", "WORLD_PUMP", "WORLD_SCRAP",
	"WORLD_SUBSTATION", "WORLD_COLD_STORAGE"]
const BRIEFS: PackedStringArray = ["HUD_OFFICE_BRIEF", "HUD_WAREHOUSE_BRIEF", "HUD_MILL_BRIEF", "HUD_PUMP_BRIEF", "HUD_SCRAP_BRIEF",
	"HUD_SUBSTATION_BRIEF", "HUD_COLD_STORAGE_BRIEF"]
const WAREHOUSE_ROWS: PackedStringArray = [
	"#################################",
	"#........#.............#........#",
	"#........#.............#........#",
	"#...i....#...i..B......#........#",
	"#........#.............#..i.....#",
	"#...L...........L.i.............#",
	"#......i...................L.i..#",
	"#....................i..........#",
	"#.i......#.............#......i.#",
	"#........#......L......#........#",
	"####..####.............####..####",
	"#........#.............#........#",
	"#.....i..#.............#..i.....#",
	"#...............................#",
	"#..i............................#",
	"#...............................#",
	"#...L....#......L......#..BL..i.#",
	"#......i........................#",
	"#.................i.............#",
	"#........#......L......#........#",
	"################D################",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,PP,PP,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,VVVV,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
]
const MILL_ROWS: PackedStringArray = [
	"#################################",
	"#.......#...............#.......#",
	"#..i....#..i....B.....i.#.......#",
	"#.....i.#..........i....#..i....#",
	"#.......#...............#.......#",
	"#...L....#####....######....L...#",
	"#...............................#",
	"#..........L........L.......i...#",
	"#...i...#.......L.......#.......#",
	"#.......#...............#.....i.#",
	"####..#####D########D######..####",
	"#...............................#",
	"#.......#...............#.......#",
	"#..i....#.......L.......#.i.....#",
	"#..........L........L...........#",
	"#...L.......................L...#",
	"#.....i...................B.....#",
	"#.............i...............i.#",
	"#.......#............i..#.......#",
	"#.......#.......L.......#.......#",
	"################D################",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,PP,PP,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,VVVV,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
]


const PUMP_ROWS: PackedStringArray = [
	"#################################",
	"#.........#............#........#",
	"#..i....B.#......i.....#........#",
	"#.....i...#..i..B......#.i......#",
	"#..L......D............D.L......#",
	"#.......i.#.......i....#...i....#",
	"#...i..L..#...L........#.....L..#",
	"#...........#.......#.i......i..#",
	"#...........#.......#...........#",
	"#......L....#...L...#...........#",
	"#####....####.......#############",
	"#...........#.......#...........#",
	"#...........#.......#...........#",
	"#......L....#.....L.#...........#",
	"#...........#.......#...........#",
	"#...............................#",
	"#.......................i.......#",
	"#....i....i.....L.........L.....#",
	"#......L....................i...#",
	"#...............................#",
	"################D################",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,PP,PP,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,VVVV,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
]

const SCRAP_ROWS: PackedStringArray = [
	"#################################",
	"#.........#...........#.........#",
	"#..i......#.....i.....#...i.....#",
	"#....L....#...........#....L....#",
	"#.....i...D.....L.....D.....B...#",
	"#..i......#...........#..i......#",
	"#.........#.....i.....#.........#",
	"####..#####...........####..#...#",
	"#....i.....L........i.......#...#",
	"#...........................#.i.#",
	"#...........................#...#",
	"#..L......i.......L.........#...#",
	"#...........................#...#",
	"#.......i...........i.......#.L.#",
	"#.....L........L......B.....#...#",
	"#...........................#...#",
	"#..i..............i.........#...#",
	"#.........L...........L.....#...#",
	"#...............................#",
	"#...............................#",
	"###D############D################",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,PP,PP,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,VVVV,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
]

const SUBSTATION_ROWS: PackedStringArray = [
	"#################################",
	"#...#..i........#....i..........#",
	"#....i....B.....#..L..........L.#",
	"#........L......D....i..........#",
	"#.i.#.i.........#........i......#",
	"#...######D###########D######.###",
	"#...#.L.....i......L.........L..#",
	"#...#...........................#",
	"#...#.i.........................#",
	"#...#........i.......i..........#",
	"#...#...........................#",
	"#...#.......B...................#",
	"#...#...........................#",
	"#...#.L............L......i..L..#",
	"#...#######..#########D#####D####",
	"#...#..L............L..#..i.....#",
	"#.i.#..................D......L.#",
	"#......................#........#",
	"#...........L..........#....i...#",
	"#...#..................#......i.#",
	"################D################",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,PP,PP,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,VVVV,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
]

const COLD_STORAGE_ROWS: PackedStringArray = [
	"#################################",
	"#.i......#.i......#.i.....#.....#",
	"#...L....D...L.B..D...L......L..#",
	"#......i.#........#..B..i.......#",
	"#........#......i.#.......#.....#",
	"####D########..#######D####...i.#",
	"#.........................#.....#",
	"#...L......L.......L......#.....#",
	"#..............i..........#.....#",
	"#..i....................L.#..L..#",
	"#.........................D.....#",
	"#.......i.................#.....#",
	"#...L......L.......L......#.i...#",
	"#.....................i...#.....#",
	"##########...########D#####.....#",
	"#.........................#.....#",
	"#.i..........................L..#",
	"#.....L.........L.....L.........#",
	"#............i..........i.....i.#",
	"#.........................#.....#",
	"################D################",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,PP,PP,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,VVVV,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
	",,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
]

## Sites a contract may end on, offered in the menu in this order.
const FINAL_SITES: Array[Site] = [Site.MILL, Site.PUMP, Site.SCRAP, Site.SUBSTATION, Site.COLD_STORAGE]
const RISK_KEYS: PackedStringArray = ["SITE_RISK_LOW", "SITE_RISK_MEDIUM", "SITE_RISK_HIGH"]
## Cell edits per seeded variant; variant 0 of every site is its base layout.
const MILL_SIDE_GATES: Dictionary[Vector2i, String] = {
	Vector2i(11, 10): "#", Vector2i(20, 10): "#", Vector2i(9, 10): "D", Vector2i(23, 10): "D",
}
const PUMP_DEEP_STOCK: Dictionary[Vector2i, String] = {
	Vector2i(26, 2): "i", Vector2i(30, 1): "i", Vector2i(12, 5): "i",
}
const SCRAP_STEEL_STOCK: Dictionary[Vector2i, String] = {
	Vector2i(24, 6): "i", Vector2i(13, 8): "i", Vector2i(19, 12): "i",
}
## Every hall lamp is out, and three more items wait in the dark hall.
const SUBSTATION_BLACKOUT: Dictionary[Vector2i, String] = {
	Vector2i(6, 6): ".", Vector2i(19, 6): ".", Vector2i(29, 6): ".",
	Vector2i(6, 13): ".", Vector2i(19, 13): ".", Vector2i(29, 13): ".",
	Vector2i(10, 7): "i", Vector2i(26, 7): "i", Vector2i(22, 12): "i",
}
## The hook rail runs on through the corridor door, with three more items on its way.
const COLD_STORAGE_LONG_RAIL: Dictionary[Vector2i, String] = {
	Vector2i(26, 10): ".", Vector2i(30, 7): "i", Vector2i(28, 15): "i", Vector2i(6, 9): "i",
}


static func has_site(site: int) -> bool:
	return site >= 0 and site < SCENES.size()


static func for_shift(shift_number: int, final_site: Site = Site.MILL) -> Site:
	if shift_number == GameConfig.CONTRACT_SHIFTS and FINAL_SITES.has(final_site):
		return final_site
	return clampi(shift_number - 1, Site.OFFICE, Site.MILL) as Site


static func rows_for(site: int, modules: PackedInt32Array = PackedInt32Array()) -> PackedStringArray:
	if site == Site.OFFICE:
		return OfficeLayout.assemble(modules)
	var variant := variant_from(site, modules)
	if modules.size() > 1 or variant < 0 or variant >= variant_count(site) or (modules.size() == 1 and variant == 0):
		return PackedStringArray()
	var rows := PackedStringArray()
	match site:
		Site.WAREHOUSE: rows = WAREHOUSE_ROWS.duplicate()
		Site.MILL: rows = MILL_ROWS.duplicate()
		Site.PUMP: rows = PUMP_ROWS.duplicate()
		Site.SCRAP: rows = SCRAP_ROWS.duplicate()
		Site.SUBSTATION: rows = SUBSTATION_ROWS.duplicate()
		Site.COLD_STORAGE: rows = COLD_STORAGE_ROWS.duplicate()
	if variant > 0:
		_apply_edits(rows, _variant_edits(site))
	return rows


## Industrial sites have two seeded variants; the office varies by modules instead.
static func variant_count(site: int) -> int:
	return 2 if FINAL_SITES.has(site as Site) else 1


static func variant_for(site: int, seed_value: int) -> int:
	return posmod(seed_value, variant_count(site))


## The layout message carries the variant as the module list, so it is part of
## the rows every peer checks against the fingerprint.
static func variant_modules(site: int, variant: int) -> PackedInt32Array:
	return PackedInt32Array([variant]) if site != Site.OFFICE and variant > 0 else PackedInt32Array()


static func variant_from(site: int, modules: PackedInt32Array) -> int:
	return modules[0] if site != Site.OFFICE and modules.size() == 1 else 0


static func variant_key(site: int, variant: int) -> String:
	return "SITE_%s_V%d" % [_site_code(site), variant] if variant_count(site) > 1 else ""


static func variant_note_key(site: int, variant: int) -> String:
	return variant_key(site, variant) + "_NOTE" if variant_count(site) > 1 else ""


## Index into RISK_KEYS: the risky variant of each final site trades danger for loot.
static func risk_level(site: int, variant: int) -> int:
	match site:
		Site.OFFICE, Site.WAREHOUSE: return 0
		Site.MILL: return 1
	return 2 if variant > 0 else 1


## Small and bulky loot spawns, read from the rows so the sheet matches the level.
static func loot_counts(rows: PackedStringArray) -> Vector2i:
	var counts := Vector2i.ZERO
	for row in rows:
		counts.x += row.count("i")
		counts.y += row.count("B")
	return counts


static func _site_code(site: int) -> String:
	return Site.keys()[site] as String


static func _variant_edits(site: int) -> Dictionary[Vector2i, String]:
	match site:
		Site.MILL: return MILL_SIDE_GATES
		Site.PUMP: return PUMP_DEEP_STOCK
		Site.SCRAP: return SCRAP_STEEL_STOCK
		Site.SUBSTATION: return SUBSTATION_BLACKOUT
		Site.COLD_STORAGE: return COLD_STORAGE_LONG_RAIL
	return {}


static func _apply_edits(rows: PackedStringArray, edits: Dictionary[Vector2i, String]) -> void:
	for cell: Vector2i in edits:
		var line := rows[cell.y]
		rows[cell.y] = line.left(cell.x) + edits[cell] + line.substr(cell.x + 1)


static func fingerprint(site: int, rows: PackedStringArray) -> String:
	if site == Site.OFFICE:
		return OfficeLayout.fingerprint(rows)
	return ("%d\n%s" % [site, "\n".join(rows)]).sha256_text()
