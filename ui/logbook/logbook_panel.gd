class_name LogbookPanel
extends Control
## Full-screen logbook overlay from the main menu: sites worked, threats seen
## with their danger signs, contracts and the sleeve mark. Built in code so it
## can redraw itself in the current language.

signal closed

const PANEL_WIDTH: float = 640.0
const LIST_HEIGHT: float = 400.0
const TITLE_SIZE: int = 26
const SECTION_SIZE: int = 19
const DIM_TEXT: Color = Color(0.78, 0.8, 0.74)
const WARNING_TEXT: Color = Color("#f2b33d")
const PANEL_COLOR: Color = Color("#14171a")
const PANEL_BORDER: Color = Color("#3a4046")

var _summary: Label
var _notice: Label
var _list: VBoxContainer
var _close_button: Button


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	# Opaque: the menu behind would otherwise show through the long text.
	var background := StyleBoxFlat.new()
	background.bg_color = PANEL_COLOR
	background.border_color = PANEL_BORDER
	background.set_border_width_all(1)
	background.set_corner_radius_all(4)
	panel.add_theme_stylebox_override(&"panel", background)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	margin.add_child(column)
	var title := Label.new()
	title.text = "UI_LOG_TITLE"
	title.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_summary = _wrapped_label(column)
	_notice = _wrapped_label(column, WARNING_TEXT)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = LIST_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_list)
	_close_button = Button.new()
	_close_button.text = "SET_CLOSE"
	_close_button.custom_minimum_size = Vector2(160, 40)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(close)
	column.add_child(_close_button)
	Settings.locale_changed.connect(_on_locale_changed)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(InputActions.PAUSE):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	visible = true
	refresh()
	_close_button.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	_summary.text = tr("UI_LOG_SUMMARY").format({
		"contracts": Profile.contracts_completed, "hard": Profile.hard_contracts_completed,
		"seen": Profile.threat_sightings.size(), "total": Profile.Threat.size(),
	})
	_summary.text += "\n" + tr("UI_LOG_HARD_UNLOCKED" if Profile.can_start_hard_contract() else "UI_LOG_HARD_LOCKED")
	_notice.visible = Profile.recovered
	_notice.text = tr("UI_LOG_RECOVERED").format({"file": Profile.backup_path.get_file()})
	for child in _list.get_children():
		child.queue_free()
	_add_sites()
	_add_threats()
	_add_marks()


func _add_sites() -> void:
	_section("UI_LOG_SECTION_SITES")
	for site in ShiftSites.TITLES.size():
		var shifts: int = Profile.site_shifts.get(site, 0)
		var key := "UI_LOG_SITE_ROW" if shifts > 0 else "UI_LOG_SITE_NEW"
		var row := _wrapped_label(_list, Color.WHITE if shifts > 0 else DIM_TEXT)
		row.text = tr(key).format({
			"site": tr(ShiftSites.TITLES[site]), "shifts": shifts, "surveys": Profile.site_surveys.get(site, 0),
		})


func _add_threats() -> void:
	_section("UI_LOG_SECTION_THREATS")
	for threat in Profile.Threat.size():
		var site := tr(ShiftSites.TITLES[Profile.THREAT_SITES[threat]])
		var seen := Profile.has_seen(threat as Profile.Threat)
		var name_row := _wrapped_label(_list, Color.WHITE if seen else DIM_TEXT)
		name_row.text = tr("UI_LOG_THREAT_ROW").format({
			"name": tr(Profile.THREAT_NAMES[threat]) if seen else "???", "site": site,
		})
		var tell := _wrapped_label(_list, DIM_TEXT)
		tell.text = tr(Profile.THREAT_TELLS[threat]) if seen else tr("UI_LOG_THREAT_UNSEEN")


func _add_marks() -> void:
	_section("UI_LOG_SECTION_MARKS")
	var picker := OptionButton.new()
	picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for mark in Profile.Mark.size():
		var unlocked := Profile.is_mark_unlocked(mark as Profile.Mark)
		var text := tr(Profile.MARK_NAMES[mark])
		if not unlocked:
			text = tr("UI_LOG_MARK_LOCKED").format({"mark": text, "goal": tr(Profile.MARK_GOALS[mark]).format({
				"reports": Profile.SURVEYOR_REPORTS, "threats": Profile.Threat.size(),
				"sites": ShiftSites.TITLES.size(),
			})})
		picker.add_item(text, mark)
		picker.set_item_disabled(mark, not unlocked)
	picker.select(Profile.worn_mark())
	picker.item_selected.connect(_on_mark_selected)
	_list.add_child(picker)
	_wrapped_label(_list, DIM_TEXT).text = tr("UI_LOG_MARK_HINT")


func _section(key: String) -> void:
	var header := Label.new()
	header.text = key
	header.add_theme_font_size_override(&"font_size", SECTION_SIZE)
	_list.add_child(header)


func _wrapped_label(parent: Control, colour: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override(&"font_color", colour)
	parent.add_child(label)
	return label


func _on_mark_selected(index: int) -> void:
	Profile.choose_mark(index as Profile.Mark)


func _on_locale_changed(_locale: String) -> void:
	if visible:
		refresh()
