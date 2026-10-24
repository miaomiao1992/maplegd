## The Beauty Album (items.md "Beauty, crates and stamps" 5, 10; UI/Equipment.img/beautyAlbum, 355 × 381, window
## 1622), opened from the Equipment window's Beauty tab beside it. Tabs Hair / Face / Skin (111 px wide at x 9 / 120 /
## 231; selected at y 24, the others 25) with each tab's "open / max" by its pill (slotCount, slotCount_2; Arial 11
## white, M). Six slots a page, slot i at (14 + 110 × (i % 3), 58 + 145 × (i / 3)) (the vectors below are slot 0's):
## an open slot's back (else the locked art); a saved look shows the character wearing it with its feet at (74, 153),
## clipped to (16, 58)-(113, 162), its name centered in (21, 165)-(115, 179) (Arial 12 black, M), the gender mark at
## (99, 152) and the color swatch at (24, 149); an empty open slot "Empty" (SP 6234) and Save, a filled one Apply and
## Delete (105, 63). The page "n" / "m" at (183, 354) / (197, 354); the wheel turns pages (M). Apply and Delete ask
## first (SP 6238 / 6239).
class_name BeautyAlbumWindow
extends Control

signal action_requested(action: int, tab: int, slot: int)
signal question_wanted(text: String, on_yes: Callable)
signal close_requested

const UI_NAME: String = "Equipment"
const ROOT: String = "beautyAlbum/"
const SLOTS_PER_PAGE: int = 6
const SLOT_STEP := Vector2(110, 145)
const TAB_WIDTH: float = 111.0
const COUNT_SIZE: int = 11
const NAME_SIZE: int = 12
const EMPTY_TEXT: String = "Empty"
const APPLY_QUESTION: String = "Change your look to #r#e%s#k#n?\r\nYour #bcurrent look will be stored in this slot#k."
const DELETE_QUESTION: String = "Delete %s?\r\nA deleted look cannot be restored."
const SAVE_BUTTONS: Array[String] = ["SaveHair", "SaveFace", "SaveSkin"]
const APPLY_BUTTONS: Array[String] = ["ApplyHair", "ApplyFace", "ApplySkin"]
const SKIN_NAMES: Array[String] = ["Light", "Tan", "Brown", "Pale", "Ashen", "Green", "Pink"]
const DRAG_HEIGHT: float = 20.0

## The album (tab → {"open", "slots"}) and the character's look and gender.
var album: Dictionary = {}
var look: Array = []
var gender: int = 0
var tab: int = 0
var page: int = 0
var _layout: UiLayoutData
var _layer: Control
var _avatars: Array[Avatar] = []
var _clips: Array[Control] = []
var _buttons: Array[Dictionary] = []
var _grab: Variant = null


static func create() -> BeautyAlbumWindow:
	return BeautyAlbumWindow.new()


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
	_layer.draw.connect(_draw_album)
	add_child(_layer)
	var clip_lt := Vector2(_layout.get_vector(ROOT + "slot/pos/vector:avatarLT"))
	var clip_rb := Vector2(_layout.get_vector(ROOT + "slot/pos/vector:avatarRB"))
	for index: int in SLOTS_PER_PAGE:
		var offset: Vector2 = _get_offset(index)
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.position = clip_lt + offset
		clip.size = clip_rb - clip_lt
		add_child(clip)
		_clips.append(clip)
		var avatar := Avatar.new()
		avatar.position = Vector2(_layout.get_vector(ROOT + "slot/pos/vector:avatar")) + offset - clip.position
		clip.add_child(avatar)
		_avatars.append(avatar)
		var row: Dictionary = {}
		for button_name: String in SAVE_BUTTONS + APPLY_BUTTONS + ["Delete"]:
			var button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + "slot/button:" + button_name)
			button.position += offset
			Hud.add_button_sounds(button)
			button.pressed.connect(_on_slot_button.bind(index, button_name))
			add_child(button)
			row[button_name] = button
		_buttons.append(row)
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), "BtClose")
	close.position = Vector2(size.x - 19, 6)
	Hud.add_button_sounds(close)
	close.pressed.connect(func() -> void: close_requested.emit())
	add_child(close)
	refresh()


func set_album(new_album: Dictionary, new_look: Array, new_gender: int) -> void:
	album = new_album
	look = new_look
	gender = new_gender
	refresh()


func refresh() -> void:
	if _layer == null:
		return
	page = clampi(page, 0, _get_pages() - 1)
	var entry: Dictionary = album.get(str(tab), {})
	var slots: Dictionary = entry.get("slots", {})
	for index: int in SLOTS_PER_PAGE:
		var slot: int = page * SLOTS_PER_PAGE + index
		var open: bool = slot < int(entry.get("open", ServerBeautyAlbum.FREE_SLOTS))
		var saved: bool = slots.has(str(slot))
		for button_name: String in _buttons[index]:
			var button: TextureButton = _buttons[index][button_name]
			button.visible = open and ((button_name == SAVE_BUTTONS[tab] and not saved)
					or ((button_name == APPLY_BUTTONS[tab] or button_name == "Delete") and saved))
		_clips[index].visible = saved
		if saved:
			_avatars[index].wear(Beauty.swap_look(look, ServerBeautyAlbum.TABS[tab], int(slots[str(slot)])))
			_avatars[index].show_action(_avatars[index].stand_action, false)
	_layer.queue_redraw()


