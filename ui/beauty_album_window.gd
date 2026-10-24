## The Beauty Album (items.md "Beauty, crates and stamps" 5, 10; UI/Equipment.img/beautyAlbum, 355 × 381, window
## 1622), opened from the Equipment window's Beauty tab beside it. Tabs Hair / Face / Skin (111 px wide at x 9 / 120 /
## 231; selected at y 24, the others 25) with each tab's "open / max" by its pill (slotCount, slotCount_2; Arial 11
## white, M). Six slots a page, slot i at (14 + 110 × (i % 3), 58 + 145 × (i / 3)) (the vectors below are slot 0's):
## an open slot's back (else the locked art); a saved look shows the character wearing it with its feet at (74, 153),
## clipped to (16, 58)-(113, 162), its name centered in (21, 165)-(115, 179) (Arial 12 black, M), the gender mark at
## (99, 152) and the color swatch at (24, 149); an empty open slot "Empty" (SP 6234) and Save, a filled one Apply and
## Delete (105, 63). The page "n" / "m" at (183, 354) / (197, 354); the wheel turns pages (M). Apply and Delete ask
## first (SP 6238 / 6239). Its scene (res://ui/<client>/BeautyAlbumWindow.tscn, made by [method build_extras]) holds
## the art, the tabs with their counts, the six slots (art, gender mark, swatch, name), the page count, each slot's
## clipped avatar and buttons, and the close button.
class_name BeautyAlbumWindow
extends Control

signal action_requested(action: int, tab: int, slot: int)
signal question_wanted(text: String, on_yes: Callable)
signal close_requested

const UI_NAME: String = "Equipment"
const SCENE_NAME: String = "BeautyAlbumWindow"
const ROOT: String = "beautyAlbum/"
const SLOTS_PER_PAGE: int = 6
const SLOT_STEP := Vector2(110, 145)
const TAB_WIDTH: float = 111.0
const TAB_LEFT: float = 9.0
const COUNT_SIZE: int = 11
const NAME_SIZE: int = 12
const EMPTY_TEXT: String = "Empty"
const APPLY_QUESTION: String = "Change your look to #r#e%s#k#n?\r\nYour #bcurrent look will be stored in this slot#k."
const DELETE_QUESTION: String = "Delete %s?\r\nA deleted look cannot be restored."
const SAVE_BUTTONS: Array[String] = ["SaveHair", "SaveFace", "SaveSkin"]
const APPLY_BUTTONS: Array[String] = ["ApplyHair", "ApplyFace", "ApplySkin"]
const DELETE_BUTTON: String = "Delete"
const SKIN_NAMES: Array[String] = ["Light", "Tan", "Brown", "Pale", "Ashen", "Green", "Pink"]
const DRAG_HEIGHT: float = 20.0
const CLOSE_FROM_RIGHT: float = 19.0
const CLOSE_TOP: float = 6.0
const CONTENT: NodePath = ^"Content"
const PAGE: NodePath = ^"Content/Page"
const PAGE_TOTAL: NodePath = ^"Content/PageTotal"
const CLOSE: NodePath = ^"BtClose"

## The album (tab → {"open", "slots"}) and the character's look and gender.
var album: Dictionary = {}
var look: Array = []
var gender: int = 0
var tab: int = 0
var page: int = 0
var _layout: UiLayoutData
var _grab: Variant = null


static func create() -> BeautyAlbumWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as BeautyAlbumWindow
	var window := BeautyAlbumWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the background; the tabs, slots and page count; each slot's
