extends Node
## Logbook storage: first launch, reading an old file, recovering a broken one,
## rewards counted once, and the hard contract rules.

const TEST_PATH: String = "user://profile_smoke.json"

var _failures: int = 0


func _ready() -> void:
	_remove(TEST_PATH)
	Profile.path = TEST_PATH
	_check_first_launch()
	_check_round_trip()
	_check_broken_files()
	_check_bad_fields()
	_check_hard_contract()
	_check_threat_entries()
	_remove(TEST_PATH)
	Profile.path = ""
	Profile.reset()
	print("PROFILE SMOKE: %s (%d failed)" % ["OK" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _check_first_launch() -> void:
	Profile.load_profile()
	_check(not Profile.recovered and Profile.contracts_completed == 0 and Profile.site_shifts.is_empty()
		and Profile.worn_mark() == Profile.Mark.NONE and not FileAccess.file_exists(TEST_PATH),
		"first launch starts an empty logbook without writing a file")
	_check(not Profile.can_start_hard_contract() and not Profile.is_mark_unlocked(Profile.Mark.CONTRACTOR),
		"hard contracts and marks start locked")


func _check_round_trip() -> void:
	Profile.record_shift(ShiftSites.Site.PUMP)
	Profile.record_survey(ShiftSites.Site.PUMP)
	Profile.record_sighting(Profile.Threat.FLOOR_LISTENER)
	_check(Profile.record_contract("session:1", false) and not Profile.record_contract("session:1", false)
		and Profile.contracts_completed == 1, "reopening a contract's results counts it once")
	Profile.choose_mark(Profile.Mark.HARD_CONTRACT)
	_check(Profile.mark == Profile.Mark.NONE, "a locked mark cannot be chosen")
	Profile.choose_mark(Profile.Mark.CONTRACTOR)
	Profile.load_profile()
	var shifts: int = Profile.site_shifts.get(ShiftSites.Site.PUMP, 0)
	var surveys: int = Profile.site_surveys.get(ShiftSites.Site.PUMP, 0)
	_check(FileAccess.file_exists(TEST_PATH) and shifts == 1 and surveys == 1 and Profile.has_seen(Profile.Threat.FLOOR_LISTENER)
		and Profile.contracts_completed == 1 and Profile.worn_mark() == Profile.Mark.CONTRACTOR,
		"an old logbook is read back with every record")
	_check(Profile.can_start_hard_contract() and not Profile.is_mark_unlocked(Profile.Mark.HARD_CONTRACT),
		"a completed contract opens hard contracts")
	Profile.record_contract("session:2", true)
	_check(Profile.hard_contracts_completed == 1 and Profile.is_mark_unlocked(Profile.Mark.HARD_CONTRACT),
		"a hard contract unlocks its mark")


func _check_broken_files() -> void:
	for text: String in ["{not json", "{\"version\": 99}", "[1, 2]"]:
		_write(TEST_PATH, text)
		Profile.load_profile()
		var kept := Profile.backup_path
		_check(Profile.recovered and Profile.contracts_completed == 0 and FileAccess.file_exists(kept)
			and FileAccess.get_file_as_string(kept) == text, "unreadable logbook %s is kept aside" % text.left(8))
		_remove(kept)
		Profile.load_profile()
		_check(not Profile.recovered, "the fresh logbook written after recovery reads cleanly")


func _check_bad_fields() -> void:
	_write(TEST_PATH, JSON.stringify({
		"version": 1, "site_shifts": {"0": "x", "9": 3, "2": 2}, "mark": 42, "contracts_completed": -3,
		"hard_contracts_completed": 5, "threat_sightings": [1],
	}))
	Profile.load_profile()
	var mill_shifts: int = Profile.site_shifts.get(2, 0)
	_check(not Profile.recovered and Profile.site_shifts.size() == 1 and mill_shifts == 2
		and Profile.mark == Profile.Mark.NONE and Profile.contracts_completed == 0
		and Profile.hard_contracts_completed == 0 and Profile.threat_sightings.is_empty(),
		"wrong fields fall back to defaults without losing the rest")


func _check_hard_contract() -> void:
	var contract := ShiftContract.new()
	contract.start(100, false, true)
	var step := float(GameConfig.QUOTA_STEP)
	var expected := int(ceilf(GameConfig.CONTRACT_QUOTA_MULTIPLIER * 100 * GameConfig.HARD_CONTRACT_QUOTA_SCALE / step) * step)
	_check(contract.hard and contract.target == expected
		and contract.credits == GameConfig.HARD_CONTRACT_STARTING_CREDITS, "a hard contract raises the target and cuts the money")
	contract.start(100, true, true)
	_check(not contract.hard, "practice is never a hard contract")
	contract.start(100)
	contract.settle(contract.target)
	_check(not contract.is_completed(), "the first shift does not complete a contract")


func _check_threat_entries() -> void:
	var listener := FloorListener.new()
	var crawler := PipeCrawler.new()
	var plain := Node.new()
	_check(ShiftRecorder.entry_for(listener) == Profile.Threat.FLOOR_LISTENER
		and ShiftRecorder.entry_for(crawler) == Profile.Threat.PIPE_CRAWLER and ShiftRecorder.entry_for(plain) == -1,
		"threats map to their logbook entries")
	listener.free()
	crawler.free()
	plain.free()


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  PASS  %s" % label)
	else:
		_failures += 1
		print("  FAIL  %s" % label)
