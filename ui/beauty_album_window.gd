## The Beauty Album (items.md "Beauty, crates and stamps" 5, 10; UI/Equipment.img/beautyAlbum, 355 × 381, window 1622),
## opened from the Equipment window's Beauty tab beside it. Tabs Hair / Face / Skin, 111 px wide from the tab strip's
## left (tab/lt: x 11 / 122 / 233; the art's y origin puts the selected one at y 24, the others at 25), each with its
## "saved / open" counts in two digits at tab/cnt (53, 4) and tab/total (74, 4) inside it (Arial 12 bold antialiased
## white; live: "03/03"; the slotCount vectors go unused). Six slots a page, slot i at (14 + 110 × (i % 3), 58 + 145 ×
## (i / 3)) (the vectors below are slot 0's): an open slot's back (else the locked art); a saved look shows an avatar in
## the character's skin, the fixed outfit and only that part (no face on the Hair tab, bald on the others; standing,
## facing left) with its feet 2 px left of (74, 153) (live), clipped to (16, 58)-(113, 162), its name cut with "..." to
## the (21, 165)-(115, 179) box and centered in it (Arial 12 black; a hair's color before it: "Black Unkempt..." live),
## the gender mark at (99, 152) and the color swatch's top left at (24, 149) (its origin ignored, live); an empty open
## slot "Empty" (SP 6234) and Save, a filled one Apply and Delete (105, 63). The pager "1 / 2 / 3 / 4" (Arial 12 black,
## the current page bold) centered in the page strip (14, 354)–(342, 370) (live); a click on a number or the wheel turns
## pages. Apply and Delete ask first (SP 6238 / 6239). Its scene (res://ui/<client>/BeautyAlbumWindow.tscn, made by
## [method build_extras]) holds the art, the tabs with their counts, the six slots (art, gender mark, swatch, name), the
## page count, each slot's clipped avatar and buttons, and the close button.
class_name BeautyAlbumWindow
extends MapleWindow

signal action_requested(action: int, tab: int, slot: int)
signal question_wanted(text: String, on_yes: Callable)
signal close_requested

## SP 6236 / 6237: the locked slots' hints.
const LOCKED_FILM: String = "Use a Film to unlock this slot."
const LOCKED_FOR_GOOD: String = "This slot cannot be unlocked."
const SKIN_TAB: int = 2
const UI_NAME: String = "Equipment"
const SCENE_NAME: String = "BeautyAlbumWindow"
const ROOT: String = "beautyAlbum/"
const SLOTS_PER_PAGE: int = 6
const SLOT_STEP := Vector2(110, 145)
const TAB_WIDTH: float = 111.0
const COUNT_SIZE: int = 12
const PAGE_SIZE: int = 12
const MAX_PAGES: int = 4
const PAGE_SEPARATOR: String = " / "
const HAIR_COLOR_NAMES: Array[String] = ["Black", "Red", "Orange", "Blonde", "Green", "Blue", "Purple", "Brown"]
const NAME_SIZE: int = 12
const EMPTY_TEXT: String = "Empty"
const APPLY_QUESTION: String = "Change your look to #r#e%s#k#n?\r\nYour #bcurrent look will be stored in this slot#k."
const DELETE_QUESTION: String = "Delete %s?\r\nA deleted look cannot be restored."
const SAVE_BUTTONS: Array[String] = ["SaveHair", "SaveFace", "SaveSkin"]
const APPLY_BUTTONS: Array[String] = ["ApplyHair", "ApplyFace", "ApplySkin"]
const DELETE_BUTTON: String = "Delete"
const SKIN_NAMES: Array[String] = ["Light", "Tan", "Brown", "Pale", "Ashen", "Green", "Pink"]
## Every slot avatar wears White Collared Shirt and Blue Skinny Jeans (items.md beauty 10, "Slot avatar").
const ALBUM_OUTFIT: Array[Array] = [["Coat", 1047088], ["Pants", 1067077]]
## Live draws the slot avatar 2 px left of the avatar vector (2026-10-21_22-19-29).
const AVATAR_SHIFT := Vector2(-2, 0)
const DRAG_HEIGHT: float = 20.0
const CLOSE_FROM_RIGHT: float = 19.0
const CLOSE_TOP: float = 6.0
const CONTENT: NodePath = ^"Content"
const PAGER: NodePath = ^"Content/Pager"
const CLOSE: NodePath = ^"BtClose"

## The album (tab → {"open", "slots"}) and the character's look and gender.
var _tool_tip: TextToolTip
## Where the locked-slot hint goes (the HUD's popups; the window itself without one).
var tool_tip_layer: Control
var album: Dictionary = { }
var look: Array = []
var gender: int = 0
var tab: int = 0
var page: int = 0
var _layout: UiLayoutData