## clipped avatar and buttons; the close button.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var content: Control = _add_group(self, String(CONTENT))
	content.size = size
	for index: int in ServerBeautyAlbum.TABS.size():
		var tab_node: Control = _add_group(content, "Tab%d" % index)
		_add_rect(tab_node, "Art")
		var count_at := Vector2(layout.get_vector(ROOT + "vector:slotCount%d" % (index + 1)))
		var total_at := Vector2(layout.get_vector(ROOT + "vector:slotCount%d_2" % (index + 1)))
		if total_at.y < 0:
			total_at.y = count_at.y
		tab_node.add_child(_make_text("Open", COUNT_SIZE, Color.WHITE, count_at))
		tab_node.add_child(_make_text("Max", COUNT_SIZE, Color.WHITE, total_at,
				str(ServerBeautyAlbum.MAX_SLOTS[index])))
	for index: int in SLOTS_PER_PAGE:
		var slot: Control = _add_group(content, "Slot%d" % index)
		slot.position = _get_offset(index)
		for node_name: String in ["Art", "Gender", "Swatch"]:
			_add_rect(slot, node_name)
		slot.add_child(_make_text("Name", NAME_SIZE, Color.BLACK,
				Vector2(layout.get_vector(ROOT + "slot/pos/vector:nameLT"))))
	content.add_child(_make_text(String(PAGE).get_file(), COUNT_SIZE, Color.BLACK,
			Vector2(layout.get_vector(ROOT + "vector:pageCount"))))
	content.add_child(_make_text(String(PAGE_TOTAL).get_file(), COUNT_SIZE, Color.BLACK,
			Vector2(layout.get_vector(ROOT + "vector:pageCount2"))))
	var clip_lt := Vector2(layout.get_vector(ROOT + "slot/pos/vector:avatarLT"))
	var clip_rb := Vector2(layout.get_vector(ROOT + "slot/pos/vector:avatarRB"))
	for index: int in SLOTS_PER_PAGE:
		var offset: Vector2 = _get_offset(index)
		var clip: Control = _add_group(self, "Clip%d" % index)
		clip.clip_contents = true
		clip.position = clip_lt + offset
		clip.size = clip_rb - clip_lt
		var avatar := Avatar.new()
		avatar.name = "Avatar"
		avatar.position = Vector2(layout.get_vector(ROOT + "slot/pos/vector:avatar")) + offset - clip.position
		clip.add_child(avatar)
		var buttons: Control = _add_group(self, "Buttons%d" % index)
		for button_name: String in SAVE_BUTTONS + APPLY_BUTTONS + [DELETE_BUTTON]:
			var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "slot/button:" + button_name)
			button.name = button_name
			button.position += offset
			buttons.add_child(button)
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), "BtClose")
	close.name = String(CLOSE)
	close.position = Vector2(size.x - CLOSE_FROM_RIGHT, CLOSE_TOP)
	add_child(close)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	for index: int in SLOTS_PER_PAGE:
		for button: Node in _get_buttons(index).get_children():
			Hud.add_button_sounds(button)
			(button as TextureButton).pressed.connect(_on_slot_button.bind(index, String(button.name)))
	var close: TextureButton = get_node(CLOSE)
	Hud.add_button_sounds(close)
	close.pressed.connect(func() -> void: close_requested.emit())
	refresh()


func set_album(new_album: Dictionary, new_look: Array, new_gender: int) -> void:
	album = new_album
	look = new_look
	gender = new_gender
	refresh()


func refresh() -> void:
	if _layout == null:
		return
	page = clampi(page, 0, _get_pages() - 1)
	var entry: Dictionary = album.get(str(tab), {})
	var slots: Dictionary = entry.get("slots", {})
	for index: int in SLOTS_PER_PAGE:
		var slot: int = page * SLOTS_PER_PAGE + index
		var open: bool = slot < int(entry.get("open", ServerBeautyAlbum.FREE_SLOTS))
		var saved: bool = slots.has(str(slot))
		for button: Node in _get_buttons(index).get_children():
			var button_name: String = String(button.name)
			(button as CanvasItem).visible = open and ((button_name == SAVE_BUTTONS[tab] and not saved)
					or ((button_name == APPLY_BUTTONS[tab] or button_name == DELETE_BUTTON) and saved))
		var clip: Control = get_node("Clip%d" % index)
		clip.visible = saved
		if saved:
			var avatar: Avatar = clip.get_node(^"Avatar")
			avatar.wear(Beauty.swap_look(look, ServerBeautyAlbum.TABS[tab], int(slots[str(slot)])))
			avatar.show_action(avatar.stand_action, false)
		_update_slot(index, open, slots.get(str(slot)))
	_update_tabs()
	(get_node(PAGE) as UiText).text = str(page + 1)
	(get_node(PAGE_TOTAL) as UiText).text = "/ %d" % _get_pages()


static func _add_group(parent: Control, group_name: String) -> Control:
	var group := Control.new()
	group.name = group_name
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(group)
	return group


static func _add_rect(parent: Control, rect_name: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = rect_name
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


static func _make_text(text_name: String, font_size: int, color: Color, at: Vector2, text: String = "") -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size)
	line.font_size = font_size
	line.color = color
	line.position = at
	line.text = text
	return line


## Shows [param sprite] at its own size at −origin from [param at] (hidden for null).
static func _place(rect: TextureRect, sprite: SpriteData, at: Vector2 = Vector2.ZERO) -> void:
	rect.visible = sprite != null
	if sprite == null:
		return
	rect.texture = sprite.texture
	rect.position = at - Vector2(sprite.origin)
	rect.size = sprite.texture.get_size()


