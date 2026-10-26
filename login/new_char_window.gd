## The character creation step (decomp/spec/login-screens.md "Character creation"; UI/Login.img/NewChar): nine look
## rows (only the selected one shows its ◀ ▶), a standing preview, the four stats with their 9 free points rolled
## on every opening, the name box with its check, and OK / Cancel. The looks come from [CreationRules]; every list
## starts random and the gender arrows toggle the gender and roll every list again. Its scene
## (res://ui/<client>/LoginNewChar.tscn, made by [method build_extras]) holds every part but the preview avatar.
class_name NewCharWindow
extends Control

## Check the name with the server (Check and OK both; the "available" box's OK creates the character).
signal check_requested(character_name: String)
## Cancel: back to character select.
signal cancel_pressed
## A notice to show (a Notice/text key).
signal notice_requested(key: String)

const UI_NAME: String = "LoginNewChar"
const ART: String = "NewChar/"
const WINDOW_SIZE := Vector2(800, 600)
const ROWS: Array[String] = [
	"gender",
	"face",
	"hairstyle",
	"haircolor",
	"skincolor",
	"top",
	"bottom",
	"shoes",
	"weapon",
]
## Each row's nodes under "Rows/<row>".
const ROW_PARTS: Array[String] = ["Plain", "Selected", "Hit", "Value", "Previous", "Next"]
const STATS: Array[String] = ["str", "dex", "int", "luk"]
const STAT_KEYS: Array[String] = ["strength", "dexterity", "intelligence", "luck"]
const OPENING: NodePath = ^"Opening"
const ROWS_NODE: NodePath = ^"Rows"
const AP: NodePath = ^"AP"
const NAME: NodePath = ^"Name"
const CHECK: NodePath = ^"Check"
const OK_BUTTON: NodePath = ^"OK"
const CANCEL: NodePath = ^"Cancel"
const AVATAR_SPOT: NodePath = ^"AvatarSpot"
const VALUE_SIZE: int = 12
const VALUE_COLOR := Color.BLACK
const AP_SIZE: int = 24
const GENDER_NAMES: Array[String] = ["Male", "Female"]
const NAME_SIZE: int = 12
const NAME_INSET: int = 0
const NAME_BASELINE: int = 11

var _art: UiLayoutData
var _rules: CreationRules
var _gender: int = 0
## The chosen index in each row's list (hair color: the color index 0-7).
var _choice: Dictionary[String, int] = { }
var _stats: Array[int] = [4, 4, 4, 4]
var _selected_row: int = 0
var _row_nodes: Dictionary[String, Dictionary] = { }
var _stat_labels: Array[UiText] = []
var _stat_buttons: Array[TextureButton] = []
var _ap_label: UiText
var _avatar: Avatar
var _avatar_spot: Control
## The look the preview wears.
var _look: Array = []
var _name_edit: LineEdit
## Input is ignored while the step's camera moves.
var locked: bool = false