func _init() -> void:
	drag_height = DRAG_HEIGHT


static func create() -> BeautyAlbumWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as BeautyAlbumWindow
	if window != null:
		return window
	window = BeautyAlbumWindow.new()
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
	# Each tab clicks over its 111 px of the strip (tab/lt to tab/rb); its looks (the art at the tab's left, its y
	# from the origin) each carry the saved / open counts at tab/cnt and tab/total from the art's top left.
	var strip_lt := Vector2(layout.get_vector(ROOT + "tab/lt"))
	var strip_rb := Vector2(layout.get_vector(ROOT + "tab/rb"))
	var tabs: Array[UiTab] = []
	for index: int in BeautyAlbum.TABS.size():
		var tab_node := UiTab.new()
		tab_node.name = "Tab%d" % index
		tab_node.index = index
		tab_node.position = Vector2(strip_lt.x + TAB_WIDTH * index, strip_lt.y)
		tab_node.size = Vector2(TAB_WIDTH, strip_rb.y - strip_lt.y)
		if index == BeautyAlbum.TABS.size() - 1:
			tab_node.size.x = strip_rb.x - tab_node.position.x
		content.add_child(tab_node)
		tabs.append(tab_node)
		for state: String in ["normal", "selected"]:
			var art: TextureRect = _add_rect(tab_node, state.capitalize())
			_place(art, layout.get_canvas(ROOT + "tab/%s/%d" % [state, index]))
			art.position = Vector2(0.0, art.position.y - strip_lt.y)
			for count_name: String in ["Saved", "Open"]:
				var count: UiText = _make_text(count_name, COUNT_SIZE, Color.WHITE, Vector2.ZERO)
				count.font = Assets.ui_font(COUNT_SIZE, true, "arial", true)
				count.position = Vector2(
					layout.get_vector(ROOT + ("tab/cnt" if count_name == "Saved" else "tab/total"))
				)
				art.add_child(count)
	UiTab.group(tabs)
	for index: int in SLOTS_PER_PAGE:
		var slot: Control = _add_group(content, "Slot%d" % index)
		slot.position = _get_offset(index)
		for node_name: String in ["Art", "Gender", "Swatch"]:
			_add_rect(slot, node_name)
		slot.add_child(
			_make_text("Name", NAME_SIZE, Color.BLACK, Vector2(layout.get_vector(ROOT + "slot/pos/vector:nameLT")))
		)
	var pager: Control = _add_group(content, String(PAGER).get_file())
	var page_top: float = float(layout.get_vector(ROOT + "vector:page_lt").y)
	for index: int in MAX_PAGES:
		pager.add_child(_make_text("Page%d" % index, PAGE_SIZE, Color.BLACK, Vector2(0, page_top), str(index + 1)))
		if index < MAX_PAGES - 1:
			pager.add_child(
				_make_text("Separator%d" % index, PAGE_SIZE, Color.BLACK, Vector2(0, page_top), PAGE_SEPARATOR)
			)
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
		avatar.position = (
			Vector2(layout.get_vector(ROOT + "slot/pos/vector:avatar")) + AVATAR_SHIFT + offset - clip.position
		)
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
			(button as TextureButton).pressed.connect(_on_slot_button.bind(index, String(button.name)))
	var close: TextureButton = get_node(CLOSE)
	close.pressed.connect(
		func() -> void:
			close_requested.emit(),
	)
	for index: int in BeautyAlbum.TABS.size():
		(get_node(CONTENT).get_node("Tab%d" % index) as UiTab).chosen.connect(_on_tab_chosen)
	UiTab.pass_other_input(self)
	refresh()


## A click on tab [param picked] (the tab plays the tab sound): its first page.
func _on_tab_chosen(picked: int) -> void:
	if picked != tab:
		tab = picked
		page = 0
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
	var entry: Dictionary = album.get(str(tab), { })
	var slots: Dictionary = entry.get("slots", { })
	for index: int in SLOTS_PER_PAGE:
		var slot: int = page * SLOTS_PER_PAGE + index
		var open: bool = slot < int(entry.get("open", BeautyAlbum.FREE_SLOTS))
		var saved: bool = slots.has(str(slot))
		for button: Node in _get_buttons(index).get_children():
			var button_name: String = String(button.name)
			(button as CanvasItem).visible = (
				open
				and (
					(button_name == SAVE_BUTTONS[tab] and not saved)
					or ((button_name == APPLY_BUTTONS[tab] or button_name == DELETE_BUTTON) and saved)
				)
			)
		var clip: Control = get_node("Clip%d" % index)
		clip.visible = saved
		if saved:
			var avatar: Avatar = clip.get_node(^"Avatar")
			avatar.wear(_get_slot_look(BeautyAlbum.TABS[tab], int(slots[str(slot)])))
			avatar.show_action(avatar.stand_action, true)
		_update_slot(index, open, slots.get(str(slot)))
	_update_tabs()
	_update_pager()