func _get_offset(index: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(SLOT_STEP.x * (index % 3), SLOT_STEP.y * (index / 3))


func _get_pages() -> int:
	return ceili(ServerBeautyAlbum.MAX_SLOTS[tab] / float(SLOTS_PER_PAGE))


func _draw_album() -> void:
	var small: Font = Assets.ui_font(COUNT_SIZE)
	var font: Font = Assets.ui_font(NAME_SIZE)
	if font == null or small == null:
		return
	for index: int in ServerBeautyAlbum.TABS.size():
		var state: String = "selected" if index == tab else "normal"
		var canvas: SpriteData = _layout.get_canvas(ROOT + "tab/%s/%d" % [state, index])
		if canvas != null:
			_layer.draw_texture(canvas.texture, -Vector2(canvas.origin))
		var tab_entry: Dictionary = album.get(str(index), {})
		var open_text: String = str(int(tab_entry.get("open", ServerBeautyAlbum.FREE_SLOTS)))
		var count_at := Vector2(_layout.get_vector(ROOT + "vector:slotCount%d" % (index + 1)))
		var total_at := Vector2(_layout.get_vector(ROOT + "vector:slotCount%d_2" % (index + 1)))
		if total_at.y < 0:
			total_at.y = count_at.y
		_text(small, open_text, Vector2(count_at.x - _width(small, open_text, COUNT_SIZE), count_at.y), Color.WHITE,
				COUNT_SIZE)
		_text(small, str(ServerBeautyAlbum.MAX_SLOTS[index]), total_at, Color.WHITE, COUNT_SIZE)
	var entry: Dictionary = album.get(str(tab), {})
	var slots: Dictionary = entry.get("slots", {})
	for index: int in SLOTS_PER_PAGE:
		var slot: int = page * SLOTS_PER_PAGE + index
		var offset: Vector2 = _get_offset(index)
		var open: bool = slot < int(entry.get("open", ServerBeautyAlbum.FREE_SLOTS))
		var art: SpriteData = _layout.get_canvas(ROOT + ("slot/back" if open else "slot/locked"))
		if art != null:
			_layer.draw_texture(art.texture, offset - Vector2(art.origin))
		if not open:
			continue
		var name_lt: Vector2 = Vector2(_layout.get_vector(ROOT + "slot/pos/vector:nameLT")) + offset
		var name_rb: Vector2 = Vector2(_layout.get_vector(ROOT + "slot/pos/vector:nameRB")) + offset
		var shown: String = EMPTY_TEXT
		if slots.has(str(slot)):
			var value: int = int(slots[str(slot)])
			shown = _get_look_name(value)
			_draw_marks(value, offset)
		var width: float = _width(font, shown, NAME_SIZE)
		_text(font, shown, Vector2(name_lt.x + floorf((name_rb.x - name_lt.x - width) / 2.0), name_lt.y), Color.BLACK,
				NAME_SIZE)
	var pages: int = _get_pages()
	_text(small, str(page + 1), Vector2(_layout.get_vector(ROOT + "vector:pageCount")), Color.BLACK, COUNT_SIZE)
	_text(small, "/ %d" % pages, Vector2(_layout.get_vector(ROOT + "vector:pageCount2")), Color.BLACK, COUNT_SIZE)


## A saved hair or face's gender mark and color swatch.
func _draw_marks(value: int, offset: Vector2) -> void:
	var kind: String = ServerBeautyAlbum.TABS[tab]
	if kind == Beauty.SKIN:
		return
	var style_gender: int = ServerBeauty.get_style_gender(value)
	var mark_name: String = "layer:genderNone" if style_gender == -1 else (
			"layer:genderMale" if style_gender == 0 else "layer:genderFemale")
	var mark: SpriteData = _layout.get_canvas(ROOT + "slot/" + mark_name)
	if mark != null:
		_layer.draw_texture(mark.texture, offset - Vector2(mark.origin))
	var swatch: SpriteData = _layout.get_canvas(ROOT + ("slot/HairColor/%d" % Beauty.get_hair_color(value)
			if kind == Beauty.HAIR else "slot/FaceColor/%d" % Beauty.get_eye_color(value)))
	if swatch != null:
		_layer.draw_texture(swatch.texture, Vector2(_layout.get_vector(ROOT + "slot/pos/vector:baseColor")) + offset
				- Vector2(swatch.origin))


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
	elif button_name == "Delete":
		question_wanted.emit(DELETE_QUESTION % saved_name, func() -> void:
			action_requested.emit(ServerBeautyAlbum.DELETE, shown_tab, slot))


func _text(font: Font, text: String, at: Vector2, color: Color, font_size: int) -> void:
	_layer.draw_string(font, at + Vector2(0, font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, color)


func _width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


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
				var picked: int = clampi(int((click.position.x - 9.0) / TAB_WIDTH), 0, ServerBeautyAlbum.TABS.size() - 1)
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
