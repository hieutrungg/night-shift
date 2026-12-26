extends Node
## Headless test of solo mode, driven through the real menu entry point:
##   godot --headless --path . res://tests/solo_smoke.tscn
## Checks it stays offline, uses the solo tuning, pauses the world, ends when
## the player dies, restarts and returns to the menu.
## Headless Godot cannot capture the mouse, so the game sits on the pause
## screen; that is exactly what the pause checks need.

const MONSTER_SCENE: PackedScene = preload("res://features/monster/mannequin.tscn")
const MENU_SCENE_PATH: String = "res://ui/main_menu/main_menu.tscn"
const PAUSE_CHECK_FRAMES: int = 30
const LOAD_TIMEOUT_SEC: float = 15.0
const SHUTDOWN_FRAMES: int = 30
const COMBAT_POSITION: Vector3 = Vector3(15.3, 0.04, 24.6)

var _failures: int = 0


func _ready() -> void:
	if get_parent() != get_tree().root or get_tree().current_scene == self:
		_relaunch_at_root()
		return
	# Keep running while the solo game pauses the tree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var pump := "--pump" in OS.get_cmdline_user_args()
	var practice := "--practice" in OS.get_cmdline_user_args()
	var combat := "--combat" in OS.get_cmdline_user_args()
	var scrap := "--scrap" in OS.get_cmdline_user_args()
	var sites := "--sites" in OS.get_cmdline_user_args()
	var substation := "--substation" in OS.get_cmdline_user_args()
	var cold := "--cold" in OS.get_cmdline_user_args()
	if cold:
		await _run_cold_storage()
	elif substation:
		await _run_substation()
	elif sites:
		await _run_site_choice()
	elif scrap:
		await _run_scrap()
	elif combat:
		await _run_combat()
	elif practice:
		await _run_practice()
	elif pump:
		await _run_pump()
	else:
		await _run()
	var suite := "PUMP SOLO SMOKE" if pump else "SOLO SMOKE"
	if practice:
		suite = "PRACTICE SOLO SMOKE"
	elif combat:
		suite = "COMBAT SOLO SMOKE"
	elif scrap:
		suite = "SCRAP SOLO SMOKE"
	elif sites:
		suite = "SITE CHOICE SOLO SMOKE"
	if substation:
		suite = "SUBSTATION SOLO SMOKE"
	if cold:
		suite = "COLD STORAGE SOLO SMOKE"
	print("%s: %s (%d failed)" % [suite, "OK" if _failures == 0 else "FAILED", _failures])
	get_tree().unload_current_scene()
	for _frame in SHUTDOWN_FRAMES:
		await get_tree().process_frame
	get_tree().quit(0 if _failures == 0 else 1)


func _relaunch_at_root() -> void:
	var runner := Node.new()
	runner.name = "SoloSmokeRunner"
	runner.set_script(get_script())
	get_tree().root.add_child.call_deferred(runner)


func _run_combat() -> void:
	Net.start_solo("Mallet test")
	var office := await _wait_for_level(-1)
	if office == null:
		_check(false, "the first contract site loads")
		return
	_start_combat_round(office)
	_check(office.get_mallet() == null, "the first contract shift has no free weapon")
	office.get_round().add_collected(55)
	office.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
	var credits := Net.contract.credits
	var order_button := office._hud._order_mallet_button
	_check(order_button.is_visible_in_tree() and not order_button.disabled, "the end-of-shift store sells the mallet")
	order_button.pressed.emit()
	Net.order_supply(ShiftContract.Supply.MALLET)
	_check(Net.contract.has_ordered(ShiftContract.Supply.MALLET) and Net.contract.credits == credits - GameConfig.MALLET_PRICE,
		"the host debits a single purchase for repeated orders")
	var flashlight := ShiftContract.Supply.LONG_FLASHLIGHT
	office._hud._order_flashlight_button.pressed.emit()
	var flashlight_price: int = ShiftContract.CATALOG[flashlight]["price"]
	_check(Net.contract.ordered_count(flashlight) == 1 and office.get_supply_item(flashlight) == null
		and Net.contract.credits == credits - GameConfig.MALLET_PRICE - flashlight_price,
		"the shop charges once and queues the flashlight for the next shift")
	office._hud._order_reflector_button.pressed.emit()
	var warehouse := await _next_shift(office) as WarehouseLevel
	if warehouse == null:
		_check(false, "the purchased weapon reaches the next shift")
		return
	_start_combat_round(warehouse)
	await _check_flashlight(warehouse)
	await _check_reflector(warehouse)
	var jaw := warehouse.cargo_jaw
	jaw.set_physics_process(false)
	var cargo := warehouse.get_item(0)
	cargo.set_monster_carry(true, jaw.global_position + Vector3.UP)
	jaw._target = cargo
	await _fit_combat_target(warehouse, jaw.health, 4)
	await _hit_until_defeated(jaw.health, 4)
	_check(not cargo.carried_by_monster, "the defeated cargo jaw releases the original loot")
	await _check_leave()
	await _run_practice_combat()


func _run_practice_combat() -> void:
	for site: ShiftSites.Site in [ShiftSites.Site.OFFICE, ShiftSites.Site.MILL, ShiftSites.Site.PUMP]:
		Net.start_solo("Mallet test", ShiftSites.Site.MILL, site)
		var level := await _wait_for_level(-1)
		_check(level != null and level.get_site() == site, "practice starts directly at site %d" % site)
		if level == null:
			return
		_start_combat_round(level)
		var health: ThreatHealth
		if level is SewingMillLevel:
			var stalker := (level as SewingMillLevel).seam_stalker
			stalker.set_physics_process(false)
			stalker._set_phase(SeamStalker.State.LATCHED, stalker.transform, false)
			health = stalker.health
		elif level is PumpStationLevel:
			var crawler := (level as PumpStationLevel).crawler
			crawler.set_physics_process(false)
			crawler._set_phase(PipeCrawler.State.HIDDEN, crawler.transform, false)
			_check(not crawler.health.can_be_hit(), "the hidden crawler cannot be hit through its pipe")
			crawler._set_phase(PipeCrawler.State.EMERGING, crawler.transform, false)
			health = crawler.health
		else:
			var mannequin := level.get_monster()
			mannequin.asleep_for = 18.0
			health = mannequin.health
		await _fit_combat_target(level, health, 3)
		if site == ShiftSites.Site.OFFICE:
			await _check_mallet_rejections(level, health)
		await _hit_until_defeated(health, 3)
		await _check_leave()


func _start_combat_round(level: GreyboxLevel) -> void:
	_start_shift(level)
	level._hud.set_process(false)
	get_tree().paused = false


func _check_flashlight(level: GreyboxLevel) -> void:
	var player := level.get_player()
	var supply := ShiftContract.Supply.LONG_FLASHLIGHT
	var gear := level.get_supply_item(supply)
	var supplies := level.get_node(^"Supplies") as ShiftSupplies
	_check(gear != null and supplies.has_node(^"SupplyCrate"), "the flashlight and delivery crate are beside the truck")
	if gear == null:
		return
	var standard_range := player._flashlight.spot_range
	var standard_angle := player._flashlight.spot_angle
	supplies.request_use(supply, gear.get_path())
	_check(Net.contract.has_supply(supply) and player.long_flashlight_seconds == -1,
		"an unheld flashlight cannot be equipped")
	player.global_position = gear.global_position + Vector3.BACK * 0.5
	gear.request_pick_up()
	level.get_van().request_deposit()
	_check(player.held_item == gear and level.get_round().collected == 0, "the flashlight is held gear and earns no cargo credit")
	player._use_held_gear()
	await _frames(2)
	_check(player.held_item == null and not Net.contract.has_supply(supply)
		and player._flashlight.spot_range > standard_range and player._flashlight.spot_angle < standard_angle,
		"equipping frees the item slot and activates the longer and narrower beam")
	if player.is_flashlight_on():
		player.toggle_flashlight()
	supplies._battery_remaining[player.get_peer_id()] = 0.05
	await get_tree().create_timer(0.15).timeout
	_check(player.long_flashlight_seconds > 0, "the battery keeps its charge while the beam is off")
	player.toggle_flashlight()
	await get_tree().create_timer(0.15).timeout
	_check(player.long_flashlight_seconds == 0 and player._flashlight.spot_range == standard_range
		and player._flashlight.spot_angle == standard_angle, "battery exhaustion restores the standard beam")


