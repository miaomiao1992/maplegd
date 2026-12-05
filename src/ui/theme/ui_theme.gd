## The client's UI theme. Its fonts live under the asset root, so each client has its own copy: the importer
## (importer/import_ui_scene.gd) saves it to res://ui/<client>/theme/theme.tres before it builds any scene, so saved
## scenes reference the file and show it in the editor; a client without a saved file (v83) builds it here at run
## time. This script is its only source: the importer rewrites the file on every run (ids fixed, so an unchanged look
## rewrites the same bytes); don't edit the saved file by hand.
##
## The theme holds only type variations (no defaults), so a control without one keeps Godot's default look. A
## control gets its variation through [method apply], which also sets the theme on the control itself: the look then
## needs no theme higher up (a shared edit maker serves windows that set none, and a saved scene shows it alone).
class_name UiTheme
extends RefCounted

## Arial 12 black text and caret on no box of its own (the art draws it), the text at the box's left edge: room
## chats, search boxes, name edits, the crafting count.
const BLACK_EDIT: StringName = &"BlackEdit"
## [constant BLACK_EDIT] in Arial 11 (the Report window's typed name).
const BLACK_EDIT_SMALL: StringName = &"BlackEditSmall"
## [constant BLACK_EDIT] with the text 2 px in and 1 px down (the megaphone's message).
const BLACK_EDIT_INSET: StringName = &"BlackEditInset"
## [constant BLACK_EDIT_SMALL] with the text 2 px in (the item megaphone's messages, at their ptText x).
const BLACK_EDIT_SMALL_INSET: StringName = &"BlackEditSmallInset"
## [constant BLACK_EDIT] in #555555 with a black caret (the trade's chat edit; decomp/spec/ui-drawing.md "Chat edit").
const GRAY_EDIT: StringName = &"GrayEdit"
## [constant BLACK_EDIT] in the palette picker's #CCCCCC on its dark boxes, right-aligned like the values beside
## the sliders (items.md 10 "Value boxes": the edits' own `color`).
const PALE_EDIT: StringName = &"PaleEdit"
## Black on UserList's textBox art, the text 4 px in, a gray hint while empty, still black when read-only (the buddy
## dialogs).
const HINT_EDIT: StringName = &"HintEdit"
## [constant HINT_EDIT] with the text 3 px in and Godot's own read-only box (the buddy group panel's name).
const HINT_EDIT_NARROW: StringName = &"HintEditNarrow"
## An ItemList on an opaque dark box (the dev tools' search matches, over whatever is under them).
const DEV_LIST: StringName = &"DevList"
const DEV_LIST_FILL := Color(0.13, 0.15, 0.2)
const DEV_LIST_BORDER := Color(0.32, 0.36, 0.45)
## Black on its own #EEEEEE box with a 1 px #A5A198 border, the text 3 px in (the name prompt).
const BOXED_EDIT: StringName = &"BoxedEdit"
## Arial 12 white with Godot's caret, on the login art, the text 6 px in, no minimum width (the login ID and password).
const LOGIN_EDIT: StringName = &"LoginEdit"
## [constant LOGIN_EDIT] with the text at the box's edge (the new character's name).
const LOGIN_EDIT_TIGHT: StringName = &"LoginEditTight"
## A TextEdit showing only its black caret: transparent Arial 11 text at 11 px rows (the Report window's details,
## whose rows are drawn as text nodes over it).
const CARET_ONLY_TEXT_EDIT: StringName = &"CaretOnlyTextEdit"
## A Label in Arial 12 black (the Cash Shop package dialog's row names).
const BLACK_LABEL: StringName = &"BlackLabel"
## A Label in Arial 11 #8C8C8C at 14 px rows (the Cash Shop checkout's attention note).
const GRAY_NOTE_LABEL: StringName = &"GrayNoteLabel"

const FOLDER: String = "res://ui/%s/theme"
const THEME_FILE: String = "theme.tres"
const EDIT_STYLES: Array[StringName] = [&"normal", &"focus", &"read_only"]
const BOXED_FILL := Color8(0xEE, 0xEE, 0xEE)
const BOXED_BORDER := Color8(0xA5, 0xA1, 0x98)
const GRAY_EDIT_COLOR := Color8(0x55, 0x55, 0x55)
const PALE_EDIT_COLOR := Color8(0xCC, 0xCC, 0xCC)
const NOTE_COLOR := Color8(0x8C, 0x8C, 0x8C)
const NOTE_SIZE: int = 11
const NOTE_LINE: int = 14
const DETAILS_SIZE: int = 11
const DETAILS_ROW: int = 11

