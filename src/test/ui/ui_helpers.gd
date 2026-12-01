## A window's visual summary for UI snapshots: every visible canvas item that
## draws something (texts, textures, buttons, color rects, the custom-drawn
## controls), one line each with its kind, its look and its rect in the
## window's coordinates, sorted by position so the tree's shape, node names and
## node order don't matter. Built so moving code-built UI into saved scenes
## keeps the summary as long as the window looks the same.
extends RefCounted


## The summary of [param window] (a [Control] or [Node2D] in the tree), one
## line per drawn item, joined with new lines (so a snapshot diff names the
## first differing item). Items whose top-left falls in one of [param masks]
## (window coordinates: clock-driven animations whose frame depends on when the
## test runs) are left out, and each mask that hid something is one
## "animated" line instead.
static func summarize(window: CanvasItem, masks: Array[Rect2i] = []) -> String:
	var lines: PackedStringArray = []
	for entry: Dictionary in entries_of(window, masks):
		lines.append(entry["line"])
	return "\n".join(lines)


## The drawn items under [param window], sorted by position: dictionaries with
## "x", "y", "w", "h", "kind", "text", "look" and "line" (the summary's line).
## Copies of one texture touching edge to edge in a row or a column are merged
## into one "tiled" entry, as a [TiledTextureRect] over them would draw them.
## [param masks] as in [method summarize].
static func entries_of(window: CanvasItem, masks: Array[Rect2i] = []) -> Array[Dictionary]:
	var origin: Vector2 = window.get_global_transform().origin
	var entries: Array[Dictionary] = []
	_collect(window, window, origin, entries)
	entries = _apply_masks(entries, masks)
	entries = _merge_runs(entries, true)
	entries = _merge_runs(entries, false)
	for entry: Dictionary in entries:
		entry["line"] = _line(entry)
	entries.sort_custom(_entry_before)
	return entries


## Every visible text drawn under [param window] (label texts, button texts,
## edit texts, custom text controls), in the summary's order.
static func visible_texts(window: CanvasItem) -> PackedStringArray:
	var texts: PackedStringArray = []
	for entry: Dictionary in entries_of(window):
		if not String(entry["text"]).is_empty():
			texts.append(entry["text"])
	return texts


## Whether [param text] is drawn (whole) somewhere visible under
## [param window].
static func shows_text(window: CanvasItem, text: String) -> bool:
	return visible_texts(window).has(text)


## The visible buttons under [param window], their summary lines (texture or
## text, "enabled" / "disabled"), sorted by position.
static func button_states(window: CanvasItem) -> PackedStringArray:
	var states: PackedStringArray = []
	for entry: Dictionary in entries_of(window):
		if String(entry["kind"]).ends_with("button"):
			states.append(entry["line"])
	return states


static func _apply_masks(entries: Array[Dictionary], masks: Array[Rect2i]) -> Array[Dictionary]:
	if masks.is_empty():
		return entries
	var kept: Array[Dictionary] = []
	var hit: Dictionary[Rect2i, bool] = { }
	for entry: Dictionary in entries:
		var masked: bool = false
		for mask: Rect2i in masks:
			if mask.has_point(Vector2i(entry["x"], entry["y"])):
				hit[mask] = true
				masked = true
				break
		if not masked:
			kept.append(entry)
	for mask: Rect2i in hit:
		kept.append(
			{
				"x": mask.position.x,
				"y": mask.position.y,
				"w": mask.size.x,
				"h": mask.size.y,
				"kind": "masked",
				"text": "",
				"look": "",
			}
		)
	return kept


static func _line(entry: Dictionary) -> String:
	var line: String = "%d,%d %dx%d %s" % [
		entry["x"],
		entry["y"],
		entry["w"],
		entry["h"],
		entry["kind"],
	]
	if not String(entry["text"]).is_empty():
		line += " '%s'" % String(entry["text"]).replace("\n", "\\n")
	if not String(entry["look"]).is_empty():
		line += " " + entry["look"]
	return line


