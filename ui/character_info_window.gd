## The Character Info window (ui-windows.md 35-36; UI/CharacterInfo.img/RemoteInfo, window 17): 320 × 183 with
## "backgrnd_detail" at (8, 25); the character's avatar at (68, 119); its name centered on x 67 at y 129 (Arial 12
## white, cut to 84 px); level, job, fame and guild ("-": no guilds) at x 208 on rows 55 / 74 / 93 / 112 (Arial 12
## black) with labels centered on x 165 ("labelOffset" −43; "LEVEL", "JOB", "FAME" in Arial 11 white; "GUILD" Arial 12
## #E5A7C1). Basic's BtClose at (300, 7) closes it (measured from live screenshots). Buttons:
## party (130, 133), trade (223, 133), item list (214, 26), citizenship (130, 26), fame up / down (285, 94) /
## (298, 94). Party needs another character and (no party or the leader); trade another character; the fame buttons
## another character and no fame block. Opens in the screen's center; Esc closes it; dragged by its top 20 px
## (assumed). The item list button toggles [CharacterItemList] at x 317 (measured); trade asks the character to trade.
## The active citizenship's grade badge (UI/Citizenship.img/badge/<grade − 1>) sits at (90, 34) (measured); the
## citizenship button asks for [CitizenshipInfoWindow]. When the character has a pet out, "button:showPet" (245, 160)
## unfolds the pet panel ([PetInfoPanel]) at PetInfo's "wndOffset" (0, 155) over the tall "backgrnd_max" (320 × 311;
## live 2026-10-24_12-49-43); the panel's own button folds it again. Its scene
## (res://ui/<client>/CharacterInfoWindow.tscn, made by [method build_extras]) holds the art, the avatar, the texts
## and the buttons; the pet panel and the item list are their own scenes.
class_name CharacterInfoWindow
extends MapleWindow

signal fame_requested(character_id: int, up: bool)
signal party_requested(name_text: String)
signal trade_requested(character_id: int)
signal citizenship_requested

const UI_NAME: String = "CharacterInfo"
const SCENE_NAME: String = "CharacterInfoWindow"
const ROOT: String = "RemoteInfo/"
const AVATAR_AT := Vector2(68, 119)
const NAME_CENTER_X: float = 67.0
const NAME_TOP: float = 129.0
const NAME_WIDTH: float = 84.0
const VALUE_X: float = 208.0
const LABEL_X: float = 165.0
const ROW_TOPS: Array[float] = [55.0, 74.0, 93.0, 112.0]
const LABELS: Array[String] = ["LEVEL", "JOB", "FAME", "GUILD"]
const GUILD_COLOR := Color8(0xE5, 0xA7, 0xC1)
const NO_GUILD: String = "-"
const DRAG_HEIGHT: float = 20.0
const BUTTONS: Array[String] = ["party", "trade", "toggleItemlist", "showCitizenship", "upPop", "downPop"]
const CLOSE_AT := Vector2(300, 7)
const ITEM_LIST_AT := Vector2(317, 0)
const BADGE_AT := Vector2(90, 34)
const BACKGROUND: NodePath = ^"Background"
const AVATAR: NodePath = ^"Avatar"
const NAME: NodePath = ^"Name"
const BADGE: NodePath = ^"Badge"
const SHOW_PET: NodePath = ^"showPet"

var character_id: int = 0
var character_name: String = ""
var level: int = 0
var job: int = 0
var fame: int = 0
var look: Array = []
## The character's equipped item ids, in slot order.
var items: Array = []
## Where the item list's tooltips go (the HUD's popups).
var tool_tip_layer: Control
## The viewer's own stats, for the item tooltips' requirement colors.
var stats: CharacterStats:
	set(value):
		stats = value
		if _item_list != null:
			_item_list.stats = value
## The citizenship record text ([constant Citizenship.RECORD]), and whether any character of the account has
## citizenship (else the CITIZENSHIP button is disabled; live).
var citizenship: String = ""
var account_citizen: bool = false
## The character's home name per citizenship record (index = town − 1; "" without a house there).
var home_names: Array = []
## The character's summoned pet ([method ServerPets.get_info]; empty without one), and whether its panel is unfolded.
var pet: Dictionary = { }
var pet_shown: bool = false
## Whether this is the local character's own window, and the client's fame block.
var own: bool = false
var fame_blocked: bool = false
## Whether the local character may invite (no party, or the leader).
var can_invite: bool = true
var _avatar: Avatar
var _item_list: CharacterItemList
## The citizenship panel ([method attach_side_panel]): it sits where the item list does, moves with the card, and only
## one of the two shows (live).
var side_panel: Control
var _background: TextureRect
var _pet_panel: PetInfoPanel


