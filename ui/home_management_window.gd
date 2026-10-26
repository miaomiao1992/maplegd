## Home Management (decomp/spec/housing.md 11; UI/Housing.img/HomeManagement, 341 × 341, modal): HOME INFO / SETTING
## / DECORATE (SP 6188 / 6192 / 6195, Arial 12 bold #24476B), the labels (Arial 11 white) centered on x 69, the values
## at x 138 (Arial 12 #24476B): the home name (its edit button shows a 20-byte edit), the resident (its edit button the
## account's characters), the start date MM/DD/YYYY; the access combo (Locked / Password / Open) with Set Password
## (only for Password) and Kick Out All; the pet combo (Default / Roam Freely); the placed / max counts per category;
## Home Decoration (edit mode). Confirm saves the name, resident, access (+ the new password) and pet; Password access
## without a password: "Password must be 4 characters using 0-9 or *." (SP 6172). Cancel / Esc close it. Its scene
## (res://ui/<client>/HomeManagementWindow.tscn, made by [method build_extras]) holds the art, the section titles,
## labels and values, the name edit, the three combos and the buttons.
class_name HomeManagementWindow
extends Control

signal save_requested(fields: Dictionary)
signal kick_requested
signal decoration_requested
signal password_wanted(on_password: Callable)

const UI_NAME: String = "Housing"
const SCENE_NAME: String = "HomeManagementWindow"
const ROOT: String = "HomeManagement/"
const TEXT_COLOR := Color8(0x24, 0x47, 0x6B)
const FONT_SIZE: int = 12
const LABEL_SIZE: int = 11
const SECTIONS: Array[Array] = [
	["HOME INFO", "vector:posSectionHomeInfo"],
	["SETTING", "vector:posSectionSetting"],
	["DECORATE", "vector:posSectionDecorate"],
]
const LABELS: Array[Array] = [
	["HOME NAME", "vector:posLabelHomeName"],
	["RESIDENT", "vector:posLabelResident"],
	["START DATE", "vector:posLabelStartDate"],
	["ACCESS SETTING", "vector:posLabelAccessType"],
	["PET BEHAVIOR", "vector:posLabelPet"],
	["FURNITURE & DECOR", "vector:posLabelFurniture"],
	["STORAGE", "vector:posLabelStorage"],
	["TRAINING", "vector:posLabelTraining"],
	["CRAFTING STATIONS", "vector:posLabelCrafting"],
]
const COUNT_AT: Array[String] = [
	"vector:posFurnitureCount",
	"vector:posStorageCount",
	"vector:posTrainingCount",
	"vector:posCraftingCount",
]
const ACCESS_NAMES: Array[String] = ["Locked", "Password", "Open"]
const PET_NAMES: Array[String] = ["Default", "Roam Freely"]
const COMBO_FONT_SIZE: int = 11
const NAME_LIMIT: int = 20
const NO_PASSWORD: String = "Password must be 4 characters using 0-9 or *."
const BUTTON_NAMES: Array[String] = [
	"editHomeName",
	"editResident",
	"setPassword",
	"kickOutAll",
	"homeDecoration",
	"confirm",
	"cancel",
]
const HOME_NAME: NodePath = ^"Content/HomeName"
const RESIDENT_NAME: NodePath = ^"Content/ResidentName"
const START_DATE: NodePath = ^"Content/StartDate"
const NAME_EDIT: NodePath = ^"NameEdit"
const RESIDENT: NodePath = ^"Resident"
const ACCESS: NodePath = ^"Access"
const PET: NodePath = ^"Pet"

var data: Dictionary = { }
var _name_edit: LineEdit
var _resident: UiComboBox
var _access: UiComboBox
var _pet: UiComboBox
var _set_password: TextureButton
var _new_password: String = ""
var _characters: Array = []