func _check_reflector(level: GreyboxLevel) -> void:
	var player := level.get_player()
	var supply := ShiftContract.Supply.REFLECTOR
	var gear := level.get_supply_item(supply)
	var supplies := level.get_node(^"Supplies") as ShiftSupplies
	_check(gear != null, "the ordered reflector arrives with the flashlight")
	if gear == null:
		return
	player.global_position = gear.global_position + Vector3.BACK * 0.5
	gear.request_pick_up()
	player.global_position = level.get_van().approach_point() + Vector3.UP * 3.0
	player._use_held_gear()
	_check(Net.contract.available_count(supply) == 1 and player.held_item == gear,
		"an invalid placement keeps the reflector in hand")
	player.global_position = level.get_van().approach_point()
	player._use_held_gear()
	player._use_held_gear()
	await _frames(2)
	_check(supplies.has_node(^"Reflector1") and not supplies.has_node(^"Reflector2") and player.held_item == null
		and not Net.contract.has_supply(supply), "valid placement consumes and displays a single reflector")


func _fit_combat_target(level: GreyboxLevel, health: ThreatHealth, count: int) -> void:
	var mallet := level.get_mallet()
	var player := level.get_player()
	_check(mallet != null and mallet.data.melee and health.required_hits == count, "the delivered mallet and hit threshold are correct")
	if mallet == null:
		return
	player.global_position = mallet.global_position + Vector3(0, 0, 0.70)
	mallet.request_pick_up()
	_check(player.held_item == mallet and mallet.holder_id == player.get_peer_id(), "the actual mallet occupies the loot slot")
	var before := level.get_round().collected
	level.get_van().request_deposit()
	level.deposit_for_boarding(player)
	_check(level.get_round().collected == before and player.held_item == mallet, "the mallet cannot be loaded as paid cargo")
	health.body.global_position = COMBAT_POSITION
	player.global_position = COMBAT_POSITION + Vector3(0, 0, 1.51)
	player.rotation.y = 0.0
	player._head.look_at(health.body.to_global(health.points[0]))
	await get_tree().physics_frame
	await get_tree().physics_frame


func _check_mallet_rejections(level: GreyboxLevel, health: ThreatHealth) -> void:
	var player := level.get_player()
	var start := player.global_position
	player.global_position += Vector3.BACK * 2.0
	Net.request_mallet_swing()
	_check(health.hits == 0, "a target beyond reach takes no damage")
	await _wait_mallet_ready()
	player.global_position = start
	var blocker := level._add_collider(COMBAT_POSITION + Vector3(0, 0.95, 0.78), Vector3(1.5, 1.9, 0.14))
	blocker.collision_layer = GameConfig.LAYER_DOORS
	await get_tree().physics_frame
	await get_tree().physics_frame
	Net.request_mallet_swing()
	_check(health.hits == 0, "a closed door blocks the swing")
	blocker.queue_free()
	await _wait_mallet_ready()


func _hit_until_defeated(health: ThreatHealth, count: int) -> void:
	for index in count:
		Net.request_mallet_swing()
		_check(health.hits == index + 1 and health.is_defeated() == (index + 1 == count),
			"hit %d of %d resolves with the correct life state" % [index + 1, count])
		Net.request_mallet_swing()
		_check(health.hits == index + 1, "a second request in the same swing never adds another hit")
		await _wait_mallet_ready()


func _wait_mallet_ready() -> void:
	await get_tree().create_timer(GameConfig.MALLET_SWING_INTERVAL + 0.12, false).timeout


func _run_pump() -> void:
	get_tree().change_scene_to_file(MENU_SCENE_PATH)
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	var option := menu.get_node(^"%FinalSitePicker") as OptionButton
	var play := menu.get_node(^"%SoloButton") as Button
	option.select(ShiftSites.FINAL_SITES.find(ShiftSites.Site.PUMP))
	play.pressed.emit()
	var level := await _wait_for_level(-1)
	for site: ShiftSites.Site in [ShiftSites.Site.OFFICE, ShiftSites.Site.WAREHOUSE]:
		_check(level != null and level.get_site() == site and Net.final_site == ShiftSites.Site.PUMP,
			"the menu option keeps the first two shifts before the pump station")
		if level == null:
			return
		_start_shift(level)
		level.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
		level = await _next_shift(level)
	var pump := level as PumpStationLevel
	_check(pump != null and Net.is_solo and Net.contract.is_final_shift(), "the menu selects the pump station for shift three")
	if pump != null:
		await _check_pump(pump)
	await _check_leave()


func _run_practice() -> void:
	get_tree().change_scene_to_file(MENU_SCENE_PATH)
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	var mode := menu.get_node(^"%ModePicker") as OptionButton
	var site := menu.get_node(^"%SitePicker") as OptionButton
	var play := menu.get_node(^"%SoloButton") as Button
	mode.select(1)
	mode.item_selected.emit(mode.selected)
	_check(site.visible and site.item_count == ShiftSites.SCENES.size(), "the menu offers practice at every site")
	site.select(ShiftSites.Site.PUMP)
	play.pressed.emit()
	var level := await _wait_for_level(-1) as PumpStationLevel
	_check(level != null and Net.is_practice() and Net.is_solo and Net.contract.shift == 1
		and Net.contract.is_final_shift(), "solo practice opens the selected site directly")
	if level == null:
		return
	var seed_value := Net.layout_seed
	var original_id := Net.contract.id
	var item_key := level.get_item(0).data.name_key
	_check(Net.contract.target == level.get_round().quota and _has_practice_supplies(),
		"one-shift practice has the normal quota and one of each supply")
	await _check_pump(level)
	_check(level._hud._play_again_button.text == "UI_REPLAY_PRACTICE" and not level._hud._supply_shop.visible,
		"practice results offer replay without a between-shift shop")
	var replay := await _next_shift(level) as PumpStationLevel
	_check(replay != null and Net.layout_seed == seed_value and Net.contract.id == original_id + 1
		and Net.contract.banked == 0 and replay.pump_report.summary.is_empty() and _has_practice_supplies(),
		"replay repeats the same site and seed with fresh supplies and route counters")
	_check(replay != null and replay.get_item(0).data.name_key == item_key,
		"the same loot roll is restored when repeating an attempt")
	_check(replay != null and not replay.water_cycle.reserve_used, "the next attempt restores the reserve")
	await _check_leave()
	_check(not Net.is_practice(), "returning to menu clears the practice session")


func _run_site_choice() -> void:
	get_tree().change_scene_to_file(MENU_SCENE_PATH)
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	(menu.get_node(^"%SoloButton") as Button).pressed.emit()
	var level := await _wait_for_level(-1)
	for site: ShiftSites.Site in [ShiftSites.Site.OFFICE, ShiftSites.Site.WAREHOUSE]:
		_check(level != null and level.get_site() == site, "shift %d runs at its fixed site" % (site + 1))
		if level == null:
			return
		_start_shift(level)
		_check(not Net.offers_site_choice(), "no site sheet while a shift runs")
		level.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
		if site == ShiftSites.Site.WAREHOUSE:
			break
		_check(not Net.offers_site_choice(), "the first shift's results have no site sheet")
		level = await _next_shift(level)
	await get_tree().process_frame
	var sheet := level._hud._site_sheet
	_check(Net.offers_site_choice() and sheet.visible and sheet._cards.size() == ShiftSites.FINAL_SITES.size()
		and not sheet._cards[0].disabled, "the warehouse results show one card per final site to the host")
	var scrap_seed := Net.offered_seed(ShiftSites.Site.SCRAP)
	var variant := ShiftSites.variant_for(ShiftSites.Site.SCRAP, scrap_seed)
	await _save_sheet_shots(level)
	_check(sheet._cards[2].text.contains(tr(ShiftSites.variant_key(ShiftSites.Site.SCRAP, variant)))
		and sheet._cards[2].text.contains(tr(ShiftSites.RISK_KEYS[ShiftSites.risk_level(ShiftSites.Site.SCRAP, variant)])),
		"the card names the seeded variant and its risk before the choice")
	sheet._cards[2].pressed.emit()
	await get_tree().process_frame
	_check(Net.final_site == ShiftSites.Site.SCRAP and sheet._cards[2].button_pressed and not sheet._cards[0].button_pressed,
		"the host's pick becomes the final site")
	var scrap := await _next_shift(level) as ScrapYardLevel
	_check(scrap != null and Net.contract.is_final_shift() and Net.layout_seed == scrap_seed
		and scrap.get_variant() == variant, "the final shift loads the chosen site with the seed shown on its card")
	if scrap != null:
		var counts := ShiftSites.loot_counts(ShiftSites.rows_for(ShiftSites.Site.SCRAP,
			ShiftSites.variant_modules(ShiftSites.Site.SCRAP, variant)))
		_check(scrap.get_items().size() >= counts.x + counts.y, "the loot on the card is the loot in the level")
		var wake_scale := GameConfig.LISTENER_EARLY_WAKE_SCALE if variant == 1 else 1.0
		_check(is_equal_approx(scrap.listener.wake_scale, wake_scale), "the variant sets how soon the listener wakes")
	await _check_leave()


