class_name Hud
extends CanvasLayer
## In-game overlay: crosshair, prompts, held item, round clock and quota,
## pause screen (settings, leave) and the end-of-round results.

## Host only: the host pressed "Play again".
signal play_again_requested

const SECONDS_PER_MINUTE: int = 60
## Seconds left at which the clock beeps; it also beeps every second below FINAL_BEEP_SEC.
const WARNING_BEEP_SECONDS: Array[int] = [60, 30]
const FINAL_BEEP_SEC: int = 10
const MALLET_FEEDBACK_SEC: float = 1.2
const RESULTS_WIDTH: float = 460.0
## The site sheet lays one card per final site side by side.
const SITE_SHEET_WIDTH: float = 1240.0
const RESULTS_SPACING: int = 14
## Tighter rows keep the sheet and the shop on a 720p screen.
const SITE_SHEET_SPACING: int = 8

var _held_item: Item = null
var _round: RoundManager = null
var _shown_seconds: int = -1
var _shown_battery: int = -1
var _spectate_target: Player = null
var _last_beep_second: int = -1
var _player: Player = null
var _trip_label: Label
var _notice_label: Label
var _warning_label: Label
var _progress: ProgressBar
var _fade: ColorRect
var _notice_left: float = 0.0
var _dispatch: ShiftDispatch
var _dispatch_label: Label
var _dispatch_sound: AudioStreamPlayer
var _dispatch_action: int
var _dispatch_zone: int
var _dispatch_sender: String
var _dispatch_expires_at: float = 0.0
var _survey: ShiftSurvey
var _survey_label: Label
var _survey_expires_at: float = -1.0
var _pump_water: PumpWaterCycle
var _pump_report: PumpRouteReport
var _last_driver: int = 0
var _quota_reached: bool = false
var _pending_driver_notice: bool = false
var _mallet_feedback: Tween
var _site_sheet: SiteSheet

@onready var _prompt_label: Label = %PromptLabel
@onready var _held_label: Label = %HeldLabel
@onready var _mallet_result: Label = %MalletResult
@onready var _time_label: Label = %TimeLabel
@onready var _quota_label: Label = %QuotaLabel
@onready var _contract_label: Label = %ContractLabel
@onready var _supplies_label: Label = %SuppliesLabel
@onready var _battery_label: Label = %BatteryLabel
@onready var _work_order_label: Label = %WorkOrderLabel
@onready var _pump_label: Label = %PumpLabel
@onready var _death_panel: Control = %DeathPanel
@onready var _spectate_label: Label = %SpectateLabel
@onready var _pause_panel: Control = %PausePanel
@onready var _paused_label: Label = %PausedLabel
@onready var _settings_button: Button = %SettingsButton
@onready var _leave_button: Button = %LeaveButton
@onready var _settings_panel: SettingsPanel = %SettingsPanel
@onready var _results_panel: Control = %ResultsPanel
@onready var _result_title: Label = %ResultTitle
@onready var _result_reason: Label = %ResultReason
@onready var _result_detail: Label = %ResultDetail
@onready var _pump_results: Label = %PumpResults
@onready var _supply_shop: VBoxContainer = %SupplyShop
@onready var _shop_title: Label = %ShopTitle
@onready var _order_wedge_button: Button = %OrderWedgeButton
@onready var _order_light_button: Button = %OrderLightButton
@onready var _order_mallet_button: Button = %OrderMalletButton
@onready var _order_flashlight_button: Button = %OrderFlashlightButton
@onready var _order_reflector_button: Button = %OrderReflectorButton
@onready var _play_again_button: Button = %PlayAgainButton
@onready var _result_waiting_label: Label = %ResultWaitingLabel
@onready var _result_leave_button: Button = %ResultLeaveButton
@onready var _sting_sound: AudioStreamPlayer = %StingSound
@onready var _beep_sound: AudioStreamPlayer = %BeepSound


