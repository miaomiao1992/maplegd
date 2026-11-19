## The client's half of housing (decomp/spec/housing.md): the house info on entering (the home name replaces the map
## name; whether you own it), the furniture layout drawn in the map, seats (the Sit key: the nearest free seat within
## 2·|dx| ≤ dist and |dy| ≤ 30; standing up again with the Sit key or a step) and toggles (a click while your 44 × 65
## box touches the piece), storage / crafting furniture (an NPC talk / the Crafting Journal), the mailbox balloon with
## its like button, the "Editing Home..." balloons, Visit Neighbors (the doorbell) with its password keypad, Home
## Management, edit mode and the result texts (chat type 11, or a notice for 14 / 19). One request a second per piece.
class_name HousingClient
extends FieldClient

const RESULT_TEXTS: Dictionary[int, String] = {
	2: "%s is not accepting visitors.",
	3: "You cannot enter right now.",
	4: "You cannot enter while dead.",
	5: "You cannot enter this home because it has reached the maximum number of visitors.",
	6: "You do not own a house.",
	13: "Remove all placed items before removing the house.",
	15: "You must wait before using this scroll again.",
	16: "You cannot like your own house.",
	17: "You have already liked a house today.",
	18: "This house no longer exists.",
	20: "You can only do this inside your own house.",
	21: "Please check the new home name again.",
	22: "Password must be 4 characters using 0-9 or *.",
	23: "The selected resident is not a character on this account.",
	24: "You have been kicked out by the house owner.",
	25: "You can only decorate inside your own house.",
	26: "This item cannot be placed in a house.",
	27: "Items can only be placed inside the designated areas.",
	28: "You cannot place any more items of this type.",
	29: "Functional items must be placed on a floor.",
	30: "Not enough items or not enough space in the Set Up tab.",
	31: "Too many items to save at once.",
	32: "The previous request is still being processed.",
}
const MAP_NOTICE_CODES: Array[int] = [14, 19]
const MAP_NOTICE: String = "You can't use that on this map."
const UNKNOWN: String = "An unknown error has occurred."
const SAVED: String = "The decoration has been saved."
const SEAT_DY: int = 30
const STAND_DY: int = 42
const STAND_DX_EXTRA: int = 24
const TOGGLE_BOX := Rect2(-22, -65, 44, 65)
const USE_GAP_MS: int = 1000
const VISIT_GAP_MS: int = 1000
## The hourglass cursor while a visit is pending (UI/Cursor.img 15; M which of 15-17).
const WAIT_CURSOR: int = 15
const SEAT_ACTIONS: Dictionary[int, StringName] = { MoveAction.PRONE: &"prone", 10: &"sit" }
const MAILBOXES: Array[int] = [237, 433]
## A house map's info/fieldType.
const HOUSE_FIELD_TYPE: int = 10

## The house the character is in ({} elsewhere): "owner", "home_name", "resident_name", "town", "access", "likes",
## "is_owner", "limits", "pet".
var house: Dictionary = { }
var pieces: Array = []
var _layer: Node2D
var _views: Dictionary[int, FurnitureView] = { }
var _last_use_ms: Dictionary[int, int] = { }
var _seated_serial: int = 0
var _neighbors: VisitNeighborsWindow
var _post_box: PostBoxBalloon
var _edit_balloons: Dictionary[int, EditHomeBalloon] = { }
## The storage / crafting NPCs standing at their furniture (housing.md 13).
var _furniture_npcs: Array[Npc] = []
## Serials of the pieces someone sits on or that are toggled on.
var active_serials: Dictionary[int, bool] = { }
## A visit waits for its answer; the last one's time (the 1 s gate).
var _visit_pending: bool = false
var _last_visit_ms: int = -VISIT_GAP_MS
var _management: HomeManagementWindow
var editor: HouseEditor
## The town of the account's house, 0 without one (its house portal shows only there).
var home_town: int = 0
## The account's home name ("" without a house): the local character's own Character Info shows it.
var home_name: String = ""


