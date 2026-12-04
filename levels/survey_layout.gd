class_name SurveyLayout
extends RefCounted
## Picks wall-mounted survey posts from the layout alone, so every peer builds
## the same posts without any extra network message.

## One post per band of columns, west to east.
const BAND_KEYS: PackedStringArray = ["WORLD_SURVEY_WEST", "WORLD_SURVEY_NORTH", "WORLD_SURVEY_EAST"]
## A back wall in this order is preferred: north walls face the crew coming in.
const WALL_SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
const POST_CHARS: String = ".L"
## Keeps the panel clear of decor that stands against the same wall.
const DECOR_CLEARANCE: float = 0.2
## Steps followed along the path out when aiming the exit arrow.
const EXIT_LOOKAHEAD: int = 2


class Post:
	var cell: Vector2i
	## Unit step from the cell into the wall the panel hangs on.
	var wall: Vector2i
	var zone_key: String
	## Floor direction (x, z) of the shortest path towards the exit.
	var exit_direction: Vector2


## `depth` holds steps from the outdoors per walkable cell; `blocked` are floor
## areas (x, z in metres) the level keeps for its own machinery.
static func find(rows: PackedStringArray, depth: Dictionary[Vector2i, int], reserved: Array[Vector2i],
		decor: Array[Rect2], blocked: Array[Rect2]) -> Array[Post]:
	var span := _interior_columns(rows)
	var posts: Array[Post] = []
	if span.y < span.x:
		return posts
	var avoid: Array[Rect2] = decor.duplicate()
	avoid.append_array(blocked)
	var band_width := float(span.y - span.x + 1) / BAND_KEYS.size()
	for band in BAND_KEYS.size():
		var first := span.x + floori(band * band_width)
		var last := span.x + floori((band + 1) * band_width) - 1
		var post := _best_in_band(rows, depth, reserved, avoid, first, last)
		if post != null:
			post.zone_key = BAND_KEYS[band]
			post.exit_direction = _exit_direction(depth, post.cell)
			posts.append(post)
	return posts


static func _interior_columns(rows: PackedStringArray) -> Vector2i:
	var span := Vector2i(1 << 20, -1)
	for row in rows:
		for col in row.length():
			if POST_CHARS.contains(row[col]):
				span.x = mini(span.x, col)
				span.y = maxi(span.y, col)
	return span


static func _best_in_band(rows: PackedStringArray, depth: Dictionary[Vector2i, int], reserved: Array[Vector2i],
		avoid: Array[Rect2], first: int, last: int) -> Post:
	var best: Post = null
	var best_score := -1
	for row in rows.size():
		for col in range(first, mini(last, rows[row].length() - 1) + 1):
			var cell := Vector2i(col, row)
			var score := _score(rows, depth, reserved, avoid, cell)
			if score <= best_score:
				continue
			best_score = score
			best = Post.new()
			best.cell = cell
			best.wall = _wall_side(rows, cell)
	return best


## Deeper cells score higher; -1 means the cell cannot carry a post.
static func _score(rows: PackedStringArray, depth: Dictionary[Vector2i, int], reserved: Array[Vector2i],
		avoid: Array[Rect2], cell: Vector2i) -> int:
	if not POST_CHARS.contains(_char(rows, cell)) or depth.get(cell, -1) <= 0 or reserved.has(cell):
		return -1
	var wall := _wall_side(rows, cell)
	if wall == Vector2i.ZERO or _near_doorway(rows, cell):
		return -1
	# The cell in front must be open too, or furniture can box the post into a pocket.
	var front := cell - wall
	if not POST_CHARS.contains(_char(rows, front)) or reserved.has(front):
		return -1
	var area := Rect2(Vector2(cell), Vector2.ONE).merge(Rect2(Vector2(front), Vector2.ONE)).grow(DECOR_CLEARANCE)
	for rect in avoid:
		if rect.intersects(area):
			return -1
	return depth[cell] * WALL_SIDES.size() + WALL_SIDES.size() - 1 - WALL_SIDES.find(wall)


static func _wall_side(rows: PackedStringArray, cell: Vector2i) -> Vector2i:
	for side in WALL_SIDES:
		if _char(rows, cell + side) == "#":
			return side
	return Vector2i.ZERO


## Door panels swing through the cells around them.
static func _near_doorway(rows: PackedStringArray, cell: Vector2i) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if "DO".contains(_char(rows, cell + Vector2i(dx, dz))):
				return true
	return false


static func _exit_direction(depth: Dictionary[Vector2i, int], start: Vector2i) -> Vector2:
	var cell := start
	for step in EXIT_LOOKAHEAD:
		var next := cell
		for side in WALL_SIDES:
			if depth.get(cell + side, -1) >= 0 and depth[cell + side] < depth.get(next, 0):
				next = cell + side
		if next == cell:
			break
		cell = next
	var direction := Vector2(cell - start)
	return direction.normalized() if direction != Vector2.ZERO else Vector2.DOWN


static func _char(rows: PackedStringArray, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return ""
	return rows[cell.y][cell.x]