func _ready() -> void:
	_prompt_label.text = ""
	_time_label.text = ""
	_quota_label.text = ""
	_results_panel.visible = false
	_death_panel.visible = false
	_paused_label.visible = Net.is_solo
	_sting_sound.stream = Sfx.death_sting()
	_beep_sound.stream = Sfx.beep()
	Settings.locale_changed.connect(_on_locale_changed)
	_settings_button.pressed.connect(_settings_panel.open)
	_leave_button.pressed.connect(_on_leave_pressed)
	_result_leave_button.pressed.connect(_on_leave_pressed)
	_play_again_button.pressed.connect(_on_play_again_pressed)
	var buttons := _supply_buttons()
	for supply: int in buttons:
		buttons[supply].pressed.connect(Net.order_supply.bind(supply))
	Net.contract_changed.connect(_on_contract_changed)
	Net.roster_changed.connect(_on_contract_changed)
	Net.site_offer_changed.connect(_on_contract_changed)
	_site_sheet = SiteSheet.new()
	_site_sheet.name = "SiteSheet"
	_site_sheet.visible = false
	_supply_shop.add_sibling(_site_sheet)
	_supply_shop.get_parent().move_child(_site_sheet, _supply_shop.get_index())
	_refresh_held()
	_create_trip_ui()


func _process(delta: float) -> void:
	# Esc frees the mouse; that is when the pause buttons are reachable.
	var menu_open := Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _results_panel.visible
	_pause_panel.visible = menu_open and not _settings_panel.visible
	# Only solo can freeze the world; online the others keep playing.
	if Net.is_solo and get_tree().paused != menu_open:
		get_tree().paused = menu_open
	_refresh_time()
	_refresh_trip(delta)
	_refresh_dispatch()
	_refresh_survey()
	_refresh_pump()
	_refresh_flashlight()


func bind_player(player: Player) -> void:
	_player = player
	player.interact_prompt_changed.connect(_on_interact_prompt_changed)
	player.held_item_changed.connect(_on_held_item_changed)


func bind_dispatch(dispatch: ShiftDispatch) -> void:
	_dispatch = dispatch
	dispatch.ping_received.connect(_on_dispatch_ping)


func bind_survey(survey: ShiftSurvey) -> void:
	_survey = survey
	survey.report_received.connect(_on_survey_report)


func bind_pump_water(water: PumpWaterCycle) -> void:
	_pump_water = water
	_refresh_pump()


func bind_pump_report(report: PumpRouteReport) -> void:
	_pump_report = report
	report.summary_received.connect(_refresh_pump_results)
	_refresh_pump_results()


func show_mallet_result(hits: int, required_hits: int) -> void:
	if _mallet_feedback != null:
		_mallet_feedback.kill()
	var key := "HUD_MALLET_MISS"
	if required_hits > 0:
		key = "HUD_MALLET_DOWN" if hits >= required_hits else "HUD_MALLET_HIT"
	_mallet_result.text = tr(key).format({"hits": hits, "total": required_hits})
	_mallet_result.show()
	_mallet_feedback = create_tween()
	_mallet_feedback.tween_interval(MALLET_FEEDBACK_SEC)
	_mallet_feedback.tween_callback(_mallet_result.hide)


func _refresh_pump() -> void:
	if _pump_water == null or _round == null:
		return
	_pump_label.visible = _round.is_playing() and not _death_panel.visible
	if _pump_label.visible:
		var text := _pump_water.status_text()
		if _pump_label.text != text:
			_pump_label.text = text
			_pump_label.modulate = PumpWaterCycle.TONES[_pump_water.phase]


func _on_dispatch_ping(action: int, zone: int, sender: int, expires_at: float) -> void:
	_dispatch_action = action
	_dispatch_zone = zone
	_dispatch_sender = Net.players.get(sender, "")
	_dispatch_expires_at = expires_at
	_dispatch_sound.pitch_scale = [1.1, 1.35, 0.8][action - ShiftDispatch.Action.RALLY]
	_dispatch_sound.play()
	_refresh_dispatch()