## Windowed runs with --shot=<dir> save the results screen in both languages.
func _save_sheet_shots(level: GreyboxLevel) -> void:
	var folder := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			folder = arg.trim_prefix("--shot=")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var original := TranslationServer.get_locale()
	for locale: String in ["en", "vi"]:
		TranslationServer.set_locale(locale)
		level._hud._show_results()
		for _frame in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("site_sheet_%s.png" % locale))
	TranslationServer.set_locale(original)
	level._hud._show_results()


func _run_scrap() -> void:
	get_tree().change_scene_to_file(MENU_SCENE_PATH)
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	var mode := menu.get_node(^"%ModePicker") as OptionButton
	var site := menu.get_node(^"%SitePicker") as OptionButton
	var final_site := menu.get_node(^"%FinalSitePicker") as OptionButton
	_check(final_site.item_count == ShiftSites.FINAL_SITES.size() and final_site.visible,
		"the contract menu offers every final site")
	mode.select(1)
	mode.item_selected.emit(mode.selected)
	_check(not final_site.visible, "practice hides the final-site choice")
	site.select(ShiftSites.Site.SCRAP)
	(menu.get_node(^"%SoloButton") as Button).pressed.emit()
	var level := await _wait_for_level(-1) as ScrapYardLevel
	_check(level != null and Net.is_practice(), "solo practice opens the scrap sorting station")
	if level == null:
		return
	await _check_listener(level)
	await _check_leave()


func _check_listener(level: ScrapYardLevel) -> void:
	_start_shift(level)
	level._hud.set_process(false)
	get_tree().paused = false
	var listener := level.listener
	var player := level.get_player()
	player.set_physics_process(false)
	await get_tree().physics_frame
	_check(listener.phase == FloorListener.State.DORMANT and listener.health.required_hits == GameConfig.LISTENER_HITS,
		"the listener sleeps at the start and takes %d mallet hits" % GameConfig.LISTENER_HITS)
	await get_tree().physics_frame
	listener.elapsed = GameConfig.SOLO_LISTENER_WAKE_DELAY_SEC
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(listener.phase == FloorListener.State.LISTENING, "the listener wakes after the solo delay")
	await _move_player(player, Vector3(12.0, 0.04, 12.5), Vector3.RIGHT, player.walk_speed, 1.2)
	_check(listener.phase == FloorListener.State.LISTENING, "walking on steel stays silent")
	await _move_player(player, Vector3(30.5, 0.04, 8.2), Vector3.BACK, player.sprint_speed, 1.2)
	_check(listener.phase == FloorListener.State.LISTENING, "running on the rubber corridor stays silent")
	await _move_player(player, Vector3(12.0, 0.04, 12.5), Vector3.RIGHT, player.sprint_speed, 0.6)
	_check(listener.phase == FloorListener.State.TURNING, "running on steel makes the listener turn first")
	var noise := listener._target
	player.global_position = Vector3(8.0, 0.04, 18.0)
	var charged := await _wait_until(func() -> bool: return listener.phase == FloorListener.State.CHARGING, 3.0)
	_check(charged and not player.is_dead, "the warning lasts before the charge")
	var arrived := await _wait_until(func() -> bool: return listener.phase == FloorListener.State.SEARCHING, 10.0)
	_check(arrived and Vector2(listener.global_position.x - noise.x, listener.global_position.z - noise.z).length() < 0.6
		and not player.is_dead, "the listener charges the noise, not the worker who left")
	var returning := await _wait_until(func() -> bool: return listener.phase == FloorListener.State.RETURNING, 6.0)
	_check(returning, "the listener gives up and crawls back to its pit")
	await _move_player(player, Vector3(19.0, 0.04, 12.5), Vector3.LEFT, player.sprint_speed, 0.6)
	var heard := await _wait_until(func() -> bool: return listener.phase == FloorListener.State.TURNING, 1.0)
	player.global_position = Vector3(listener._target.x, 0.04, listener._target.z)
	var caught := await _wait_until(func() -> bool: return player.is_dead, 10.0)
	_check(heard and caught and level.get_round().phase == RoundManager.Phase.ENDED,
		"a worker who stays at the noise is caught and the solo shift ends")


func _run_substation() -> void:
	get_tree().change_scene_to_file(MENU_SCENE_PATH)
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	var mode := menu.get_node(^"%ModePicker") as OptionButton
	var site := menu.get_node(^"%SitePicker") as OptionButton
	mode.select(1)
	mode.item_selected.emit(mode.selected)
	site.select(ShiftSites.Site.SUBSTATION)
	(menu.get_node(^"%SoloButton") as Button).pressed.emit()
	var level := await _wait_for_level(-1) as SubstationLevel
	_check(level != null and Net.is_practice(), "solo practice opens the substation")
	if level == null:
		return
	await _check_moth(level)
	await _check_leave()


func _check_moth(level: SubstationLevel) -> void:
	_start_shift(level)
	level._hud.set_process(false)
	get_tree().paused = false
	var moth := level.moth
	var player := level.get_player()
	player.set_physics_process(false)
	player._flashlight.visible = false
	await get_tree().physics_frame
	_check(moth.phase == LampMoth.State.DORMANT and moth.health.required_hits == GameConfig.MOTH_HITS
		and level.get_light_flicker().restless.has(moth) and ShiftRecorder.entry_for(moth) == Profile.Threat.LAMP_MOTH,
		"the moth sleeps at the start, takes %d mallet hits and stirs the lamps" % GameConfig.MOTH_HITS)
	await get_tree().physics_frame
	moth.elapsed = GameConfig.SOLO_MOTH_WAKE_DELAY_SEC
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(moth.phase == LampMoth.State.DRIFTING, "the moth wakes after the solo delay")
	var hall_spot := Vector3(6.5, 0.04, 13.0)
	await _place_moth(moth, player, hall_spot)
	_check(moth.phase == LampMoth.State.DRIFTING, "a worker in sight with the flashlight off is ignored")
	player.global_position = Vector3(2.5, 0.04, 9.0)
	player._flashlight.visible = true
	await _place_moth(moth, player, Vector3(2.5, 0.04, 9.0))
	_check(moth.phase == LampMoth.State.DRIFTING, "the gallery wall hides a lit flashlight")
	player._flashlight.visible = false
	await _place_moth(moth, player, hall_spot)
	player._flashlight.visible = true
	var noticed := await _wait_until(func() -> bool: return moth.phase == LampMoth.State.NOTICING, 1.0)
	_check(noticed and moth.target_peer == player.get_peer_id(), "a lit flashlight in sight makes the moth notice it first")
	player._flashlight.visible = false
	var lost := await _wait_until(func() -> bool: return moth.phase == LampMoth.State.DRIFTING, 1.0)
	_check(lost and not player.is_dead, "switching the flashlight off during the buzz loses it")
	level._supplies._show_light(Vector3(16.5, 0.0, 15.5), 0.0)
	await _place_moth(moth, player, hall_spot)
	player._flashlight.visible = true
	var lured := await _wait_until(func() -> bool: return moth.phase == LampMoth.State.LURED, 1.0)
	_check(lured and moth.target_peer == 0, "a placed work light pulls the moth away from flashlights")
	level._supplies._hide_light()
	await _frames(3)
	var released := await _wait_until(func() -> bool: return moth.phase != LampMoth.State.LURED, 1.0)
	_check(released, "the moth goes back to the lamps once the work light is gone")
	player._flashlight.visible = false
	await _place_moth(moth, player, hall_spot)
	player._flashlight.visible = true
	var dived := await _wait_until(func() -> bool: return moth.phase == LampMoth.State.DIVING, 3.0)
	_check(dived and not player.is_dead, "the warning lasts before the dive")
	var caught := await _wait_until(func() -> bool: return player.is_dead, 6.0)
	_check(caught and level.get_round().phase == RoundManager.Phase.ENDED,
		"a worker who keeps the light on is caught and the solo shift ends")


## Puts the moth at the hall's west lamp, six metres north of the worker.
func _place_moth(moth: LampMoth, player: Player, worker_at: Vector3) -> void:
	player.global_position = worker_at
	moth._set_phase(LampMoth.State.DRIFTING, moth.transform, false)
	moth.global_position = Vector3(6.5, 0.03, 7.0)
	moth._path.clear()
	moth._hover_left = 100.0
	await _frames(3)


