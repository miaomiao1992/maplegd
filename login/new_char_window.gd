## The character creation step (decomp/spec/login-screens.md "Character creation"; UI/Login.img/NewChar): nine look
## rows (only the selected one shows its ◀ ▶), a standing preview, the four stats with their 9 free points rolled
## on every opening, the name box with its check, and OK / Cancel. The looks come from [CreationRules]; every list
## starts random and the gender arrows toggle the gender and roll every list again.
class_name NewCharWindow
extends Control

## Check the name with the server.
signal check_requested(character_name: String)
## Create the character ([param choice]: [method Packet.create_character]'s keys).
signal create_requested(choice: Dictionary)
## Cancel: back to character select.
signal cancel_pressed
## A notice to show (a Notice/text key).
signal notice_requested(key: String)

const ART: String = "NewChar/"
const WINDOW_SIZE := Vector2(800, 600)
const ROWS: Array[String] = ["gender", "face", "hairstyle", "haircolor", "skincolor", "top", "bottom", "shoes",
	"weapon"]
const STATS: Array[String] = ["str", "dex", "int", "luk"]
const STAT_KEYS: Array[String] = ["strength", "dexterity", "intelligence", "luck"]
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
var _choice: Dictionary[String, int] = {}
var _stats: Array[int] = [4, 4, 4, 4]
var _selected_row: int = 0
var _rows := Control.new()
var _row_nodes: Dictionary[String, Dictionary] = {}
var _stat_labels: Array[UiText] = []
var _stat_buttons: Array[TextureButton] = []
var _ap_label: UiText
var _avatar: Avatar
var _name_edit := LineEdit.new()
## Input is ignored while the step's camera moves.
var locked: bool = false


static func create() -> NewCharWindow:
	var window := NewCharWindow.new()
	window._art = LoginArt.layout()
	window._rules = Assets.creation_rules()
	window._build()
	return window


func _build() -> void:
	size = WINDOW_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.visible = false
	# The scroll rolls open behind the rows, which show once it is open.
	var opening: UiAnimation = LoginArt.animation(_art, ART + "customize/animOpen",
			Vector2(_art.get_vector(ART + "vector:customize")), false)
	opening.keep_last = true
	add_child(opening)
	add_child(_rows)
	opening.play_once()
	opening.finished.connect(func() -> void: _rows.visible = true)
	for index: int in ROWS.size():
		_build_row(index)
	var statback: TextureRect = LoginArt.canvas(_art, ART + "stat/canvas:statback", Vector2.ZERO)
	if statback != null:
		add_child(statback)
	for index: int in STATS.size():
		var minus: TextureButton = LoginArt.widget_button(_art, ART + "stat/button:%s_prev" % STATS[index])
		var plus: TextureButton = LoginArt.widget_button(_art, ART + "stat/button:%s_next" % STATS[index])
		minus.pressed.connect(_change_stat.bind(index, -1))
		plus.pressed.connect(_change_stat.bind(index, 1))
		add_child(minus)
		add_child(plus)
		_stat_buttons.append_array([minus, plus])
		var label: UiText = LoginArt.text("", VALUE_SIZE, false, VALUE_COLOR)
		add_child(label)
		_stat_labels.append(label)
	_ap_label = LoginArt.text("", AP_SIZE, false, VALUE_COLOR)
	add_child(_ap_label)
	_build_name_edit()
	var check: TextureButton = LoginArt.widget_button(_art, ART + "button:check_name")
	check.pressed.connect(_on_check)
	add_child(check)
	var ok: TextureButton = LoginArt.widget_button(_art, ART + "button:ok")
	ok.pressed.connect(_on_ok)
	add_child(ok)
	var cancel: TextureButton = LoginArt.widget_button(_art, ART + "button:cancel")
	cancel.pressed.connect(func() -> void: if not locked: cancel_pressed.emit())
	add_child(cancel)
	_avatar = Avatar.new()
	_avatar.position = Vector2(_art.get_vector(ART + "vector:avatar_pos"))
	add_child(_avatar)
	if _rules != null:
		_gender = 1 if _rules.choosable_gender == 3 else 0
	_roll_looks()
	_roll_stats()
	_refresh()