func _refresh_dispatch() -> void:
	var active := (_dispatch != null and _round != null and _round.is_playing()
		and _dispatch.elapsed() < _dispatch_expires_at)
	_dispatch_label.visible = active
	if active:
		_dispatch_label.text = tr("HUD_DISPATCH_PING").format({
			"action": tr(ShiftDispatch.ACTION_KEYS[_dispatch_action]),
			"zone": tr(_dispatch.zone_key(_dispatch_zone)), "sender": _dispatch_sender,
		})


func _on_survey_report(post: int, sender: int) -> void:
	_survey_label.text = tr("HUD_SURVEY_REPORT").format({
		"number": "%02d" % (Net.get_crew_slot(sender) + 1), "sender": Net.players.get(sender, ""),
		"zone": tr(_survey.zone_key(post)),
	})
	_survey_expires_at = _survey.elapsed() + GameConfig.SURVEY_NOTICE_SEC
	_dispatch_sound.pitch_scale = 1.6
	_dispatch_sound.play()
	_refresh_survey()


func _refresh_survey() -> void:
	_survey_label.visible = (_survey != null and _round != null and _round.is_playing()
		and _survey.elapsed() < _survey_expires_at)


func bind_round(round_manager: RoundManager) -> void:
	_round = round_manager
	_round.collected_changed.connect(_on_collected_changed)
	_round.round_started.connect(func(_duration: float, _quota: int) -> void: _refresh_quota())
	_round.round_ended.connect(_on_round_ended)
	_round.work_order_fulfilled.connect(_refresh_work_order)
	_refresh_quota()
	if _round.phase == RoundManager.Phase.ENDED:
		_show_results()


func play_death_sting() -> void:
	_sting_sound.play()


## Shown once this peer's player died.
func bind_spectator(spectator: Spectator) -> void:
	_death_panel.visible = true
	_supplies_label.text = ""
	_prompt_label.text = ""
	spectator.target_changed.connect(_on_spectate_target_changed)
	_on_spectate_target_changed(spectator.get_target())


func _on_interact_prompt_changed(text: String) -> void:
	_prompt_label.text = text


func _on_held_item_changed(item: Item) -> void:
	if is_instance_valid(_held_item):
		_held_item.work_order_status_changed.disconnect(_refresh_held)
	_held_item = item
	if is_instance_valid(_held_item):
		_held_item.work_order_status_changed.connect(_refresh_held)
	_refresh_held()


func _on_collected_changed(_collected: int, _quota: int) -> void:
	_refresh_quota()
	if _round.quota > 0 and _round.collected >= _round.quota and not _quota_reached:
		_quota_reached = true
		var notice_key := "HUD_EARLY_DEPARTURE_READY" if Net.contract.is_active() else "HUD_QUOTA_REACHED"
		if _notice_left > 0.0:
			_notice_label.text += "\n" + tr(notice_key)
		else:
			_notice_label.text = tr(notice_key)
		_notice_left = GameConfig.TRIP_NOTICE_SEC
		_beep_sound.stream = Sfx.quota_reached()
		_beep_sound.play()


func _on_round_ended(_success: bool, _collected: int, _quota: int) -> void:
	_refresh_quota()
	_show_results()


func _on_locale_changed(_locale: String) -> void:
	_refresh_held()
	_refresh_spectate()
	_refresh_quota()
	_shown_seconds = -1
	_shown_battery = -1
	if _results_panel.visible:
		_show_results()


func _on_contract_changed() -> void:
	_refresh_quota()
	if _results_panel.visible:
		_show_results()


func _on_play_again_pressed() -> void:
	_play_again_button.disabled = true
	_site_sheet.lock()
	var buttons := _supply_buttons()
	for supply: int in buttons:
		buttons[supply].disabled = true
	play_again_requested.emit()


func _on_leave_pressed() -> void:
	Net.return_to_menu()


