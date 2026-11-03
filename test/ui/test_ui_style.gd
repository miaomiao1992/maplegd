## The shared UI style pieces (waves 2A / 2B): the client's font-type table
## (UiFontTypes), the shared colors (UiColors), the client theme's type
## variations and UiTheme.apply, and UiNodeCanvas's pooled nodes, which must
## show exactly what the one-shot helpers make.
extends "res://test/fixtures/cw_test.gd"

const VARIATIONS: Array[StringName] = [
	UiTheme.BLACK_EDIT,
	UiTheme.BLACK_EDIT_SMALL,
	UiTheme.BLACK_EDIT_INSET,
	UiTheme.BLACK_EDIT_SMALL_INSET,
	UiTheme.GRAY_EDIT,
	UiTheme.HINT_EDIT,
	UiTheme.HINT_EDIT_NARROW,
	UiTheme.BOXED_EDIT,
	UiTheme.LOGIN_EDIT,
	UiTheme.LOGIN_EDIT_TIGHT,
	UiTheme.CARET_ONLY_TEXT_EDIT,
	UiTheme.BLACK_LABEL,
	UiTheme.GRAY_NOTE_LABEL,
	UiTheme.DEV_LIST,
]


## Every fType: [type, face, size, color, bold], pinned whole, plus the ones
## many windows use.
func test_font_type_table() -> void:
	var table: Array = []
	var types: Array = UiFontTypes.TABLE.keys()
	types.sort()
	for font_type: int in types:
		table.append(
			[
				font_type,
				UiFontTypes.get_face(font_type),
				UiFontTypes.get_size(font_type),
				UiFontTypes.get_color(font_type).to_html(),
				UiFontTypes.is_bold(font_type),
			]
		)
	assert_eq(table.size(), 283)
	assert_snapshot("ui/style/font_types", table)
	assert_eq(UiFontTypes.get_size(283), 11)
	assert_eq(UiFontTypes.get_color(283), Color8(0x24, 0x47, 0x6B))
	assert_true(UiFontTypes.is_bold(1))
	assert_false(UiFontTypes.is_bold(0))


func test_unknown_font_type_reads_as_arial_12_black() -> void:
	assert_false(UiFontTypes.has_type(99999))
	assert_eq(UiFontTypes.get_face(99999), "arial")
	assert_eq(UiFontTypes.get_size(99999), 12)
	assert_eq(UiFontTypes.get_color(99999), Color.BLACK)


func test_font_types_find_their_font_files() -> void:
	for font_type: int in [0, 1, 2, 283]:
		var font: FontFile = UiFontTypes.get_font(font_type)
		assert_not_null(font, "fType %d" % font_type)
		if font != null:
			assert_string_contains(font.resource_path, UiFontTypes.get_face(font_type))


## The shared colors are the fType colors they name.
func test_shared_colors_match_their_font_types() -> void:
	assert_eq(UiColors.TEXT_DARK, UiFontTypes.get_color(283))
	assert_eq(UiColors.HIGHLIGHT, UiFontTypes.get_color(11))
	assert_eq(UiColors.CHAT_OWN, UiFontTypes.get_color(247))
	assert_eq(UiColors.CHAT_OTHER, UiFontTypes.get_color(249))
	assert_eq(UiColors.TEXT_DISABLED, Color8(0xA5, 0xA5, 0xA5))


## The theme holds the 13 variations and nothing else; each one's fonts,
## sizes, colors, constants and boxes are pinned.
func test_theme_variations() -> void:
	var theme: Theme = UiTheme.build_theme()
	var types: Array = sorted_names(theme.get_type_list())
	assert_eq(types, sorted_names(VARIATIONS))
	assert_snapshot("ui/style/theme", describe_theme(theme))


## The saved CW theme (ui/cw/theme/theme.tres, written by the importer) is
## the theme this script builds.
func test_saved_theme_matches_the_built_one() -> void:
	var saved: Theme = UiTheme.get_client_theme()
	assert_string_contains(saved.resource_path, "res://ui/cw/theme/theme.tres")
	assert_eq(describe_theme(saved), describe_theme(UiTheme.build_theme()))


## apply gives the control the theme and the variation, and the look takes
## effect outside the tree (no default 31 px LineEdit height).
func test_apply_sets_the_theme_and_variation() -> void:
	var edit: LineEdit = autofree(LineEdit.new())
	UiTheme.apply(edit, UiTheme.BLACK_EDIT)
	assert_same(edit.theme, UiTheme.get_client_theme())
	assert_eq(edit.theme_type_variation, UiTheme.BLACK_EDIT)
	assert_eq(edit.get_theme_font_size(&"font_size"), 12)
	assert_eq(edit.get_theme_color(&"font_color"), Color.BLACK)
	assert_lt(edit.get_combined_minimum_size().y, 31.0)
	var note: Label = autofree(Label.new())
	UiTheme.apply(note, UiTheme.GRAY_NOTE_LABEL)
	assert_eq(note.get_theme_font_size(&"font_size"), 11)
	assert_eq(note.get_theme_color(&"font_color"), Color8(0x8C, 0x8C, 0x8C))