func _run_cold_storage() -> void:
	get_tree().change_scene_to_file(MENU_SCENE_PATH)
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	var mode := menu.get_node(^"%ModePicker") as OptionButton
	var site := menu.get_node(^"%SitePicker") as OptionButton
	mode.select(1)
	mode.item_selected.emit(mode.selected)
	site.select(ShiftSites.Site.COLD_STORAGE)
	(menu.get_node(^"%SoloButton") as Button).pressed.emit()
	var level := await _wait_for_level(-1) as ColdStorageLevel
	_check(level != null and Net.is_practice(), "solo practice opens the cold storage")
	if level == null:
		return
	await _check_hanger(level)
	await _check_leave()


func _check_hanger(level: ColdStorageLevel) -> void:
	_start_shift(level)
	level._hud.set_process(false)
	get_tree().paused = false
	var hanger := level.hanger
	var player := level.get_player()
	player.set_physics_process(false)
	player.crouching = true
	await get_tree().physics_frame
	_check(hanger.phase == RailHanger.State.DORMANT and hanger.health.required_hits == GameConfig.HANGER_HITS
		and level.get_light_flicker().restless.has(hanger) and ShiftRecorder.entry_for(hanger) == Profile.Threat.RAIL_HANGER,
		"the hanger sleeps at the start, takes %d mallet hits and stirs the lamps" % GameConfig.HANGER_HITS)
	await get_tree().physics_frame
	hanger.elapsed = GameConfig.SOLO_HANGER_WAKE_DELAY_SEC
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(hanger.phase == RailHanger.State.PATROLLING, "the hanger wakes after the solo delay")
	var open_floor := Vector3(12.5, 0.04, 10.0)
	await _place_hanger(hanger, player, open_floor)
	_check(hanger.phase == RailHanger.State.PATROLLING, "a crouching worker under the rail is not seen")
	player.crouching = false
	var corridor := Vector3(29.5, 0.04, 8.0)
	await _place_hanger(hanger, player, corridor)
	if level.get_variant() == 0:
		_check(hanger.phase == RailHanger.State.PATROLLING and hanger.rail_distance(corridor) > 5.0,
			"an upright worker in the packing corridor is off the rail")
	else:
		_check(hanger.rail_distance(corridor) < 0.1, "the long rail runs down the packing corridor")
	await _place_hanger(hanger, player, Vector3(7.5, 0.04, 11.0), Vector3(7.5, 0.03, 8.5))
	_check(hanger.phase == RailHanger.State.PATROLLING, "a carton stack hides an upright worker")
	player.crouching = true
	await _place_hanger(hanger, player, open_floor)
	player.crouching = false
	var noticed := await _wait_until(func() -> bool: return hanger.phase == RailHanger.State.NOTICING, 1.0)
	_check(noticed and hanger.target_peer == player.get_peer_id(), "an upright worker near the rail is noticed first")
	player.crouching = true
	var lost := await _wait_until(func() -> bool: return hanger.phase == RailHanger.State.SEARCHING, 1.0)
	_check(lost and not player.is_dead, "crouching during the rattle loses it")
	var resumed := await _wait_until(func() -> bool: return hanger.phase == RailHanger.State.PATROLLING, 4.0)
	_check(resumed and not player.is_dead, "it goes back to its patrol with the worker still crouched")
	await _place_hanger(hanger, player, open_floor, Vector3(3.5, 0.03, 8.5))
	player.crouching = false
	var chased := await _wait_until(func() -> bool: return hanger.phase == RailHanger.State.CHASING, 3.0)
	_check(chased and not player.is_dead, "the rattle lasts before it rushes along the rail")
	var caught := await _wait_until(func() -> bool: return player.is_dead, 6.0)
	_check(caught and level.get_round().phase == RoundManager.Phase.ENDED,
		"a worker who stays upright is caught and the solo shift ends")


## Hangs the hanger at a rail point (by default the middle junction of the north rail).
func _place_hanger(hanger: RailHanger, player: Player, worker_at: Vector3,
		hang_at: Vector3 = Vector3(12.5, 0.03, 8.5)) -> void:
	player.global_position = worker_at
	hanger._set_phase(RailHanger.State.PATROLLING, hanger.transform, false)
	hanger.global_position = hang_at
	hanger._path.clear()
	hanger._pause_left = 100.0
	await _frames(3)


## Moves the worker like synced movement does, one physics frame at a time.
func _move_player(player: Player, start: Vector3, direction: Vector3, speed: float, seconds: float) -> void:
	player.global_position = start
	var elapsed := 0.0
	while elapsed < seconds:
		await get_tree().physics_frame
		var step := get_physics_process_delta_time()
		elapsed += step
		player.global_position += direction * speed * step


func _has_practice_supplies() -> bool:
	for supply: int in ShiftContract.CATALOG:
		if Net.contract.available_count(supply) != 1:
			return false
	return true


func _check_pump(level: PumpStationLevel) -> void:
	_start_shift(level)
	level._hud.set_process(false)
	get_tree().paused = false
	var water := level.water_cycle
	var player := level.get_player()
	var basin_center := Vector3(16.5, 0.02, 11.0)
	await get_tree().physics_frame
	_check(not water.slows_at(basin_center) and level.crawler.phase == PipeCrawler.State.HIDDEN,
		"the low route is dry enough to walk while the crawler hides")
	var low_distance := await _sample_basin_walk(player)
	await _check_pump_reserve(level, player)
	var regular := level.get_item(0)
	player.global_position = regular.global_position + Vector3(0.43, 0, 0)
	regular.request_pick_up()
	_check(player.held_item == regular, "the low-route test carries actual loot")
	player.global_position = Vector3(16.5, 0.08, 6.05)
	_check(await _walk_south(player, 15.82, 260), "real movement crosses the low-route shortcut")
	_deposit_carried(level)
	await _advance_water(water, PumpWaterCycle.Phase.RISING)
	_check(level.crawler.phase == PipeCrawler.State.EMERGING and not player.is_dead,
		"the crawler emerges as the rising phase warns the crew")
	await _advance_water(water, PumpWaterCycle.Phase.HIGH)
	_check(water.slows_at(basin_center) and level.crawler.phase == PipeCrawler.State.HUNTING,
		"high water slows the basin and enables pursuit")
	_check(not water.slows_at(Vector3(7.0, PumpStationLevel.DECK_HEIGHT, 11.0)),
		"the deck stays dry at high water")
	var before := level.crawler.global_position
	var high_distance := await _sample_basin_walk(player)
	_check(high_distance > 0.4 and high_distance < low_distance * 0.82,
		"the same movement input is slower in deep water")
	_check(level.crawler.global_position.distance_to(player.global_position) < before.distance_to(player.global_position) - 0.25,
		"the crawler closes on a worker in the basin")
	await _check_loaded_catwalk(level)
	await _advance_water(water, PumpWaterCycle.Phase.FALLING)
	_check(level.crawler.phase == PipeCrawler.State.RETREATING, "falling water sends the crawler back to the pipe")
	await _advance_water(water, PumpWaterCycle.Phase.LOW)
	_check(level.crawler.phase == PipeCrawler.State.HIDDEN and level.crawler.global_position.is_equal_approx(level.crawler.pipe_mouth),
		"the next low phase resets the crawler in its pipe")
	level.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
	_check(Net.contract.last_work_order_reward == GameConfig.WORK_ORDER_REWARD, "pump extraction credits the optional order")
	var metrics := level.pump_report.summary
	_check(metrics.size() == PumpRouteReport.SUMMARY_SIZE and metrics[0] == 1 and metrics[1] == 1 and metrics[2] > 0
		and metrics[3] == 1 and metrics[4] == 1 and metrics[5] > 0 and metrics[PumpRouteReport.REROUTES_INDEX] == 1,
		"results credit one real delivery on each route and one wet-to-dry reroute")
	_check(metrics.size() == PumpRouteReport.SUMMARY_SIZE and metrics[PumpRouteReport.RESERVE_USED_INDEX] == 1
		and metrics[PumpRouteReport.RESERVE_CROSSINGS_INDEX] == 1, "the report credits the crossing in the reserve window")
	_check(level._hud._pump_results.visible and level._hud._pump_results.text.contains(tr("WORLD_PUMP_CATWALK")),
		"the route summary is shown on the results screen")
	level._hud.set_process(true)


