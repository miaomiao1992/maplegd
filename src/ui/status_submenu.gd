## The status bar's Menu and Shortcut submenus (decomp/spec/ui.md 38, decomp/spec/ui-windows.md 71), on the bar
## scene's "submenu" pieces: the background's top, middle (stretched) and bottom, the title and one 81 × 25 button
## per entry on a 26 px pitch, 26n + 37 tall. A submenu opens centered over its bar button, above it, fading in over
## 250 ms with its first entry selected (CUISystemMenu__OnCreate_q resets it on every open, decomp/spec/ui-drawing.md
## "Status bar"). Up / Down wrap but stay put when the next entry is disabled, Left / Right reopen the other submenu,
## Enter picks the selected entry (if enabled) and Esc closes. Entries in [constant HIDDEN_ENTRIES] never show and
## take no part in the keys.
## Live CW screenshots (2026-10-20) confirm the placement (the bottom's arrow tip on the button's top) and the
## selection drawn with its mouseOver look; hovering another entry lights it too (its own mouseOver / pressed)
## without moving the selection. Assumed: a click elsewhere closes the submenu.
class_name StatusSubmenu
extends Node

## An entry was picked: its submenu ("menu" or "shortcut") and its name ("Channel", "Item" …).
signal entry_chosen(menu: String, entry: String)

const MENUS: Array[String] = ["menu", "shortcut"]
## The bar buttons that open each submenu.
const OPENERS: Dictionary[String, String] = { "menu": "button:Menu", "shortcut": "button:Shortcut" }
const ROOT: String = "submenu"
const TOP: String = "submenu/backgrnd/0"
const MIDDLE: String = "submenu/backgrnd/1"
const BOTTOM: String = "submenu/backgrnd/2"
const ENTRY_PITCH: int = 26
const EXTRA_HEIGHT: int = 37
const FADE_MS: float = 250.0
## Entries of the data ("menu/entry") that never show and can't be used: Shortcut's Guild (v2.0.0, ui-windows.md 71),
## guilds being disabled in CW's client.
const HIDDEN_ENTRIES: Array[String] = ["shortcut/Guild"]
## Assumed (how live lays the popup out around a hidden entry isn't known): the entries after a hidden one move up
## a pitch each and the popup is that much shorter. False keeps the data's places and height, leaving the hidden
## entry's slot empty.
const CLOSE_HIDDEN_ENTRY_GAPS: bool = true

var bar: StatusBar
## The open submenu, "" when none.
var shown: String = ""

var _root: Control
## Where the popups draw (the HUD's top layer), once given.
var _layer: Control
var _top: TextureRect
var _middle: TextureRect
var _bottom: TextureRect
## Each submenu's shown entry buttons in order, the slots its popup is tall for, and its selected index.
var _entries: Dictionary[String, Array] = { }
var _slot_counts: Dictionary[String, int] = { }
var _selected: Dictionary[String, int] = { "menu": 0, "shortcut": 0 }
var _fade_ms: float = FADE_MS


## Adds the background's three pieces under [param root] (the bar's "submenu" group) as saved nodes "Top",
## "Middle" and "Bottom", behind the rest, and hides the converted animation of them.
static func build_background(layout: UiLayoutData, root: Control) -> void:
	var animated: CanvasItem = root.get_node_or_null(^"backgrnd") as CanvasItem
	if animated != null:
		animated.visible = false
	for entry: Array in [["Bottom", BOTTOM], ["Middle", MIDDLE], ["Top", TOP]]:
		var rect: TextureRect = UiSceneBuilder.make_canvas(layout, entry[1])
		rect.name = entry[0]
		root.add_child(rect)
		root.move_child(rect, 0)


## Takes over [param status_bar]'s submenu pieces.
func setup(status_bar: StatusBar) -> void:
	bar = status_bar
	_root = bar.get_piece(ROOT) as Control
	if _root == null:
		return
	_root.visible = false
	_top = _root.get_node_or_null(^"Top") as TextureRect
	_middle = _root.get_node_or_null(^"Middle") as TextureRect
	_bottom = _root.get_node_or_null(^"Bottom") as TextureRect
	if _top == null or _middle == null or _bottom == null:
		return
	for menu: String in MENUS:
		var buttons: Array[TextureButton] = []
		var prefix: String = "%s/%s/button:" % [ROOT, menu]
		var hidden: int = 0
		for path: String in bar.layout.order:
			if path.begins_with(prefix):
				var button: TextureButton = _get_piece(path) as TextureButton
				if button == null:
					continue
				if "%s/%s" % [menu, path.trim_prefix(prefix)] in HIDDEN_ENTRIES:
					button.visible = false
					hidden += 1
					continue
				if CLOSE_HIDDEN_ENTRY_GAPS:
					button.position.y -= ENTRY_PITCH * hidden
				var index: int = buttons.size()
				button.pressed.connect(_choose.bind(menu, index))
				buttons.append(button)
		_entries[menu] = buttons
		_slot_counts[menu] = buttons.size() + (0 if CLOSE_HIDDEN_ENTRY_GAPS else hidden)
		var opener: TextureButton = bar.get_piece(OPENERS[menu]) as TextureButton
		if opener != null:
			opener.pressed.connect(toggle.bind(menu))
	if _layer != null:
		use_layer(_layer)