## Merges texture entries with the same look that touch along a row
## ([param across]) or a column into "tiled" entries.
static func _merge_runs(entries: Array[Dictionary], across: bool) -> Array[Dictionary]:
	var along: String = "x" if across else "y"
	var side: String = "y" if across else "x"
	var length: String = "w" if across else "h"
	var thickness: String = "h" if across else "w"
	var mergeable: Array[Dictionary] = []
	var result: Array[Dictionary] = []
	for entry: Dictionary in entries:
		if entry["kind"] == "texture" or entry["kind"] == "tiled":
			mergeable.append(entry)
		else:
			result.append(entry)
	mergeable.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			for key: String in ["look", side, thickness, along]:
				if a[key] != b[key]:
					return a[key] < b[key]
			return false,
	)
	var run: Dictionary = { }
	for entry: Dictionary in mergeable:
		if (
			not run.is_empty() and run["look"] == entry["look"] and run[side] == entry[side]
			and run[thickness] == entry[thickness] and run[along] + run[length] == entry[along]
		):
			run[length] = int(run[length]) + int(entry[length])
			run["kind"] = "tiled"
			continue
		if not run.is_empty():
			result.append(run)
		run = entry.duplicate()
	if not run.is_empty():
		result.append(run)
	return result


## Texture [param texture] as a stable name: an atlas frame is its sheet's
## path and region (never the frame's own sub-resource id, which changes
## when a frame moves into a scene file).
static func describe_texture(texture: Texture2D) -> String:
	if texture == null:
		return "<none>"
	var atlas := texture as AtlasTexture
	if atlas != null:
		var region: Rect2i = Rect2i(atlas.region)
		return "%s@%d,%d,%dx%d" % [
			describe_texture(atlas.atlas),
			region.position.x,
			region.position.y,
			region.size.x,
			region.size.y,
		]
	var path: String = texture.resource_path
	if path.is_empty() or path.contains("::"):
		# A texture made in code: its size and a hash of its pixels.
		var image: Image = texture.get_image()
		var pixels: String = "?"
		if image != null:
			pixels = "%08x" % hash(image.get_data())
		return "%s %dx%d %s" % [
			texture.get_class(),
			texture.get_width(),
			texture.get_height(),
			pixels,
		]
	return path


static func describe_font(font: Font) -> String:
	if font == null:
		return "<none>"
	var path: String = font.resource_path
	if not path.is_empty() and not path.contains("::"):
		return path.get_file()
	return "%s %s" % [font.get_class(), font.get_font_name()]


static func describe_color(color: Color) -> String:
	return "#" + color.to_html(color.a < 1.0)


static func _entry_before(a: Dictionary, b: Dictionary) -> bool:
	if a["y"] != b["y"]:
		return a["y"] < b["y"]
	if a["x"] != b["x"]:
		return a["x"] < b["x"]
	if a["kind"] != b["kind"]:
		return a["kind"] < b["kind"]
	return a["line"] < b["line"]


static func _collect(
	node: Node,
	window: CanvasItem,
	origin: Vector2,
	entries: Array[Dictionary],
) -> void:
	var item := node as CanvasItem
	if item != null and not item.visible:
		return
	if node is CanvasLayer and node != window:
		if not (node as CanvasLayer).visible:
			return
	if item != null:
		_describe(item, window, origin, entries)
	for child: Node in node.get_children(true):
		_collect(child, window, origin, entries)


## The modulate an item is drawn with (its own and its parents' up to the
## window).
static func _tint(item: CanvasItem, window: CanvasItem) -> Color:
	var tint: Color = item.self_modulate
	var current: Node = item
	while current != null:
		var canvas := current as CanvasItem
		if canvas != null:
			tint *= canvas.modulate
		if current == window:
			break
		current = current.get_parent()
	return tint


