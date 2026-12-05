extends Node
## Autoload "Profile": this player's own logbook, saved on this machine only.
## The host owns contract results; every machine records what its player did
## or saw from the replicated data (see ShiftRecorder).

signal changed

enum Threat { MANNEQUIN, TROLLEY, CARGO_JAW, SEAM_STALKER, PIPE_CRAWLER, FLOOR_LISTENER, LAMP_MOTH, RAIL_HANGER }
## Crew marks worn on the sleeve. NONE is always available.
enum Mark { NONE, CONTRACTOR, SURVEYOR, FIELD_GUIDE, ALL_SITES, HARD_CONTRACT }

const SAVE_PATH: String = "user://profile.json"
## Bump when the saved shape changes; older files are read field by field.
const DATA_VERSION: int = 1
const THREAT_GROUP: StringName = &"logbook_threats"
const THREAT_NAMES: PackedStringArray = [
	"UI_LOG_THREAT_MANNEQUIN", "UI_LOG_THREAT_TROLLEY", "UI_LOG_THREAT_CARGO_JAW",
	"UI_LOG_THREAT_SEAM_STALKER", "UI_LOG_THREAT_PIPE_CRAWLER", "UI_LOG_THREAT_FLOOR_LISTENER",
	"UI_LOG_THREAT_LAMP_MOTH", "UI_LOG_THREAT_RAIL_HANGER",
]
const THREAT_TELLS: PackedStringArray = [
	"UI_LOG_TELL_MANNEQUIN", "UI_LOG_TELL_TROLLEY", "UI_LOG_TELL_CARGO_JAW",
	"UI_LOG_TELL_SEAM_STALKER", "UI_LOG_TELL_PIPE_CRAWLER", "UI_LOG_TELL_FLOOR_LISTENER",
	"UI_LOG_TELL_LAMP_MOTH", "UI_LOG_TELL_RAIL_HANGER",
]
const THREAT_SITES: Array[ShiftSites.Site] = [
	ShiftSites.Site.OFFICE, ShiftSites.Site.OFFICE, ShiftSites.Site.WAREHOUSE,
	ShiftSites.Site.MILL, ShiftSites.Site.PUMP, ShiftSites.Site.SCRAP,
	ShiftSites.Site.SUBSTATION, ShiftSites.Site.COLD_STORAGE,
]
const MARK_NAMES: PackedStringArray = [
	"UI_LOG_MARK_NONE", "UI_LOG_MARK_CONTRACTOR", "UI_LOG_MARK_SURVEYOR",
	"UI_LOG_MARK_FIELD_GUIDE", "UI_LOG_MARK_ALL_SITES", "UI_LOG_MARK_HARD_CONTRACT",
]
const MARK_GOALS: PackedStringArray = [
	"", "UI_LOG_GOAL_CONTRACTOR", "UI_LOG_GOAL_SURVEYOR",
	"UI_LOG_GOAL_FIELD_GUIDE", "UI_LOG_GOAL_ALL_SITES", "UI_LOG_GOAL_HARD_CONTRACT",
]
const MARK_COLORS: Array[Color] = [
	Color.TRANSPARENT, Color("#e8e4d4"), Color("#4fd1b0"),
	Color("#f2b33d"), Color("#5b8df0"), Color("#e0463a"),
]
const SURVEYOR_REPORTS: int = 10

## Empty while a test scene runs, so tests never touch the player's real logbook.
var path: String = SAVE_PATH
## True when the saved logbook could not be read and a fresh one was started.
var recovered: bool = false
var backup_path: String = ""
var site_shifts: Dictionary[int, int] = {}
var site_surveys: Dictionary[int, int] = {}
var threat_sightings: Dictionary[int, int] = {}
var contracts_completed: int = 0
var hard_contracts_completed: int = 0
var mark: Mark = Mark.NONE

var _recorded_contracts: Dictionary[String, bool] = {}


func _ready() -> void:
	if _is_test_run():
		path = ""
		return
	load_profile()


func load_profile() -> void:
	reset()
	if path.is_empty() or not FileAccess.file_exists(path):
		return  # First launch: an empty logbook.
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var data: Dictionary = {}
	if json.parse(text) == OK and json.data is Dictionary:
		data = json.data
	var version := _count(data.get("version"))
	if version < 1 or version > DATA_VERSION:
		_recover()
		return
	_read(data)