## Image piece [param path] ("submenu/…" ones are found under the popup, wherever it was moved to).
func _get_piece(path: String) -> Node:
	if path.begins_with(ROOT + "/") and _root != null:
		return _root.get_node_or_null(UiSceneBuilder.get_node_path(path.trim_prefix(ROOT + "/")))
	return bar.get_piece(path)


## A bar button or hotkey: opens [param menu], or closes whichever popup is open (only the popup's own Left / Right
## switch menus; decomp/spec/ui.md 38).
func toggle(menu: String) -> void:
	if not shown.is_empty():
		close()
	else:
		open(menu)


## Draws the popups on [param layer], above every window (CW's popup is its own window over the bar).
func use_layer(layer: Control) -> void:
	_layer = layer
	if _root != null and _root.get_parent() != layer:
		_root.reparent(layer, false)


func open(menu: String) -> void:
	if _root == null or not _entries.has(menu):
		return
	shown = menu
	_selected[menu] = 0
	for other: String in MENUS:
		var group: CanvasItem = _get_piece("%s/%s" % [ROOT, other])
		if group != null:
			group.visible = other == menu
		var title: CanvasItem = _get_piece("%s/canvas:%s" % [ROOT, other])
		if title != null:
			title.visible = other == menu
	var height: float = ENTRY_PITCH * _slot_counts[menu] + EXTRA_HEIGHT
	_top.position = Vector2.ZERO
	_top.size = _top.texture.get_size() if _top.texture != null else Vector2.ZERO
	var width: float = _top.size.x
	_bottom.size = _bottom.texture.get_size() if _bottom.texture != null else Vector2.ZERO
	_bottom.position = Vector2(0.0, height - _bottom.size.y)
	_middle.position = Vector2(0.0, _top.size.y)
	_middle.size = Vector2(width, _bottom.position.y - _top.size.y)
	var opener: TextureButton = bar.get_piece(OPENERS[menu]) as TextureButton
	if opener != null and opener.texture_normal != null:
		var center: float = opener.position.x + floorf(opener.texture_normal.get_width() / 2.0)
		_root.position = Vector2(center - floorf(width / 2.0), opener.position.y - height)
		if _root.get_parent() != bar:
			_root.position += bar.position
	_root.visible = true
	_fade_ms = 0.0
	_show_selection()


func close() -> void:
	shown = ""
	if _root != null:
		_root.visible = false


func _process(delta: float) -> void:
	if _root == null or not _root.visible:
		return
	_fade_ms = minf(_fade_ms + delta * 1000.0, FADE_MS)
	_root.modulate.a = _fade_ms / FADE_MS


func _input(event: InputEvent) -> void:
	if shown.is_empty():
		return
	var key := event as InputEventKey
	if key != null and key.pressed:
		_handle_key(key)
		get_viewport().set_input_as_handled()
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and not _is_over_submenu_or_openers(click.position):
		close()


func _handle_key(key: InputEventKey) -> void:
	var count: int = _entries[shown].size()
	match key.keycode:
		KEY_UP, KEY_DOWN:
			var target: int = posmod(_selected[shown] + (-1 if key.keycode == KEY_UP else 1), count)
			if not (_entries[shown][target] as TextureButton).disabled:
				_select(shown, target)
		KEY_LEFT, KEY_RIGHT:
			open(MENUS[(MENUS.find(shown) + 1) % MENUS.size()])
		KEY_ENTER, KEY_KP_ENTER:
			if not key.echo and not (_entries[shown][_selected[shown]] as TextureButton).disabled:
				_choose(shown, _selected[shown])
		KEY_ESCAPE:
			close()


func _is_over_submenu_or_openers(at: Vector2) -> bool:
	var pieces: Array[CanvasItem] = [_root]
	for menu: String in MENUS:
		pieces.append(bar.get_piece(OPENERS[menu]))
	for piece: CanvasItem in pieces:
		var control := piece as Control
		if control != null and control.is_visible_in_tree() and _get_screen_rect(control).has_point(at):
			return true
	return false


func _get_screen_rect(control: Control) -> Rect2:
	var rect := Rect2(Vector2.ZERO, control.size)
	if control == _root:
		rect.size = Vector2(_top.size.x, _bottom.position.y + _bottom.size.y)
	elif control is TextureButton and (control as TextureButton).texture_normal != null:
		rect.size = (control as TextureButton).texture_normal.get_size()
	return control.get_global_transform_with_canvas() * rect


func _select(menu: String, index: int) -> void:
	_selected[menu] = index
	if menu == shown:
		_show_selection()


## The selected entry shows its mouseOver look, the others their normal one.
func _show_selection() -> void:
	var buttons: Array = _entries[shown]
	for index: int in buttons.size():
		var button: TextureButton = buttons[index]
		var path: String = "%s/%s/button:%s" % [ROOT, shown, button.name.trim_prefix("button_")]
		var states: Dictionary = bar.layout.get_button(path)
		var state: String = "mouseOver" if index == _selected[shown] else "normal"
		var look: SpriteAnimationData = states.get(state)
		if look != null and not look.frames.is_empty():
			button.texture_normal = look.frames[0].texture


func _choose(menu: String, index: int) -> void:
	_selected[menu] = index
	var button: TextureButton = _entries[menu][index]
	close()
	entry_chosen.emit(menu, String(button.name).trim_prefix("button_"))
