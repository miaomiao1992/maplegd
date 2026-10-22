## The quick slot (decomp/spec/ui-drawing.md "Quick slot", ui-windows.md 34; UI/QuickSlot.img), on its scene
## (res://ui/<client>/QuickSlot.tscn): the image's backgrounds plus the nodes [method build_extras] adds (twelve
## [KeySlot]s and their key labels). It sits at the status bar's origin + "vector:offset", behind the bar, and shows
## the active preset's bindings of the character's quick-slot keys: in 2-row mode slots 0-7 at
## (65 + 35(i % 4), 41 + 34(i / 4)) on "layer:backgrnd"; in 3-row mode (the Quick Slot Keys dialog's option) slots
## 0-11 on "layer:3row_background", data row r drawn at visual row (r + 1) % 3 (so slots 8-11 are on top, at y 7).
## Each key's label ("key/<code>", the right-hand keys reusing the left-hand labels) is at the slot + (2, 2). An item
## the inventory has none of is grayed, a skill the character can't use shows its disabled icon. It is shown by
## default; the Quick Slot function, the bar's QuickSlot button (show) and QuickSlotD button (hide) slide it in and
## out over "hideAnimDuration" (200 ms; assumed: down behind the bar), a toggle mid-slide being ignored.
## Skills on their server cooldown show the sweep and the time left ([KeySlot]). Not yet: the cooldown's ending
## effect, the trigger effect, the controller layout.
class_name QuickSlotWindow
extends Control

## It started sliding in ([param is_shown]) or out.
signal shown_changed(is_shown: bool)
## A carried skill or item was dropped on a slot: bind these keys in the active preset (sent at once).
signal bindings_dropped(changes: Dictionary)

const UI_NAME: String = "QuickSlot"
const SHOWN: Array[String] = ["layer_backgrnd", "layer_3row_background"]
const TWO_ROWS_BACKGROUND: NodePath = ^"layer_backgrnd"
const THREE_ROWS_BACKGROUND: NodePath = ^"layer_3row_background"
const SLOTS: NodePath = ^"Slots"
const LABELS: NodePath = ^"Labels"
const OFFSET: String = "vector:offset"
const SECOND_ROW_OFFSET: String = "2ndRowOffset"
const HIDE_DURATION: String = "hideAnimDuration"
const SLOT_ORIGIN := Vector2(65, 7)
const SLOT_PITCH := Vector2(35, 34)
const COLUMNS: int = 4
const TWO_ROW_SLOTS: int = 8
const THREE_ROW_SLOTS: int = 12
const LABEL_AT := Vector2(2, 2)
const LABEL_ALIASES: Dictionary[int, int] = {54: 42, 89: 29, 90: 56}
const KEY_LABELS: String = "key"
const KEY_BINDINGS_UI: String = "KeyBindings"
const WINDOW_SIZE := Vector2(209, 114)

@export var layout: UiLayoutData
var settings: KeySettingsData
var inventory: Dictionary[int, Dictionary] = {}
var stats: CharacterStats
## Skills on their server cooldown (the field's; see [member KeySlot.cooldowns]).
var cooldowns: Dictionary[int, Array] = {}
var three_rows: bool = false
## Shown (or sliding in).
var shown: bool = true

## The slide's progress: 0 fully in, 1 fully out.
var _slide: float = 0.0


static func create() -> QuickSlotWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as QuickSlotWindow
	var window := QuickSlotWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the nodes the image doesn't have, so the scene holds them: twelve key slots and their labels; the image's
## other pieces (the controller background, cooldown and trigger art, key labels) are hidden.
func build_extras() -> void:
	for child: Node in get_children():
		(child as CanvasItem).visible = String(child.name) in SHOWN
	size = WINDOW_SIZE
	var slots := Control.new()
	slots.name = String(SLOTS)
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slots)
	var labels := Control.new()
	labels.name = String(LABELS)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(labels)
	for index: int in THREE_ROW_SLOTS:
		var slot := KeySlot.new()
		slot.name = "Slot%d" % index
		slot.quick_slot = true
		slots.add_child(slot)
		var label := TextureRect.new()
		label.name = "Slot%d" % index
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.add_child(label)


