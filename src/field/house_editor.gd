## Edit mode in the owner's house (decomp/spec/housing.md 15-19): the character freezes, the house NPCs and mobs hide,
## the camera comes free (right-drag scrolls; a 2 s tip), others see "Editing Home...", and Home Decoration opens.
## A stored cell's piece follows the cursor (z 9) and a left click places it (sound Place) where it is valid: its rect
## (x − w/2, y − h, w, h) inside one housing grid rect and, for functional items, on a floor within 12 px below
## (snapped to it); white when valid, #FF6060 when not. A click on a placed piece selects and drags it; right-click
## cancels; the arrow keys nudge the selection 1 px and Delete removes it. The selection panel: the "selected" frame
## around the piece and, 17 px under it, the bar with its name, flip (sound Flip; not for noFlip), front / back (z ± 1
## within 0-100), the z edit and delete (sound Remove). Save asks (SP 6271) unless nothing changed; Cancel / X / Esc ask
## (SP 6272) when something did; Remove All asks (SP 6273 / 6274) and saves at once.
class_name HouseEditor
extends RefCounted

const NEW_Z: int = 9
const FLOOR_SNAP: int = 12
const SAVE_QUESTION: String = "Save the current decoration?"
const DISCARD_QUESTION: String = "Discard all changes and leave the edit mode?"
const REMOVE_DECO_QUESTION: String = "Remove all placed furniture and decor? They will be returned to the Set Up tab."
const REMOVE_FUNCTIONAL_QUESTION: String = (
	"Remove all placed functional items? They will be returned to the Set Up tab."
)
const SCROLL_TIP: String = "You can scroll the screen by right clicking and moving the cursor."
const PLACE_SOUND: String = "Game/HousingEditPlace"
const FLIP_SOUND: String = "Game/HousingEditFlip"
const REMOVE_SOUND: String = "Game/HousingEditRemove"

var active: bool = false
var working: Array = []
var _saved: Array = []
var _field: Field
var _hud: Hud
var _housing: HousingClient
var _window: HomeDecorationWindow
var _panel: HouseSelectionPanel
var _selected: int = -1
var _ghost: FurnitureView
var _dragging: bool = false
var _drag_offset := Vector2.ZERO
var _camera_drag: bool = false
var _save_pending: bool = false
var _stay_after_save: bool = false


func _init(field: Field, hud: Hud, housing: HousingClient) -> void:
	_field = field
	_hud = hud
	_housing = housing


func open(pieces: Array) -> void:
	active = true
	_saved = pieces.duplicate(true)
	working = pieces.duplicate(true)
	_housing.send(HousingPackets.housing(Housing.EDIT_MODE, { "enter": true }))
	_set_world_hidden(true)
	if _field.camera != null:
		_field.camera.free_center = _field.camera.position
	_hud.show_screen_messages([SCROLL_TIP])
	_window = HomeDecorationWindow.create()
	_window.stored_picked.connect(_pick_stored)
	_window.placed_picked.connect(_select)
	_window.placed_deleted.connect(_delete)
	_window.remove_all_requested.connect(_remove_all)
	_window.expand_requested.connect(
		func(category: int) -> void:
			_housing.send(HousingPackets.housing(Housing.EXPAND, { "category": category })),
	)
	_window.save_requested.connect(_ask_save)
	_window.cancel_requested.connect(_ask_cancel)
	_hud.show_room(_window)
	_refresh()


## Leaves edit mode ([param tell] the server).
func close(tell: bool = true) -> void:
	if not active:
		return
	active = false
	if tell:
		_housing.send(HousingPackets.housing(Housing.EDIT_MODE, { "enter": false }))
	_clear_ghost()
	if is_instance_valid(_panel):
		_panel.queue_free()
	if is_instance_valid(_window):
		_window.queue_free()
	if _field.camera != null:
		_field.camera.free_center = null
	_set_world_hidden(false)
	_housing.on_editor_closed()


## The saved layout came back (after a save): leave unless the save was a Remove All.
func on_layout(pieces: Array) -> void:
	if not _save_pending:
		return
	_save_pending = false
	_saved = pieces.duplicate(true)
	working = pieces.duplicate(true)
	if _stay_after_save:
		_stay_after_save = false
		_refresh()
	else:
		close()