func _get_offset(index: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(SLOT_STEP.x * (index % 3), SLOT_STEP.y * (index / 3))


func _get_pages() -> int:
	return ceili(ServerBeautyAlbum.MAX_SLOTS[tab] / float(SLOTS_PER_PAGE))


func _get_buttons(index: int) -> Control:
	return get_node("Buttons%d" % index)


## Each tab's art (selected or not) and its open count, right-aligned on its pill.
func _update_tabs() -> void:
	for index: int in ServerBeautyAlbum.TABS.size():
		var tab_node: Control = get_node(CONTENT).get_node("Tab%d" % index)
		var state: String = "selected" if index == tab else "normal"
		_place(tab_node.get_node(^"Art"), _layout.get_canvas(ROOT + "tab/%s/%d" % [state, index]))
		var open_text: UiText = tab_node.get_node(^"Open")
		open_text.text = str(int((album.get(str(index), {}) as Dictionary).get("open", ServerBeautyAlbum.FREE_SLOTS)))
		open_text.position.x = _layout.get_vector(ROOT + "vector:slotCount%d" % (index + 1)).x \
				- _width(open_text, COUNT_SIZE)


## Slot [param index]'s art (open or locked) and, when open, its name ("Empty" without [param value]) centered in
## the name box, with a saved hair or face's marks.
func _update_slot(index: int, open: bool, value: Variant) -> void:
	var slot: Control = get_node(CONTENT).get_node("Slot%d" % index)
	_place(slot.get_node(^"Art"), _layout.get_canvas(ROOT + ("slot/back" if open else "slot/locked")))
	var name_text: UiText = slot.get_node(^"Name")
	name_text.visible = open
	var marked: bool = open and value != null and ServerBeautyAlbum.TABS[tab] != Beauty.SKIN
	(slot.get_node(^"Gender") as CanvasItem).visible = marked
	(slot.get_node(^"Swatch") as CanvasItem).visible = marked
	if not open:
		return
	name_text.text = EMPTY_TEXT if value == null else _get_look_name(int(value))
	if marked:
		_update_marks(slot, int(value))
	var name_lt := Vector2(_layout.get_vector(ROOT + "slot/pos/vector:nameLT"))
	var name_rb := Vector2(_layout.get_vector(ROOT + "slot/pos/vector:nameRB"))
	name_text.position.x = name_lt.x + floorf((name_rb.x - name_lt.x - _width(name_text, NAME_SIZE)) / 2.0)


## A saved hair or face's gender mark and color swatch.
func _update_marks(slot: Control, value: int) -> void:
	var kind: String = ServerBeautyAlbum.TABS[tab]
	var style_gender: int = ServerBeauty.get_style_gender(value)
	var mark_name: String = "layer:genderNone" if style_gender == -1 else (
			"layer:genderMale" if style_gender == 0 else "layer:genderFemale")
	_place(slot.get_node(^"Gender"), _layout.get_canvas(ROOT + "slot/" + mark_name))
	var swatch_path: String = "slot/HairColor/%d" % Beauty.get_hair_color(value) if kind == Beauty.HAIR \
			else "slot/FaceColor/%d" % Beauty.get_eye_color(value)
	_place(slot.get_node(^"Swatch"), _layout.get_canvas(ROOT + swatch_path),
			Vector2(_layout.get_vector(ROOT + "slot/pos/vector:baseColor")))


func _get_look_name(value: int) -> String:
	var kind: String = ServerBeautyAlbum.TABS[tab]
	if kind == Beauty.SKIN:
		return SKIN_NAMES[value] if value >= 0 and value < SKIN_NAMES.size() else ""
	return Beauty.get_style_name(kind, value)


func _on_slot_button(index: int, button_name: String) -> void:
	var slot: int = page * SLOTS_PER_PAGE + index
	var slots: Dictionary = (album.get(str(tab), {}) as Dictionary).get("slots", {})
	var saved_name: String = _get_look_name(int(slots.get(str(slot), 0)))
	var shown_tab: int = tab
	if button_name in SAVE_BUTTONS:
		action_requested.emit(ServerBeautyAlbum.SAVE, shown_tab, slot)
	elif button_name in APPLY_BUTTONS:
		question_wanted.emit(APPLY_QUESTION % saved_name, func() -> void:
			action_requested.emit(ServerBeautyAlbum.APPLY, shown_tab, slot))
	elif button_name == DELETE_BUTTON:
		question_wanted.emit(DELETE_QUESTION % saved_name, func() -> void:
			action_requested.emit(ServerBeautyAlbum.DELETE, shown_tab, slot))


static func _width(line: UiText, font_size: int) -> float:
	return line.font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x \
			if line.font != null else 0.0


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		page = clampi(page + (1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, _get_pages() - 1)
		refresh()
		accept_event()
		return
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if click.pressed:
			var tab_lt := Vector2(_layout.get_vector(ROOT + "tab/lt"))
			var tab_rb := Vector2(_layout.get_vector(ROOT + "tab/rb"))
			if Rect2(tab_lt, tab_rb - tab_lt).has_point(click.position):
				var picked: int = clampi(int((click.position.x - TAB_LEFT) / TAB_WIDTH), 0,
						ServerBeautyAlbum.TABS.size() - 1)
				if picked != tab:
					tab = picked
					page = 0
					Sfx.play(self, "UI/Tab")
					refresh()
			elif click.position.y < DRAG_HEIGHT:
				_grab = click.position
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _grab != null:
		position = WindowPlacement.drag(self, motion, _grab)
		accept_event()