func _init() -> void:
	drag_height = DRAG_HEIGHT


static func create() -> CharacterInfoWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as CharacterInfoWindow
	if window != null:
		return window
	window = CharacterInfoWindow.new()
	window.build_extras()
	return window


## Shows [param info] ([method FamePackets.character_info]'s fields).
func show_info(info: Dictionary, is_own: bool) -> void:
	character_id = int(info["character_id"])
	character_name = str(info["name"])
	level = int(info["level"])
	job = int(info["job"])
	fame = int(info["fame"])
	look = info.get("look", [])
	items = info.get("items", [])
	citizenship = str(info.get("citizenship", ""))
	account_citizen = bool(info.get("account_citizen", false))
	home_names = info.get("home_names", [])
	pet = info.get("pet", { })
	if bool(info.get("show_pet", false)):
		pet_shown = true
	if pet.is_empty():
		pet_shown = false
	own = is_own
	if is_inside_tree():
		_item_list.set_items(items)
		_avatar.wear(look)
		_avatar.show_action(_avatar.stand_action, false)
		refresh()


## Shows pet [param new_pet] ([method ServerPets.get_info]'s fields; empty: none out) while the card is open: the
## owner's pet client calls it on every change (summoned, put away, renamed, fed, its closeness, level or equip).
func set_pet(new_pet: Dictionary) -> void:
	pet = new_pet
	if pet.is_empty():
		pet_shown = false
	if is_inside_tree():
		refresh()


## Adds the window's nodes (saved with its scene): the backgrounds, the avatar, the name, badge, labels and values,
## the buttons and Basic's close button.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = String(BACKGROUND)
	add_child(background)
	size = background.size
	var detail: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd_detail")
	detail.name = "Detail"
	detail.position = -Vector2(layout.get_canvas(ROOT + "backgrnd_detail").origin)
	add_child(detail)
	var avatar := Avatar.new()
	avatar.name = String(AVATAR)
	avatar.position = AVATAR_AT
	add_child(avatar)
	add_child(_make_text(String(NAME), 12, Color.WHITE, Vector2(0, NAME_TOP)))
	var badge := TextureRect.new()
	badge.name = String(BADGE)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.position = BADGE_AT
	add_child(badge)
	for index: int in ROW_TOPS.size():
		var label_size: int = 12 if index == 3 else 11
		var label: UiText = _make_text(
			"Label%d" % index,
			label_size,
			GUILD_COLOR if index == 3 else Color.WHITE,
			Vector2(0, ROW_TOPS[index]),
		)
		label.text = LABELS[index]
		var font: Font = label.font
		if font != null:
			var label_width: float = font.get_string_size(LABELS[index], HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
			label.position.x = floorf(LABEL_X - label_width / 2.0)
		add_child(label)
		add_child(_make_text("Value%d" % index, 12, Color.BLACK, Vector2(VALUE_X, ROW_TOPS[index])))
	var show_pet: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:showPet")
	show_pet.name = String(SHOW_PET)
	add_child(show_pet)
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name
		add_child(button)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, "BtClose")
		close.name = "BtClose"
		close.position = CLOSE_AT
		add_child(close)


static func _make_text(text_name: String, font_size: int, color: Color, at: Vector2) -> UiText:
	var text := UiText.new()
	text.name = text_name
	text.font = Assets.ui_font(font_size)
	text.font_size = font_size
	text.color = color
	text.position = at
	return text


