class_name GameConfig
extends RefCounted
## Fixed game rules shared by every system. Change numbers only here.

## Hard design rule: an online match always has 2 to 4 players, host included.
## Solo mode is separate and fully offline (Net.start_solo); it never relaxes this.
const MIN_PLAYERS: int = 2
const MAX_PLAYERS: int = 4

const DEFAULT_PORT: int = 7777
const LEVEL_LOAD_TIMEOUT_SEC: float = 35.0

## Players must run the same build: the host refuses a different version.
## Bump this every time a new build is shared with friends.
const GAME_VERSION: String = "0.23.2"

## How far (m, from the player's feet) the host accepts a door or item request.
## Longer than the interact ray to absorb network lag.
const INTERACT_MAX_DISTANCE: float = 3.5

## Round rules.
const ROUND_DURATION_SEC: float = 300.0
const ARRIVAL_SEC: float = 8.0
const AUTO_DISEMBARK_SEC: float = 5.0
const DEPARTURE_COUNTDOWN_SEC: float = 5.0
const DEPARTURE_SEC: float = 8.0
const DRIVER_HOLD_SEC: float = 3.0
const TRUCK_SEAT_HEIGHT: float = 2.3
const TRUCK_SEAT_SPACING: float = 0.65
const TRUCK_OUTSIDE_DISTANCE: float = 8.0
const GATE_MOVE_SEC: float = 1.0
const TRIP_NOTICE_SEC: float = 5.0
const DISPATCH_LIGHT_SEC: float = 12.0
const DISPATCH_COOLDOWN_SEC: float = 20.0
const DISPATCH_PING_SEC: float = 5.0
const DISPATCH_PING_INTERVAL_SEC: float = 2.0
const DISPATCH_ZONE_INTERVAL_SEC: float = 0.35
## One survey report per worker per interval, so a held key cannot flood the crew.
const SURVEY_REPORT_INTERVAL_SEC: float = 3.0
## How long the HUD keeps a survey report on screen.
const SURVEY_NOTICE_SEC: float = 5.0
## Share of the spawned loot value the team must bring back to the van.
const QUOTA_RATIO: float = 0.5
## Quotas are rounded to this step so they read nicely.
const QUOTA_STEP: int = 10

const CONTRACT_SHIFTS: int = 3
const CONTRACT_QUOTA_MULTIPLIER: int = 2
const CONTRACT_STARTING_CREDITS: int = 30
const WORK_ORDER_REWARD: int = 15
## Hard contract (unlocked after a completed contract): a bigger target, less money.
const HARD_CONTRACT_QUOTA_SCALE: float = 1.25
const HARD_CONTRACT_STARTING_CREDITS: int = 10
## A threat counts as seen in the logbook within this range (m) and in plain view.
const SIGHTING_RANGE: float = 14.0
const SIGHTING_INTERVAL_SEC: float = 0.4
const WEDGE_PRICE: int = 20
const WEDGE_DURATION_SEC: float = 30.0
const WORK_LIGHT_PRICE: int = 30
const MALLET_PRICE: int = 40
const LONG_FLASHLIGHT_PRICE: int = 35
const REFLECTOR_PRICE: int = 10
const LONG_FLASHLIGHT_RANGE: float = 32.0
const LONG_FLASHLIGHT_ANGLE: float = 14.0
const LONG_FLASHLIGHT_BATTERY_SEC: float = 60.0
const MALLET_REACH: float = 2.10
const MALLET_SWING_INTERVAL: float = 0.72
const MALLET_STAGGER: float = 0.30
const MIN_THREAT_HITS: int = 3
const WORK_LIGHT_DURATION_SEC: float = 60.0

## Floor listener (scrap yard): asleep at first, then hunts noise on metal floor.
const LISTENER_WAKE_DELAY_SEC: float = 25.0
const SOLO_LISTENER_WAKE_DELAY_SEC: float = 40.0
## Running faster than this (m/s, horizontal) on metal floor makes noise.
const LISTENER_RUN_SPEED: float = 4.6
const LISTENER_HITS: int = 4
## Scrap yard variant 1: the listener wakes after this share of the usual delay.
const LISTENER_EARLY_WAKE_SCALE: float = 0.4