func _show_results() -> void:
	_settings_panel.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_results_panel.visible = true
	var contract := Net.contract
	var contract_active := contract.is_active()
	_result_title.text = tr("ROUND_SUCCESS" if _round.success else "ROUND_FAILED")
	_result_reason.text = tr(_round.get_end_reason_key())
	_result_detail.text = tr("ROUND_COLLECTED").format({"collected": _round.collected, "quota": _round.quota})
	if contract_active and not Net.is_practice():
		_show_shift_account(contract)
	if contract_active:
		if _round.end_reason != RoundManager.EndReason.CREW_SHORT:
			_result_detail.text += "\n" + _work_order_result(contract)
	_result_detail.text += "\n" + tr("ROUND_SURVIVORS").format({"count": _round.survivors})
	if not _round.left_names.is_empty():
		_result_detail.text += "\n" + tr("ROUND_LEFT_BEHIND").format({"names": ", ".join(_round.left_names)})
	_refresh_pump_results()
	var is_host := multiplayer.is_server()
	var may_continue := not contract_active or Net.has_shift_crew()
	_play_again_button.visible = is_host and may_continue
	var next_key := "UI_PLAY_AGAIN"
	if Net.is_practice():
		next_key = "UI_REPLAY_PRACTICE"
	elif contract_active:
		next_key = "UI_NEW_CONTRACT" if contract.is_final_shift() else "UI_NEXT_SHIFT"
	_play_again_button.text = next_key
	_result_waiting_label.visible = (not may_continue or not is_host) and _round.end_reason != RoundManager.EndReason.CREW_SHORT
	_result_waiting_label.text = "ROUND_WAITING_FOR_HOST" if may_continue else "ROUND_REASON_CREW_SHORT"
	_supply_shop.visible = contract_active and may_continue and contract.settled and not contract.is_final_shift()
	if _supply_shop.visible:
		_refresh_shop(contract)
	_site_sheet.visible = may_continue and Net.offers_site_choice()
	if _site_sheet.visible:
		_site_sheet.refresh()
	var column := _supply_shop.get_parent() as Control
	column.custom_minimum_size.x = SITE_SHEET_WIDTH if _site_sheet.visible else RESULTS_WIDTH
	column.add_theme_constant_override(&"separation", SITE_SHEET_SPACING if _site_sheet.visible else RESULTS_SPACING)


func _refresh_pump_results() -> void:
	_pump_results.text = _pump_report.get_summary_text() if _pump_report != null and _results_panel.visible else ""
	_pump_results.visible = not _pump_results.text.is_empty()


func _show_shift_account(contract: ShiftContract) -> void:
	var title_key := "ROUND_SHIFT_DONE"
	if _round.end_reason == RoundManager.EndReason.CREW_SHORT:
		title_key = "ROUND_CONTRACT_INTERRUPTED"
	elif contract.is_final_shift():
		title_key = "ROUND_CONTRACT_MET" if contract.banked >= contract.target else "ROUND_CONTRACT_MISSED"
	_result_title.text = tr(title_key)
	_result_detail.text = tr("ROUND_SHIFT_ACCOUNT").format({
		"shift": contract.shift, "total": contract.shift_count, "amount": contract.last_credited,
	})
	_result_detail.text += "\n" + _contract_totals(contract)


func _work_order_result(contract: ShiftContract) -> String:
	if contract.last_work_order_reward > 0:
		if Net.is_practice():
			return tr("ROUND_PRACTICE_JOB_DONE")
		return tr("ROUND_WORK_ORDER_REWARD").format({"reward": contract.last_work_order_reward})
	return tr("ROUND_WORK_ORDER_LOST" if _round.work_order_completed else "ROUND_WORK_ORDER_SKIPPED")


func _supply_buttons() -> Dictionary[int, Button]:
	return {
		ShiftContract.Supply.WEDGE: _order_wedge_button,
		ShiftContract.Supply.WORK_LIGHT: _order_light_button,
		ShiftContract.Supply.MALLET: _order_mallet_button,
		ShiftContract.Supply.LONG_FLASHLIGHT: _order_flashlight_button,
		ShiftContract.Supply.REFLECTOR: _order_reflector_button,
	}


