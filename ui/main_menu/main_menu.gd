extends Control
## Main menu: pick solo or friends, set up the shift, then the lobby until the
## host starts.

enum SessionMode { CONTRACT, PRACTICE }
enum Page { HOME, SOLO, FRIENDS, LOBBY }

const ADDRESS_SEPARATOR: String = "  ·  "
const VERSION_LABEL_ALPHA: float = 0.5
const VERSION_LABEL_MARGIN: int = 12
const FADE_IN_SEC: float = 1.2
## The lamp in the picture sags and recovers slowly; never fast enough to strobe.
const LAMP_SAG: float = 0.16
const LAMP_SAG_SPEED: float = 0.9

var _status_key: String = ""
var _status_args: Dictionary = {}
var _version_label: Label
var _hard_check: CheckBox
var _logbook_panel: LogbookPanel
var _page: Page = Page.HOME
var _lamp_time: float = 0.0

@onready var _art: TextureRect = %Art
@onready var _menu_panel: Control = %MenuPanel
@onready var _setup_panel: Control = %SetupPanel
@onready var _lobby_panel: Control = %LobbyPanel
@onready var _name_edit: LineEdit = %NameEdit
@onready var _address_edit: LineEdit = %AddressEdit
@onready var _solo_button: Button = %SoloButton
@onready var _mode_picker: OptionButton = %ModePicker
@onready var _site_picker: OptionButton = %SitePicker
@onready var _final_site_picker: OptionButton = %FinalSitePicker
@onready var _setup_title: Label = %SetupTitle
@onready var _join_group: Control = %JoinGroup
@onready var _solo_page_button: Button = %SoloPageButton
@onready var _friends_page_button: Button = %FriendsPageButton
@onready var _logbook_button: Button = %LogbookButton
@onready var _back_button: Button = %BackButton
@onready var _host_button: Button = %HostButton
@onready var _join_button: Button = %JoinButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit_button: Button = %QuitButton
@onready var _status_label: Label = %StatusLabel
@onready var _player_list: VBoxContainer = %PlayerList
@onready var _lobby_status_label: Label = %LobbyStatusLabel
@onready var _lobby_site_label: Label = %LobbySiteLabel
@onready var _address_info_label: Label = %AddressInfoLabel
@onready var _start_button: Button = %StartButton
@onready var _leave_button: Button = %LeaveButton
@onready var _settings_panel: SettingsPanel = %SettingsPanel


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_name_edit.text = Settings.player_name
	_name_edit.max_length = Net.MAX_NAME_LENGTH
	_solo_page_button.pressed.connect(_show_page.bind(Page.SOLO))
	_friends_page_button.pressed.connect(_show_page.bind(Page.FRIENDS))
	_back_button.pressed.connect(_show_page.bind(Page.HOME))
	_solo_button.pressed.connect(_on_solo_pressed)
	_setup_mode_choices()
	_mode_picker.item_selected.connect(_refresh_mode_choices)
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_settings_button.pressed.connect(_settings_panel.open)
	_add_logbook()
	_add_hard_contract_choice()
	_quit_button.pressed.connect(_on_quit_pressed)
	_start_button.pressed.connect(_on_start_pressed)
	_leave_button.pressed.connect(_on_leave_pressed)
	Net.roster_changed.connect(_refresh_lobby)
	Net.connected_to_lobby.connect(_show_lobby)
	Net.join_failed.connect(_on_join_failed)
	Settings.locale_changed.connect(_on_locale_changed)
	_add_version_label()
	_show_page(Page.HOME)
	modulate = Color.BLACK
	create_tween().tween_property(self, ^"modulate", Color.WHITE, FADE_IN_SEC)
	if not Net.last_end_reason_key.is_empty():
		_set_status(Net.last_end_reason_key)
		Net.last_end_reason_key = ""


func _process(delta: float) -> void:
	_lamp_time += delta * LAMP_SAG_SPEED
	var sag := maxf(sin(_lamp_time) * sin(_lamp_time * 0.37 + 1.0), 0.0)
	_art.self_modulate = Color.WHITE.darkened(sag * sag * LAMP_SAG)


func _unhandled_input(event: InputEvent) -> void:
	if _setup_panel.visible and not _back_button.disabled and event.is_action_pressed(InputActions.PAUSE):
		_show_page(Page.HOME)
		get_viewport().set_input_as_handled()


func _on_solo_pressed() -> void:
	Settings.set_player_name(_name_edit.text)
	Net.start_solo(_name_edit.text, _chosen_final_site(), _chosen_practice_site(), _chose_hard_contract())