func _build_row(index: int) -> void:
	var row: String = ROWS[index]
	var plain: TextureRect = LoginArt.canvas(_art, ART + "customize/canvas:" + row, Vector2.ZERO)
	var selected: TextureRect = LoginArt.canvas(_art, ART + "customize/canvas:%s_selected" % row, Vector2.ZERO)
	var previous: TextureButton = LoginArt.widget_button(_art, ART + "customize/button:%s_prev" % row)
	var next: TextureButton = LoginArt.widget_button(_art, ART + "customize/button:%s_next" % row)
	var value: UiText = LoginArt.text("", VALUE_SIZE, false, VALUE_COLOR)
	var hit := Control.new()
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	if plain != null:
		hit.position = plain.position
		hit.size = plain.size
	hit.gui_input.connect(_on_row_input.bind(index))
	for node: Control in [plain, selected, hit, value, previous, next]:
		if node != null:
			_rows.add_child(node)
	previous.pressed.connect(_cycle.bind(row, -1))
	next.pressed.connect(_cycle.bind(row, 1))
	_row_nodes[row] = {"plain": plain, "selected": selected, "previous": previous, "next": next, "value": value}


## The name box (white text on the board, at most 12 characters, no hint; cleared on every opening). The text
## starts 1 px in (the glyphs' own bearing), its baseline 11 px below the box's top (measured live).
func _build_name_edit() -> void:
	var top_left := Vector2(_art.get_vector(ART + "edit:edit_name/lt"))
	var bottom_right := Vector2(_art.get_vector(ART + "edit:edit_name/rb"))
	var font: Font = Assets.ui_font(NAME_SIZE)
	var ascent: float = font.get_ascent(NAME_SIZE) if font != null else float(NAME_BASELINE)
	_name_edit.max_length = int(_art.get_value(ART + "edit:edit_name/maxlen", CreationRules.NAME_MAX_LENGTH))
	_name_edit.flat = true
	_name_edit.add_theme_font_override(&"font", font)
	_name_edit.add_theme_font_size_override(&"font_size", NAME_SIZE)
	_name_edit.add_theme_color_override(&"font_color", Color.WHITE)
	_name_edit.add_theme_constant_override(&"minimum_character_width", 0)
	var empty := StyleBoxEmpty.new()
	empty.set_content_margin_all(0)
	for style: StringName in [&"normal", &"focus", &"read_only"]:
		_name_edit.add_theme_stylebox_override(style, empty)
	_name_edit.text_submitted.connect(func(_text: String) -> void: _on_ok())
	add_child(_name_edit)
	_name_edit.position = Vector2(top_left.x + NAME_INSET, top_left.y + NAME_BASELINE - ascent)
	_name_edit.set_meta(&"size", Vector2(bottom_right.x - top_left.x - NAME_INSET,
			font.get_height(NAME_SIZE) if font != null else bottom_right.y - top_left.y))


# Sized once in the tree with its overrides, or the default theme's minimum height sticks.
func _ready() -> void:
	_name_edit.size = _name_edit.get_meta(&"size")


## Empties the name box (the "available" box's No).
func clear_name() -> void:
	_name_edit.text = ""


func _process(delta: float) -> void:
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


func _get_choice() -> Dictionary:
	var choice: Dictionary = {"name": _name_edit.text, "gender": _gender,
		"skin": int(_list("skincolor")[_choice["skincolor"]]), "face": int(_list("face")[_choice["face"]]),
		"hair": _get_hair(), "top": int(_list("top")[_choice["top"]]),
		"bottom": int(_list("bottom")[_choice["bottom"]]), "shoes": int(_list("shoes")[_choice["shoes"]]),
		"weapon": int(_list("weapon")[_choice["weapon"]])}
	for index: int in STAT_KEYS.size():
		choice[STAT_KEYS[index]] = _stats[index]
	return choice


func _refresh() -> void:
	if _rules == null:
		return
	var choice: Dictionary = _get_choice()
	for index: int in ROWS.size():
		var row: String = ROWS[index]
		var nodes: Dictionary = _row_nodes[row]
		var selected: bool = index == _selected_row
		for key: String in ["previous", "next", "selected"]:
			if nodes[key] != null:
				(nodes[key] as Control).visible = selected
		var value: UiText = nodes["value"]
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
	_avatar.queue_free()
	var position_of: Vector2 = _avatar.position
	_avatar = LoginArt.avatar(LoginArt.make_look(choice["skin"], choice["face"], choice["hair"],
			[choice["top"], choice["bottom"], choice["shoes"], choice["weapon"]]))
	_avatar.position = position_of
	add_child(_avatar)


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
	var key: String = {"top": "top", "bottom": "bottom", "shoes": "shoes", "weapon": "weapon"}[row]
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


func _on_ok() -> void:
	if not locked and _check_locally():
		create_requested.emit(_get_choice())