## A slot's avatar: a fresh look with the character's skin (body and head), the fixed outfit and only the tab's
## saved part, so the Hair tab is faceless (the head art's eye shading shows) and the Face and Skin tabs are bald.
func _get_slot_look(kind: String, value: int) -> Array:
	var slot_look: Array = []
	for entry: Variant in look:
		var pair: Array = entry
		if pair[0] == "" and int(pair[1]) < AvatarLook.HEAD_ID + 1000:
			slot_look.append(pair.duplicate())
	for part: Array in ALBUM_OUTFIT:
		slot_look.append(part.duplicate())
	if kind == Beauty.SKIN:
		return Beauty.swap_look(slot_look, kind, value)
	slot_look.append(["Hair" if Beauty.KEYS[kind] == "hair" else "Face", value])
	return slot_look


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
	return ceili(BeautyAlbum.MAX_SLOTS[tab] / float(SLOTS_PER_PAGE))


func _get_buttons(index: int) -> Control:
	return get_node("Buttons%d" % index)


## Each tab's look (selected or not) and its saved / open counts in two digits.
func _update_tabs() -> void:
	for index: int in BeautyAlbum.TABS.size():
		var tab_node: UiTab = get_node(CONTENT).get_node("Tab%d" % index)
		tab_node.show_selected(index == tab)
		var entry: Dictionary = album.get(str(index), { })
		for look_name: String in ["Normal", "Selected"]:
			(tab_node.get_node(look_name + "/Saved") as UiText).text = (
				"%02d" % (entry.get("slots", { }) as Dictionary).size()
			)
			(tab_node.get_node(look_name + "/Open") as UiText).text = (
				"%02d" % int(entry.get("open", BeautyAlbum.FREE_SLOTS))
			)


## The pager: one number per page with the separators between, centered in the strip, the current page bold.
func _update_pager() -> void:
	var pager: Control = get_node(PAGER)
	var pages: int = _get_pages()
	var regular: Font = Assets.ui_font(PAGE_SIZE)
	var bold: Font = Assets.ui_font(PAGE_SIZE, true)
	var shown: Array[UiText] = []
	for index: int in MAX_PAGES:
		var number: UiText = pager.get_node("Page%d" % index)
		number.visible = index < pages
		number.font = bold if index == page and bold != null else regular
		if number.visible:
			shown.append(number)
		if index < MAX_PAGES - 1:
			var separator: UiText = pager.get_node("Separator%d" % index)
			separator.visible = index < pages - 1
			if separator.visible:
				shown.append(separator)
	var total: float = 0.0
	for line: UiText in shown:
		total += _width(line, PAGE_SIZE)
	var lt := Vector2(_layout.get_vector(ROOT + "vector:page_lt"))
	var rb := Vector2(_layout.get_vector(ROOT + "vector:page_rb"))
	var x: float = lt.x + floorf((rb.x - lt.x - total) / 2.0 + 0.5)
	for line: UiText in shown:
		line.position.x = x
		x += _width(line, PAGE_SIZE)


## Slot [param index]'s art (open or locked) and, when open, its name ("Empty" without [param value]) centered in
## the name box, with a saved hair or face's marks.
func _update_slot(index: int, open: bool, value: Variant) -> void:
	var slot: Control = get_node(CONTENT).get_node("Slot%d" % index)
	_place(slot.get_node(^"Art"), _layout.get_canvas(ROOT + ("slot/back" if open else "slot/locked")))
	var name_text: UiText = slot.get_node(^"Name")
	name_text.visible = open
	var marked: bool = open and value != null and BeautyAlbum.TABS[tab] != Beauty.SKIN
	(slot.get_node(^"Gender") as CanvasItem).visible = marked
	(slot.get_node(^"Swatch") as CanvasItem).visible = marked
	if not open:
		return
	name_text.text = EMPTY_TEXT if value == null else _get_look_name(int(value))
	if marked:
		_update_marks(slot, int(value))
	var name_lt := Vector2(_layout.get_vector(ROOT + "slot/pos/vector:nameLT"))
	var name_rb := Vector2(_layout.get_vector(ROOT + "slot/pos/vector:nameRB"))
	name_text.text = TextFormat.cut_to_width_trimmed(name_text.text, name_text.font, NAME_SIZE, name_rb.x - name_lt.x)
	name_text.position.x = name_lt.x + floorf((name_rb.x - name_lt.x - _width(name_text, NAME_SIZE)) / 2.0)