func save() -> void:
	if path.is_empty():
		return
	var data := {
		"version": DATA_VERSION,
		"site_shifts": _keys_to_text(site_shifts),
		"site_surveys": _keys_to_text(site_surveys),
		"threat_sightings": _keys_to_text(threat_sightings),
		"contracts_completed": contracts_completed,
		"hard_contracts_completed": hard_contracts_completed,
		"mark": mark,
	}
	# Write beside the file first so a crash mid-write cannot corrupt the logbook.
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save profile: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var error := DirAccess.rename_absolute(temp, path)
	if error != OK:
		push_warning("Could not save profile: %s" % error_string(error))


func reset() -> void:
	recovered = false
	backup_path = ""
	site_shifts = {}
	site_surveys = {}
	threat_sightings = {}
	contracts_completed = 0
	hard_contracts_completed = 0
	mark = Mark.NONE
	_recorded_contracts.clear()


func record_shift(site: int) -> void:
	site_shifts[site] = site_shifts.get(site, 0) + 1
	_store()


func record_survey(site: int) -> void:
	site_surveys[site] = site_surveys.get(site, 0) + 1
	_store()


func record_sighting(threat: Threat) -> void:
	threat_sightings[threat] = threat_sightings.get(threat, 0) + 1
	_store()


## `token` names one contract of one session, so reopening its results never counts twice.
func record_contract(token: String, hard: bool) -> bool:
	if _recorded_contracts.has(token):
		return false
	_recorded_contracts[token] = true
	contracts_completed += 1
	if hard:
		hard_contracts_completed += 1
	_store()
	return true


func has_seen(threat: Threat) -> bool:
	return threat_sightings.get(threat, 0) > 0


func sites_worked() -> int:
	return site_shifts.size()


func survey_total() -> int:
	var total := 0
	for count: int in site_surveys.values():
		total += count
	return total


func can_start_hard_contract() -> bool:
	return contracts_completed > 0


func is_mark_unlocked(candidate: Mark) -> bool:
	match candidate:
		Mark.CONTRACTOR:
			return contracts_completed > 0
		Mark.SURVEYOR:
			return survey_total() >= SURVEYOR_REPORTS
		Mark.FIELD_GUIDE:
			return threat_sightings.size() >= Threat.size()
		Mark.ALL_SITES:
			return sites_worked() >= ShiftSites.TITLES.size()
		Mark.HARD_CONTRACT:
			return hard_contracts_completed > 0
	return true


func choose_mark(candidate: Mark) -> void:
	if is_mark_unlocked(candidate):
		mark = candidate
		_store()


## The mark this player shows to the crew; a locked one falls back to none.
func worn_mark() -> Mark:
	return mark if is_mark_unlocked(mark) else Mark.NONE


static func mark_color(index: int) -> Color:
	return MARK_COLORS[clampi(index, 0, MARK_COLORS.size() - 1)]


func _store() -> void:
	save()
	changed.emit()


func _read(data: Dictionary) -> void:
	site_shifts = _counts(data.get("site_shifts"), ShiftSites.TITLES.size())
	site_surveys = _counts(data.get("site_surveys"), ShiftSites.TITLES.size())
	threat_sightings = _counts(data.get("threat_sightings"), Threat.size())
	contracts_completed = _count(data.get("contracts_completed"))
	hard_contracts_completed = mini(_count(data.get("hard_contracts_completed")), contracts_completed)
	var saved_mark := _count(data.get("mark"))
	mark = saved_mark as Mark if saved_mark < Mark.size() else Mark.NONE


## Keeps the unreadable file beside the new one, so nothing the player earned is deleted.
func _recover() -> void:
	backup_path = "%s.broken-%d" % [path, int(Time.get_unix_time_from_system())]
	var error := DirAccess.rename_absolute(path, backup_path)
	if error != OK:
		push_warning("Could not back up the unreadable profile: %s" % error_string(error))
		backup_path = ""
	recovered = true
	save()


func _counts(value: Variant, limit: int) -> Dictionary[int, int]:
	var result: Dictionary[int, int] = {}
	if not value is Dictionary:
		return result
	var source: Dictionary = value
	for key: Variant in source:
		var text := str(key)
		var count := _count(source[key])
		if text.is_valid_int() and int(text) >= 0 and int(text) < limit and count > 0:
			result[int(text)] = count
	return result


func _count(value: Variant) -> int:
	if value is float or value is int:
		var number: float = value
		return maxi(int(number), 0)
	return 0


func _keys_to_text(counts: Dictionary[int, int]) -> Dictionary:
	var result := {}
	for key: int in counts:
		result[str(key)] = counts[key]
	return result


func _is_test_run() -> bool:
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/"):
			return true
	return false