## Lamp moth (substation): sleeps under the ceiling, then dives at lit flashlights.
const MOTH_WAKE_DELAY_SEC: float = 25.0
const SOLO_MOTH_WAKE_DELAY_SEC: float = 40.0
## A switched-on flashlight this close (m) with a clear line draws it.
const MOTH_NOTICE_RANGE: float = 11.0
## A placed work light this close (m) pulls it away from every flashlight.
const MOTH_LURE_RANGE: float = 18.0
const MOTH_TELL_SEC: float = 1.2
const SOLO_MOTH_TELL_SEC: float = 1.8
const MOTH_HITS: int = 3

## Rail hanger (cold storage): rides the ceiling hook rail, sees only upright workers.
const HANGER_WAKE_DELAY_SEC: float = 20.0
const SOLO_HANGER_WAKE_DELAY_SEC: float = 35.0
## An upright worker this close (m) and this close to the rail (m) can be seen.
const HANGER_NOTICE_RANGE: float = 10.0
const HANGER_RAIL_REACH: float = 1.8
const HANGER_TELL_SEC: float = 1.0
const SOLO_HANGER_TELL_SEC: float = 1.6
const HANGER_HITS: int = 3

const TROLLEY_TRIPS_TO_CHARGE: int = 3
const TROLLEY_WARNING_SEC: float = 1.6
const TROLLEY_CHARGE_SEC: float = 1.2
const TROLLEY_RETURN_SEC: float = 2.8
const SOLO_TROLLEY_BYPASS_SEC: float = 10.0

## The first mannequin stays still this long after a round starts, so players can get inside.
const MONSTER_WAKE_DELAY_SEC: float = 20.0
## Mannequins per match, indexed by player count. One mannequin is easy for a
## group because a single watcher freezes it, so bigger groups face more.
const MANNEQUINS_BY_PLAYERS: Array[int] = [1, 1, 2, 2, 3]
## Wake time of each mannequin (in spawn order), so pressure builds through the round.
const MANNEQUIN_WAKE_DELAYS_SEC: Array[float] = [20.0, 50.0, 80.0]

## Solo mode tuning: one person must both watch the mannequin and carry loot.
const SOLO_QUOTA_RATIO: float = 0.35
const SOLO_MONSTER_SPEED_SCALE: float = 0.75
const SOLO_MONSTER_WAKE_DELAY_SEC: float = 30.0

const DEFAULT_LOCALE: String = "en"
const SUPPORTED_LOCALES: PackedStringArray = ["en", "vi"]

## Physics layer bits (see layer_names in project.godot). The mannequin only
## collides with the world: it opens doors instead and walks through loot.
const LAYER_WORLD: int = 1
const LAYER_DOORS: int = 2
const LAYER_ITEMS: int = 4

## Opt-in for playtest metric files in a release build (they are always on in debug).
const PLAYTEST_METRICS_ARG: String = "--playtest-metrics"


static func mannequin_count(players: int) -> int:
	return MANNEQUINS_BY_PLAYERS[clampi(players, 0, MANNEQUINS_BY_PLAYERS.size() - 1)]


## Wake delay for the mannequin spawned at `index` (solo uses its own, longer delay).
static func mannequin_wake_delay(index: int, solo: bool) -> float:
	if solo:
		return SOLO_MONSTER_WAKE_DELAY_SEC
	return MANNEQUIN_WAKE_DELAYS_SEC[clampi(index, 0, MANNEQUIN_WAKE_DELAYS_SEC.size() - 1)]


## Friends' release builds must not fill user:// with playtest logs every round.
static func records_playtest_metrics() -> bool:
	return OS.is_debug_build() or OS.get_cmdline_user_args().has(PLAYTEST_METRICS_ARG)
