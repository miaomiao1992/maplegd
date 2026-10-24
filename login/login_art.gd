## Pieces of UI/Login.img placed the way the login stage draws them (decomp/spec/login-screens.md): canvases and
## buttons at their point − origin, centered text, and standing avatars made from a character's look.
class_name LoginArt
extends RefCounted

const UI_NAME: String = "Login"
## The look parts a character always has under its clothes (as [Player] adds them).
const IMPLICIT_COAT: int = 1040000
const IMPLICIT_PANTS: int = 1060000
const BAREHANDS: int = 1392000
## Printable ASCII, all the edits accept.
const ASCII_FIRST: int = 0x20
const ASCII_LAST: int = 0x7E


## The converted Login.img (null when it isn't converted).
static func layout() -> UiLayoutData:
	return Assets.ui_layout(UI_NAME)


## Login window [param ui_name]'s saved scene (res://ui/<client>/<name>.tscn, made by the importer), or null when it
## hasn't been saved (the caller builds the window itself then).
static func instantiate(ui_name: String) -> Control:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, ui_name)
	return (load(path) as PackedScene).instantiate() as Control if ResourceLoader.exists(path) else null


## Keeps [param edit] to printable ASCII (the client's font has nothing else): other characters are dropped as they
## are typed or pasted.
static func ascii_only(edit: LineEdit) -> void:
	edit.text_changed.connect(func(typed: String) -> void:
		var kept: String = ""
		for character: String in typed:
			var code: int = character.unicode_at(0)
			if code >= ASCII_FIRST and code <= ASCII_LAST:
				kept += character
		if kept != typed:
			var caret: int = edit.caret_column - (typed.length() - kept.length())
			edit.text = kept
			edit.caret_column = clampi(caret, 0, kept.length()))


## Canvas [param path] drawn with its origin at [param at] (null when missing).
static func canvas(art: UiLayoutData, path: String, at: Vector2) -> TextureRect:
	var sprite: SpriteData = art.get_canvas(path)
	if sprite == null:
		return null
	var rect: TextureRect = UiSceneBuilder.make_canvas(art, path)
	rect.position = at - Vector2(sprite.origin)
	return rect


## The state group [param path] ("normal", "mouseOver", "pressed", "disabled" animations) as a button whose normal
## art's origin is at [param at].
static func state_button(art: UiLayoutData, path: String, at: Vector2) -> TextureButton:
	var button: TextureButton = UiSceneBuilder.make_state_button(art, path)
	var normal: SpriteAnimationData = art.get_animation(path + "/normal")
	var origin := Vector2(normal.frames[0].origin) if normal != null and not normal.frames.is_empty() else Vector2.ZERO
	button.position = at - origin
	return button


## The "button:" widget [param path] with its origin at [param at] (its control point; [code]Vector2.ZERO[/code] for
## the widget's own place).
static func widget_button(art: UiLayoutData, path: String, at: Vector2 = Vector2.ZERO) -> TextureButton:
	var button: TextureButton = UiSceneBuilder.make_button(art, path)
	button.position += at
	return button


## The frames [param path]/0, /1 … as an animation: Login.img's "animation:" nodes also hold "z" / "visible" keys,
## so the converter keeps them as groups of canvases.
static func frames(art: UiLayoutData, path: String) -> SpriteAnimationData:
	var found: SpriteAnimationData = art.get_animation(path)
	if found != null:
		return found
	found = SpriteAnimationData.new()
	var index: int = 0
	while art.get_canvas("%s/%d" % [path, index]) != null:
		found.frames.append(art.get_canvas("%s/%d" % [path, index]))
		index += 1
	return found


## An animation piece with its frames' origins at [param at].
static func animation(art: UiLayoutData, path: String, at: Vector2, looping: bool = true) -> UiAnimation:
	var node := UiAnimation.new()
	node.animation = frames(art, path)
	node.looping = looping
	node.position = at
	return node


## A one-line text in Arial [param font_size] (bold when [param bold], antialiased when [param antialiased], as live
## draws the server select's labels).
static func text(value: String, font_size: int, bold: bool, color: Color, antialiased: bool = false) -> UiText:
	var label := UiText.new()
	label.font = Assets.ui_font(font_size, bold, "arial", antialiased)
	label.font_size = font_size
	label.color = color
	label.text = value
	return label


## How wide [param value] is in [param label]'s font.
static func text_width(label: UiText, value: String) -> float:
	return label.font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x \
			if label.font != null else 0.0


## Places [param label] so its text is centered on x [param center_x] with its top at [param top].
static func center_text(label: UiText, center_x: float, top: float) -> void:
	label.position = Vector2(floorf(center_x - text_width(label, label.text) / 2.0), top)


## A standing avatar wearing [param look] ([category, item id] pairs), facing right.
static func avatar(look: Array) -> Avatar:
	var node := Avatar.new()
	var categories: Array[int] = []
	for entry: Array in look:
		@warning_ignore("integer_division")
		categories.append(int(entry[1]) / 10000)
	var parts: Array = look.duplicate()
	if not (Player.COAT_CATEGORY in categories or Player.OVERALL_CATEGORY in categories):
		parts.append(["Coat", IMPLICIT_COAT])
	if not (Player.PANTS_CATEGORY in categories or Player.OVERALL_CATEGORY in categories):
		parts.append(["Pants", IMPLICIT_PANTS])
	if not look.any(func(entry: Array) -> bool: return entry[0] == "Weapon"):
		parts.append(["Weapon", BAREHANDS])
	var avatar_parts: Array[AvatarPartData] = []
	for entry: Array in parts:
		var part: AvatarPartData = Assets.avatar_part(entry[0], int(entry[1]))
		if part != null:
			avatar_parts.append(part)
	node.set_parts(avatar_parts, Assets.avatar_layers())
	node.show_action(node.stand_action, false)
	return node


## The look of a character: its body, head, face and hair from [param skin], [param face] and [param hair], plus
## [param worn] item ids.
static func make_look(skin: int, face: int, hair: int, worn: Array) -> Array:
	var look: Array = [["", Player.BODY_ID + skin], ["", Player.HEAD_ID + skin], ["Face", face], ["Hair", hair]]
	for item_id: Variant in worn:
		look.append([EquipSlots.get_category(int(item_id)), int(item_id)])
	return look