## A field input while editing (map point [param at]); true when used.
func handle_input(event: InputEvent, at: Vector2) -> bool:
	if not active:
		return false
	var click := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	var key := event as InputEventKey
	if motion != null:
		if _camera_drag and _field.camera != null:
			_field.camera.free_center = Vector2(_field.camera.free_center) - motion.relative
		elif _ghost != null:
			_move_ghost(at)
		elif _dragging and _selected >= 0:
			_move_piece(_selected, at + _drag_offset)
		return true
	if click != null and click.button_index == MOUSE_BUTTON_RIGHT:
		if click.pressed and _ghost != null:
			_clear_ghost()
		_camera_drag = click.pressed
		return true
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			if _ghost != null:
				_place_ghost()
			else:
				_select(_piece_at(at))
				if _selected >= 0:
					_dragging = true
					_drag_offset = Vector2(int(working[_selected]["x"]), int(working[_selected]["y"])) - at
		else:
			_dragging = false
		return true
	if key != null and key.pressed and _selected >= 0:
		var nudge := Vector2i.ZERO
		match key.keycode:
			KEY_LEFT:
				nudge = Vector2i(-1, 0)
			KEY_RIGHT:
				nudge = Vector2i(1, 0)
			KEY_UP:
				nudge = Vector2i(0, -1)
			KEY_DOWN:
				nudge = Vector2i(0, 1)
			KEY_DELETE:
				_delete(_selected)
				return true
			KEY_ESCAPE:
				_ask_cancel()
				return true
		if nudge != Vector2i.ZERO:
			var piece: Dictionary = working[_selected]
			_move_piece(_selected, Vector2(int(piece["x"]) + nudge.x, int(piece["y"]) + nudge.y))
			return true
	return false


## The Set Up tab's furniture with what it can still place: held + saved − placed.
func get_stored() -> Array:
	var counts: Dictionary[int, int] = { }
	var setup: Dictionary = _field.inventory.get(ItemData.Tab.SETUP, { })
	for slot: Variant in setup:
		var entry: Array = setup[slot]
		if int(slot) > 0 and Housing.get_category(int(entry[0])) >= 0:
			counts[int(entry[0])] = int(counts.get(int(entry[0]), 0)) + int(entry[1])
	for piece: Dictionary in _saved:
		counts[int(piece["item"])] = int(counts.get(int(piece["item"]), 0)) + 1
	for piece: Dictionary in working:
		counts[int(piece["item"])] = int(counts.get(int(piece["item"]), 0)) - 1
	var stored: Array = []
	for item_id: int in counts:
		if counts[item_id] > 0:
			stored.append([item_id, counts[item_id]])
	return stored


func is_valid(item: ItemData, at: Vector2) -> bool:
	return (
		Housing.is_inside_grid(_field.data, item, Vector2i(at))
		and (Housing.get_category(item.id) == Housing.CATEGORY_DECOR or _floor_below(at) != null)
	)


func _floor_below(at: Vector2) -> Variant:
	var below: Array = _field.space.find_foothold_below(int(at.x), int(at.y) - 1, int(at.y) + FLOOR_SNAP)
	return below[1] if below[0] != null else null


func _pick_stored(item_id: int) -> void:
	_clear_ghost()
	_select(-1)
	_ghost = FurnitureView.create({ "item": item_id, "x": 0, "y": 0, "z": NEW_Z, "flip": false, "serial": 0 })
	_ghost.editing = true
	var layer: Node2D = _housing.get_layer()
	if layer != null:
		layer.add_child(_ghost)


func _move_ghost(at: Vector2) -> void:
	_ghost.position = at.round()
	_ghost.tint = Color.WHITE if is_valid(_ghost.item, _ghost.position) else FurnitureView.INVALID_TINT


func _place_ghost() -> void:
	if _ghost == null or not is_valid(_ghost.item, _ghost.position):
		return
	# Past the category's limit: "You cannot place any more items of this type." (SP 6280; housing.md 12).
	var category: int = Housing.get_category(_ghost.item.id)
	var limits: Array = Housing.get_limits(_housing.house)
	var placed: int = working \
			.filter(
		func(piece: Dictionary) -> bool:
			return Housing.get_category(int(piece["item"])) == category,
	) \
			.size()
	if category >= 0 and category < limits.size() and placed >= int(limits[category]):
		_housing.show_result(Housing.RESULT_CATEGORY_FULL)
		return
	var at: Vector2 = _ghost.position
	if Housing.get_category(_ghost.item.id) != Housing.CATEGORY_DECOR:
		at.y = float(_floor_below(at))
	working.append({ "serial": 0, "item": _ghost.item.id, "x": int(at.x), "y": int(at.y), "z": NEW_Z, "flip": false })
	Sfx.play(_ghost, PLACE_SOUND)
	_clear_ghost()
	_select(working.size() - 1)


func _clear_ghost() -> void:
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null


func _move_piece(index: int, at: Vector2) -> void:
	var piece: Dictionary = working[index]
	_reset_if_active(piece)
	var item: ItemData = Assets.item(int(piece["item"]))
	var target: Vector2 = at.round()
	if item != null and Housing.get_category(item.id) != Housing.CATEGORY_DECOR:
		var floor_y: Variant = _floor_below(target)
		if floor_y != null:
			target.y = float(floor_y)
	piece["x"] = int(target.x)
	piece["y"] = int(target.y)
	var view: FurnitureView = _housing.get_views().get(index)
	if view != null:
		view.set_piece(piece)
		view.editing = true
		view.tint = Color.WHITE if item != null and is_valid(item, target) else FurnitureView.INVALID_TINT
	_place_panel()


