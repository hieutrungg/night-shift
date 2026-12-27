class_name SiteStyle
extends RefCounted
## What each site is built of: its surfaces, lamp colour and the dressing
## SiteDressing adds. Looks only; nothing here changes collision or rules.

enum Mark { LEAK, CRACK, MOULD, SCRAPE, POSTER_VOLT, POSTER_GEAR }

## Flat marks on the lot of every industrial site; the office has its own.
const LOT: Array[Array] = [
	["puddle", 9.0, 25.4, 12.0], ["puddle", 27.2, 30.6, 80.0], ["asphaltCrack", 15.6, 28.2, 20.0],
	["asphaltCrack", 6.2, 31.0, 75.0], ["asphaltCrack", 21.0, 30.8, -15.0], ["oilStain", 23.6, 27.6, 30.0],
	["oilStain", 5.3, 27.8, 0.0], ["parkingLine", 3.4, 29.4, 0.0], ["parkingLine", 6.4, 29.4, 0.0],
	["parkingLine", 9.4, 29.4, 0.0], ["parkingLine", 12.4, 29.4, 0.0],
]

## Every wall image shows one full storey, from the floor line to the ceiling.
const WALL_TILE_M: float = 3.0

var wall: String = "office_wall"
var wall_tint: Color = Color.WHITE
## "" keeps the base level's floor or ceiling.
var floor: String = ""
var floor_tile_m: float = 4.0
var floor_tint: Color = Color.WHITE
## The door leaf: a picture of exactly one door, and the colour of the frame round it.
var door: String = "door_office"
var door_tint: Color = Color.WHITE
var door_frame: Color = Color("#4a3627")
var ceiling: String = ""
var ceiling_tint: Color = Color.WHITE
## "" leaves plain plaster on the outside.
var facade: String = ""
var facade_tint: Color = Color.WHITE
var lamp: Color = Color(1.0, 0.85, 0.65)
var haze: Color = Color(0.42, 0.44, 0.48)
## Light that reaches the corners no lamp does.
var ambient: float = 0.18
## Pipes along the top of each wall (0 to 2), columns against the walls and beams.
var pipes: int = 0
var pipe_colour: Color = Color("#7c8580")
var columns: bool = false
var beams: bool = false
var trim_colour: Color = Color("#6a6f6b")
## One wall cell in this many carries a mark.
var mark_every: int = 6
var marks: Array[Mark] = [Mark.LEAK, Mark.CRACK, Mark.MOULD]
var oil_every: int = 0
var papers: int = 0
var rubble: int = 0
## Decor entries added to the site's own, see Greybox01Decor for the format.
var lot: Array[Array] = []


static func for_site(site: ShiftSites.Site) -> SiteStyle:
	var style := SiteStyle.new()
	if site != ShiftSites.Site.OFFICE:
		style.lot = LOT
	match site:
		ShiftSites.Site.WAREHOUSE:
			style._warehouse()
		ShiftSites.Site.MILL:
			style._mill()
		ShiftSites.Site.PUMP:
			style._pump()
		ShiftSites.Site.SCRAP:
			style._scrap()
		ShiftSites.Site.SUBSTATION:
			style._substation()
		ShiftSites.Site.COLD_STORAGE:
			style._cold_storage()
		_:
			style.papers = 40
			style.ambient = 0.12
	return style


func _warehouse() -> void:
	door = "door_steel"
	door_frame = Color("#4c5358")
	wall = "warehouse_wall"
	facade = wall
	floor = "concrete_floor"
	ceiling = "steel_deck"
	lamp = Color(0.93, 0.93, 0.84)
	pipes = 1
	pipe_colour = Color("#8f3b2c")
	columns = true
	beams = true
	trim_colour = Color("#58656d")
	marks = [Mark.SCRAPE, Mark.LEAK, Mark.SCRAPE, Mark.POSTER_GEAR]
	oil_every = 28
	papers = 25
	rubble = 60


