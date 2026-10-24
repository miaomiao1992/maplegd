## Home Management (decomp/spec/housing.md 11; UI/Housing.img/HomeManagement, 341 × 341, modal): HOME INFO / SETTING
## / DECORATE (SP 6188 / 6192 / 6195, Arial 12 bold #24476B), the labels (Arial 11 white) centered on x 69, the values
## at x 138 (Arial 12 #24476B): the home name (its edit button shows a 20-byte edit), the resident (its edit button the
## account's characters), the start date MM/DD/YYYY; the access combo (Locked / Password / Open) with Set Password
## (only for Password) and Kick Out All; the pet combo (Default / Roam Freely); the placed / max counts per category;
## Home Decoration (edit mode). Confirm saves the name, resident, access (+ the new password) and pet; Password access
## without a password: "Password must be 4 characters using 0-9 or *." (SP 6172). Cancel / Esc close it.
class_name HomeManagementWindow
extends Control

signal save_requested(fields: Dictionary)
signal kick_requested
signal decoration_requested
signal password_wanted(on_password: Callable)

const UI_NAME: String = "Housing"
const ROOT: String = "HomeManagement/"
const TEXT_COLOR := Color8(0x24, 0x47, 0x6B)
const SECTIONS: Array[Array] = [["HOME INFO", "vector:posSectionHomeInfo"], ["SETTING", "vector:posSectionSetting"],
	["DECORATE", "vector:posSectionDecorate"]]
const LABELS: Array[Array] = [["HOME NAME", "vector:posLabelHomeName"], ["RESIDENT", "vector:posLabelResident"],
	["START DATE", "vector:posLabelStartDate"], ["ACCESS SETTING", "vector:posLabelAccessType"],
	["PET BEHAVIOR", "vector:posLabelPet"], ["FURNITURE & DECOR", "vector:posLabelFurniture"],
	["STORAGE", "vector:posLabelStorage"], ["TRAINING", "vector:posLabelTraining"],
	["CRAFTING STATIONS", "vector:posLabelCrafting"]]
const COUNT_AT: Array[String] = ["vector:posFurnitureCount", "vector:posStorageCount", "vector:posTrainingCount",
	"vector:posCraftingCount"]
const ACCESS_NAMES: Array[String] = ["Locked", "Password", "Open"]
const PET_NAMES: Array[String] = ["Default", "Roam Freely"]
const COMBO_FONT_SIZE: int = 11
const NO_PASSWORD: String = "Password must be 4 characters using 0-9 or *."

var data: Dictionary = {}
var _layout: UiLayoutData
var _layer: Control
var _name_edit: LineEdit
var _resident: UiComboBox
var _access: UiComboBox
var _pet: UiComboBox
var _set_password: TextureButton
var _new_password: String = ""
var _characters: Array = []


static func create(management: Dictionary) -> HomeManagementWindow:
	var window := HomeManagementWindow.new()
	window.data = management
	return window


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	_layer = Control.new()
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.draw.connect(_draw_window)
	add_child(_layer)
	_name_edit = RoomChatLog.make_input(20)
	var name_lt := Vector2(_layout.get_vector(ROOT + "edit:homeName/lt"))
	_name_edit.position = name_lt + Vector2(1, -2)
	_name_edit.size = Vector2(_layout.get_vector(ROOT + "edit:homeName/rb")) - name_lt + Vector2(0, 4)
	_name_edit.text = str(data.get("home_name", ""))
	_name_edit.visible = false
	add_child(_name_edit)
	_characters = data.get("characters", [])
	var names: Array[String] = []
	var resident_index: int = 0
	for index: int in _characters.size():
		names.append(str((_characters[index] as Dictionary).get("name", "")))
		if int((_characters[index] as Dictionary).get("id", 0)) == int(data.get("resident_id", 0)):
			resident_index = index
	_resident = _make_combo("combo:resident", names, resident_index)
	_resident.visible = false
	_access = _make_combo("combo:accessType", ACCESS_NAMES, int(data.get("access", ServerHousing.ACCESS_OPEN)))
	_access.chosen.connect(func(_index: int) -> void: _refresh())
	_pet = _make_combo("combo:pet", PET_NAMES, int(data.get("pet", 0)))
	for entry: Array in [["editHomeName", _edit_name], ["editResident", _edit_resident],
			["setPassword", _ask_password], ["kickOutAll", func() -> void: kick_requested.emit()],
			["homeDecoration", func() -> void: decoration_requested.emit()], ["confirm", _confirm],
			["cancel", func() -> void: queue_free()]]:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + "button:" + str(entry[0]))
		Hud.add_button_sounds(button)
		button.pressed.connect(entry[1])
		add_child(button)
		if entry[0] == "setPassword":
			_set_password = button
	_refresh()