## Moving or removing a piece someone sits on (or that is toggled) tells the server to reset it (housing.md 19).
func _reset_if_active(piece: Dictionary) -> void:
	var serial: int = int(piece.get("serial", 0))
	if serial != 0 and _housing.active_serials.has(serial):
		_housing.active_serials.erase(serial)
		_housing.send(HousingPackets.housing(Housing.RESET_FURNITURE, { "serial": serial }))


func _piece_at(at: Vector2) -> int:
	var best: int = -1
	var best_z: int = -1
	for index: int in working.size():
		var view: FurnitureView = _housing.get_views().get(index)
		if view != null and view.get_rect().has_point(at) and int(working[index]["z"]) >= best_z:
			best = index
			best_z = int(working[index]["z"])
	return best


func _select(index: int) -> void:
	_selected = index
	if is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null
	if index >= 0:
		_panel = HouseSelectionPanel.create()
		_panel.flip_pressed.connect(
			func() -> void:
				_change(index, "flip"),
		)
		_panel.front_pressed.connect(
			func() -> void:
				_change(index, "front"),
		)
		_panel.back_pressed.connect(
			func() -> void:
				_change(index, "back"),
		)
		_panel.z_typed.connect(
			func(z: int) -> void:
				_change(index, "z", z),
		)
		_panel.delete_pressed.connect(
			func() -> void:
				_delete(index),
		)
		var layer: Node2D = _housing.get_layer()
		if layer != null:
			layer.add_child(_panel)
		_place_panel()
	refresh_window()


func _place_panel() -> void:
	if not is_instance_valid(_panel) or _selected < 0:
		return
	var view: FurnitureView = _housing.get_views().get(_selected)
	if view == null:
		return
	_panel.show_for(view, int(working[_selected]["z"]))


func _change(index: int, what: String, value: int = 0) -> void:
	if index < 0 or index >= working.size():
		return
	var piece: Dictionary = working[index]
	var item: ItemData = Assets.item(int(piece["item"]))
	match what:
		"flip":
			if item != null and int(item.info.get("noFlip", 0)) != 0:
				return
			piece["flip"] = not bool(piece["flip"])
			Sfx.play(_panel, FLIP_SOUND)
		"front":
			piece["z"] = mini(int(piece["z"]) + 1, 100)
		"back":
			piece["z"] = maxi(int(piece["z"]) - 1, 0)
		"z":
			piece["z"] = clampi(value, 0, 100)
	var view: FurnitureView = _housing.get_views().get(index)
	if view != null:
		view.set_piece(piece)
		view.editing = true
	_place_panel()


func _delete(index: int) -> void:
	if index < 0 or index >= working.size():
		return
	_reset_if_active(working[index])
	working.remove_at(index)
	Sfx.play(_field, REMOVE_SOUND)
	_selected = -1
	_refresh()


func _remove_all(functional: bool) -> void:
	_hud.ask_yes_no(
		REMOVE_FUNCTIONAL_QUESTION if functional else REMOVE_DECO_QUESTION,
		func() -> void:
			for piece: Dictionary in working:
				if (Housing.get_category(int(piece["item"])) == Housing.CATEGORY_DECOR) != functional:
					_reset_if_active(piece)
			working = working.filter(
				func(piece: Dictionary) -> bool:
					return (Housing.get_category(int(piece["item"])) == Housing.CATEGORY_DECOR) == functional,
			)
			_selected = -1
			_refresh()
			_save(true),
	)


func _ask_save() -> void:
	if working == _saved:
		close()
		return
	_hud.ask_yes_no(
		SAVE_QUESTION,
		func() -> void:
			_save(false),
	)


func _ask_cancel() -> void:
	if working == _saved:
		close()
		return
	_hud.ask_yes_no(
		DISCARD_QUESTION,
		func() -> void:
			working = _saved.duplicate(true)
			close(),
	)


func _save(stay: bool) -> void:
	_save_pending = true
	_stay_after_save = stay
	var pieces: Array = []
	for piece: Dictionary in working:
		pieces.append(
			{
				"serial": int(piece.get("serial", 0)),
				"item": int(piece["item"]),
				"x": int(piece["x"]),
				"y": int(piece["y"]),
				"z": int(piece["z"]),
				"flip": bool(piece["flip"]),
			}
		)
	_housing.send(HousingPackets.housing(Housing.DECORATION_SAVE, { "pieces": pieces }))


func _refresh() -> void:
	_housing.show_pieces(working, true)
	_select(_selected if _selected < working.size() else -1)


## Shows the stored furniture, the working layout and the house's current limits (again after an expansion).
func refresh_window() -> void:
	if is_instance_valid(_window):
		_window.set_contents(get_stored(), working, _housing.house.get("limits", Housing.START_LIMITS), _selected)


func _set_world_hidden(hidden: bool) -> void:
	for npc: Npc in _field.npcs:
		# The mailbox and its balloon stay (live; audit P56-14).
		if is_instance_valid(npc) and not npc.template_id in HousingClient.MAILBOXES:
			npc.visible = not hidden
	for mob: Mob in _field.mobs:
		if is_instance_valid(mob):
			mob.visible = not hidden