func is_in_house() -> bool:
	return not house.is_empty()


func is_owner() -> bool:
	return bool(house.get("is_owner", false))


## Whether pets roam freely here (pets.md "House roaming" 1, 0x141F5AAF0): a house map (field type
## [constant HOUSE_FIELD_TYPE]) whose house info is loaded and whose PET BEHAVIOR is Roam Freely (housing.md 11).
func is_pet_roaming() -> bool:
	var info: MapInfoData = field.data.info if field != null and field.data != null else null
	if info == null or int(info.properties.get("fieldType", 0)) != HOUSE_FIELD_TYPE or not is_in_house():
		return false
	return int(house.get("pet", Housing.PET_DEFAULT)) == Housing.PET_ROAM


## Whether the house is in decoration mode (edit mode): a roaming pet stands still (pets.md "House roaming" 1).
func is_decorating() -> bool:
	return editor != null and editor.active


## A map change: the house (and its furniture) goes; the new map's info comes again if it is one.
func on_map_left() -> void:
	_end_visit()
	active_serials.clear()
	house = { }
	pieces = []
	_furniture_npcs.clear()
	_views.clear()
	_layer = null
	_post_box = null
	_edit_balloons.clear()
	_seated_serial = 0
	if editor != null:
		editor.close(false)
		editor = null


func register(router: MessageRouter) -> void:
	router.on(Packet.HOUSING_EVENT, _on_housing_event)


func _on_housing_event(message: Dictionary) -> void:
	match int(message.get("action", 0)):
		Housing.EVENT_HOUSE_INFO:
			house = (message.get("house", { }) as Dictionary).duplicate(true)
			_refresh_post_box()
			# An expansion comes back as new house info: Home Decoration shows the new limits at once.
			if editor != null and editor.active:
				editor.refresh_window()
		Housing.EVENT_LAYOUT:
			pieces = (message.get("pieces", []) as Array).duplicate(true)
			if editor != null and editor.active:
				editor.on_layout(pieces)
			else:
				_rebuild_furniture()
		Housing.EVENT_FURNITURE_STATE:
			_apply_furniture_state(message)
		Housing.EVENT_EDIT_STATE:
			_show_edit_balloon(int(message.get("character_id", 0)), bool(message.get("state", false)))
		Housing.EVENT_SHOW_NEIGHBORS:
			_open_neighbors()
		Housing.EVENT_NEIGHBOR_LIST:
			if is_instance_valid(_neighbors):
				_neighbors.set_rows(int(message.get("list", 0)), message.get("rows", []))
		Housing.EVENT_SHOW_MANAGEMENT:
			_open_management(message)
		Housing.EVENT_HOME_TOWN:
			home_town = int(message.get("town", 0))
			home_name = str(message.get("home_name", ""))
			field.refresh_portal_gates()
		Housing.EVENT_RESULT:
			_end_visit()
			show_result(int(message.get("code", 0)), str(message.get("name", "")))


## The Sit key's furniture seat: true when it asked to sit (the nearest free seat in range).
func try_sit() -> bool:
	var player: Player = field.player
	if not is_in_house() or player == null or (editor != null and editor.active):
		return false
	var at := Vector2(player.controller.x, player.controller.y)
	var best: FurnitureView = null
	var best_dx: float = INF
	for view: FurnitureView in _views.values():
		var seats: Array = view.item.furniture.get("seats", []) if view.item != null else []
		if seats.is_empty():
			continue
		var dist: float = float(view.item.furniture.get("dist", 0))
		var dx: float = absf(at.x - view.position.x)
		if 2.0 * dx <= dist and absf(at.y - view.position.y) <= SEAT_DY and dx < best_dx and _has_free_seat(view):
			best = view
			best_dx = dx
	if best == null:
		return false
	_use(best, Housing.FURNITURE_SEAT, 1)
	return true


