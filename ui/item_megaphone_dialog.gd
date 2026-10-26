## The Item Megaphone dialog (social.md "Megaphones and notices" 1): modeless, UI/Megaphone.img "ItemMegaphone1"
## (238 × 216) or, for the Double Item Megaphone, "ItemMegaphone2" (254 × 230). The guide (SID_ITEMMEGAPHONE_GUIDE_
## DESCRIPTION, fType 38: Arial 11 white, shadowed) wrapped in its box; one or two item slots at the layout's
## ItemIconPos, no count, with the item's name at ItemNamePos (Arial 12 white, cut to 159 px; live). An item held
## on the cursor (any inventory tab, or worn equipment) dropped on the dialog fills the first empty row, or replaces
## row 0 when all are full (the same item twice is refused silently); a click on a filled slot clears it; hovering
## one shows its tooltip at the cursor + (0, 20). The message edit(s) (Arial 11 black, at most 60, the text at
## ptText), the whisper check box (checked), OK / Cancel. OK with any message empty → SP 174; with an empty row → the
## Yes / No SP 2979, the empty rows then sent without a link. The host closes it once the request goes out
## (social.md "Item megaphone details" 5). Its scene (res://ui/<client>/ItemMegaphoneDialog.tscn, made by
## [method build_extras]) holds both layouts; [member double] picks one.
class_name ItemMegaphoneDialog
extends Control

## OK: the message lines, the linked items ([tab, slot] each, empty when none) and the whisper icon.
signal confirmed(lines: PackedStringArray, links: Array, whisper: bool)
## A notice for the host to show (the dialog stays open).
signal notice_wanted(text: String)
## A Yes / No for the host to ask: [param on_yes] sends anyway.
signal question_wanted(text: String, on_yes: Callable)

const SCENE_NAME: String = "ItemMegaphoneDialog"
const UI_NAME: String = "Megaphone"
const SINGLE: String = "ItemMegaphone1"
const DOUBLE: String = "ItemMegaphone2"
const GUIDE: String = "Place an item into the slot below to advertise it with the Megaphone."
## SP 174 and SP 2979.
const NO_MESSAGE: String = "Enter your comments through the megaphone."
const NO_ITEM: String = "You have not selected an item.\r\nAre you sure you still want to use it?"
const MAX_LENGTH: int = 60
const NAME_WIDTH: int = 159
const GUIDE_SIZE: int = 11
## The message edits' font (live: Arial 11; the plain Megaphone's is 12).
const EDIT_SIZE: int = 11
## Live: the names sit 2 px right and 2 px below ItemNamePos; the check box art 2 px right and 1 px below its box.
const NAME_SHIFT := Vector2(2, 2)
const CHECK_SHIFT := Vector2(2, 1)
const GUIDE_WRAP_MARGIN: int = 8
const TEXT_SIZE: int = 12
## The guide's shadow: shadowColor FF000033 at shadowOpacity 30 per stamp (M: drawn as UiStaticText's glow).
const GUIDE_SHADOW := Color8(0x00, 0x00, 0x33, 30)

## The Double Item Megaphone's layout (two slots, two lines).
var double: bool = false
## The character's items (tab → slot → entry), for the names and icons.
var inventory: Dictionary[int, Dictionary] = { }
## The character (for the tooltips).
var stats: CharacterStats
## The inventory item held on the cursor ([tab, slot], empty for none) and how to let go of it.
var get_held: Callable = func() -> Array:
	return []
var release_held: Callable = func() -> void:
	pass

## The linked items: [tab, slot] per slot, empty for none.
var _links: Array = [[], []]
var _tips: Array[ItemToolTip] = []
var _tip_key: String = ""


static func create(is_double: bool) -> ItemMegaphoneDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var dialog: ItemMegaphoneDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as ItemMegaphoneDialog
	else:
		dialog = ItemMegaphoneDialog.new()
		dialog.build_extras()
	dialog.double = is_double
	return dialog