## A pooled node starts hidden; showing it makes what the one-shot helper
## makes.
func test_pooled_nodes_show_what_the_helpers_make() -> void:
	var holder: Control = add_child_autofree(Control.new())
	var picture: Texture2D = ImageTexture.create_from_image(Image.create(7, 5, false, Image.FORMAT_RGBA8))
	var tint := Color(1, 1, 1, 0.5)
	var made: TextureRect = UiNodeCanvas.texture(holder, picture, Vector2(3, 4), tint)
	var pooled: TextureRect = UiNodeCanvas.pooled_texture(holder)
	assert_false(pooled.visible)
	UiNodeCanvas.show_texture(pooled, picture, Vector2(3, 4), tint)
	assert_eq(describe_node(pooled), describe_node(made))
	var font: Font = Assets.ui_font(12)
	var text: UiText = UiNodeCanvas.text(holder, font, Vector2(10, 20), "Maple", 12, Color.RED)
	var pooled_text: UiText = UiNodeCanvas.pooled_text(holder)
	assert_false(pooled_text.visible)
	UiNodeCanvas.show_text(pooled_text, font, Vector2(10, 20), "Maple", 12, Color.RED)
	assert_eq(describe_node(pooled_text), describe_node(text))
	var area := Rect2(1, 2, 30, 1)
	var line: ColorRect = UiNodeCanvas.rect(holder, area, Color.BLUE)
	var pooled_rect: ColorRect = UiNodeCanvas.pooled_rect(holder)
	assert_false(pooled_rect.visible)
	UiNodeCanvas.show_rect(pooled_rect, area, Color.BLUE)
	assert_eq(describe_node(pooled_rect), describe_node(line))


func test_hide_from_hides_the_unused_tail() -> void:
	var holder: Control = add_child_autofree(Control.new())
	for index: int in 4:
		UiNodeCanvas.show_rect(UiNodeCanvas.pooled_rect(holder), Rect2(0, index, 1, 1), Color.WHITE)
	UiNodeCanvas.hide_from(holder, 2)
	var shown: Array = holder.get_children().map(
		func(child: Node) -> bool:
			return (child as CanvasItem).visible,
	)
	assert_eq(shown, [true, true, false, false])


## [param theme] as plain values, its types sorted (font files by name).
static func describe_theme(theme: Theme) -> Array:
	var described: Array = []
	for type: String in sorted_names(theme.get_type_list()):
		var entry: Dictionary = { "type": type, "base": theme.get_type_variation_base(type) }
		for font_name: StringName in theme.get_font_list(type):
			var font: Font = theme.get_font(font_name, type)
			var file_name: Variant = null
			if font != null:
				file_name = font.resource_path.get_file()
			entry["font/" + font_name] = file_name
		for size_name: StringName in theme.get_font_size_list(type):
			entry["size/" + size_name] = theme.get_font_size(size_name, type)
		for color_name: StringName in theme.get_color_list(type):
			entry["color/" + color_name] = theme.get_color(color_name, type).to_html()
		for constant_name: StringName in theme.get_constant_list(type):
			entry["constant/" + constant_name] = theme.get_constant(constant_name, type)
		for box_name: StringName in theme.get_stylebox_list(type):
			entry["box/" + box_name] = describe_box(theme.get_stylebox(box_name, type))
		described.append(entry)
	return described


static func describe_box(box: StyleBox) -> Array:
	var described: Array = [
		box.get_class(),
		box.content_margin_left,
		box.content_margin_top,
		box.content_margin_right,
		box.content_margin_bottom,
	]
	if box is StyleBoxFlat:
		var flat := box as StyleBoxFlat
		described.append_array([flat.bg_color.to_html(), flat.border_color.to_html(), flat.border_width_left])
	return described


## What a canvas node shows: its class, rect, visibility and look.
static func describe_node(node: CanvasItem) -> Dictionary:
	var described: Dictionary = { "class": node.get_class(), "visible": node.visible, "modulate": node.modulate }
	if node is Control:
		described["rect"] = Rect2((node as Control).position, (node as Control).size)
	if node is TextureRect:
		described["texture"] = (node as TextureRect).texture
	if node is ColorRect:
		described["color"] = (node as ColorRect).color
	if node is UiText:
		var label := node as UiText
		described["text"] = [label.text, label.font, label.font_size, label.color]
	return described


## [param names] as strings, sorted (StringNames don't sort by text).
static func sorted_names(names: Variant) -> Array:
	var sorted: Array = []
	for name_value: Variant in names:
		sorted.append(str(name_value))
	sorted.sort()
	return sorted


## Helper text is sized to its string: Godot culls a Control by its rect, so a zero size vanished once its top-left
## left the screen (NPC name tags at the left edge; the user, 2026-10-30).
func test_helper_text_is_sized_to_its_string() -> void:
	var holder: Control = add_child_autofree(Control.new())
	var font: Font = Assets.ui_font(12)
	var label: UiText = UiNodeCanvas.text(holder, font, Vector2(0, 12), "Regular Cab", 12, Color.WHITE)
	assert_eq(label.size.x, font.get_string_size("Regular Cab", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	assert_gt(label.size.y, 0.0)