func _mill() -> void:
	door = "door_wood"
	door_frame = Color("#3b3a31")
	wall = "mill_wall"
	facade = wall
	facade_tint = Color(0.8, 0.76, 0.74)
	floor = "mill_floor"
	floor_tile_m = 3.0
	floor_tint = Color(0.72, 0.72, 0.74)
	ceiling = "concrete_ceiling"
	ceiling_tint = Color(0.9, 0.86, 0.8)
	lamp = Color(1.0, 0.8, 0.56)
	pipes = 2
	pipe_colour = Color("#8a8371")
	columns = true
	beams = true
	trim_colour = Color("#3f5146")
	marks = [Mark.LEAK, Mark.CRACK, Mark.POSTER_GEAR, Mark.MOULD]
	oil_every = 40
	papers = 45
	rubble = 40


func _pump() -> void:
	door = "door_steel"
	door_tint = Color(0.78, 1.0, 0.86)
	door_frame = Color("#4a554d")
	wall = "pump_wall"
	facade = "substation_wall"
	floor = "concrete_floor"
	floor_tint = Color(0.78, 0.83, 0.79)
	ceiling = "concrete_ceiling"
	ceiling_tint = Color(0.86, 0.89, 0.86)
	lamp = Color(0.93, 1.0, 0.9)
	haze = Color(0.41, 0.46, 0.44)
	pipes = 2
	pipe_colour = Color("#4f7465")
	beams = true
	trim_colour = Color("#7d8078")
	marks = [Mark.MOULD, Mark.LEAK, Mark.MOULD, Mark.CRACK]
	mark_every = 5
	oil_every = 30
	rubble = 50


func _scrap() -> void:
	door = "door_rust"
	door_frame = Color("#4e3527")
	wall = "scrap_wall"
	facade = wall
	floor = "oily_floor"
	floor_tint = Color(1.5, 1.45, 1.38)
	ceiling = "steel_deck"
	ceiling_tint = Color(0.8, 0.68, 0.58)
	lamp = Color(1.0, 0.82, 0.58)
	ambient = 0.26
	haze = Color(0.49, 0.44, 0.38)
	pipes = 1
	pipe_colour = Color("#7a5a3c")
	columns = true
	beams = true
	trim_colour = Color("#6b4f3a")
	marks = [Mark.SCRAPE, Mark.POSTER_GEAR, Mark.LEAK]
	oil_every = 18
	rubble = 140


func _substation() -> void:
	door = "door_steel"
	door_tint = Color(1.0, 0.92, 0.72)
	door_frame = Color("#55544a")
	wall = "substation_wall"
	facade = wall
	floor = "concrete_floor"
	floor_tint = Color(0.82, 0.82, 0.74)
	ceiling = "concrete_ceiling"
	ceiling_tint = Color(0.82, 0.84, 0.78)
	lamp = Color(1.0, 0.9, 0.62)
	pipes = 2
	pipe_colour = Color("#59605a")
	columns = true
	trim_colour = Color("#7f8079")
	marks = [Mark.POSTER_VOLT, Mark.LEAK, Mark.CRACK, Mark.LEAK]
	oil_every = 26
	papers = 20
	rubble = 60


func _cold_storage() -> void:
	door = "door_cold"
	door_tint = Color(0.66, 0.72, 0.76)
	door_frame = Color("#6d777c")
	wall = "cold_wall"
	facade = "warehouse_wall"
	facade_tint = Color(0.92, 0.96, 0.98)
	floor = "cold_floor"
	floor_tile_m = 3.0
	ceiling = "cold_ceiling"
	lamp = Color(0.8, 0.93, 1.0)
	haze = Color(0.5, 0.57, 0.63)
	pipes = 2
	pipe_colour = Color("#aab4b8")
	marks = [Mark.SCRAPE, Mark.MOULD, Mark.LEAK]
	oil_every = 34
	rubble = 20