## Built themes of clients without a saved file, by theme path.
static var _built: Dictionary[String, Theme] = { }


## Gives [param control] the client theme's [param variation]. Outside the tree a control reads its theme only on
## the notification sent here (else a LineEdit keeps the default theme's 31 px minimum height, and a size set
## before it enters the tree is clamped to it). Call it before placing or sizing the control: outside the tree its
## minimum size is computed once, at the first layout change, and nothing updates it there.
static func apply(control: Control, variation: StringName) -> void:
	control.theme = get_client_theme()
	control.theme_type_variation = variation
	control.notification(Control.NOTIFICATION_THEME_CHANGED)


## The current client's theme (see the class description).
static func get_client_theme() -> Theme:
	var path: String = get_folder(Assets.root).path_join(THEME_FILE)
	if ResourceLoader.exists(path):
		return load(path) as Theme
	if not _built.has(path):
		_built[path] = build_theme()
	return _built[path]


## The folder of [param asset_root]'s client's theme files.
static func get_folder(asset_root: String) -> String:
	return FOLDER % Assets.get_client_name(asset_root)


## Saves the current client's theme (the importer's first step).
static func save_client_theme() -> Error:
	var path: String = get_folder(Assets.root).path_join(THEME_FILE)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var theme: Theme = build_theme()
	# Fixed ids (the font files' names), so saving it again writes the same bytes.
	for type: StringName in theme.get_type_list():
		for font_name: StringName in theme.get_font_list(type):
			var font: Font = theme.get_font(font_name, type)
			if font != null:
				font.set_id_for_path(path, font.resource_path.get_file().get_basename())
	var error: Error = ResourceSaver.save(theme, path)
	if error == OK:
		# Later loads in this run (the scenes being built) must read the file just written.
		theme.take_over_path(path)
	return error


static func build_theme() -> Theme:
	var theme := Theme.new()
	_add_edit(theme, BLACK_EDIT, 12, Color.BLACK, _empty_box(BLACK_EDIT, 0, 0))
	_add_edit(theme, BLACK_EDIT_SMALL, 11, Color.BLACK, _empty_box(BLACK_EDIT_SMALL, 0, 0))
	_add_edit(theme, BLACK_EDIT_INSET, 12, Color.BLACK, _empty_box(BLACK_EDIT_INSET, 2, 1))
	_add_edit(theme, BLACK_EDIT_SMALL_INSET, 11, Color.BLACK, _empty_box(BLACK_EDIT_SMALL_INSET, 2, 0))
	_add_edit(theme, GRAY_EDIT, 12, GRAY_EDIT_COLOR, _empty_box(GRAY_EDIT, 0, 0))
	_add_edit(theme, PALE_EDIT, 12, PALE_EDIT_COLOR, _empty_box(PALE_EDIT, 0, 0))
	theme.set_color(&"caret_color", PALE_EDIT, PALE_EDIT_COLOR)
	# Godot keeps four characters' room free by default, which would push these 21 px boxes out of their art.
	theme.set_constant(&"minimum_character_width", PALE_EDIT, 0)
	_add_edit(theme, HINT_EDIT, 12, Color.BLACK, _empty_box(HINT_EDIT, 4, 0))
	theme.set_color(&"font_placeholder_color", HINT_EDIT, UiColors.TEXT_DISABLED)
	theme.set_color(&"font_uneditable_color", HINT_EDIT, Color.BLACK)
	_add_edit(theme, HINT_EDIT_NARROW, 12, Color.BLACK, _empty_box(HINT_EDIT_NARROW, 3, 0), [&"normal", &"focus"])
	theme.set_color(&"font_placeholder_color", HINT_EDIT_NARROW, UiColors.TEXT_DISABLED)
	var boxed := StyleBoxFlat.new()
	boxed.resource_scene_unique_id = String(BOXED_EDIT)
	boxed.bg_color = BOXED_FILL
	boxed.border_color = BOXED_BORDER
	boxed.set_border_width_all(1)
	boxed.content_margin_left = 3.0
	boxed.content_margin_top = 0.0
	boxed.content_margin_bottom = 0.0
	_add_edit(theme, BOXED_EDIT, 12, Color.BLACK, boxed)
	for entry: Array in [[LOGIN_EDIT, 6], [LOGIN_EDIT_TIGHT, 0]]:
		var variation: StringName = entry[0]
		_add_edit(theme, variation, 12, Color.WHITE, _empty_box(variation, entry[1], 0))
		# Godot's own caret (the login art is dark).
		theme.clear_color(&"caret_color", variation)
		theme.set_constant(&"minimum_character_width", variation, 0)
	_add_caret_only(theme)
	var dev_list := StyleBoxFlat.new()
	dev_list.resource_scene_unique_id = String(DEV_LIST)
	dev_list.bg_color = DEV_LIST_FILL
	dev_list.border_color = DEV_LIST_BORDER
	dev_list.set_border_width_all(1)
	dev_list.set_content_margin_all(4.0)
	theme.set_type_variation(DEV_LIST, &"ItemList")
	theme.set_stylebox(&"panel", DEV_LIST, dev_list)
	var no_focus := StyleBoxEmpty.new()
	no_focus.resource_scene_unique_id = String(DEV_LIST) + "Focus"
	theme.set_stylebox(&"focus", DEV_LIST, no_focus)
	_add_label(theme, BLACK_LABEL, 12, Color.BLACK)
	var note_font: Font = _add_label(theme, GRAY_NOTE_LABEL, NOTE_SIZE, NOTE_COLOR)
	if note_font != null:
		theme.set_constant(&"line_spacing", GRAY_NOTE_LABEL, NOTE_LINE - int(note_font.get_height(NOTE_SIZE)))
	return theme