func _check_pump_reserve(level: PumpStationLevel, player: Player) -> void:
	var water := level.water_cycle
	var panel := level.reserve_panel
	Net.request_pump_reserve()
	_check(not water.reserve_used, "the host refuses reserve activation from the far side of the basin")
	var button := panel.button_position()
	player.global_position = Vector3(button.x, 0.03, button.z - 0.90)
	player.rotation.y = PI
	player._camera.look_at(button)
	player._interact_ray.force_raycast_update()
	_check(player._find_interactable() == panel.get_node(^"Interactable"), "the first-person ray finds the cabinet")
	player._try_interact()
	player._camera.rotation = Vector3.ZERO
	var base := water.durations[PumpWaterCycle.Phase.LOW]
	_check(water.reserve_used and is_equal_approx(water.phase_duration(), base + PumpWaterCycle.RESERVE_SECONDS),
		"using the cabinet grants exactly one eight-second reserve")
	water.phase_elapsed = base + 0.1
	Net.request_pump_reserve()
	await get_tree().physics_frame
	_check(water.is_in_reserve_window() and level.crawler.phase == PipeCrawler.State.HIDDEN
		and water.remaining_seconds() <= int(PumpWaterCycle.RESERVE_SECONDS),
		"the second press adds no time and the crawler stays hidden beyond the normal cutoff")


func _check_loaded_catwalk(level: PumpStationLevel) -> void:
	var player := level.get_player()
	var valve := level.get_item(level.get_item_spawns().size())
	player.global_position = valve.global_position + Vector3(0.44, 0.0, 0.0)
	valve.request_pick_up()
	_check(player.held_item == valve and valve.work_order_target, "the marked valve is real bulky loot")
	await _turn_back_at_basin(player)
	player.global_position = Vector3(7.0, 0.08, 5.43)
	var reached := await _walk_south(player, 16.38, 780)
	_check(reached and not player.is_dead and valve.work_order_verified,
		"a full-size player carries the valve up and down the real ramps even at high water")
	_deposit_carried(level)
	_check(level.get_round().work_order_completed, "the truck recognizes the valve from the maintenance route")


func _walk_south(player: Player, target_z: float, max_frames: int) -> bool:
	player.rotation.y = PI
	player.velocity = Vector3.ZERO
	Input.action_press(InputActions.MOVE_FORWARD)
	for _frame in max_frames:
		await get_tree().physics_frame
		if player.global_position.z >= target_z or player.is_dead:
			break
	Input.action_release(InputActions.MOVE_FORWARD)
	return player.global_position.z >= target_z


func _sample_basin_walk(player: Player) -> float:
	var start := Vector3(14.1, 0.04, 7.65)
	player.global_position = start
	await _walk_south(player, INF, 34)
	return player.global_position.z - start.z


func _turn_back_at_basin(player: Player) -> void:
	player.global_position = Vector3(13.55, 0.05, 6.68)
	var entered := await _walk_south(player, 7.32, 130)
	Input.action_press(InputActions.MOVE_BACK)
	for _frame in 140:
		await get_tree().physics_frame
		if player.global_position.z <= 6.70 or player.is_dead:
			break
	Input.action_release(InputActions.MOVE_BACK)
	_check(entered and not player.is_dead and player.global_position.z <= 6.70,
		"the worker turns back with the valve after entering high water")


func _advance_water(water: PumpWaterCycle, target: PumpWaterCycle.Phase) -> void:
	water.phase_elapsed = water.phase_duration()
	var changed := await _wait_until(func() -> bool: return water.phase == target, 2.0)
	await get_tree().physics_frame
	_check(changed, "host begins water phase %d on schedule" % target)


func _run() -> void:
	Profile.reset()
	Net.start_solo("Solo")
	var level := await _wait_for_level(-1)
	_check(level != null, "solo match loads the level")
	if level == null:
		return
	_check(Net.is_solo and not Net.is_online() and Net.players.size() == 1, "solo is offline with one player")
	_check(not Net.can_start_game(), "online start rule (2-4 players) is untouched")
	var player := level.get_player()
	_check(player != null and player.is_local(), "solo player spawned and controlled locally")
	var trip := level.get_trip()
	trip.arrival_elapsed = GameConfig.ARRIVAL_SEC
	trip._disembark(player.get_peer_id())
	trip._check_arrival_complete()
	_check_tuning(level)
	var office_shifts: int = Profile.site_shifts.get(ShiftSites.Site.OFFICE, 0)
	_check(office_shifts == 1 and Profile.contracts_completed == 0 and player.mark == Profile.Mark.NONE,
		"the logbook counts the office shift once it starts")
	await _check_sighting(level)
	_check(Net.contract.shift == 1 and Net.contract.target == level.get_round().quota * GameConfig.CONTRACT_QUOTA_MULTIPLIER,
		"solo starts a contract with a fixed target from shift one")
	await _check_pause(level)
	await _check_dispatch(level)
	_check_survey(level)
	var office_surveys: int = Profile.site_surveys.get(ShiftSites.Site.OFFICE, 0)
	_check(office_surveys == 1, "the logbook counts the accepted survey report only")
	_check_trolley_reset(level)
	await _check_death_ends_round(level)
	await _check_contract(level)


## The mannequin takes a random decoy's place, and one decoy faces a wall, so
## try every side for a place with nothing between the eye and the mannequin.
func _clear_spot_near(level: GreyboxLevel, monster: Mannequin) -> Vector3:
	var space := level.get_world_3d().direct_space_state
	var chest := monster.global_position + Vector3.UP
	for step in 8:
		var away := monster.global_basis.z.rotated(Vector3.UP, step * TAU / 8.0) * 2.5
		var query := PhysicsRayQueryParameters3D.create(chest, chest + away * 1.2, GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS)
		query.exclude = [monster.get_rid()]
		if space.intersect_ray(query).is_empty():
			return monster.global_position + away
	return monster.global_position + monster.global_basis.z * 2.5


## A threat in plain view of the camera is logged once per shift.
func _check_sighting(level: GreyboxLevel) -> void:
	var monster := level.get_monster()
	var player := level.get_player()
	var view := player.get_node(^"Head/Camera3D") as Camera3D
	var recorder := level.get_node(^"Recorder") as ShiftRecorder
	var position_before := player.global_position
	var rotation_before := view.rotation
	var spot := _clear_spot_near(level, monster)
	player.global_position = Vector3(spot.x, monster.global_position.y, spot.z)
	await _frames(2)
	view.look_at(monster.global_position + Vector3.UP)
	recorder._process(GameConfig.SIGHTING_INTERVAL_SEC)
	_check(Profile.has_seen(Profile.Threat.MANNEQUIN), "a mannequin in plain view is logged")
	var sightings: int = Profile.threat_sightings.get(Profile.Threat.MANNEQUIN, 0)
	recorder._process(GameConfig.SIGHTING_INTERVAL_SEC)
	var again: int = Profile.threat_sightings.get(Profile.Threat.MANNEQUIN, 0)
	_check(again == sightings, "a threat counts once per shift")
	player.global_position = position_before
	view.rotation = rotation_before
	await _frames(2)


func _check_tuning(level: GreyboxLevel) -> void:
	var total := 0
	for item in level.get_items():
		total += item.data.value
	var steps := roundi(total * GameConfig.SOLO_QUOTA_RATIO / GameConfig.QUOTA_STEP)
	var expected := maxi(steps, 1) * GameConfig.QUOTA_STEP
	var round_manager := level.get_round()
	_check(round_manager.quota == expected, "solo quota %d (expected %d of $%d loot)" % [round_manager.quota, expected, total])
	var monster := level.get_monster()
	var reference := MONSTER_SCENE.instantiate() as Mannequin
	var base_speed := reference.move_speed
	reference.free()
	_check(monster != null and is_equal_approx(monster.move_speed, base_speed * GameConfig.SOLO_MONSTER_SPEED_SCALE),
		"solo mannequin is slower")
	_check(monster != null and monster.asleep_for > GameConfig.MONSTER_WAKE_DELAY_SEC, "solo mannequin sleeps longer")


func _check_pause(level: GreyboxLevel) -> void:
	var round_manager := level.get_round()
	await _frames(5)
	var time_before := round_manager.time_left
	await _frames(PAUSE_CHECK_FRAMES)
	_check(get_tree().paused, "pause screen freezes the solo world")
	_check(is_equal_approx(round_manager.time_left, time_before), "round clock stops while paused")