func _on_host_pressed() -> void:
	Settings.set_player_name(_name_edit.text)
	var error := Net.host(_name_edit.text, GameConfig.DEFAULT_PORT, _chosen_final_site(), _chosen_practice_site(),
		_chose_hard_contract())
	if error != OK:
		_set_status("ERR_HOST_FAILED", {"port": GameConfig.DEFAULT_PORT, "error": error_string(error)})


func _on_join_pressed() -> void:
	var address := _address_edit.text.strip_edges()
	if address.is_empty():
		_set_status("ERR_INVALID_ADDRESS")
		return
	Settings.set_player_name(_name_edit.text)
	var error := Net.join(address, _name_edit.text)
	if error != OK:
		_set_status("ERR_CONNECT_FAILED")
		return
	_set_status("MSG_CONNECTING")
	_set_menu_buttons_enabled(false)


func _on_join_failed(reason_key: String) -> void:
	_show_page(Page.FRIENDS)
	_set_status(reason_key)


func _on_start_pressed() -> void:
	Net.start_game()


func _chosen_final_site() -> ShiftSites.Site:
	return ShiftSites.FINAL_SITES[maxi(_final_site_picker.selected, 0)]


func _chosen_practice_site() -> int:
	return _site_picker.get_selected_id() if _mode_picker.selected == SessionMode.PRACTICE else Net.NO_PRACTICE


func _chose_hard_contract() -> bool:
	return _hard_check.visible and _hard_check.button_pressed


func _setup_mode_choices() -> void:
	_mode_picker.add_item("", SessionMode.CONTRACT)
	_mode_picker.add_item("", SessionMode.PRACTICE)
	for site in ShiftSites.TITLES.size():
		_site_picker.add_item("", site)
	_site_picker.select(ShiftSites.Site.PUMP)
	for site in ShiftSites.FINAL_SITES:
		_final_site_picker.add_item("", site)
	_final_site_picker.select(0)
	_translate_mode_choices()
	_refresh_mode_choices(_mode_picker.selected)


func _translate_mode_choices() -> void:
	_mode_picker.set_item_text(SessionMode.CONTRACT, tr("UI_MODE_CONTRACT"))
	_mode_picker.set_item_text(SessionMode.PRACTICE, tr("UI_MODE_PRACTICE"))
	for site in ShiftSites.TITLES.size():
		_site_picker.set_item_text(site, tr(ShiftSites.TITLES[site]))
	for index in ShiftSites.FINAL_SITES.size():
		var title := tr(ShiftSites.TITLES[ShiftSites.FINAL_SITES[index]])
		_final_site_picker.set_item_text(index, tr("UI_FINAL_SITE_OPTION").format({"site": title}))


func _refresh_mode_choices(mode: int) -> void:
	_site_picker.visible = mode == SessionMode.PRACTICE
	_final_site_picker.visible = mode == SessionMode.CONTRACT
	if _hard_check != null:
		_hard_check.visible = mode == SessionMode.CONTRACT and Profile.can_start_hard_contract()


func _on_leave_pressed() -> void:
	Net.leave()
	_show_page(Page.FRIENDS)


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_locale_changed(_locale: String) -> void:
	_version_label.text = tr("UI_VERSION").format({"version": GameConfig.GAME_VERSION})
	_translate_mode_choices()
	_refresh_setup_title()
	_refresh_lobby()
	if not _status_key.is_empty():
		_set_status(_status_key, _status_args)


func _show_page(page: Page) -> void:
	# Going back lands on the entry that was opened, for keyboard players.
	var home_focus := _friends_page_button if _page == Page.FRIENDS else _solo_page_button
	_page = page
	_menu_panel.visible = page == Page.HOME
	_setup_panel.visible = page == Page.SOLO or page == Page.FRIENDS
	_lobby_panel.visible = page == Page.LOBBY
	_solo_button.visible = page == Page.SOLO
	_host_button.visible = page == Page.FRIENDS
	_join_group.visible = page == Page.FRIENDS
	_set_menu_buttons_enabled(true)
	_refresh_setup_title()
	_status_key = ""
	_status_label.text = ""
	match page:
		Page.HOME: home_focus.grab_focus()
		Page.SOLO: _solo_button.grab_focus()
		Page.FRIENDS: _host_button.grab_focus()


func _show_lobby() -> void:
	_show_page(Page.LOBBY)
	_refresh_lobby()