## A left click on the map at [param at] (map coordinates): a toggle or a functional piece; true when handled.
func click(at: Vector2) -> bool:
	var player: Player = field.player
	if not is_in_house() or player == null or (editor != null and editor.active):
		return false
	var box: Rect2 = TOGGLE_BOX
	box.position += Vector2(player.controller.x, player.controller.y)
	for view: FurnitureView in _views.values():
		if view.item == null or not view.get_rect().has_point(at):
			continue
		var selector: Array = view.item.furniture.get("selector", [])
		if selector.size() > 1 and box.intersects(view.get_rect()):
			_use(view, Housing.FURNITURE_TOGGLE, (view.state + 1) % selector.size())
			return true
	return false


## Steps away from a seat stand the character up (2·|dx| > dist + 24 or |dy| > 42).
func tick() -> void:
	var player: Player = field.player
	if _seated_serial == 0 or player == null or not _views.has(_seated_serial):
		return
	var view: FurnitureView = _views[_seated_serial]
	var dist: float = float(view.item.furniture.get("dist", 0))
	if (
		2.0 * absf(player.controller.x - view.position.x) > dist + STAND_DX_EXTRA
		or absf(player.controller.y - view.position.y) > STAND_DY
	):
		player.stand_up()


## The local character stood up from its seat.
func on_stood() -> void:
	if _seated_serial != 0:
		send(
			HousingPackets.housing(
				Housing.USE_FURNITURE,
				{ "serial": _seated_serial, "kind": Housing.FURNITURE_SEAT, "value": 0 },
			)
		)
		_seated_serial = 0


## Shows [param shown] instead of the saved layout (edit mode's working copy, keyed by index).
func show_pieces(shown: Array, editing: bool) -> void:
	_ensure_layer()
	if _layer == null:
		return
	for child: Node in _layer.get_children():
		if child is FurnitureView:
			child.queue_free()
	_views.clear()
	for index: int in shown.size():
		var view := FurnitureView.create(shown[index])
		view.editing = editing
		_layer.add_child(view)
		_views[index] = view


## Edit mode ended: the saved layout again.
func on_editor_closed() -> void:
	_rebuild_furniture()


func get_views() -> Dictionary[int, FurnitureView]:
	return _views


func get_layer() -> Node2D:
	return _layer


func _use(view: FurnitureView, kind: int, value: int) -> void:
	var serial: int = int(view.piece["serial"])
	var now: int = Time.get_ticks_msec()
	if now - int(_last_use_ms.get(serial, -USE_GAP_MS)) < USE_GAP_MS:
		return
	_last_use_ms[serial] = now
	send(HousingPackets.housing(Housing.USE_FURNITURE, { "serial": serial, "kind": kind, "value": value }))


func _has_free_seat(view: FurnitureView) -> bool:
	var seated: Array = view.get_meta(&"seated", [])
	var seats: int = (view.item.furniture.get("seats", []) as Array).size()
	for index: int in seats:
		if index >= seated.size() or int(seated[index]) == 0:
			return true
	return false


func _ensure_layer() -> void:
	if field.map == null:
		return
	if _layer == null or not is_instance_valid(_layer):
		_layer = Node2D.new()
		_layer.name = "Furniture"
		var map_layer: MapLayer = field.map.get_layer(0)
		map_layer.add_child(_layer)
		if map_layer.life != null:
			map_layer.move_child(_layer, map_layer.life.get_index())


func _rebuild_furniture() -> void:
	_ensure_layer()
	if _layer == null:
		return
	for child: Node in _layer.get_children():
		if child is FurnitureView:
			child.queue_free()
	_views.clear()
	for npc: Npc in _furniture_npcs:
		field.remove_npc(npc)
	_furniture_npcs.clear()
	for entry: Variant in pieces:
		var view := FurnitureView.create(entry)
		_layer.add_child(view)
		_views[int((entry as Dictionary)["serial"])] = view
		# Storage / crafting furniture: the real NPC stands at its spot (the furniture draws it only in edit mode).
		var npc_id: int = int(view.item.info.get("npcID", 0)) if view.item != null else 0
		if npc_id != 0:
			var npc: Npc = field.add_npc(npc_id, Vector2i(view.position))
			if npc != null:
				_furniture_npcs.append(npc)