func _check_dispatch(level: GreyboxLevel) -> void:
	var dispatch := level.get_dispatch()
	var round_manager := level.get_round()
	var player := level.get_player()
	var body := player.get_node(^"Body") as WorkerBody
	_check(body != null and not body.visible, "cleanup worker rig preserves the solo first-person view")
	Net.request_dispatch(ShiftDispatch.Action.FIELD_SWITCH)
	_check(not dispatch.lamp_on, "host rejects a remote use of the solo timer")
	var position_before := player.global_position
	var view := player.get_node(^"Head/Camera3D") as Camera3D
	var rotation_before := view.rotation
	var ray := view.get_node(^"InteractRay") as RayCast3D
	var button := dispatch.control_position(ShiftDispatch.Action.ZONE)
	player.global_position = Vector3(button.x, 0.05, button.z - 1.25)
	view.look_at(button)
	ray.force_raycast_update()
	var board_target := player._find_interactable()
	_check(board_target != null and board_target.prompt_subject_key == ShiftDispatch.ACTION_KEYS[ShiftDispatch.Action.ZONE],
		"the normal interaction ray can reach the truck's controls")
	player._try_interact()
	_check(dispatch.selected_zone == 1, "using the zone button advances its selection")
	Net.request_dispatch(ShiftDispatch.Action.RALLY)
	_check(level._hud._dispatch_action == ShiftDispatch.Action.RALLY and level._hud._dispatch_zone == 1,
		"rally uses the selected zone")
	round_manager.time_left -= GameConfig.DISPATCH_PING_INTERVAL_SEC + 0.1
	Net.request_dispatch(ShiftDispatch.Action.HELP)
	_check(level._hud._dispatch_action == ShiftDispatch.Action.HELP and level._hud._dispatch_zone == 1,
		"help uses the selected zone")
	round_manager.time_left -= GameConfig.DISPATCH_PING_INTERVAL_SEC + 0.1
	Net.request_dispatch(ShiftDispatch.Action.RETURN)
	_check(level._hud._dispatch_action == ShiftDispatch.Action.RETURN
		and dispatch.zone_key(level._hud._dispatch_zone) == "WORLD_DISPATCH_TRUCK", "return always names the truck")
	var at := dispatch.control_position(ShiftDispatch.Action.FIELD_SWITCH)
	player.global_position = Vector3(at.x - 0.75, 0.05, at.z + 0.17)
	view.look_at(at)
	ray.force_raycast_update()
	var target := player._find_interactable()
	_check(target != null and target.prompt_subject_key == ShiftDispatch.ACTION_KEYS[ShiftDispatch.Action.FIELD_SWITCH],
		"the normal interaction ray can reach the field timer")
	player._try_interact()
	var lamp := dispatch.get_node(^"HandoffLamp") as SpotLight3D
	_check(dispatch.lamp_on and lamp.visible, "solo timer lights the office handoff")
	var start_time := round_manager.time_left
	Net.request_dispatch(ShiftDispatch.Action.FIELD_SWITCH)
	_check(dispatch._lamp_uses == 1, "the timer cannot be restarted while lit")
	level._hud.set_process(false)
	get_tree().paused = false
	round_manager.time_left = start_time - GameConfig.DISPATCH_LIGHT_SEC - 0.5
	await _frames(3)
	_check(not dispatch.lamp_on, "the lamp turns off after 12 seconds")
	Net.request_dispatch(ShiftDispatch.Action.FIELD_SWITCH)
	_check(dispatch._lamp_uses == 1, "the timer cannot be used during the 20-second cooldown")
	round_manager.time_left = start_time - GameConfig.DISPATCH_LIGHT_SEC - GameConfig.DISPATCH_COOLDOWN_SEC - 0.6
	Net.request_dispatch(ShiftDispatch.Action.FIELD_SWITCH)
	_check(dispatch.lamp_on and dispatch._lamp_uses == 2, "the timer works again after cooldown")
	round_manager.time_left = round_manager.duration_sec
	player.global_position = position_before
	view.rotation = rotation_before
	level._hud.set_process(true)
	await _frames(2)


func _check_survey(level: GreyboxLevel) -> void:
	var survey := level.get_survey()
	var player := level.get_player()
	var view := player.get_node(^"Head/Camera3D") as Camera3D
	var ray := view.get_node(^"InteractRay") as RayCast3D
	var position_before := player.global_position
	var rotation_before := view.rotation
	_check(survey.posts.size() == SurveyLayout.BAND_KEYS.size() and not survey.surveyed.has(true),
		"the office has three unsurveyed posts")
	Net.request_survey(0)
	_check(survey.report_count == 0, "host rejects a survey report from across the map")
	var post := survey.posts[0]
	var front := post.cell - post.wall
	player.global_position = Vector3(front.x + 0.5, 0.05, front.y + 0.5)
	view.look_at(survey.post_position(0))
	ray.force_raycast_update()
	var target := player._find_interactable()
	_check(target != null and target.prompt_key == "HUD_SURVEY_USE" and target.prompt_subject_key == post.zone_key,
		"the interaction ray reaches the survey post")
	player._try_interact()
	_check(survey.surveyed[0] and survey.reports.has(1) and survey.reports[1].post == 0,
		"reporting marks the post and the last position of the worker")
	_check(level._hud._survey_label.visible and level._hud._survey_label.text.contains(tr(post.zone_key)),
		"the report is readable on the HUD without sound")
	var arrow := survey.get_node(^"ExitArrow0") as Node3D
	_check(arrow.visible, "a used post shows the solo worker the way out")
	player._try_interact()
	_check(survey.report_count == 1, "repeat reports wait for the survey interval")
	var board := level.get_van().get_node(^"SurveyBoard") as SurveyBoard
	_check(board._crew_label.text.contains("01") and board._crew_label.text.contains(tr(post.zone_key))
		and board._markers[0].visible, "the truck map shows worker 01 at the reported post")
	player.global_position = position_before
	view.rotation = rotation_before


func _check_death_ends_round(level: GreyboxLevel) -> void:
	level.get_round().add_collected(level.get_round().quota)
	level.kill_player(1)
	await _frames(5)
	var round_manager := level.get_round()
	_check(round_manager.phase == RoundManager.Phase.ENDED
		and round_manager.end_reason == RoundManager.EndReason.ALL_DEAD, "dying alone ends the round")
	_check(not get_tree().paused, "results screen is not paused")
	_check(Net.contract.banked == 0 and Net.contract.last_credited == 0
		and Net.contract.credits == GameConfig.CONTRACT_STARTING_CREDITS, "a wipe banks nothing")
	_check(round_manager.work_order_completed and Net.contract.last_work_order_reward == 0
		and level._hud._result_detail.text.contains(tr("ROUND_WORK_ORDER_LOST")),
		"the office order was loaded but does not pay when nobody extracts")


func _check_contract(first: GreyboxLevel) -> void:
	var first_id := Net.contract.id
	var target := Net.contract.target
	first._hud._order_wedge_button.pressed.emit()
	Net.order_supply(ShiftContract.Supply.WEDGE)
	Net.order_supply(ShiftContract.Supply.WORK_LIGHT)
	var balance := GameConfig.CONTRACT_STARTING_CREDITS - GameConfig.WEDGE_PRICE
	_check(Net.contract.credits == balance and Net.contract.has_ordered(ShiftContract.Supply.WEDGE)
		and not Net.contract.has_ordered(ShiftContract.Supply.WORK_LIGHT), "duplicate and unaffordable orders leave one charge")
	var second := await _next_shift(first)
	_check(second != null and Net.is_solo and Net.contract.id == first_id and Net.contract.shift == 2
		and Net.contract.target == target and Net.contract.credits == balance, "next shift keeps the contract and wallet")
	if second == null:
		return
	_check(not second.get_player().is_dead and Net.contract.has_supply(ShiftContract.Supply.WEDGE)
		and second.get_trip().driver_id == 0, "next shift respawns the player and delivers the wedge")
	_check(not second.get_dispatch().lamp_on and second.get_dispatch().selected_zone == 0
		and second.get_dispatch().zone_key(0) == "WORLD_DISPATCH_WAIT", "warehouse dispatch starts fresh")
	_check(second.get_survey().report_count == 0 and not second.get_survey().surveyed.has(true),
		"the next shift starts with a blank survey map")
	await _check_wedge(second)
	await _check_warehouse(second as WarehouseLevel)
	var credited := second.get_round().collected
	_check(second.get_round().work_order_completed and Net.contract.credits == balance,
		"loading the marked crate waits for extraction before paying")
	second.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
	var paid_balance := balance + credited + GameConfig.WORK_ORDER_REWARD
	_check(Net.contract.banked == credited and Net.contract.credits == paid_balance
		and Net.contract.last_work_order_reward == GameConfig.WORK_ORDER_REWARD,
		"below-quota extraction pays the warehouse order into the wallet only")
	second.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
	_check(Net.contract.credits == paid_balance, "a duplicate finish cannot pay the work order again")
	Net.order_supply(ShiftContract.Supply.WORK_LIGHT)
	var third := await _next_shift(second)
	_check(third != null and Net.contract.is_final_shift() and Net.contract.banked == credited
		and Net.contract.credits == paid_balance - GameConfig.WORK_LIGHT_PRICE
		and Net.contract.last_work_order_reward == 0 and not third.get_round().work_order_completed,
		"the wallet carries forward and the next work order starts fresh")
	if third == null:
		return
	await _check_final_shift(third, target - credited)
	Net.contract_changed.emit()
	_check(Profile.contracts_completed == 1 and Profile.hard_contracts_completed == 0
		and Profile.can_start_hard_contract(), "the met contract is logged once and opens hard contracts")
	var clean := await _next_shift(third)
	_check(clean != null and Net.contract.shift == 1 and Net.contract.id == first_id + 1
		and Net.contract.banked == 0 and Net.contract.credits == GameConfig.CONTRACT_STARTING_CREDITS,
		"new contract clears the old ledger")
	await _check_failed_contract(clean)
	_check(Profile.contracts_completed == 1, "a missed contract is not logged")
	await _check_leave()