func _refresh_shop(contract: ShiftContract) -> void:
	_shop_title.text = tr("ROUND_SUPPLY_SHOP").format({"shift": contract.shift + 1})
	var buttons := _supply_buttons()
	for supply: int in buttons:
		var entry := ShiftContract.CATALOG[supply]
		var name_key: String = entry["name"]
		var button := buttons[supply]
		button.text = tr("ROUND_SUPPLY_ORDER").format({
			"item": tr(name_key), "price": entry["price"],
			"quantity": contract.ordered_count(supply), "limit": entry["limit"],
		})
		button.disabled = not Net.can_order_supply(supply)


func _refresh_held() -> void:
	if not is_instance_valid(_held_item):
		_held_label.text = ""
		return
	if _held_item.data.melee:
		_held_label.text = tr("HUD_MALLET_CONTROL")
		return
	if not _held_item.data.is_loot():
		var control := "HUD_LONG_FLASHLIGHT_CONTROL" if _held_item.data.supply == ShiftContract.Supply.LONG_FLASHLIGHT else "HUD_REFLECTOR_CONTROL"
		_held_label.text = tr(control)
		return
	var key := "HUD_CARRYING_BULKY" if _held_item.data.bulky else "HUD_HOLDING"
	_held_label.text = tr(key).format({
		"item": tr(_held_item.data.name_key),
		"value": _held_item.data.value,
	})
	if _held_item.work_order_target and _round != null and not _round.work_order_completed:
		var status := "WORLD_WORK_ORDER_READY" if _held_item.work_order_verified else "WORLD_WORK_ORDER_TAG"
		_held_label.text += "\n" + tr(status)


func _refresh_quota() -> void:
	_contract_label.text = ""
	_supplies_label.text = ""
	_refresh_work_order()
	if _round == null or _round.phase == RoundManager.Phase.WAITING:
		_quota_label.text = ""
		return
	var contract := Net.contract
	var quota_key := "HUD_EARLY_DEPARTURE" if contract.is_active() else "HUD_QUOTA"
	_quota_label.text = tr(quota_key).format({"current": _round.collected, "target": _round.quota})
	if contract.is_active():
		var shift_text := tr("HUD_SHIFT").format({"shift": contract.shift, "total": contract.shift_count})
		if contract.hard:
			shift_text += " · " + tr("HUD_HARD_CONTRACT")
		_contract_label.text = tr("UI_MODE_PRACTICE") if Net.is_practice() else shift_text
		_contract_label.text += " · " + tr(ShiftSites.TITLES[Net.level_id])
		if not Net.is_practice():
			_contract_label.text += "\n" + _contract_totals(contract)
		if _round.phase == RoundManager.Phase.ARRIVING:
			_contract_label.text += "\n" + tr(ShiftSites.BRIEFS[Net.level_id])
			var variant_key := ShiftSites.variant_key(Net.level_id, ShiftSites.variant_from(Net.level_id, Net.layout_modules))
			if not variant_key.is_empty():
				_contract_label.text += "\n" + tr("HUD_SITE_VARIANT").format({"variant": tr(variant_key)})
		if not _death_panel.visible:
			_refresh_supplies(contract)


func _refresh_work_order() -> void:
	_refresh_held()
	_work_order_label.visible = (_round != null and Net.contract.is_active()
		and _round.phase in [RoundManager.Phase.ARRIVING, RoundManager.Phase.PLAYING]
		and not _death_panel.visible)
	if not _work_order_label.visible:
		return
	if _round.work_order_completed:
		_work_order_label.text = tr("HUD_PRACTICE_JOB_LOADED" if Net.is_practice() else "HUD_WORK_ORDER_LOADED")
	else:
		_work_order_label.text = tr("HUD_WORK_ORDER_BRIEF").format({
			"reward": GameConfig.WORK_ORDER_REWARD,
		})
		if Net.is_practice():
			_work_order_label.text = tr("HUD_PRACTICE_JOB")
		_work_order_label.text += "\n" + tr(ShiftWorkOrder.BRIEF_KEYS[Net.level_id])