func _make_combo(path: String, names: Array[String], index: int) -> UiComboBox:
	var lt := Vector2(_layout.get_vector(ROOT + path + "/lt"))
	var rb := Vector2(_layout.get_vector(ROOT + path + "/rb"))
	var combo := UiComboBox.new(names, rb - lt)
	# fType 36 (Arial 11) and textLeft 8 (measured on the live screenshot).
	combo.font_size = COMBO_FONT_SIZE
	combo.text_left = float(_layout.get_value(ROOT + path + "/textLeft", 8))
	combo.position = lt
	combo.selected = index
	add_child(combo)
	return combo


func _refresh() -> void:
	_set_password.disabled = _access.selected != ServerHousing.ACCESS_PASSWORD
	_layer.queue_redraw()


func _edit_name() -> void:
	_name_edit.visible = true
	_name_edit.grab_focus()
	_layer.queue_redraw()


func _edit_resident() -> void:
	_resident.visible = true
	_layer.queue_redraw()


func _ask_password() -> void:
	password_wanted.emit(func(password: String) -> void: _new_password = password)


func _confirm() -> void:
	var access: int = _access.selected
	if access == ServerHousing.ACCESS_PASSWORD and _new_password.is_empty() and not bool(data.get("has_password", false)):
		var notice := NoticeDialog.show_text(NO_PASSWORD)
		get_parent().add_child(notice)
		return
	var fields: Dictionary = {"home_name": _name_edit.text.strip_edges(), "access": access, "pet": _pet.selected}
	if not _new_password.is_empty():
		fields["password"] = _new_password
	if _resident.selected < _characters.size():
		fields["resident_id"] = int((_characters[_resident.selected] as Dictionary).get("id", 0))
	save_requested.emit(fields)


func _draw_window() -> void:
	var font: Font = Assets.ui_font(12)
	var bold: Font = Assets.ui_font(12, true)
	var small: Font = Assets.ui_font(11)
	if font == null or small == null:
		return
	for section: Array in SECTIONS:
		_text(bold if bold != null else font, str(section[0]), Vector2(_layout.get_vector(ROOT + str(section[1]))),
				TEXT_COLOR, 12)
	for label: Array in LABELS:
		var at := Vector2(_layout.get_vector(ROOT + str(label[1])))
		var width: float = small.get_string_size(str(label[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		_text(small, str(label[0]), Vector2(floorf(at.x - width / 2.0), at.y), Color.WHITE, 11)
	if not _name_edit.visible:
		_text(font, str(data.get("home_name", "")), Vector2(_layout.get_vector(ROOT + "vector:posHomeName")),
				TEXT_COLOR, 12)
	if not _resident.visible:
		_text(font, str(data.get("resident_name", "")), Vector2(_layout.get_vector(ROOT + "vector:posResidentName")),
				TEXT_COLOR, 12)
	var start: Dictionary = Time.get_date_dict_from_unix_time(int(data.get("start", 0)))
	_text(font, "%02d/%02d/%04d" % [int(start["month"]), int(start["day"]), int(start["year"])],
			Vector2(_layout.get_vector(ROOT + "vector:posStartDate")), TEXT_COLOR, 12)
	var counts: Array = data.get("counts", [0, 0, 0, 0])
	var limits: Array = data.get("limits", ServerHousing.START_LIMITS)
	for index: int in COUNT_AT.size():
		_text(font, "%d / %d" % [int(counts[index]), int(limits[index])],
				Vector2(_layout.get_vector(ROOT + COUNT_AT[index])), TEXT_COLOR, 12)


func _text(font: Font, text: String, at: Vector2, color: Color, font_size: int) -> void:
	_layer.draw_string(font, at + Vector2(0, font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, color)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
