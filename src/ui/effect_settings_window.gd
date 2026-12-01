## The Effects Settings window (CUIEffectSetting, window 1625; build note 2026-11-18 "Effects Settings" 1.4;
## UI/Equipment.img/effects, 229 × 255), opened by the Equipment window's EFFECTS button and placed left of it. The
## background has the frame and the "EFFECTS SETTINGS" title; over it "WEAPON" (SP 6390) at vector:title in Arial 12
## bold black, the five labels (SP 6391-6395) in Arial 12 white, each centered on its vector's x, and the note
## (SP 6396) in Arial 11 black wrapped in the desc_lt-desc_rb box at the font's height + 2 a line. Five check boxes
## (Basic's CheckBox in the middle of each check:… box) edit a copy of the character's flags ([EffectOptions]); OK
## emits [signal confirmed] with the copy, Cancel, the close button and Esc [signal close_requested]. Nothing is
## applied here: the flags change when the server's answer comes. Its scene
## (res://ui/<client>/EffectSettingsWindow.tscn, made by [method build_extras]) holds the art, the texts, the check
## boxes and the buttons.
class_name EffectSettingsWindow
extends Control

## OK was pressed with the edited flags ([EffectOptions] bits); the host sends them when they differ and closes.
signal confirmed(options: int)
signal close_requested

const UI_NAME: String = "Equipment"
const SCENE_NAME: String = "EffectSettingsWindow"
const ROOT: String = "effects/"
const TITLE: String = "WEAPON"
const NOTE: String = "Certain decoration items might not have the effects above applied to them."
## Each flag's row, in [enum EffectOptions.Flag] order: [node name, check box, label vector, label].
const ROWS: Array[Array] = [
	["Normal", "check:wepon_normal", "vector:normal", "Default Effects"],
	["Jump", "check:wepon_jump", "vector:jump", "Jump Effects"],
	["Special", "check:wepon_special", "vector:special", "Special Effects"],
	["Cape", "check:wepon_cape", "vector:cape", "Cape"],
	["Hat", "check:cap", "vector:hat", "Hat"],
]
const TITLE_SIZE: int = 12
const LABEL_SIZE: int = 12
const NOTE_SIZE: int = 11
## The note's line step: Arial 11's height (12) + 2.
const NOTE_LINE: float = 14.0
const CHECKS: NodePath = ^"Checks"
const OK: NodePath = ^"OK"
const CANCEL: NodePath = ^"Cancel"
const CLOSE: NodePath = ^"Close"

## The edited copy of the flags ([EffectOptions] bits), shown by the check boxes.
var options: int = EffectOptions.ALL_ON:
	set(value):
		options = value
		_show_options()


static func create() -> EffectSettingsWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as EffectSettingsWindow
	if window != null:
		return window
	window = EffectSettingsWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the background, the heading, the labels and the note, the check
## boxes and the buttons.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var texts := Control.new()
	texts.name = "Texts"
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(texts)
	var title: UiText = _make_text("Title", TITLE, Assets.ui_font(TITLE_SIZE, true), TITLE_SIZE, Color.BLACK)
	title.position = Vector2(layout.get_vector(ROOT + "vector:title"))
	texts.add_child(title)
	var label_font: Font = Assets.ui_font(LABEL_SIZE)
	var checks := Control.new()
	checks.name = String(CHECKS)
	checks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(checks)
	for row: Array in ROWS:
		var label: UiText = _make_text(row[0], row[3], label_font, LABEL_SIZE, Color.WHITE)
		var at := Vector2(layout.get_vector(ROOT + str(row[2])))
		# Centered on the vector's x: x − width / 2, in whole pixels.
		var width: int = (
			int(label_font.get_string_size(row[3], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x)
			if (label_font != null)
			else 0
		)
		@warning_ignore("integer_division")
		label.position = Vector2(at.x - width / 2, at.y)
		texts.add_child(label)
		var check := UiCheckBox.new()
		check.name = row[0]
		var box_lt := Vector2(layout.get_vector(ROOT + str(row[1]) + "/lt"))
		var box_rb := Vector2(layout.get_vector(ROOT + str(row[1]) + "/rb"))
		check.position = box_lt + ((box_rb - box_lt - UiCheckBox.SIZE) / 2.0).floor()
		checks.add_child(check)
	var note_font: Font = Assets.ui_font(NOTE_SIZE)
	var note_lt := Vector2(layout.get_vector(ROOT + "vector:desc_lt"))
	var note_rb := Vector2(layout.get_vector(ROOT + "vector:desc_rb"))
	var lines: Array[Array] = UiRichText.wrap(NOTE, Color.BLACK, note_font, NOTE_SIZE, note_rb.x - note_lt.x, true)
	for index: int in lines.size():
		var line := UiRichText.new()
		line.name = "Note%d" % (index + 1)
		line.font = note_font
		line.font_size = NOTE_SIZE
		line.runs = lines[index]
		line.position = note_lt + Vector2(0, NOTE_LINE * index)
		texts.add_child(line)
	for entry: Array in [[OK, "button:ok"], [CANCEL, "button:cancel"], [CLOSE, "button:close"]]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + str(entry[1]))
		button.name = String(entry[0])
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var checks: Node = get_node_or_null(CHECKS)
	if checks == null:
		return
	for check: UiCheckBox in checks.get_children():
		check.clicked.connect(_toggle.bind(check.get_index()))
	(get_node(OK) as TextureButton).pressed.connect(
		func() -> void:
			confirmed.emit(options),
	)
	(get_node(CANCEL) as TextureButton).pressed.connect(close_requested.emit)
	(get_node(CLOSE) as TextureButton).pressed.connect(close_requested.emit)
	_show_options()


## Whether [param flag]'s check box is checked.
func is_checked(flag: EffectOptions.Flag) -> bool:
	return EffectOptions.is_on(options, flag)


## A click on [param flag]'s check box: only the copy changes.
func toggle(flag: EffectOptions.Flag) -> void:
	_toggle(flag)


func _toggle(flag: int) -> void:
	options = EffectOptions.with_flag(options, flag as EffectOptions.Flag, not is_checked(flag as EffectOptions.Flag))


func _show_options() -> void:
	var checks: Node = get_node_or_null(CHECKS)
	if checks == null:
		return
	for check: UiCheckBox in checks.get_children():
		check.checked = EffectOptions.is_on(options, check.get_index() as EffectOptions.Flag)


static func _make_text(node_name: String, text: String, font: Font, font_size: int, color: Color) -> UiText:
	var label := UiText.new()
	label.name = node_name
	label.font = font
	label.font_size = font_size
	label.color = color
	label.text = text
	return label
