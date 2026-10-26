## The client's UI theme and label settings. Their fonts live under the asset root, so each client has its own copy:
## the importer (importer/import_ui_scene.gd) saves them to res://ui/<client>/theme/ before it builds any scene, so
## saved scenes reference the files and show them in the editor; a client without saved files (v83) builds them here
## at run time. This script is their only source: the importer rewrites the files on every run (ids fixed, so an
## unchanged look rewrites the same bytes); don't edit the saved files by hand.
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
## Black on UserList's textBox art, the text 4 px in, a gray hint while empty, still black when read-only (the buddy
## dialogs).
const HINT_EDIT: StringName = &"HintEdit"
## [constant HINT_EDIT] with the text 3 px in and Godot's own read-only box (the buddy group panel's name).
const HINT_EDIT_NARROW: StringName = &"HintEditNarrow"
## Black on its own #EEEEEE box with a 1 px #A5A198 border, the text 3 px in (the name prompt).
const BOXED_EDIT: StringName = &"BoxedEdit"
## Arial 12 white with Godot's caret, on the login art, the text 6 px in, no minimum width (the login ID and password).
const LOGIN_EDIT: StringName = &"LoginEdit"
## [constant LOGIN_EDIT] with the text at the box's edge (the new character's name).
const LOGIN_EDIT_TIGHT: StringName = &"LoginEditTight"
## A TextEdit showing only its black caret: transparent Arial 11 text at 11 px rows (the Report window's details,
## whose rows are drawn as text nodes over it).
const CARET_ONLY_TEXT_EDIT: StringName = &"CaretOnlyTextEdit"
## Label settings: Arial 12 black.
const LABEL_BLACK: String = "black_text"
## Label settings: Arial 11 #8C8C8C at 14 px rows (the Cash Shop checkout's attention note).
const LABEL_GRAY_NOTE: String = "gray_note"

const FOLDER: String = "res://ui/%s/theme"
const THEME_FILE: String = "theme.tres"
const EDIT_STYLES: Array[StringName] = [&"normal", &"focus", &"read_only"]
const BOXED_FILL := Color8(0xEE, 0xEE, 0xEE)
const BOXED_BORDER := Color8(0xA5, 0xA1, 0x98)
const GRAY_EDIT_COLOR := Color8(0x55, 0x55, 0x55)
const NOTE_COLOR := Color8(0x8C, 0x8C, 0x8C)
const NOTE_SIZE: int = 11
const NOTE_LINE: int = 14
const DETAILS_SIZE: int = 11
const DETAILS_ROW: int = 11

## Built themes and label settings of clients without saved files, by asset root and name.
static var _built: Dictionary[String, Resource] = { }


## Gives [param control] the client theme's [param variation]. Outside the tree a control reads its theme only on
## the notification sent here (else a LineEdit keeps the default theme's 31 px minimum height, and a size set
## before it enters the tree is clamped to it).
static func apply(control: Control, variation: StringName) -> void:
	control.theme = get_client_theme()
	control.theme_type_variation = variation
	control.notification(Control.NOTIFICATION_THEME_CHANGED)


## The current client's theme (see the class description).
static func get_client_theme() -> Theme:
	return _get_resource(THEME_FILE, build_theme) as Theme


## The current client's label settings [param settings_name] ([constant LABEL_BLACK] …).
static func get_label_settings(settings_name: String) -> LabelSettings:
	return _get_resource(settings_name + ".tres", build_label_settings.bind(settings_name)) as LabelSettings


## The folder of [param asset_root]'s client's theme files.
static func get_folder(asset_root: String) -> String:
	return FOLDER % Assets.get_client_name(asset_root)


## Saves the current client's theme and label settings (the importer's first step). Returns the first error.
static func save_client_files() -> Error:
	var folder: String = get_folder(Assets.root)
	DirAccess.make_dir_recursive_absolute(folder)
	var files: Dictionary[String, Resource] = { THEME_FILE: build_theme() }
	for settings_name: String in [LABEL_BLACK, LABEL_GRAY_NOTE]:
		files[settings_name + ".tres"] = build_label_settings(settings_name)
	for file: String in files:
		_name_fonts(files[file], folder.path_join(file))
		var error: Error = ResourceSaver.save(files[file], folder.path_join(file))
		if error != OK:
			return error
		# Later loads in this run (the scenes being built) must read the file just written.
		files[file].take_over_path(folder.path_join(file))
	return OK


static func build_theme() -> Theme:
	var theme := Theme.new()
	_add_edit(theme, BLACK_EDIT, 12, Color.BLACK, _empty_box(BLACK_EDIT, 0, 0))
	_add_edit(theme, BLACK_EDIT_SMALL, 11, Color.BLACK, _empty_box(BLACK_EDIT_SMALL, 0, 0))
	_add_edit(theme, BLACK_EDIT_INSET, 12, Color.BLACK, _empty_box(BLACK_EDIT_INSET, 2, 1))
	_add_edit(theme, BLACK_EDIT_SMALL_INSET, 11, Color.BLACK, _empty_box(BLACK_EDIT_SMALL_INSET, 2, 0))
	_add_edit(theme, GRAY_EDIT, 12, GRAY_EDIT_COLOR, _empty_box(GRAY_EDIT, 0, 0))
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
	return theme


static func build_label_settings(settings_name: String) -> LabelSettings:
	var settings := LabelSettings.new()
	match settings_name:
		LABEL_BLACK:
			settings.font = Assets.ui_font(12)
			settings.font_size = 12
			settings.font_color = Color.BLACK
		LABEL_GRAY_NOTE:
			var font: Font = Assets.ui_font(NOTE_SIZE)
			settings.font = font
			settings.font_size = NOTE_SIZE
			settings.font_color = NOTE_COLOR
			if font != null:
				settings.line_spacing = NOTE_LINE - int(font.get_height(NOTE_SIZE))
		_:
			push_error("Unknown label settings %s." % settings_name)
	return settings


## Gives the fonts [param resource] uses fixed ids in the file at [param path] (their file names), so saving it again
## writes the same bytes.
static func _name_fonts(resource: Resource, path: String) -> void:
	var fonts: Array[Font] = []
	var theme := resource as Theme
	if theme != null:
		for type: StringName in theme.get_type_list():
			for font_name: StringName in theme.get_font_list(type):
				fonts.append(theme.get_font(font_name, type))
	var settings := resource as LabelSettings
	if settings != null and settings.font != null:
		fonts.append(settings.font)
	for font: Font in fonts:
		if font != null:
			font.set_id_for_path(path, font.resource_path.get_file().get_basename())


static func _get_resource(file: String, build: Callable) -> Resource:
	var path: String = get_folder(Assets.root).path_join(file)
	if ResourceLoader.exists(path):
		return load(path)
	if not _built.has(path):
		_built[path] = build.call()
	return _built[path]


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


## A box drawing nothing, the text [param left] px in and [param top] px down; its id keeps the saved file stable.
static func _empty_box(variation: StringName, left: int, top: int) -> StyleBoxEmpty:
	var box := StyleBoxEmpty.new()
	box.resource_scene_unique_id = String(variation)
	box.content_margin_left = left
	if top != 0:
		box.content_margin_top = top
	return box