static func create() -> NewCharWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as NewCharWindow
	if window == null:
		window = NewCharWindow.new()
		window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the opening roll, the rows ("Rows/<row>/Plain", "Selected", "Hit",
## "Value", "Previous", "Next"), the stat board ("Stats/<stat>/Minus", "Plus", "Value"), the AP left, the name box,
## Check / OK / Cancel and the preview's spot.
func build_extras() -> void:
	_art = LoginArt.layout()
	size = WINDOW_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The scroll rolls open behind the rows, which show once it is open.
	var opening: UiAnimation = LoginArt.animation(
		_art,
		ART + "customize/animOpen",
		Vector2(_art.get_vector(ART + "vector:customize")),
		false,
	)
	opening.keep_last = true
	opening.playing = false
	_add(self, opening, String(OPENING))
	var rows: Control = _add(self, _group(), String(ROWS_NODE))
	rows.visible = false
	for row: String in ROWS:
		var group: Control = _add(rows, _group(), row)
		var plain: TextureRect = LoginArt.canvas(_art, ART + "customize/canvas:" + row, Vector2.ZERO)
		_add(group, plain, "Plain")
		_add(group, LoginArt.canvas(_art, ART + "customize/canvas:%s_selected" % row, Vector2.ZERO), "Selected")
		var hit := Control.new()
		hit.mouse_filter = Control.MOUSE_FILTER_STOP
		hit.position = plain.position
		hit.size = plain.size
		_add(group, hit, "Hit")
		_add(group, LoginArt.text("", VALUE_SIZE, false, VALUE_COLOR), "Value")
		_add(group, LoginArt.widget_button(_art, ART + "customize/button:%s_prev" % row), "Previous")
		_add(group, LoginArt.widget_button(_art, ART + "customize/button:%s_next" % row), "Next")
	_add(self, LoginArt.canvas(_art, ART + "stat/canvas:statback", Vector2.ZERO), "Statback")
	var stats: Control = _add(self, _group(), "Stats")
	for stat: String in STATS:
		var group: Control = _add(stats, _group(), stat)
		_add(group, LoginArt.widget_button(_art, ART + "stat/button:%s_prev" % stat), "Minus")
		_add(group, LoginArt.widget_button(_art, ART + "stat/button:%s_next" % stat), "Plus")
		_add(group, LoginArt.text("", VALUE_SIZE, false, VALUE_COLOR), "Value")
	_add(self, LoginArt.text("", AP_SIZE, false, VALUE_COLOR), String(AP))
	_add(self, _make_name_edit(), String(NAME))
	_add(self, LoginArt.widget_button(_art, ART + "button:check_name"), String(CHECK))
	_add(self, LoginArt.widget_button(_art, ART + "button:ok"), String(OK_BUTTON))
	_add(self, LoginArt.widget_button(_art, ART + "button:cancel"), String(CANCEL))
	var spot: Control = _add(self, _group(), String(AVATAR_SPOT))
	spot.position = Vector2(_art.get_vector(ART + "vector:avatar_pos"))


func _group() -> Control:
	var group := Control.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return group


func _add(parent: Node, node: Control, node_name: String) -> Control:
	node.name = node_name
	parent.add_child(node)
	return node


## The name box (white text on the board, at most 12 characters, no hint; cleared on every opening). The text
## starts 1 px in (the glyphs' own bearing), its baseline 11 px below the box's top (measured live).
func _make_name_edit() -> LineEdit:
	var edit := LineEdit.new()
	var font: Font = Assets.ui_font(NAME_SIZE)
	edit.max_length = int(_art.get_value(ART + "edit:edit_name/maxlen", CreationRules.NAME_MAX_LENGTH))
	edit.flat = true
	edit.add_theme_font_override(&"font", font)
	edit.add_theme_font_size_override(&"font_size", NAME_SIZE)
	edit.add_theme_color_override(&"font_color", Color.WHITE)
	edit.add_theme_constant_override(&"minimum_character_width", 0)
	var empty := StyleBoxEmpty.new()
	empty.set_content_margin_all(0)
	for style: StringName in [&"normal", &"focus", &"read_only"]:
		edit.add_theme_stylebox_override(style, empty)
	return edit


func _ready() -> void:
	_art = LoginArt.layout()
	_rules = Assets.creation_rules()
	for index: int in ROWS.size():
		var row: String = ROWS[index]
		var nodes: Dictionary = { }
		for part: String in ROW_PARTS:
			nodes[part] = get_node("%s/%s/%s" % [ROWS_NODE, row, part])
		_row_nodes[row] = nodes
		(nodes["Hit"] as Control).gui_input.connect(_on_row_input.bind(index))
		(nodes["Previous"] as TextureButton).pressed.connect(_cycle.bind(row, -1))
		(nodes["Next"] as TextureButton).pressed.connect(_cycle.bind(row, 1))
	for index: int in STATS.size():
		var minus: TextureButton = get_node("Stats/%s/Minus" % STATS[index])
		var plus: TextureButton = get_node("Stats/%s/Plus" % STATS[index])
		minus.pressed.connect(_change_stat.bind(index, -1))
		plus.pressed.connect(_change_stat.bind(index, 1))
		_stat_buttons.append_array([minus, plus])
		_stat_labels.append(get_node("Stats/%s/Value" % STATS[index]))
	_ap_label = get_node(AP)
	_avatar_spot = get_node(AVATAR_SPOT)
	_name_edit = get_node(NAME)
	_size_name_edit()
	LoginArt.ascii_only(_name_edit)
	_name_edit.text_submitted.connect(
		func(_text: String) -> void:
			_on_ok(),
	)
	(get_node(CHECK) as TextureButton).pressed.connect(_on_check)
	(get_node(OK_BUTTON) as TextureButton).pressed.connect(_on_ok)
	(get_node(CANCEL) as TextureButton).pressed.connect(
		func() -> void:
			if not locked:
				cancel_pressed.emit(),
	)
	var opening: UiAnimation = get_node(OPENING)
	opening.finished.connect(
		func() -> void:
			(get_node(ROWS_NODE) as Control).visible = true,
	)
	opening.play_once()
	if _rules != null:
		_gender = 1 if _rules.choosable_gender == 3 else 0
	_roll_looks()
	_roll_stats()
	_refresh()


## Places and sizes the name box here, in the tree with its overrides (the default theme's minimum height would stick
## otherwise).
func _size_name_edit() -> void:
	var top_left := Vector2(_art.get_vector(ART + "edit:edit_name/lt"))
	var bottom_right := Vector2(_art.get_vector(ART + "edit:edit_name/rb"))
	var font: Font = _name_edit.get_theme_font(&"font")
	var ascent: float = font.get_ascent(NAME_SIZE) if font != null else float(NAME_BASELINE)
	_name_edit.position = Vector2(top_left.x + NAME_INSET, top_left.y + NAME_BASELINE - ascent)
	_name_edit.size = Vector2(
		bottom_right.x - top_left.x - NAME_INSET,
		font.get_height(NAME_SIZE) if font != null else bottom_right.y - top_left.y,
	)


func _process(delta: float) -> void:
	if _avatar != null:
		_avatar.advance(delta * 1000.0)


func _on_row_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and not locked:
		_selected_row = index
		_refresh()


func _list(row: String) -> Array:
	if _rules == null or not _rules.looks.has(_gender):
		return []
	var parts: Dictionary = _rules.looks[_gender]
	match row:
		"gender":
			return [0, 1] if _rules.choosable_gender == 1 else [_gender]
		"hairstyle":
			return parts["hair"]
		"haircolor":
			return range(8)
		"skincolor":
			return _rules.skins
	return parts.get(row, [])


## Every list starts at a random entry (uniform per list).
func _roll_looks() -> void:
	for row: String in ROWS:
		if row != "gender":
			_choice[row] = randi_range(0, maxi(_list(row).size() - 1, 0))


## The 9 free points go one at a time to a random stat, skipping one already at 12 (CLogin__RollNewCharStats_q).
func _roll_stats() -> void:
	_stats = [CreationRules.STAT_MIN, CreationRules.STAT_MIN, CreationRules.STAT_MIN, CreationRules.STAT_MIN]
	var left: int = CreationRules.STAT_TOTAL - CreationRules.STAT_MIN * STATS.size()
	while left > 0:
		var index: int = randi_range(0, STATS.size() - 1)
		if _stats[index] < CreationRules.STAT_MAX:
			_stats[index] += 1
			left -= 1


func _cycle(row: String, direction: int) -> void:
	if locked:
		return
	if row == "gender":
		if _rules != null and _rules.choosable_gender == 1:
			_gender = 1 - _gender
			_roll_looks()
		_refresh()
		return
	var count: int = _list(row).size()
	if count > 0:
		_choice[row] = posmod(_choice.get(row, 0) + direction, count)
	_refresh()


func _change_stat(index: int, direction: int) -> void:
	if locked:
		return
	var value: int = _stats[index] + direction
	if value < CreationRules.STAT_MIN or value > CreationRules.STAT_MAX:
		return
	if direction > 0 and _get_ap_left() <= 0:
		return
	_stats[index] = value
	_refresh()


func _get_ap_left() -> int:
	var total: int = 0
	for value: int in _stats:
		total += value
	return CreationRules.STAT_TOTAL - total


## The chosen hair id: the hairstyle's id for the chosen color.
func _get_hair() -> int:
	var styles: Array = _list("hairstyle")
	if styles.is_empty():
		return 0
	var colors: Array = (_rules.looks[_gender]["hair_colors"] as Dictionary).get(styles[_choice["hairstyle"]], [])
	return int(colors[_choice["haircolor"]]) if _choice["haircolor"] < colors.size() else int(styles[0])


## The character as chosen (a create request's keys).
func get_choice() -> Dictionary:
	var choice: Dictionary = {
		"name": _name_edit.text,
		"gender": _gender,
		"skin": int(_list("skincolor")[_choice["skincolor"]]),
		"face": int(_list("face")[_choice["face"]]),
		"hair": _get_hair(),
		"top": int(_list("top")[_choice["top"]]),
		"bottom": int(_list("bottom")[_choice["bottom"]]),
		"shoes": int(_list("shoes")[_choice["shoes"]]),
		"weapon": int(_list("weapon")[_choice["weapon"]]),
	}
	for index: int in STAT_KEYS.size():
		choice[STAT_KEYS[index]] = _stats[index]
	return choice


func _refresh() -> void:
	if _rules == null:
		return
	var choice: Dictionary = get_choice()
	for index: int in ROWS.size():
		var row: String = ROWS[index]
		var nodes: Dictionary = _row_nodes[row]
		var selected: bool = index == _selected_row
		for key: String in ["Previous", "Next", "Selected"]:
			(nodes[key] as Control).visible = selected
		var value: UiText = nodes["Value"]
		value.text = _row_text(row, choice)
		var at := Vector2(_art.get_vector(ART + "customize/vector:%s_text" % row))
		LoginArt.center_text(value, at.x, at.y)
	for index: int in STATS.size():
		var label: UiText = _stat_labels[index]
		label.text = str(_stats[index])
		var at := Vector2(_art.get_vector(ART + "stat/vector:%s_text" % STATS[index]))
		LoginArt.center_text(label, at.x, at.y)
		_stat_buttons[index * 2].disabled = _stats[index] <= CreationRules.STAT_MIN
		_stat_buttons[index * 2 + 1].disabled = _stats[index] >= CreationRules.STAT_MAX or _get_ap_left() <= 0
	_ap_label.text = str(_get_ap_left())
	var ap_at := Vector2(_art.get_vector(ART + "stat/vector:ap_text"))
	LoginArt.center_text(_ap_label, ap_at.x, ap_at.y)
	# The preview restarts its animation only when the look changes (an arrow), not on a row click.
	var look: Array = LoginArt.make_look(
		choice["skin"],
		choice["face"],
		choice["hair"],
		[choice["top"], choice["bottom"], choice["shoes"], choice["weapon"]],
	)
	if look == _look:
		return
	_look = look
	if _avatar != null:
		_avatar.queue_free()
	_avatar = LoginArt.avatar(look)
	_avatar_spot.add_child(_avatar)


func _row_text(row: String, choice: Dictionary) -> String:
	match row:
		"gender":
			return GENDER_NAMES[_gender]
		"haircolor":
			return str(_art.get_value("HairColorName/%d" % _choice["haircolor"], ""))
		"skincolor":
			return _part_name("", Player.HEAD_ID + int(choice["skin"]))
		"face":
			return _part_name("Face", choice["face"])
		"hairstyle":
			return _part_name("Hair", choice["hair"])
	var key: String = { "top": "top", "bottom": "bottom", "shoes": "shoes", "weapon": "weapon" }[row]
	var item_id: int = int(choice[key])
	return _part_name(EquipSlots.get_category(item_id), item_id)


func _part_name(category: String, item_id: int) -> String:
	var part: AvatarPartData = Assets.avatar_part(category, item_id)
	return part.item_name if part != null else ""


## The client's own checks before it asks the server (empty name: nothing; AP left: "use all AP").
func _check_locally() -> bool:
	var character_name: String = _name_edit.text
	if character_name.is_empty():
		return false
	if _get_ap_left() != 0:
		notice_requested.emit("useAllAP")
		return false
	if not CreationRules.is_name_well_formed(character_name):
		notice_requested.emit("cannotUseThisName")
		return false
	return true


func _on_check() -> void:
	if not locked and _check_locally():
		check_requested.emit(_name_edit.text)


## OK runs the same check as Check: the "available" box's OK then creates the character.
func _on_ok() -> void:
	_on_check()