func _apply_furniture_state(message: Dictionary) -> void:
	var serial: int = int(message.get("serial", 0))
	# Which pieces are occupied or toggled (edit mode resets them when they move or go).
	var active: bool = (
		(int(message.get("kind", 0)) == Housing.FURNITURE_TOGGLE and int(message.get("state", 0)) != 0)
		or (
			int(message.get("kind", 0)) == Housing.FURNITURE_SEAT
			and (message.get("seated", []) as Array).any(
				func(seat: Variant) -> bool:
					return seat != null,
			)
		)
	)
	if active:
		active_serials[serial] = true
	else:
		active_serials.erase(serial)
	var view: FurnitureView = _views.get(serial)
	if view == null:
		return
	match int(message.get("kind", 0)):
		Housing.FURNITURE_TOGGLE:
			view.set_state(int(message.get("state", 0)))
			if bool(message.get("effect", false)):
				var sounds: Array = view.item.furniture.get("sounds", [])
				if view.state < sounds.size():
					Sfx.play(view, str(sounds[view.state]).trim_prefix("Sound/").replace(".img/", "/"))
		Housing.FURNITURE_SEAT:
			var seated: Array = message.get("seated", [])
			view.set_meta(&"seated", seated)
			_seat_characters(view, seated)
		_:
			view.set_state(0)
			view.set_meta(&"seated", [])


## Puts the seated characters on their seats ("pos", mirrored for a flipped piece; "moveAction"; "face").
func _seat_characters(view: FurnitureView, seated: Array) -> void:
	var seats: Array = view.item.furniture.get("seats", [])
	var own_id: int = field.get_own_character_id()
	var still_seated: bool = false
	for index: int in mini(seats.size(), seated.size()):
		var character_id: int = int(seated[index])
		if character_id == 0:
			continue
		var seat: Dictionary = seats[index]
		var pos: Vector2i = seat.get("pos", Vector2i.ZERO)
		var at: Vector2 = view.position + Vector2(-pos.x if view.scale.x < 0 else pos.x, pos.y)
		var action: StringName = SEAT_ACTIONS.get(int(seat.get("moveAction", 10)), &"sit")
		var facing_left: bool = not bool(seat.get("left", 0)) == (view.scale.x < 0)
		if character_id == own_id and field.player != null:
			field.player.sit_on_furniture(at, action, facing_left)
			_seated_serial = int(view.piece["serial"])
			still_seated = true
		else:
			var remote_character: RemoteCharacter = field.remote_characters.get(character_id)
			if remote_character != null:
				remote_character.position = at
				remote_character.avatar.show_action(action, facing_left)
	if not still_seated and _seated_serial == int(view.piece["serial"]):
		_seated_serial = 0


func _refresh_post_box() -> void:
	if _post_box != null and is_instance_valid(_post_box):
		_post_box.queue_free()
	_post_box = null
	for npc: Npc in field.npcs:
		if is_instance_valid(npc) and npc.template_id in MAILBOXES:
			_post_box = PostBoxBalloon.create(house)
			_post_box.like_pressed.connect(
				func() -> void:
					send(HousingPackets.housing(Housing.LIKE)),
			)
			_post_box.position = Vector2(0, -npc.get_frame_top())
			npc.add_child(_post_box)
			return


func _show_edit_balloon(character_id: int, editing: bool) -> void:
	if _edit_balloons.has(character_id) and is_instance_valid(_edit_balloons[character_id]):
		_edit_balloons[character_id].queue_free()
	_edit_balloons.erase(character_id)
	if not editing:
		return
	var holder: Node2D = field.get_character(character_id)
	if holder == null:
		return
	var balloon := EditHomeBalloon.create()
	holder.add_child(balloon)
	_edit_balloons[character_id] = balloon