## Builds both layouts' nodes (a group per layout).
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	for root: String in [SINGLE, DOUBLE]:
		var group := Control.new()
		group.name = root
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(group)
		var background: TextureRect = UiSceneBuilder.make_canvas(layout, root + "/backgrnd")
		background.name = "Background"
		group.add_child(background)
		var guide := UiStaticText.new()
		guide.name = "Guide"
		var guide_lt := Vector2(layout.get_vector(root + "/staticText:Guide/lt"))
		guide.position = guide_lt
		guide.size = Vector2(layout.get_vector(root + "/staticText:Guide/rb")) - guide_lt
		guide.font = Assets.ui_font(GUIDE_SIZE)
		guide.font_size = GUIDE_SIZE
		guide.color = Color.WHITE
		guide.align_vertical = 1
		guide.text = GUIDE
		guide.glow_color = GUIDE_SHADOW
		# Live: it wraps 8 px short of its box and cuts what doesn't fit with "...".
		guide.wrap_margin = GUIDE_WRAP_MARGIN
		guide.ellipsis = true
		group.add_child(guide)
		for index: int in 2 if root == DOUBLE else 1:
			var slot := ItemSlot.new()
			slot.name = "Slot%d" % index
			slot.position = Vector2(layout.get_vector("%s/vector:ItemIconPos%d" % [root, index + 1]))
			# Live shows no count.
			slot.show_count = false
			group.add_child(slot)
			var item_name := UiText.new()
			item_name.name = "Name%d" % index
			item_name.position = Vector2(layout.get_vector("%s/vector:ItemNamePos%d" % [root, index + 1])) + NAME_SHIFT
			item_name.font = Assets.ui_font(TEXT_SIZE)
			item_name.font_size = TEXT_SIZE
			item_name.color = Color.WHITE
			item_name.max_width = NAME_WIDTH
			group.add_child(item_name)
			var edit := LineEdit.new()
			edit.name = "Message%d" % index
			edit.max_length = MAX_LENGTH
			edit.add_theme_font_override(&"font", Assets.ui_font(EDIT_SIZE))
			edit.add_theme_font_size_override(&"font_size", EDIT_SIZE)
			edit.add_theme_color_override(&"font_color", Color.BLACK)
			edit.add_theme_color_override(&"caret_color", Color.BLACK)
			var text_at := Vector2(layout.get_vector("%s/edit:Message%d/ptText" % [root, index + 1]))
			for style_name: StringName in [&"normal", &"focus", &"read_only"]:
				var style := StyleBoxEmpty.new()
				style.content_margin_left = text_at.x
				edit.add_theme_stylebox_override(style_name, style)
			group.add_child(edit)
		var check := UiCheckBox.new()
		check.name = "Whisper"
		check.position = Vector2(layout.get_vector(root + "/check:whisper/lt")) + CHECK_SHIFT
		group.add_child(check)
		for entry: Array in [["OK", root + "/button:OK"], ["Cancel", root + "/button:Cancle"]]:
			var button: TextureButton = UiSceneBuilder.make_button(layout, entry[1])
			button.name = entry[0]
			group.add_child(button)


func _ready() -> void:
	var root: String = DOUBLE if double else SINGLE
	(get_node(NodePath(SINGLE)) as CanvasItem).visible = not double
	(get_node(NodePath(DOUBLE)) as CanvasItem).visible = double
	var group: Control = get_node(NodePath(root))
	size = (group.get_node(^"Background") as Control).size
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	for index: int in _get_slot_count():
		var edit: LineEdit = group.get_node(NodePath("Message%d" % index))
		var lt := Vector2(layout.get_vector("%s/edit:Message%d/lt" % [root, index + 1]))
		# Sized here: before entering the tree it would keep the theme's minimum height.
		edit.position = lt
		edit.custom_minimum_size = Vector2.ZERO
		edit.size = Vector2(layout.get_vector("%s/edit:Message%d/rb" % [root, index + 1])) - lt
		edit.text_submitted.connect(
			func(_text: String) -> void:
				_confirm(),
		)
		LoginArt.ascii_only(edit)
		var slot: ItemSlot = group.get_node(NodePath("Slot%d" % index))
		slot.gui_input.connect(_on_slot_input.bind(index))
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		# Live shows no count (not kept in the scene).
		slot.show_count = false
	(group.get_node(NodePath("Message0")) as LineEdit).grab_focus.call_deferred()
	var check: UiCheckBox = group.get_node(^"Whisper")
	check.checked = true
	check.clicked.connect(
		func() -> void:
			check.checked = not check.checked,
	)
	for button_name: String in ["OK", "Cancel"]:
		Hud.add_button_sounds(group.get_node(NodePath(button_name)))
	(group.get_node(^"OK") as TextureButton).pressed.connect(_confirm)
	(group.get_node(^"Cancel") as TextureButton).pressed.connect(queue_free)
	_refresh()