## The cursor over the quick slot (decomp/spec/ui.md 29): the item-slot hand over a filled slot.
func get_cursor_state(at: Vector2) -> int:
	for node: Node in get_node(SLOTS).get_children():
		var slot := node as KeySlot
		if slot != null and slot.is_visible_in_tree() and Rect2(slot.position, KeySlot.SIZE).has_point(at) \
				and int(slot.binding[0]) != KeyMapData.Type.NONE:
			return GameCursor.ITEM_SLOT
	return GameCursor.NORMAL


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	var key_bindings: UiLayoutData = Assets.ui_layout(KEY_BINDINGS_UI)
	for slot: Node in get_node(SLOTS).get_children():
		(slot as KeySlot).layout = key_bindings
		# Not kept in the scene (a plain property).
		(slot as KeySlot).quick_slot = true
	refresh()


## The bar's origin; the window keeps "vector:offset" from it.
func place(bar_origin: Vector2) -> void:
	position = bar_origin + Vector2(layout.get_vector(OFFSET)) + Vector2(0, _slide * WINDOW_SIZE.y)


## Slides in ([param slide_in]) or out; ignored while a slide runs.
func set_shown(slide_in: bool) -> void:
	if _slide > 0.0 and _slide < 1.0:
		return
	shown = slide_in
	set_process(true)
	shown_changed.emit(shown)


func toggle() -> void:
	set_shown(not shown)


func _process(delta: float) -> void:
	var duration: float = float(layout.get_value(HIDE_DURATION, 200)) / 1000.0
	var target: float = 0.0 if shown else 1.0
	var before: float = _slide
	_slide = move_toward(_slide, target, delta / duration)
	if _slide != before:
		position.y += (_slide - before) * WINDOW_SIZE.y
	visible = _slide < 1.0
	if _slide == target:
		set_process(false)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT or not KeyDrag.is_carrying():
		return
	for slot: Node in get_node(SLOTS).get_children():
		var control := slot as Control
		if control.visible and Rect2(control.position, KeySlot.SIZE).has_point(button.position):
			_drop_on(control.get_index())
			accept_event()
			return


## Binds the carried skill or item to quick slot [param index]'s key in the active preset (one key per binding).
func _drop_on(index: int) -> void:
	var key_map: KeyMapData = settings.get_active()
	var carried: Array = KeyDrag.binding.duplicate()
	KeyDrag.end()
	var changes: Dictionary = {}
	for other: int in key_map.find(int(carried[0]), int(carried[1])):
		if not KeyMapData.SHARED_KEYS.has(other):
			key_map.bindings.erase(other)
			changes[other] = [KeyMapData.Type.NONE, 0]
	var scan: int = int(KeyMapData.SHARED_KEYS.get(settings.quick_slot_keys[index], settings.quick_slot_keys[index]))
	key_map.bindings[scan] = carried
	changes[scan] = carried.duplicate()
	bindings_dropped.emit(changes)
	refresh()


## Shows the active preset's quick-slot bindings.
func refresh() -> void:
	if not is_node_ready() or settings == null:
		return
	var key_map: KeyMapData = settings.get_active()
	var count: int = THREE_ROW_SLOTS if three_rows else TWO_ROW_SLOTS
	(get_node(TWO_ROWS_BACKGROUND) as CanvasItem).visible = not three_rows
	(get_node(THREE_ROWS_BACKGROUND) as CanvasItem).visible = three_rows
	var row_offset: float = 0.0 if three_rows else float(layout.get_value(SECOND_ROW_OFFSET, 34))
	for index: int in THREE_ROW_SLOTS:
		var slot: KeySlot = get_node(SLOTS).get_child(index)
		var label: TextureRect = get_node(LABELS).get_child(index)
		var used: bool = index < count and index < settings.quick_slot_keys.size()
		slot.visible = used
		label.visible = used
		if not used:
			continue
		@warning_ignore("integer_division")
		var row: int = index / COLUMNS
		var visual_row: int = (row + 1) % 3 if three_rows else row
		slot.position = SLOT_ORIGIN + Vector2(SLOT_PITCH.x * (index % COLUMNS), SLOT_PITCH.y * visual_row + row_offset)
		var scan: int = settings.quick_slot_keys[index]
		slot.inventory = inventory
		slot.stats = stats
		slot.cooldowns = cooldowns
		slot.binding = key_map.get_binding(scan)
		var label_frame: SpriteData = layout.get_named_frame(KEY_LABELS, str(LABEL_ALIASES.get(scan, scan)))
		label.texture = label_frame.texture if label_frame != null else null
		label.position = slot.position + LABEL_AT