static func _describe(
	item: CanvasItem,
	window: CanvasItem,
	origin: Vector2,
	entries: Array[Dictionary],
) -> void:
	var kind: String = ""
	var look: String = ""
	var text: String = ""
	var at: Vector2 = item.get_global_transform().origin - origin
	var extent := Vector2.ZERO
	var control := item as Control
	if control != null:
		extent = control.size * control.get_global_transform().get_scale()
	if item is UiText:
		var ui_text := item as UiText
		if ui_text.text.is_empty() or ui_text.font == null:
			return
		kind = "text"
		text = ui_text.text
		look = _text_look(ui_text.font, ui_text.font_size, ui_text.color)
		if ui_text.outline_color.a > 0.0:
			look += " outline " + describe_color(ui_text.outline_color)
		if ui_text.max_width > 0:
			look += " max_width %d" % ui_text.max_width
		if ui_text.align_right:
			var font: Font = ui_text.font
			var left := HORIZONTAL_ALIGNMENT_LEFT
			var shown: Vector2 = font.get_string_size(ui_text.text, left, -1, ui_text.font_size)
			at.x += extent.x - shown.x
		extent = Vector2.ZERO
	elif item is UiStaticText:
		var static_text := item as UiStaticText
		if static_text.text.is_empty() or static_text.font == null:
			return
		kind = "text"
		text = " / ".join(static_text.get_lines())
		look = _text_look(static_text.font, static_text.font_size, static_text.color)
		look += " align %d,%d" % [static_text.align_horizontal, static_text.align_vertical]
		if static_text.glow_color.a > 0.0:
			look += " glow " + describe_color(static_text.glow_color)
	elif item is UiRichText:
		var rich := item as UiRichText
		if rich.runs.is_empty():
			return
		kind = "text"
		var parts: PackedStringArray = []
		var colors: PackedStringArray = []
		for run: Array in rich.runs:
			parts.append(str(run[0]))
			colors.append(describe_color(run[1]))
		text = "".join(parts)
		look = "%s %d runs %s" % [describe_font(rich.font), rich.font_size, ",".join(colors)]
		extent = Vector2.ZERO
	elif item is UiDigitText:
		var digits := item as UiDigitText
		if digits.text.is_empty():
			return
		kind = "digits"
		text = digits.text
		look = "spacing %d" % digits.spacing
		for glyph: Variant in digits.glyphs.values():
			if glyph is SpriteData and (glyph as SpriteData).texture != null:
				look += " " + describe_texture((glyph as SpriteData).texture).get_slice("@", 0)
				break
	elif item is UiAnimation:
		var animation := item as UiAnimation
		if animation.animation == null or animation.animation.frames.is_empty():
			return
		var frame: SpriteData = animation.animation.frames[0]
		kind = "animation"
		look = "%d frames %s" % [animation.animation.frames.size(), describe_texture(frame.texture)]
		at -= Vector2(frame.origin)
		if frame.texture != null:
			extent = frame.texture.get_size()
	elif item is TiledTextureRect:
		var tiled := item as TiledTextureRect
		if tiled.texture == null:
			return
		kind = "tiled"
		look = describe_texture(tiled.texture)
	elif item is Label:
		var label := item as Label
		if label.text.is_empty():
			return
		kind = "text"
		text = label.text
		look = _text_look(
			label.get_theme_font(&"font"),
			label.get_theme_font_size(&"font_size"),
			label.get_theme_color(&"font_color"),
		)
		look += " halign %d" % label.horizontal_alignment
		# Where the first glyph's cell is drawn (alignment and margins
		# included), so a box that is only sized differently matches.
		var bounds: Rect2 = label.get_character_bounds(0)
		if bounds.size != Vector2.ZERO:
			at += bounds.position
			extent = Vector2.ZERO
	elif item is RichTextLabel:
		var rich_label := item as RichTextLabel
		if rich_label.get_parsed_text().is_empty():
			return
		kind = "rich_text"
		text = rich_label.get_parsed_text()
		look = _text_look(
			rich_label.get_theme_font(&"normal_font"),
			rich_label.get_theme_font_size(&"normal_font_size"),
			rich_label.get_theme_color(&"default_color"),
		)
	elif item is LineEdit:
		var edit := item as LineEdit
		kind = "edit"
		text = edit.text
		look = _text_look(
			edit.get_theme_font(&"font"),
			edit.get_theme_font_size(&"font_size"),
			edit.get_theme_color(&"font_color"),
		)
		look += " max %d%s%s" % [
			edit.max_length,
			" secret" if edit.secret else "",
			" readonly" if not edit.editable else "",
		]
		if not edit.placeholder_text.is_empty():
			look += " placeholder '%s'" % edit.placeholder_text
	elif item is TextEdit:
		var text_edit := item as TextEdit
		kind = "edit"
		text = text_edit.text
		look = _text_look(
			text_edit.get_theme_font(&"font"),
			text_edit.get_theme_font_size(&"font_size"),
			text_edit.get_theme_color(&"font_color"),
		)
	elif item is TextureButton:
		var texture_button := item as TextureButton
		kind = "texture_button"
		var shown: Texture2D = texture_button.texture_normal
		if texture_button.disabled and texture_button.texture_disabled != null:
			shown = texture_button.texture_disabled
		elif texture_button.button_pressed and texture_button.texture_pressed != null:
			shown = texture_button.texture_pressed
		if shown == null and texture_button.get_child_count() == 0:
			return
		look = describe_texture(shown)
		look += " disabled" if texture_button.disabled else " enabled"
		if texture_button.toggle_mode:
			look += " on" if texture_button.button_pressed else " off"
	elif item is OptionButton:
		var option := item as OptionButton
		kind = "option_button"
		text = option.text
		look = "%d items selected %d" % [option.item_count, option.selected]
		look += " disabled" if option.disabled else " enabled"
	elif item is CheckBox or item is CheckButton:
		var check := item as BaseButton
		kind = "check_button"
		text = (item as Button).text
		look = "on" if check.button_pressed else "off"
		look += " disabled" if check.disabled else " enabled"
	elif item is Button:
		var button := item as Button
		kind = "button"
		text = button.text
		look = "flat" if button.flat else "boxed"
		if button.icon != null:
			look += " icon " + describe_texture(button.icon)
		look += " disabled" if button.disabled else " enabled"
	elif item is NinePatchRect:
		var patch := item as NinePatchRect
		if patch.texture == null:
			return
		kind = "nine_patch"
		look = "%s margins %d,%d,%d,%d" % [
			describe_texture(patch.texture),
			patch.patch_margin_left,
			patch.patch_margin_top,
			patch.patch_margin_right,
			patch.patch_margin_bottom,
		]
	elif item is TextureRect:
		var rect := item as TextureRect
		if rect.texture == null:
			return
		kind = "texture"
		look = describe_texture(rect.texture)
		if rect.flip_h or rect.flip_v:
			look += " flip %s%s" % ["h" if rect.flip_h else "", "v" if rect.flip_v else ""]
		if rect.stretch_mode == TextureRect.STRETCH_TILE:
			look += " tiled"
	elif item is TextureProgressBar:
		var bar := item as TextureProgressBar
		kind = "progress"
		look = "%s %s/%s" % [describe_texture(bar.texture_progress), bar.value, bar.max_value]
	elif item is ColorRect:
		var color_rect := item as ColorRect
		if color_rect.color.a <= 0.0:
			return
		kind = "color"
		look = describe_color(color_rect.color)
	elif item is ItemList:
		var list := item as ItemList
		kind = "item_list"
		var rows: PackedStringArray = []
		for index: int in list.item_count:
			rows.append(list.get_item_text(index))
		text = " | ".join(rows)
	elif item is Sprite2D:
		var sprite := item as Sprite2D
		if sprite.texture == null:
			return
		kind = "sprite"
		look = describe_texture(sprite.texture)
		var sprite_size: Vector2 = sprite.texture.get_size()
		at += sprite.offset
		if sprite.centered:
			at -= sprite_size / 2.0
		extent = sprite_size
	elif item is Panel or item is PanelContainer:
		kind = "panel"
		var style: StyleBox = (item as Control).get_theme_stylebox(&"panel")
		look = style.get_class() if style != null else "<none>"
		var flat := style as StyleBoxFlat
		if flat != null:
			look += " " + describe_color(flat.bg_color)
	elif _draws_itself(item):
		# Anything else with its own _draw: its class stands for its look.
		kind = "custom"
		look = (item.get_script() as Script).get_global_name()
	else:
		return
	var tint: Color = _tint(item, window)
	if tint != Color.WHITE:
		look += " tint " + describe_color(tint)
	var position := Vector2i(at.round())
	entries.append(
		{
			"x": position.x,
			"y": position.y,
			"w": roundi(extent.x),
			"h": roundi(extent.y),
			"kind": kind,
			"text": text,
			"look": look,
		}
	)


## Whether [param item]'s script draws it ([method CanvasItem._draw]).
static func _draws_itself(item: CanvasItem) -> bool:
	var script := item.get_script() as Script
	while script != null:
		for method: Dictionary in script.get_script_method_list():
			if method["name"] == "_draw":
				return true
		script = script.get_base_script()
	return false


static func _text_look(font: Font, font_size: int, color: Color) -> String:
	return "%s %d %s" % [describe_font(font), font_size, describe_color(color)]