func _open_neighbors() -> void:
	if is_instance_valid(_neighbors):
		hud.raise_window(_neighbors)
		return
	_neighbors = VisitNeighborsWindow.create()
	_neighbors.list_requested.connect(
		func(list: int, name: String) -> void:
			send(HousingPackets.housing(Housing.NEIGHBORS, { "list": list, "name": name })),
	)
	_neighbors.visit_requested.connect(_visit)
	_neighbors.close_requested.connect(
		func() -> void:
			if is_instance_valid(_neighbors):
				_neighbors.queue_free(),
	)
	hud.show_room(_neighbors)


## A visit (housing.md 4): one pending at a time, 1 s apart, with the wait cursor until its answer (a result, or the
## map change into the house).
func _visit(owner: int, access: int, own: bool) -> void:
	if access == Housing.ACCESS_PASSWORD and not own:
		var keypad := HousePasswordDialog.create(false)
		keypad.confirmed.connect(
			func(password: String) -> void:
				_send_visit({ "owner": owner, "password": password }),
		)
		hud.show_dialog(keypad)
		return
	_send_visit({ "owner": owner })


func _send_visit(fields: Dictionary) -> void:
	var now: int = Time.get_ticks_msec()
	if _visit_pending or now - _last_visit_ms < VISIT_GAP_MS:
		return
	_visit_pending = true
	_last_visit_ms = now
	GameCursor.forced_state = WAIT_CURSOR
	send(HousingPackets.housing(Housing.VISIT, fields))


## The visit's answer came (or the map changed): the gate opens and the cursor comes back.
func _end_visit() -> void:
	if _visit_pending:
		_visit_pending = false
		if GameCursor.forced_state == WAIT_CURSOR:
			GameCursor.forced_state = -1


func _open_management(message: Dictionary) -> void:
	if is_instance_valid(_management):
		_management.queue_free()
	_management = HomeManagementWindow.create(message)
	_management.save_requested.connect(
		func(fields: Dictionary) -> void:
			send(HousingPackets.housing(Housing.MANAGE_SAVE, fields)),
	)
	_management.kick_requested.connect(
		func() -> void:
			hud.ask_yes_no(
				"Kick out all visitors currently in your house?",
				func() -> void:
					send(HousingPackets.housing(Housing.KICK_ALL)),
			),
	)
	_management.decoration_requested.connect(
		func() -> void:
			if is_instance_valid(_management):
				_management.queue_free()
			start_editing(),
	)
	_management.password_wanted.connect(
		func(on_password: Callable) -> void:
			var keypad := HousePasswordDialog.create(true)
			keypad.confirmed.connect(on_password)
			hud.show_dialog(keypad),
	)
	hud.show_dialog(_management)


## Starts edit mode (the owner, in the house; housing.md 15).
func start_editing() -> void:
	# A visitor: "You can only decorate inside your own house." (SP 6277, code 25; housing.md 15).
	if not is_owner():
		show_result(Housing.RESULT_DECORATE_OWN, "")
		return
	if editor != null and editor.active:
		return
	editor = HouseEditor.new(field, hud, self)
	editor.open(pieces)


## Shows housing result [param code] (with [param name] in its text): a chat line, or a notice for the map ones.
func show_result(code: int, name: String = "") -> void:
	if code == Housing.RESULT_OK:
		if is_instance_valid(_management):
			_management.queue_free()
		return
	if code == Housing.RESULT_SAVED:
		hud.chat_log.add_line(SAVED, ChatType.SYSTEM)
		return
	if code in MAP_NOTICE_CODES:
		hud.show_notice(MAP_NOTICE)
		return
	var text: String = RESULT_TEXTS.get(code, UNKNOWN)
	hud.chat_log.add_line(text % name if "%s" in text else text, ChatType.SYSTEM)