## A saved hair or face's gender mark and color swatch.
func _update_marks(slot: Control, value: int) -> void:
	var kind: String = BeautyAlbum.TABS[tab]
	var style_gender: int = Beauty.get_style_gender(value)
	var mark_name: String = (
		"layer:genderNone"
		if style_gender == -1
		else ("layer:genderMale" if style_gender == 0 else "layer:genderFemale")
	)
	_place(slot.get_node(^"Gender"), _layout.get_canvas(ROOT + "slot/" + mark_name))
	var swatch_path: String = (
		"slot/HairColor/%d" % Beauty.get_hair_color(value)
		if kind == Beauty.HAIR
		else "slot/FaceColor/%d" % Beauty.get_eye_color(value)
	)
	var swatch: TextureRect = slot.get_node(^"Swatch")
	_place(swatch, _layout.get_canvas(ROOT + swatch_path))
	swatch.position = Vector2(_layout.get_vector(ROOT + "slot/pos/vector:baseColor"))


func _get_look_name(value: int) -> String:
	var kind: String = BeautyAlbum.TABS[tab]
	if kind == Beauty.SKIN:
		return SKIN_NAMES[value] if value >= 0 and value < SKIN_NAMES.size() else ""
	if kind == Beauty.HAIR:
		return "%s %s" % [HAIR_COLOR_NAMES[Beauty.get_hair_color(value)], Beauty.get_style_name(kind, value)]
	return Beauty.get_style_name(kind, value)


func _on_slot_button(index: int, button_name: String) -> void:
	var slot: int = page * SLOTS_PER_PAGE + index
	var slots: Dictionary = (album.get(str(tab), { }) as Dictionary).get("slots", { })
	var saved_name: String = _get_look_name(int(slots.get(str(slot), 0)))
	var shown_tab: int = tab
	if button_name in SAVE_BUTTONS:
		action_requested.emit(BeautyAlbum.SAVE, shown_tab, slot)
	elif button_name in APPLY_BUTTONS:
		question_wanted.emit(
			APPLY_QUESTION % saved_name,
			func() -> void:
				action_requested.emit(BeautyAlbum.APPLY, shown_tab, slot),
		)
	elif button_name == DELETE_BUTTON:
		question_wanted.emit(
			DELETE_QUESTION % saved_name,
			func() -> void:
				action_requested.emit(BeautyAlbum.DELETE, shown_tab, slot),
		)


## A click on a page number turns to it; true when one was hit.
func _pick_page(at: Vector2) -> bool:
	var pager: Control = get_node(PAGER)
	for index: int in _get_pages():
		var number: UiText = pager.get_node("Page%d" % index)
		var rect := Rect2(number.position, Vector2(_width(number, PAGE_SIZE), PAGE_SIZE + 4))
		if rect.has_point(at - pager.position):
			if index != page:
				page = index
				refresh()
			return true
	return false


static func _width(line: UiText, font_size: int) -> float:
	return TextFormat.text_width(line.font, line.text, font_size)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		page = clampi(page + (1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, _get_pages() - 1)
		refresh()
		accept_event()
		return
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		end_drag()
		if click.pressed and _pick_page(click.position):
			accept_event()
			return
		if click.pressed:
			try_start_drag(click.position)
		accept_event()
	var motion := event as InputEventMouseMotion
	if drag_to(motion):
		accept_event()
	elif motion != null:
		_update_locked_tip(motion.position)


## A locked slot's hint under [param at] (audit HOME-31): SP 6236 where a Film can open it (hair, face), SP 6237 on
## the skin tab, whose film isn't sold (M which slots say which). It shows at the layer's own cursor (the user,
## 2026-10-30: it sat far from the mouse).
func _update_locked_tip(at: Vector2) -> void:
	if _tool_tip == null:
		_tool_tip = TextToolTip.new()
		_tool_tip.name = "AlbumToolTip"
		(tool_tip_layer if tool_tip_layer != null else self).add_child(_tool_tip)
		mouse_exited.connect(_hide_tool_tip)
		tree_exiting.connect(_tool_tip.queue_free)
	var opened: int = int((album.get(str(tab), { }) as Dictionary).get("open", BeautyAlbum.FREE_SLOTS))
	for index: int in SLOTS_PER_PAGE:
		var slot: int = page * SLOTS_PER_PAGE + index
		var clip: Control = get_node("Clip%d" % index)
		if slot >= opened and slot < BeautyAlbum.MAX_SLOTS[tab] and Rect2(clip.position, clip.size).has_point(at):
			_tool_tip.show_text(
				LOCKED_FILM if tab != SKIN_TAB else LOCKED_FOR_GOOD,
				_tool_tip.get_global_mouse_position(),
			)
			return
	_tool_tip.visible = false


func _hide_tool_tip() -> void:
	if is_instance_valid(_tool_tip):
		_tool_tip.visible = false