## The avatar plays its stand animation (and blinks), like live's card.
func _process(delta: float) -> void:
	if _avatar != null:
		_avatar.advance(delta * 1000.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null or not has_node(AVATAR):
		return
	_background = get_node(BACKGROUND)
	_avatar = get_node(AVATAR)
	_avatar.wear(look)
	_avatar.show_action(_avatar.stand_action, false)
	# The pet panel is its own scene, drawn under the buttons.
	_pet_panel = PetInfoPanel.create()
	_pet_panel.position = Vector2(layout.get_vector("PetInfo/vector:wndOffset"))
	_pet_panel.visible = false
	_pet_panel.hide_requested.connect(
		func() -> void:
			pet_shown = false
			refresh(),
	)
	var show_pet: TextureButton = get_node(SHOW_PET)
	add_child(_pet_panel)
	move_child(_pet_panel, show_pet.get_index())
	show_pet.pressed.connect(
		func() -> void:
			pet_shown = true
			refresh(),
	)
	for button_name: String in BUTTONS:
		var button: TextureButton = get_node(button_name)
		button.pressed.connect(_on_button.bind(button_name))
	var close: TextureButton = get_node_or_null(^"BtClose")
	if close != null:
		close.pressed.connect(
			func() -> void:
				visible = false,
		)
	_item_list = CharacterItemList.create()
	_item_list.name = "ItemList"
	_item_list.items = items
	_item_list.tool_tip_layer = tool_tip_layer
	_item_list.stats = stats
	_item_list.position = ITEM_LIST_AT
	_item_list.visible = false
	add_child(_item_list)
	refresh()


func refresh() -> void:
	var other: bool = not own
	(get_node("party") as TextureButton).disabled = not (other and can_invite)
	(get_node("trade") as TextureButton).disabled = not other
	(get_node("showCitizenship") as TextureButton).disabled = not account_citizen
	for button_name: String in ["upPop", "downPop"]:
		(get_node(button_name) as TextureButton).disabled = not other or fame_blocked
	var unfolded: bool = pet_shown and not pet.is_empty()
	(get_node(SHOW_PET) as TextureButton).visible = not pet.is_empty() and not unfolded
	_pet_panel.visible = unfolded
	if unfolded:
		_pet_panel.show_pet(pet)
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var back: SpriteData = (
		layout.get_canvas(ROOT + ("backgrnd_max" if unfolded else "backgrnd")) if layout != null else null
	)
	if back != null:
		_background.texture = back.texture
		_background.size = back.texture.get_size()
		size = _background.size
	_show_texts()


## The name (cut to 84 px, centered on x 67), the citizenship badge and the values.
func _show_texts() -> void:
	var name_text: UiText = get_node(NAME)
	var font: Font = name_text.font
	if font == null:
		return
	var shown: String = TextFormat.cut_to_width(character_name, font, 12, NAME_WIDTH, "")
	name_text.text = shown
	name_text.position.x = floorf(
		NAME_CENTER_X - font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2.0
	)
	var grade: int = Citizenship.get_active_grade(citizenship)
	var badges: UiLayoutData = Assets.ui_layout(CitizenshipInfoWindow.BADGES_UI) if grade >= 1 else null
	var badge_art: SpriteData = badges.get_canvas("badge/%d" % (grade - 1)) if badges != null else null
	var badge: TextureRect = get_node(BADGE)
	badge.texture = badge_art.texture if badge_art != null else null
	badge.size = badge_art.texture.get_size() if badge_art != null else Vector2.ZERO
	var values: Array[String] = [str(level), str(CharacterStats.JOB_NAMES.get(job, "")), str(fame), NO_GUILD]
	for index: int in values.size():
		(get_node("Value%d" % index) as UiText).text = values[index]


## The citizenship records by town, for [CitizenshipInfoWindow].
func get_citizenship_records() -> Dictionary:
	var records: Dictionary = { }
	for town: int in Citizenship.TOWNS:
		var record: Dictionary = Citizenship.get_town(citizenship, town)
		record["home_name"] = str(home_names[town - 1]) if town - 1 < home_names.size() else ""
		records[town] = record
	return records


## Takes [param panel] (the citizenship window) as part of the card, at the item list's place.
func attach_side_panel(panel: Control) -> void:
	side_panel = panel
	# Closing the card closes it too (it isn't a window of its own for Esc). A method, not a lambda holding the panel:
	# a freed capture logs "Lambda capture ... was freed" on every call.
	if not visibility_changed.is_connected(_hide_side_panel):
		visibility_changed.connect(_hide_side_panel)
	if panel.get_parent() != self:
		if panel.get_parent() != null:
			panel.get_parent().remove_child(panel)
		add_child(panel)
	panel.position = ITEM_LIST_AT


func _hide_side_panel() -> void:
	if not visible and is_instance_valid(side_panel):
		side_panel.visible = false


func _on_button(button_name: String) -> void:
	match button_name:
		"party":
			party_requested.emit(character_name)
		"upPop", "downPop":
			fame_requested.emit(character_id, button_name == "upPop")
		"trade":
			trade_requested.emit(character_id)
		"toggleItemlist":
			_item_list.visible = not _item_list.visible
			if _item_list.visible and side_panel != null:
				side_panel.visible = false
		"showCitizenship":
			if side_panel != null and side_panel.visible:
				side_panel.visible = false
			else:
				_item_list.visible = false
				citizenship_requested.emit()


func _gui_input(event: InputEvent) -> void:
	handle_title_drag(event)