func _get_slot_count() -> int:
	return 2 if double else 1


func _get_group() -> Control:
	return get_node(NodePath(DOUBLE if double else SINGLE))


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and _drop_held():
		accept_event()


## Drops the held item into the first empty row (row 0 when all are full); false when nothing is held.
func _drop_held() -> bool:
	var held: Array = get_held.call()
	if held.is_empty():
		return false
	if not _links.slice(0, _get_slot_count()).has(held):
		var row: int = 0
		for index: int in _get_slot_count():
			if (_links[index] as Array).is_empty():
				row = index
				break
		_links[row] = held.duplicate()
	release_held.call()
	_refresh()
	return true


## A press on item slot [param index]: a held item drops in, else a filled slot clears.
func _on_slot_input(event: InputEvent, index: int) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if _drop_held():
		return
	if not (_links[index] as Array).is_empty():
		_links[index] = []
		_refresh()


func _process(_delta: float) -> void:
	# A filled slot's tooltip at the cursor + (0, 20).
	var hovered: Array = []
	var key: String = ""
	var group: Control = _get_group()
	for index: int in _get_slot_count():
		var slot: Control = group.get_node(NodePath("Slot%d" % index))
		var over: bool = Rect2(Vector2.ZERO, slot.size).has_point(slot.get_local_mouse_position())
		if (_links[index] as Array).is_empty() or not over:
			continue
		var link: Array = _links[index]
		hovered = inventory.get(int(link[0]), { }).get(int(link[1]), [])
		key = "%d:%s" % [index, str(link)]
	var layer := get_parent() as Control
	_tip_key = ItemToolTip.update_hover(layer, _tips, _tip_key, key, hovered, inventory, stats, false)


func _exit_tree() -> void:
	for tip: ItemToolTip in _tips:
		tip.queue_free()
	_tips.clear()


## Shows the linked items' icons and names.
func _refresh() -> void:
	var group: Control = _get_group()
	for index: int in _get_slot_count():
		var link: Array = _links[index]
		var entry: Array = inventory.get(int(link[0]), { }).get(int(link[1]), []) if not link.is_empty() else []
		var slot: ItemSlot = group.get_node(NodePath("Slot%d" % index))
		slot.item_id = int(entry[0]) if not entry.is_empty() else 0
		slot.count = int(entry[1]) if not entry.is_empty() else 0
		slot.data = entry[2] if entry.size() > 2 else { }
		var item: ItemData = Assets.item(slot.item_id) if slot.item_id != 0 else null
		(group.get_node(NodePath("Name%d" % index)) as UiText).text = item.item_name if item != null else ""


func _confirm() -> void:
	var group: Control = _get_group()
	var lines := PackedStringArray()
	for index: int in _get_slot_count():
		lines.append((group.get_node(NodePath("Message%d" % index)) as LineEdit).text)
	# Every row's message is needed (the Double too).
	if Array(lines).any(
		func(line: String) -> bool:
			return line.strip_edges().is_empty(),
	):
		notice_wanted.emit(NO_MESSAGE)
		return
	var links: Array = _links.slice(0, _get_slot_count())
	var whisper: bool = (group.get_node(^"Whisper") as UiCheckBox).checked
	var send: Callable = func() -> void:
		confirmed.emit(lines, links, whisper)
	if links.any(
		func(link: Array) -> bool:
			return link.is_empty(),
	):
		question_wanted.emit(NO_ITEM, send)
		return
	send.call()