func _contract_totals(contract: ShiftContract) -> String:
	return tr("HUD_CONTRACT_TOTAL").format({
		"banked": contract.banked, "target": contract.target, "credits": contract.credits,
	})


func _refresh_supplies(contract: ShiftContract) -> void:
	var hints: Array[String] = []
	if contract.has_supply(ShiftContract.Supply.WEDGE):
		hints.append(tr("HUD_USE_WEDGE"))
	if contract.has_supply(ShiftContract.Supply.WORK_LIGHT):
		hints.append(tr("HUD_PLACE_WORK_LIGHT"))
	if _round.phase == RoundManager.Phase.ARRIVING and not contract.available.is_empty():
		hints.append(tr("HUD_SUPPLY_DELIVERY"))
	_supplies_label.text = "\n".join(hints)


func _refresh_flashlight() -> void:
	var seconds := -1
	if is_instance_valid(_player) and not _player.is_dead and _round != null and _round.is_playing():
		seconds = _player.long_flashlight_seconds
	if seconds == _shown_battery:
		return
	_shown_battery = seconds
	_battery_label.visible = seconds >= 0
	_battery_label.text = tr("HUD_LONG_FLASHLIGHT_BATTERY").format({"seconds": seconds}) if seconds > 0 else tr("HUD_LONG_FLASHLIGHT_EMPTY")


func _refresh_time() -> void:
	if _round == null or _round.phase == RoundManager.Phase.WAITING:
		return
	var seconds := ceili(_round.time_left)
	if seconds == _shown_seconds:
		return
	_shown_seconds = seconds
	_maybe_beep(seconds)
	@warning_ignore("integer_division")
	var clock := "%d:%02d" % [seconds / SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE]
	_time_label.text = tr("HUD_TIME_LEFT").format({"time": clock})


func _on_spectate_target_changed(target: Player) -> void:
	_spectate_target = target
	_refresh_spectate()


func _refresh_spectate() -> void:
	if not is_instance_valid(_spectate_target):
		_spectate_label.text = ""
		return
	var target_name: String = Net.players.get(_spectate_target.get_peer_id(), "")
	_spectate_label.text = tr("HUD_SPECTATING").format({"name": target_name})


func _maybe_beep(seconds: int) -> void:
	if not _round.is_playing() or seconds == _last_beep_second or seconds <= 0:
		return
	if seconds in WARNING_BEEP_SECONDS or seconds <= FINAL_BEEP_SEC:
		_last_beep_second = seconds
		_beep_sound.stream = Sfx.beep()
		_beep_sound.play()


func _create_trip_ui() -> void:
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER_TOP)
	column.offset_left = -300.0
	column.offset_right = 300.0
	column.offset_top = 80.0
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Root.add_child(column)
	_notice_label = Label.new()
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.add_theme_font_size_override("font_size", 20)
	column.add_child(_notice_label)
	_trip_label = Label.new()
	_trip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trip_label.add_theme_font_size_override("font_size", 20)
	column.add_child(_trip_label)
	_warning_label = Label.new()
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_label.add_theme_font_size_override("font_size", 32)
	_warning_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.25))
	_warning_label.text = "HUD_DEPARTURE_WARNING"
	column.add_child(_warning_label)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 16.0
	_progress.max_value = GameConfig.DRIVER_HOLD_SEC
	_progress.show_percentage = false
	_progress.visible = false
	column.add_child(_progress)
	_dispatch_label = Label.new()
	_dispatch_label.visible = false
	_dispatch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dispatch_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dispatch_label.add_theme_font_size_override("font_size", 22)
	_dispatch_label.add_theme_color_override("font_color", Color("#efe1ac"))
	_dispatch_label.add_theme_color_override("font_outline_color", Color("#19272b"))
	_dispatch_label.add_theme_constant_override("outline_size", 8)
	column.add_child(_dispatch_label)
	_survey_label = Label.new()
	_survey_label.visible = false
	_survey_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_survey_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_survey_label.add_theme_font_size_override("font_size", 20)
	_survey_label.add_theme_color_override("font_color", Color("#a8e7bd"))
	_survey_label.add_theme_color_override("font_outline_color", Color("#19272b"))
	_survey_label.add_theme_constant_override("outline_size", 8)
	column.add_child(_survey_label)
	_dispatch_sound = AudioStreamPlayer.new()
	_dispatch_sound.stream = Sfx.beep()
	_dispatch_sound.volume_db = -8.0
	add_child(_dispatch_sound)
	_fade = ColorRect.new()
	_fade.color = Color.TRANSPARENT
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$Root.add_child(_fade)
	$Root.move_child(_fade, 0)