static func _add_edit(
	theme: Theme,
	variation: StringName,
	font_size: int,
	color: Color,
	box: StyleBox,
	styles: Array[StringName] = EDIT_STYLES,
) -> void:
	theme.set_type_variation(variation, &"LineEdit")
	theme.set_font(&"font", variation, Assets.ui_font(font_size))
	theme.set_font_size(&"font_size", variation, font_size)
	theme.set_color(&"font_color", variation, color)
	theme.set_color(&"caret_color", variation, Color.BLACK)
	for style: StringName in styles:
		theme.set_stylebox(style, variation, box)


static func _add_caret_only(theme: Theme) -> void:
	var variation: StringName = CARET_ONLY_TEXT_EDIT
	theme.set_type_variation(variation, &"TextEdit")
	var font: Font = Assets.ui_font(DETAILS_SIZE)
	theme.set_font(&"font", variation, font)
	theme.set_font_size(&"font_size", variation, DETAILS_SIZE)
	theme.set_color(&"font_color", variation, Color.TRANSPARENT)
	theme.set_color(&"font_selected_color", variation, Color.TRANSPARENT)
	theme.set_color(&"caret_color", variation, Color.BLACK)
	var height: int = int(font.get_height(DETAILS_SIZE)) if font != null else DETAILS_ROW
	theme.set_constant(&"line_spacing", variation, DETAILS_ROW - height)
	var box: StyleBoxEmpty = _empty_box(variation, 0, 0)
	for style: StringName in EDIT_STYLES:
		theme.set_stylebox(style, variation, box)


## Adds a Label variation in Arial [param font_size]; returns its font.
static func _add_label(theme: Theme, variation: StringName, font_size: int, color: Color) -> Font:
	theme.set_type_variation(variation, &"Label")
	var font: Font = Assets.ui_font(font_size)
	theme.set_font(&"font", variation, font)
	theme.set_font_size(&"font_size", variation, font_size)
	theme.set_color(&"font_color", variation, color)
	return font


## A box drawing nothing, the text [param left] px in and [param top] px down; its id keeps the saved file stable.
static func _empty_box(variation: StringName, left: int, top: int) -> StyleBoxEmpty:
	var box := StyleBoxEmpty.new()
	box.resource_scene_unique_id = String(variation)
	box.content_margin_left = left
	if top != 0:
		box.content_margin_top = top
	return box