func _check_wedge(level: GreyboxLevel) -> void:
	_start_shift(level)
	var door := level.get_doors()[0]
	var player := level.get_player()
	var supplies := level.get_node(^"Supplies") as ShiftSupplies
	supplies.request_use(ShiftContract.Supply.WEDGE, door.get_path())
	_check(Net.contract.has_supply(ShiftContract.Supply.WEDGE), "invalid wedge placement does not consume it")
	door.open_by_host()
	door._tween.custom_step(door.swing_time + 0.1)
	var panel := door.get_panel_position()
	var hinge := door.get_node(^"Hinge") as Node3D
	player.global_position = Vector3(panel.x, 0.1, panel.z) + hinge.global_basis.z * 0.6
	await _frames(2)
	supplies.request_use(ShiftContract.Supply.WEDGE, door.get_path())
	_check(not Net.contract.has_supply(ShiftContract.Supply.WEDGE) and not door.can_wedge(), "wedge is used on the open door")
	door.request_set_open(false)
	_check(door.is_open, "wedge blocks closing the door")
	door._expire_wedge()
	door.request_set_open(false)
	_check(not door.is_open, "door closes again after the wedge expires")


func _check_final_shift(level: GreyboxLevel, remaining: int) -> void:
	_start_shift(level)
	_check(not level.get_dispatch().lamp_on and level.get_dispatch().zone_key(0) == "WORLD_DISPATCH_VIEW",
		"mill dispatch starts fresh and uses its own zones")
	await _check_mill(level as SewingMillLevel)
	level.get_player().global_position = level.get_van().approach_point()
	await _frames(2)
	var supplies := level.get_node(^"Supplies") as ShiftSupplies
	supplies.request_use(ShiftContract.Supply.WORK_LIGHT)
	var lamp := supplies.get_node_or_null(^"WorkLight")
	_check(lamp != null and not Net.contract.has_supply(ShiftContract.Supply.WORK_LIGHT), "work light is placed and uses team stock")
	level.get_round().add_collected(remaining - level.get_round().collected)
	level.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
	_check(Net.contract.banked == Net.contract.target and level._hud._result_title.text == tr("ROUND_CONTRACT_MET")
		and not level._hud._supply_shop.visible, "third shift reports contract completion and closes the shop")
	_check(Net.contract.last_work_order_reward == GameConfig.WORK_ORDER_REWARD
		and level._hud._result_detail.text.contains(tr("ROUND_WORK_ORDER_REWARD").format({"reward": GameConfig.WORK_ORDER_REWARD})),
		"the mill work order pays and appears in the results")


func _check_failed_contract(level: GreyboxLevel) -> void:
	if level == null:
		return
	for index in GameConfig.CONTRACT_SHIFTS:
		_start_shift(level)
		if Net.contract.shift == 1:
			_check_trolley_charge(level)
		elif level is WarehouseLevel:
			await _check_jaw_bite(level as WarehouseLevel)
		elif level is SewingMillLevel:
			await _check_stalker_catch(level as SewingMillLevel)
		if level.get_round().is_playing():
			level.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
		if index < GameConfig.CONTRACT_SHIFTS - 1:
			level = await _next_shift(level)
			if level == null:
				_check(false, "contract can reach its final shift without loot")
				return
	_check(Net.contract.banked == 0 and level._hud._result_title.text == tr("ROUND_CONTRACT_MISSED"),
		"third shift reports a missed contract quota")


func _check_trolley_reset(level: GreyboxLevel) -> void:
	var trolley := level.get_trolley()
	var player := level.get_player()
	_check(trolley != null and trolley.phase == InventoryTrolley.Phase.COUNTING and not level.get_monsters().is_empty(),
		"office keeps the trolley as an area hazard alongside mannequins")
	if trolley == null:
		return
	_arm_trolley(trolley, player)
	Net.set_trolley_reset(1, true)
	_check(trolley.phase == InventoryTrolley.Phase.WARNING, "a distant reset cannot stop the warning")
	_trolley_sample(trolley, player, Vector3(-0.9, 0.1, -0.55))
	Net._request_trolley_reset.rpc_id(1, Net.contract.id, Net.contract.shift - 1, 0, true)
	_check(trolley.phase == InventoryTrolley.Phase.WARNING, "a reset from a previous shift is ignored")
	Net.set_trolley_reset(0, true)
	_check(trolley.phase == InventoryTrolley.Phase.BYPASSED and trolley.trip_count == 0,
		"solo can cancel the warning before the charge")
	var bulky := level.get_item(level.get_item_spawns().size())
	player.global_position = bulky.global_position + Vector3(0.5, 0.0, 0.0)
	bulky.request_pick_up()
	_check(player.is_carrying_bulky(), "solo picks up a real bulky item for the handoff")
	_check(level._hud._held_label.text.contains(tr("WORLD_WORK_ORDER_TAG")),
		"held-item HUD shows the work-order label")
	var work_order := level.get_work_order()
	player.global_position = trolley.to_global(Vector3(0.0, 0.1, 0.4))
	work_order._physics_process(0.0)
	player.global_position = trolley.to_global(Vector3(0.0, 0.1, 3.6))
	work_order._physics_process(0.0)
	_check(not bulky.work_order_verified, "jumping between samples cannot verify the office crossing")
	var spot := Vector3(0.0, 0.1, -0.25)
	player.global_position = trolley.to_global(spot)
	work_order._physics_process(0.0)
	for _step in 5:
		spot.z += 1.0
		_trolley_sample(trolley, player, spot, 1.0 / player.bulky_carry_speed)
		work_order._physics_process(0.0)
	_check(trolley.phase == InventoryTrolley.Phase.BYPASSED and trolley.trip_count == 0 and not player.is_dead,
		"solo can carry bulky loot across both strips during the reset")
	_check(bulky.work_order_verified and not level.get_round().work_order_completed,
		"crossing both reset strips verifies the item before deposit")
	_check(level._hud._held_label.text.contains(tr("WORLD_WORK_ORDER_READY")),
		"held-item HUD updates immediately when the crate is ready")
	trolley._physics_process(GameConfig.SOLO_TROLLEY_BYPASS_SEC)
	_check(trolley.phase == InventoryTrolley.Phase.COUNTING, "solo bypass expires and re-arms the sensors")
	_deposit_carried(level)
	_check(level.get_round().work_order_completed, "the truck records the verified office item")


func _check_trolley_charge(level: GreyboxLevel) -> void:
	var trolley := level.get_trolley()
	var player := level.get_player()
	_arm_trolley(trolley, player)
	trolley._physics_process(GameConfig.TROLLEY_WARNING_SEC)
	_check(trolley.phase == InventoryTrolley.Phase.CHARGING, "three trips start a telegraphed charge")
	_trolley_sample(trolley, player, Vector3(1.09, 0.1, 1.4), GameConfig.TROLLEY_CHARGE_SEC * 0.5)
	_check(not player.is_dead, "marked rail leaves room to escape to the side")
	_trolley_sample(trolley, player, Vector3(0.0, 0.1, 2.65), GameConfig.TROLLEY_CHARGE_SEC * 0.5)
	_check(player.is_dead and level.get_round().end_reason == RoundManager.EndReason.ALL_DEAD,
		"host kills a player caught on the charging track")


func _arm_trolley(trolley: InventoryTrolley, player: Player) -> void:
	_trolley_sample(trolley, player, Vector3(0.0, 0.1, 0.6))
	_trolley_sample(trolley, player, Vector3(0.0, 0.1, 1.4))
	_trolley_sample(trolley, player, Vector3(0.0, 0.1, 0.97))
	_check(trolley.trip_count == 1, "moving inside the marking does not add another trip")
	_trolley_sample(trolley, player, Vector3(0.0, 0.1, 0.6))
	_trolley_sample(trolley, player, Vector3(0.0, 0.1, 1.4))
	_check(trolley.phase == InventoryTrolley.Phase.WARNING and trolley.trip_count == GameConfig.TROLLEY_TRIPS_TO_CHARGE,
		"the third crossing arms the warning")


