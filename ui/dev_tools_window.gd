## The admin dev tools window (F8 in the game; [DevToolsClient]), on its scene (res://ui/<client>/DevTools.tscn, made
## by [method build_extras]): a draggable panel of plain Godot controls with one tab per group. The window only
## reports what the admin changes ([signal settings_changed] for the server's switches, the other signals for the
## client's own views); [DevToolsClient] sends and applies them.
class_name DevToolsWindow
extends Control

## The server switches ([DevSettings]) changed: name → value.
signal settings_changed(values: Dictionary)
signal debug_info_toggled(on: bool)
signal hitboxes_toggled(on: bool)
signal zoom_changed(zoom: float)
signal warp_requested(map_id: int)
signal talk_requested(npc_id: int)
signal spawn_requested(mob_id: int, count: int)
signal item_requested(item_id: int, count: int, best: bool, drop: bool)
signal pickup_toggled(on: bool)
signal vacuum_toggled(on: bool)
signal close_requested

const UI_NAME: String = "DevTools"
const WINDOW_SIZE := Vector2(460, 420)
const TABS: NodePath = ^"Panel/Box/Tabs"
## The rate spin boxes and the switch check boxes, by [DevSettings] name: [tab, label].
const RATE_ROWS: Array[Array] = [["exp_rate", "EXP rate"], ["meso_rate", "Meso rate"], ["drop_rate", "Drop rate"]]
const SWITCH_ROWS: Array[Array] = [["drop_all", "Rates", "Mobs drop everything they can"],
	["god_mode", "Cheats", "Godmode (no damage, no MP spent)"], ["sure_scrolls", "Cheats", "Scrolls always succeed"],
	["freeze_pet", "Cheats", "Freeze pet fullness"]]
const ZOOM_MIN: float = 0.25
const ZOOM_MAX: float = 4.0

var _dragging: bool = false
var _drag_from := Vector2.ZERO
## Set from the server's state without echoing it back.
var _quiet: bool = false


static func create() -> DevToolsWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as DevToolsWindow
	var window := DevToolsWindow.new()
	window.name = UI_NAME
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the title bar, then the tabs and their rows.
func build_extras() -> void:
	size = WINDOW_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.size = WINDOW_SIZE
	add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Box"
	panel.add_child(box)
	var title_bar := HBoxContainer.new()
	title_bar.name = "TitleBar"
	box.add_child(title_bar)
	var title := Label.new()
	title.name = "Title"
	title.text = "Dev Tools (F8)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	title_bar.add_child(title)
	var close := Button.new()
	close.name = "Close"
	close.text = "X"
	title_bar.add_child(close)
	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	for tab_name: String in ["Rates", "Cheats", "Warp", "Spawn", "Items", "Control", "Debug"]:
		var page := VBoxContainer.new()
		page.name = tab_name
		tabs.add_child(page)
	_build_world(tabs)
	var control: Control = tabs.get_node(^"Control")
	_add_check(control, "pickup", "Player pickup: hold left click on a player to drag, let go to throw")
	_add_check(control, "vacuum", "Mob vacuum: every mob on the map follows the cursor (Mouse 4)")
	var rates: Control = tabs.get_node(^"Rates")
	for row: Array in RATE_ROWS:
		var spin := _add_spin_row(rates, row[0], row[1], 0.0, DevSettings.RATE_MAX, 0.1, 1.0)
		spin.suffix = "x"
	for row: Array in SWITCH_ROWS:
		_add_check(tabs.get_node(NodePath(row[1])), row[0], row[2])
	var debug: Control = tabs.get_node(^"Debug")
	_add_check(debug, "debug_info", "Show debug info (position, foothold, FPS, ping…)")
	_add_check(debug, "hitboxes", "Show hitboxes, footholds and ladders")
	_add_spin_row(debug, "zoom", "Camera zoom", ZOOM_MIN, ZOOM_MAX, 0.05, 1.0).suffix = "x"


## The Warp, Spawn and Items tabs: a search box each, with its amount and buttons.
static func _build_world(tabs: Control) -> void:
	var warp: Control = tabs.get_node(^"Warp")
	_add_label(warp, "Teleport to a map")
	_add_search(warp, "map", ["maps"], "Map name or id")
	_add_button(warp, "warp", "Teleport")
	_add_label(warp, "Talk to an NPC")
	_add_search(warp, "npc", ["npcs"], "NPC name or id")
	_add_button(warp, "talk", "Talk")
	var spawn: Control = tabs.get_node(^"Spawn")
	_add_label(spawn, "Spawn a mob at your position")
	_add_search(spawn, "mob", ["mobs"], "Mob name or id")
	_add_spin_row(spawn, "mob_count", "Amount", 1, 100, 1, 1)
	_add_button(spawn, "spawn", "Spawn")
	var items: Control = tabs.get_node(^"Items")
	_add_label(items, "Make an item")
	_add_search(items, "item", ["items", "equips"], "Item name or id")
	_add_spin_row(items, "item_count", "Amount", 1, 9999, 1, 1)
	_add_check(items, "best", "Equips get the highest stat rolls")
	var buttons := HBoxContainer.new()
	buttons.name = "ItemButtons"
	items.add_child(buttons)
	_add_button(buttons, "give", "Put in inventory")
	_add_button(buttons, "drop", "Drop at my feet")