func _refresh_trip(delta: float) -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree() or _player.trip == null or _round == null:
		return
	var trip := _player.trip
	if not is_instance_valid(trip.van) or not trip.van.is_inside_tree():
		return
	var local_id := _player.get_peer_id()
	if trip.driver_id != _last_driver:
		_last_driver = trip.driver_id
		if trip.driver_id == local_id:
			_pending_driver_notice = true
		else:
			_pending_driver_notice = false
	_notice_left = maxf(_notice_left - delta, 0.0)
	if _pending_driver_notice:
		_pending_driver_notice = false
		if _notice_left > 0.0:
			_notice_label.text += "\n" + tr("HUD_YOU_ARE_DRIVER")
		else:
			_notice_label.text = tr("HUD_YOU_ARE_DRIVER")
		_notice_left = GameConfig.TRIP_NOTICE_SEC
	_notice_label.visible = _notice_left > 0.0
	var lines: Array[String] = []
	var seated := _player.seat_index >= 0
	# Once the truck is about to leave only the warning and the countdown matter.
	var leaving_soon := trip.hold_elapsed >= 0.0 or trip.countdown >= 0.0
	var nearby := trip.van.distance_to(_player.global_position) <= GameConfig.INTERACT_MAX_DISTANCE
	if leaving_soon:
		pass
	elif seated and (_round.is_playing() or (_round.phase == RoundManager.Phase.ARRIVING and trip.arrival_elapsed >= GameConfig.ARRIVAL_SEC)):
		lines.append(tr("HUD_DISEMBARK"))
		if trip.driver_id == local_id:
			lines.append(tr("HUD_DRIVER_HINT"))
	elif nearby and _round.is_playing():
		lines.append(tr("HUD_BOARD"))
	if not leaving_soon and (nearby or seated) and trip.driver_id != 0 and trip.driver_id != local_id:
		lines.append(tr("HUD_DRIVER_NAME").format({"name": Net.players.get(trip.driver_id, "")}))
	if not leaving_soon and seated and _round.is_playing() and _round.collected < _round.quota:
		var missing_key := "HUD_EARLY_DEPARTURE_MISSING" if Net.contract.is_active() else "HUD_QUOTA_MISSING"
		lines.append(tr(missing_key).format({"missing": _round.quota - _round.collected}))
	if trip.countdown >= 0.0:
		lines.append(tr("HUD_DEPARTURE_COUNTDOWN").format({"seconds": ceili(trip.countdown)}))
	_warning_label.visible = trip.hold_elapsed >= 0.0 and _round.is_playing()
	_progress.visible = _warning_label.visible
	_progress.value = maxf(trip.hold_elapsed, 0.0)
	_trip_label.text = "\n".join(lines)
	if _round.phase == RoundManager.Phase.DEPARTING:
		_fade.color = Color(0.0, 0.0, 0.0, minf(_fade.color.a + delta / GameConfig.DEPARTURE_SEC, 1.0))


# While a solo game is paused the player node gets no input, so the HUD
# (which always runs) handles the click that resumes it.
func _unhandled_input(event: InputEvent) -> void:
	if not get_tree().paused or _settings_panel.visible or not is_instance_valid(_player):
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_player.capture_mouse()
		get_viewport().set_input_as_handled()
