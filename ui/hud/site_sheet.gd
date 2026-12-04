class_name SiteSheet
extends VBoxContainer
## Final-shift sheet on the results screen: one card per final site with its
## seeded variant, risk and loot. The host picks; the crew sees the same cards.

const CARD_FONT_SIZE: int = 15
const SELECTED_COLOR: Color = Color("#f5ce82")

var _title: Label
var _cards: Array[Button] = []
var _group: ButtonGroup = ButtonGroup.new()
var _locked: bool = false


func _ready() -> void:
	add_theme_constant_override(&"separation", 6)
	_title = Label.new()
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	for site in ShiftSites.FINAL_SITES:
		var card := Button.new()
		card.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		card.toggle_mode = true
		card.button_group = _group
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_theme_font_size_override(&"font_size", CARD_FONT_SIZE)
		card.add_theme_color_override(&"font_pressed_color", SELECTED_COLOR)
		card.add_theme_color_override(&"font_hover_pressed_color", SELECTED_COLOR)
		card.pressed.connect(_on_card_pressed.bind(site))
		row.add_child(card)
		_cards.append(card)


func refresh() -> void:
	var is_host := multiplayer.is_server()
	_title.text = tr("ROUND_SITE_SHEET_HOST" if is_host else "ROUND_SITE_SHEET_WAIT")
	for index in _cards.size():
		var site := ShiftSites.FINAL_SITES[index]
		var card := _cards[index]
		card.text = card_text(site, Net.offered_seed(site))
		card.set_pressed_no_signal(site == Net.final_site)
		card.disabled = not is_host or _locked


## Stops further picks once the host moves on to the next shift.
func lock() -> void:
	_locked = true
	refresh()


static func card_text(site: ShiftSites.Site, seed_value: int) -> String:
	var variant := ShiftSites.variant_for(site, seed_value)
	var counts := ShiftSites.loot_counts(ShiftSites.rows_for(site, ShiftSites.variant_modules(site, variant)))
	var lines: PackedStringArray = [
		TranslationServer.translate(ShiftSites.TITLES[site]),
		TranslationServer.translate(ShiftSites.variant_key(site, variant)),
		TranslationServer.translate("ROUND_SITE_RISK").format({
			"risk": TranslationServer.translate(ShiftSites.RISK_KEYS[ShiftSites.risk_level(site, variant)]),
		}),
		TranslationServer.translate("ROUND_SITE_LOOT").format({"small": counts.x, "bulky": counts.y}),
		TranslationServer.translate(ShiftSites.variant_note_key(site, variant)),
	]
	return "\n".join(lines)


func _on_card_pressed(site: ShiftSites.Site) -> void:
	if multiplayer.is_server() and not _locked:
		Net.choose_final_site(site)