static func _add_label(page: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	page.add_child(label)


static func _add_search(page: Control, box_name: String, categories: PackedStringArray, hint: String) -> void:
	var box := DevSearchBox.new()
	box.name = box_name
	box.categories = categories
	box.placeholder = hint
	box.build()
	page.add_child(box)


static func _add_button(page: Control, button_name: String, text: String) -> void:
	var button := Button.new()
	button.name = button_name
	button.text = text
	page.add_child(button)


static func _add_check(page: Control, check_name: String, text: String) -> CheckButton:
	var check := CheckButton.new()
	check.name = check_name
	check.text = text
	page.add_child(check)
	return check


static func _add_spin_row(page: Control, spin_name: String, text: String, low: float, high: float, step: float,
		value: float) -> SpinBox:
	var row := HBoxContainer.new()
	row.name = spin_name + "_row"
	page.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(140, 0)
	row.add_child(label)
	var spin := SpinBox.new()
	spin.name = spin_name
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = value
	spin.custom_minimum_size = Vector2(120, 0)
	row.add_child(spin)
	return spin


func _ready() -> void:
	var tabs: Control = get_node(TABS)
	for row: Array in RATE_ROWS:
		var spin: SpinBox = tabs.get_node("Rates/%s_row/%s" % [row[0], row[0]])
		spin.value_changed.connect(func(value: float) -> void: _report(row[0], value))
	for row: Array in SWITCH_ROWS:
		var check: CheckButton = tabs.get_node("%s/%s" % [row[1], row[0]])
		check.toggled.connect(func(on: bool) -> void: _report(row[0], on))
	(tabs.get_node(^"Debug/debug_info") as CheckButton).toggled.connect(debug_info_toggled.emit)
	(tabs.get_node(^"Debug/hitboxes") as CheckButton).toggled.connect(hitboxes_toggled.emit)
	(tabs.get_node(^"Debug/zoom_row/zoom") as SpinBox).value_changed.connect(zoom_changed.emit)
	(get_node(^"Panel/Box/TitleBar/Close") as Button).pressed.connect(close_requested.emit)
	(tabs.get_node(^"Control/pickup") as CheckButton).toggled.connect(pickup_toggled.emit)
	(tabs.get_node(^"Control/vacuum") as CheckButton).toggled.connect(vacuum_toggled.emit)
	var search: Callable = func(path: String) -> int: return (tabs.get_node(path) as DevSearchBox).get_id()
	var amount: Callable = func(path: String) -> int: return int((tabs.get_node(path) as SpinBox).value)
	(tabs.get_node(^"Warp/warp") as Button).pressed.connect(func() -> void:
		if search.call("Warp/map") >= 0:
			warp_requested.emit(search.call("Warp/map")))
	(tabs.get_node(^"Warp/talk") as Button).pressed.connect(func() -> void:
		if search.call("Warp/npc") >= 0:
			talk_requested.emit(search.call("Warp/npc")))
	(tabs.get_node(^"Spawn/spawn") as Button).pressed.connect(func() -> void:
		if search.call("Spawn/mob") >= 0:
			spawn_requested.emit(search.call("Spawn/mob"), amount.call("Spawn/mob_count_row/mob_count")))
	for drop: bool in [false, true]:
		(tabs.get_node("Items/ItemButtons/%s" % ("drop" if drop else "give")) as Button).pressed.connect(
				func() -> void:
					if search.call("Items/item") >= 0:
						item_requested.emit(search.call("Items/item"), amount.call("Items/item_count_row/item_count"),
								(tabs.get_node(^"Items/best") as CheckButton).button_pressed, drop))
	(get_node(^"Panel/Box/TitleBar/Title") as Label).gui_input.connect(_on_title_input)


func _report(key: String, value: Variant) -> void:
	if not _quiet:
		settings_changed.emit({key: value})


## Shows the server's switches ([param values]: [method DevSettings.to_dictionary]) without sending them back.
func show_settings(values: Dictionary) -> void:
	_quiet = true
	var tabs: Control = get_node(TABS)
	for row: Array in RATE_ROWS:
		if values.has(row[0]):
			(tabs.get_node("Rates/%s_row/%s" % [row[0], row[0]]) as SpinBox).value = float(values[row[0]])
	for row: Array in SWITCH_ROWS:
		if values.has(row[0]):
			(tabs.get_node("%s/%s" % [row[1], row[0]]) as CheckButton).button_pressed = bool(values[row[0]])
	_quiet = false


## Shows the client's own views without reporting them.
func show_views(debug_info: bool, hitboxes: bool, zoom: float, pickup: bool = false, vacuum: bool = false) -> void:
	var tabs: Control = get_node(TABS)
	(tabs.get_node(^"Control/pickup") as CheckButton).set_pressed_no_signal(pickup)
	(tabs.get_node(^"Control/vacuum") as CheckButton).set_pressed_no_signal(vacuum)
	(tabs.get_node(^"Debug/debug_info") as CheckButton).set_pressed_no_signal(debug_info)
	(tabs.get_node(^"Debug/hitboxes") as CheckButton).set_pressed_no_signal(hitboxes)
	(tabs.get_node(^"Debug/zoom_row/zoom") as SpinBox).set_value_no_signal(zoom)


## Dragged by its title.
func _on_title_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed
		_drag_from = get_global_mouse_position() - global_position
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		global_position = (get_global_mouse_position() - _drag_from).floor()