static func create(management: Dictionary) -> HomeManagementWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var window: HomeManagementWindow
	if ResourceLoader.exists(path):
		window = load(path).instantiate() as HomeManagementWindow
	else:
		window = HomeManagementWindow.new()
		window.build_extras()
	window.data = management
	return window


## Adds the window's nodes (saved with its scene): the background; the section titles, labels, values and counts;
## the name edit, the resident / access / pet combos and the buttons.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var content := Control.new()
	content.name = "Content"
	content.size = size
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	for index: int in SECTIONS.size():
		content.add_child(
			_make_text(
				"Section%d" % index,
				FONT_SIZE,
				TEXT_COLOR,
				Vector2(layout.get_vector(ROOT + str(SECTIONS[index][1]))),
				str(SECTIONS[index][0]),
				true,
			)
		)
	var small: Font = Assets.ui_font(LABEL_SIZE)
	for index: int in LABELS.size():
		var at := Vector2(layout.get_vector(ROOT + str(LABELS[index][1])))
		var width: float = (
			small.get_string_size(str(LABELS[index][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x if small != null else 0.0
		)
		content.add_child(
			_make_text(
				"Label%d" % index,
				LABEL_SIZE,
				Color.WHITE,
				Vector2(floorf(at.x - width / 2.0), at.y),
				str(LABELS[index][0]),
			)
		)
	for entry: Array in [
		[HOME_NAME, "vector:posHomeName"],
		[RESIDENT_NAME, "vector:posResidentName"],
		[START_DATE, "vector:posStartDate"],
	]:
		content.add_child(
			_make_text(
				String(entry[0]).get_file(),
				FONT_SIZE,
				TEXT_COLOR,
				Vector2(layout.get_vector(ROOT + str(entry[1]))),
			)
		)
	for index: int in COUNT_AT.size():
		content.add_child(
			_make_text("Count%d" % index, FONT_SIZE, TEXT_COLOR, Vector2(layout.get_vector(ROOT + COUNT_AT[index])))
		)
	var name_edit: LineEdit = RoomChatLog.make_plain_input(NAME_LIMIT)
	name_edit.name = String(NAME_EDIT)
	var name_lt := Vector2(layout.get_vector(ROOT + "edit:homeName/lt"))
	name_edit.position = name_lt + Vector2(1, -2)
	name_edit.size = Vector2(layout.get_vector(ROOT + "edit:homeName/rb")) - name_lt + Vector2(0, 4)
	name_edit.visible = false
	add_child(name_edit)
	# The edit's white field over its lt–rb rect, behind the text and shown with it (audit P56-14; M: no border).
	var field := ColorRect.new()
	field.name = "Field"
	field.color = Color.WHITE
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.show_behind_parent = true
	field.position = name_lt - name_edit.position
	field.size = Vector2(layout.get_vector(ROOT + "edit:homeName/rb")) - name_lt
	name_edit.add_child(field)
	for entry: Array in [[RESIDENT, "combo:resident"], [ACCESS, "combo:accessType"], [PET, "combo:pet"]]:
		add_child(_make_combo(layout, String(entry[0]), str(entry[1])))
	(get_node(RESIDENT) as CanvasItem).visible = false
	for button_name: String in BUTTON_NAMES:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not has_node(NAME_EDIT):
		return
	_name_edit = get_node(NAME_EDIT)
	LoginArt.ascii_only(_name_edit)
	_name_edit.text = str(data.get("home_name", ""))
	_characters = data.get("characters", [])
	var names: Array[String] = []
	var resident_index: int = 0
	for index: int in _characters.size():
		names.append(str((_characters[index] as Dictionary).get("name", "")))
		if int((_characters[index] as Dictionary).get("id", 0)) == int(data.get("resident_id", 0)):
			resident_index = index
	_resident = _fill_combo(RESIDENT, names, resident_index)
	_access = _fill_combo(ACCESS, ACCESS_NAMES, int(data.get("access", ServerHousing.ACCESS_OPEN)))
	_access.chosen.connect(
		func(_index: int) -> void:
			_refresh(),
	)
	_pet = _fill_combo(PET, PET_NAMES, int(data.get("pet", 0)))
	var actions: Dictionary[String, Callable] = {
		"editHomeName": _edit_name,
		"editResident": _edit_resident,
		"setPassword": _ask_password,
		"kickOutAll": func() -> void:
			kick_requested.emit(),
		"homeDecoration": func() -> void:
			decoration_requested.emit(),
		"confirm": _confirm,
		"cancel": func() -> void:
			queue_free(),
	}
	for button_name: String in BUTTON_NAMES:
		var button: TextureButton = get_node(button_name)
		Hud.add_button_sounds(button)
		button.pressed.connect(actions[button_name])
	_set_password = get_node(^"setPassword")
	var start: Dictionary = Time.get_date_dict_from_unix_time(int(data.get("start", 0)))
	(get_node(START_DATE) as UiText).text = "%02d/%02d/%04d" % [
		int(start["month"]),
		int(start["day"]),
		int(start["year"]),
	]
	var counts: Array = data.get("counts", [0, 0, 0, 0])
	var limits: Array = data.get("limits", ServerHousing.START_LIMITS)
	for index: int in COUNT_AT.size():
		(get_node("Content/Count%d" % index) as UiText).text = "%d / %d" % [int(counts[index]), int(limits[index])]
	_refresh()


static func _make_text(
	text_name: String,
	font_size: int,
	color: Color,
	at: Vector2,
	text: String = "",
	bold: bool = false,
) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size, bold)
	line.font_size = font_size
	line.color = color
	line.position = at
	line.text = text
	return line


static func _make_combo(layout: UiLayoutData, combo_name: String, path: String) -> UiComboBox:
	var lt := Vector2(layout.get_vector(ROOT + path + "/lt"))
	var rb := Vector2(layout.get_vector(ROOT + path + "/rb"))
	var combo := UiComboBox.new([], rb - lt)
	combo.name = combo_name
	# fType 36 (Arial 11) and textLeft 8 (measured on the live screenshot).
	combo.font_size = COMBO_FONT_SIZE
	combo.text_left = float(layout.get_value(ROOT + path + "/textLeft", 8))
	combo.position = lt
	return combo


func _fill_combo(path: NodePath, names: Array[String], index: int) -> UiComboBox:
	var combo: UiComboBox = get_node(path)
	combo.options = names
	combo.selected = index
	return combo


## The Set Password button follows the access; the home name and resident show while not being edited.
func _refresh() -> void:
	_set_password.disabled = _access.selected != ServerHousing.ACCESS_PASSWORD
	var home_name: UiText = get_node(HOME_NAME)
	home_name.text = str(data.get("home_name", ""))
	home_name.visible = not _name_edit.visible
	var resident_name: UiText = get_node(RESIDENT_NAME)
	resident_name.text = str(data.get("resident_name", ""))
	resident_name.visible = not _resident.visible


func _edit_name() -> void:
	_name_edit.visible = true
	_name_edit.grab_focus()
	_refresh()


func _edit_resident() -> void:
	_resident.visible = true
	_refresh()


func _ask_password() -> void:
	password_wanted.emit(
		func(password: String) -> void:
			_new_password = password,
	)


func _confirm() -> void:
	var access: int = _access.selected
	if (
		access == ServerHousing.ACCESS_PASSWORD and _new_password.is_empty()
		and not bool(data.get("has_password", false))
	):
		var notice := NoticeDialog.show_text(NO_PASSWORD)
		get_parent().add_child(notice)
		return
	var fields: Dictionary = { "home_name": _name_edit.text.strip_edges(), "access": access, "pet": _pet.selected }
	if not _new_password.is_empty():
		fields["password"] = _new_password
	if _resident.selected < _characters.size():
		fields["resident_id"] = int((_characters[_resident.selected] as Dictionary).get("id", 0))
	save_requested.emit(fields)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