func _trolley_sample(trolley: InventoryTrolley, player: Player, spot: Vector3, delta: float = 0.0) -> void:
	player.global_position = trolley.to_global(spot)
	trolley._physics_process(delta)


func _check_warehouse(level: WarehouseLevel) -> void:
	_check(level != null and Net.level_id == ShiftSites.Site.WAREHOUSE, "second shift visits the warehouse")
	if level == null:
		return
	var jaw := level.cargo_jaw
	var bait := level.get_item(level.get_item_spawns().size())
	var player := level.get_player()
	level._hud.set_process(false)
	get_tree().paused = false
	player.global_position = bait.global_position + Vector3(0.5, 0.0, 0.0)
	bait.request_pick_up()
	_check(bait.work_order_target and not bait.work_order_verified, "an untouched warehouse crate earns no work-order credit")
	player.global_position = Vector3(17.3, 0.1, 12.6)
	var warned := await _wait_until(func() -> bool: return jaw.phase == CargoJaw.State.WARNING, 3.0)
	_check(warned, "cargo in the marked lane triggers a warning")
	if warned:
		var drop_at := Transform3D(Basis.IDENTITY, Vector3(17.3, 0.82, 11.5))
		bait.request_drop(drop_at, Vector3.ZERO)
		player.global_position = Vector3(16.5, 0.1, 18.3)
		var taken := await _wait_until(func() -> bool: return bait.carried_by_monster, 5.0)
		if not taken:
			print("  Jaw phase=", jaw.phase, " position=", jaw.global_position, " strike=", jaw._strike_at,
				" bait=", bait.global_position, " holder=", bait.holder_id, " player=", player.global_position)
		_check(taken and player.held_item == null and not player.is_dead, "jaw grabs dropped bait while solo escapes")
		var returned := await _wait_until(func() -> bool: return not bait.carried_by_monster, 7.0)
		_check(returned and bait.global_position.x > WarehouseLevel.LANE.end.x and level.get_items().size() == 17,
			"jaw returns the same item to the holding area without duplicating it")
		_check(bait.work_order_verified, "the jaw's delivery verifies the same freight crate")
		player.global_position = bait.global_position + Vector3(0.5, 0.0, 0.0)
		bait.request_pick_up()
		_deposit_carried(level)
	level._hud.set_process(true)


func _check_mill(level: SewingMillLevel) -> void:
	_check(level != null and Net.level_id == ShiftSites.Site.MILL, "third shift visits the sewing mill")
	if level == null:
		return
	level._hud.set_process(false)
	get_tree().paused = false
	var stalker := level.seam_stalker
	var player := level.get_player()
	var ready := await _wait_until(func() -> bool: return stalker.phase == SeamStalker.State.LATCHED, 3.0)
	_check(ready, "stalker visibly latches onto a transfer door")
	if ready:
		var bad := posmod(Net.layout_seed, stalker.doors.size())
		var wrong := stalker.doors[bad]
		var safe := stalker.doors[1 - bad]
		player.global_position = stalker.anchors[bad] + Vector3(0.0, 0.07, 0.75)
		wrong.request_set_open(true)
		_check(stalker.phase == SeamStalker.State.WARNING and not wrong.is_open, "opening the false exit warns before the chase")
		player.global_position = stalker.anchors[1 - bad] + Vector3(0.0, 0.07, 0.18)
		safe.request_set_open(true)
		_check(safe.is_open, "the other transfer door opens")
		_check_mill_work_order(level, bad)
		player.global_position = stalker.anchors[1 - bad] + Vector3(0.0, 0.07, 0.18)
		stalker._closes_in[1 - bad] = 0.0
		stalker._tick_gates(0.01)
		_check(safe.is_open, "a player in the doorway delays automatic closing")
		player.global_position = Vector3(16.5, 0.1, 17.0)
		stalker._tick_gates(0.01)
		_check(not safe.is_open, "transfer door closes once clear")
	level._hud.set_process(true)


func _check_mill_work_order(level: SewingMillLevel, blocked: int) -> void:
	var player := level.get_player()
	var item := level.get_item(level.get_item_spawns().size())
	player.global_position = item.global_position + Vector3(0.5, 0.0, 0.0)
	item.request_pick_up()
	var stalker := level.seam_stalker
	_sample_mill_passage(level, stalker.transfer_passage(blocked))
	_check(not item.work_order_verified, "the blocked transfer door cannot verify cargo")
	_sample_mill_passage(level, stalker.transfer_passage(1 - blocked))
	_check(item.work_order_verified, "the clear transfer door verifies the fabric carton")
	_deposit_carried(level)


func _sample_mill_passage(level: SewingMillLevel, passage: Rect2) -> void:
	var x := passage.get_center().x
	for z: float in [passage.position.y - 0.18, passage.get_center().y, passage.end.y + 0.18]:
		level.get_player().global_position = Vector3(x, 0.05, z)
		level.get_work_order()._physics_process(0.0)


func _deposit_carried(level: GreyboxLevel) -> void:
	level.get_player().global_position = level.get_van().approach_point()
	level.get_van().request_deposit()


func _check_jaw_bite(level: WarehouseLevel) -> void:
	var player := level.get_player()
	var item := level.get_item(0)
	level._hud.set_process(false)
	get_tree().paused = false
	player.global_position = item.global_position + Vector3(0.5, 0.0, 0.0)
	item.request_pick_up()
	player.rotation.y = PI * 0.5
	player.global_position = Vector3(17.8, 0.1, 11.5)
	var bitten := await _wait_until(func() -> bool: return player.is_dead, 6.0)
	_check(bitten and level.get_round().end_reason == RoundManager.EndReason.ALL_DEAD,
		"jaw lands a lethal bite on a player who stands in the strike")
	level._hud.set_process(true)


func _check_stalker_catch(level: SewingMillLevel) -> void:
	var stalker := level.seam_stalker
	var player := level.get_player()
	level._hud.set_process(false)
	get_tree().paused = false
	var armed := await _wait_until(func() -> bool: return stalker.phase == SeamStalker.State.LATCHED, 3.0)
	if armed:
		var index := posmod(Net.layout_seed, stalker.doors.size())
		player.global_position = stalker.anchors[index] + Vector3(0.0, 0.07, 1.4)
		stalker.doors[index].request_set_open(true)
	var caught := await _wait_until(func() -> bool: return player.is_dead, 7.0)
	_check(caught and level.get_round().end_reason == RoundManager.EndReason.ALL_DEAD,
		"stalker chases and catches a player who stays by the trapped door")
	level._hud.set_process(true)


func _start_shift(level: GreyboxLevel) -> void:
	var trip := level.get_trip()
	trip.motion_tween.custom_step(GameConfig.ARRIVAL_SEC + 0.1)
	trip.arrival_elapsed = GameConfig.ARRIVAL_SEC
	trip._disembark(level.get_player().get_peer_id())
	trip._check_arrival_complete()


func _next_shift(level: GreyboxLevel) -> GreyboxLevel:
	var old_id := level.get_instance_id()
	level._hud._play_again_button.pressed.emit()
	return await _wait_for_level(old_id)


func _check_leave() -> void:
	Net.return_to_menu()
	var at_menu := await _wait_until(func() -> bool:
		var scene := get_tree().current_scene
		return scene != null and scene.scene_file_path == MENU_SCENE_PATH, LOAD_TIMEOUT_SEC)
	_check(at_menu and not Net.is_solo and not get_tree().paused and not Net.contract.is_active(),
		"leaving clears the contract and returns to an unpaused menu")


## Waits for a ready level (different from `old_id`) whose round is running.
func _wait_for_level(old_id: int) -> GreyboxLevel:
	var ready := await _wait_until(func() -> bool:
		var level := get_tree().current_scene as GreyboxLevel
		return (level != null and level.get_instance_id() != old_id and level.is_node_ready()
			and level.get_player() != null and level.get_round().phase != RoundManager.Phase.WAITING), LOAD_TIMEOUT_SEC)
	return get_tree().current_scene as GreyboxLevel if ready else null


func _wait_until(condition: Callable, timeout_sec: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var done: bool = condition.call()
		if done:
			return true
		await get_tree().process_frame
	return false


func _frames(count: int) -> void:
	for _frame in count:
		await get_tree().process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  PASS  ", label)
	else:
		_failures += 1
		print("  FAIL  ", label)