func _refresh_lobby() -> void:
	if not _lobby_panel.visible:
		return
	for child in _player_list.get_children():
		child.queue_free()
	var peer_ids: Array[int] = []
	peer_ids.assign(Net.players.keys())
	peer_ids.sort()
	for peer_id in peer_ids:
		_player_list.add_child(_make_player_row(peer_id))

	var is_host := multiplayer.is_server()
	_start_button.visible = is_host
	_start_button.disabled = not Net.can_start_game()
	_lobby_status_label.text = tr("UI_LOBBY_STATUS").format({
		"count": Net.players.size(),
		"max": GameConfig.MAX_PLAYERS,
		"min": GameConfig.MIN_PLAYERS,
	})
	var site_key := "UI_LOBBY_PRACTICE_SITE" if Net.is_practice() else "UI_LOBBY_FINAL_SITE"
	var displayed_site: int = Net.practice_site if Net.is_practice() else Net.final_site
	_lobby_site_label.text = tr(site_key).format({"site": tr(ShiftSites.TITLES[displayed_site])})
	if Net.hard_contract:
		_lobby_site_label.text += " · " + tr("HUD_HARD_CONTRACT")
	if is_host:
		_address_info_label.text = tr("UI_YOUR_ADDRESSES").format(
			{"addresses": ADDRESS_SEPARATOR.join(_local_ipv4_addresses())})
	else:
		_address_info_label.text = tr("UI_WAITING_FOR_HOST")


func _make_player_row(peer_id: int) -> Label:
	var row := Label.new()
	row.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var text: String = Net.players[peer_id]
	if peer_id == 1:
		text += " " + tr("UI_TAG_HOST")
	if peer_id == multiplayer.get_unique_id():
		text += " " + tr("UI_TAG_YOU")
	var mark: int = Net.marks.get(peer_id, Profile.Mark.NONE)
	if mark != Profile.Mark.NONE:
		text += " · " + tr(Profile.MARK_NAMES[clampi(mark, 0, Profile.MARK_NAMES.size() - 1)])
		row.add_theme_color_override(&"font_color", Profile.mark_color(mark))
	row.text = text
	return row


func _local_ipv4_addresses() -> PackedStringArray:
	var result := PackedStringArray()
	for address in IP.get_local_addresses():
		var is_ipv4 := address.count(".") == 3
		if is_ipv4 and not address.begins_with("127.") and not address.begins_with("169.254."):
			result.append(address)
	return result


func _set_status(key: String, args: Dictionary = {}) -> void:
	_status_key = key
	_status_args = args
	var values := {"max": GameConfig.MAX_PLAYERS, "min": GameConfig.MIN_PLAYERS, "version": GameConfig.GAME_VERSION}
	values.merge(args, true)
	_status_label.text = tr(key).format(values)


func _refresh_setup_title() -> void:
	_setup_title.text = tr("UI_SOLO") if _page == Page.SOLO else tr("UI_WITH_FRIENDS").format(
		{"min": GameConfig.MIN_PLAYERS, "max": GameConfig.MAX_PLAYERS})


func _set_menu_buttons_enabled(enabled: bool) -> void:
	_solo_button.disabled = not enabled
	_mode_picker.disabled = not enabled
	_site_picker.disabled = not enabled
	_final_site_picker.disabled = not enabled
	_hard_check.disabled = not enabled
	_host_button.disabled = not enabled
	_join_button.disabled = not enabled
	_back_button.disabled = not enabled


func _add_logbook() -> void:
	_logbook_panel = LogbookPanel.new()
	add_child(_logbook_panel)
	_logbook_button.pressed.connect(_logbook_panel.open)


## Unlocked by a completed contract; the host decides for the whole crew.
func _add_hard_contract_choice() -> void:
	_hard_check = CheckBox.new()
	_hard_check.text = "UI_HARD_CONTRACT"
	_hard_check.tooltip_text = "UI_HARD_CONTRACT_HINT"
	_final_site_picker.add_sibling(_hard_check)
	_refresh_mode_choices(_mode_picker.selected)


## Shown in the corner so friends can check they all run the same build.
func _add_version_label() -> void:
	_version_label = Label.new()
	_version_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_version_label.text = tr("UI_VERSION").format({"version": GameConfig.GAME_VERSION})
	_version_label.modulate = Color(1.0, 1.0, 1.0, VERSION_LABEL_ALPHA)
	_version_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, VERSION_LABEL_MARGIN)
	_version_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_version_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_version_label)
