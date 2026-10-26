## The local character's seats ([Player]; decomp/spec/field.md "Seats and chairs"): sitting on the map's seats,
## on chairs and on house furniture, with the requests to the server.
class_name PlayerSeat
extends RefCounted

## Sitting (decomp/spec/field.md "Seats and chairs"): requests at most one at a time, 500 ms apart; a seat is in
## reach within x [sx − 10, sx + 10) and y [sy − 30, sy + 30) of the character.
const SIT_GAP_MS: int = 500
const SEAT_REACH := Rect2i(-10, -30, 20, 60)
## SP 4493, 4495.
const NO_CHAIR: String = "Chairs cannot be used here."
const WRONG_GENDER: String = "The selected item is not usable by your gender."
## SP 132: a chair while some dialogs are open (field.md "Seats and chairs" 5).
const BUSY_ELSEWHERE: String = "You cannot do that while doing something else."

## Whether the character sits, and on which seat (−1 none; the chair is [member CharacterView.chair_id]).
var sitting: bool = false
## On a house furniture seat (housing.md 14): the seat's action (sit, or prone to lie) while seated, and the hook the
## Sit key tries first (true when it sat or asked to).
var furniture_seated: bool = false
var sit_action: StringName = &"sit"
var furniture_sit: Callable = func() -> bool:
	return false
var seat_id: int = -1
## The map's seats (set by the field).
var seats: Array[Vector2i] = []

var _player: Player
var _sit_pending: bool = false
var _sit_request_ms: int = -SIT_GAP_MS


func _init(player: Player) -> void:
	_player = player


## The Sit key (field.md "Seats and chairs" 3): stands a sitting character up; otherwise, standing still on a
## foothold, sits on the first seat in reach, else on the first chair held.
func press_sit() -> void:
	if not can_request_sit() or _player.is_stunned():
		return
	if sitting:
		stand_up()
		return
	if not _is_still():
		return
	# Transformed: the transform notice (field.md "Seats and chairs" 3; Phase 3 audit LIF-06).
	if _player.is_morphed():
		_player.show_message.call(Player.MORPH_BLOCKED)
		return
	if furniture_sit.call():
		_sit_request_ms = _player.field_time_ms
		return
	var seat: int = find_seat()
	if seat >= 0:
		_request_sit(seat, 0)
		return
	var chair: int = _get_first_chair()
	if chair != 0:
		use_chair(chair)


## Sits on chair [param item_id] (field.md "Seats and chairs" 5): refused silently while a request is pending or too
## soon, at 0 HP, already sitting, not standing still or in Dark Sight; with a notice on noChair maps or for the
## other gender's chair; silently below its reqLevel; SP 132 while a dialog is open.
func use_chair(item_id: int) -> void:
	var stats: CharacterStats = _player.stats
	if (
		not can_request_sit() or stats.hp <= 0 or sitting or not _is_still()
		or stats.temporary.has_stat(TemporaryStats.DARK_SIGHT) or _player.is_stunned() or _player.refuse_while_morphed()
	):
		return
	var map_info: MapInfoData = _player.map_info
	if map_info != null and int(map_info.properties.get("noChair", 0)) != 0:
		_player.show_message.call(NO_CHAIR)
		return
	var item: ItemData = Assets.item(item_id)
	if item == null:
		return
	var gender: int = int(item.info.get("gender", 2))
	if gender != 2 and gender != stats.gender:
		_player.show_notice.call(WRONG_GENDER)
		return
	if stats.level < int(item.info.get("reqLevel", 0)):
		return
	if _player.is_dialog_open.call():
		_player.show_notice.call(BUSY_ELSEWHERE)
		return
	_request_sit(-1, item_id)
	# The local chair shows at once.
	_sit_down(-1, item_id)


## Stands up at once and tells the server.
func stand_up() -> void:
	if furniture_seated:
		_sit_request_ms = _player.field_time_ms
		_player.furniture_stood.emit()
	else:
		_request_sit(-1, 0)
	_stand_local()


## Seats the character on a house furniture seat at [param at] with [param action] (housing.md 14).
func sit_on_furniture(at: Vector2, action: StringName, facing_left: bool) -> void:
	var controller: PlayerMovementController = _player.controller
	controller.x = at.x
	controller.y = at.y
	controller.move_action = MoveAction.make(MoveAction.STAND, facing_left)
	sitting = true
	furniture_seated = true
	sit_action = action
	seat_id = -1


## The server's answer: seated on [param new_seat] / [param new_chair], or (both none) standing.
func apply_sit(new_seat: int, new_chair: int) -> void:
	_sit_pending = false
	if new_seat < 0 and new_chair == 0:
		_stand_local()
		return
	if new_seat >= 0 and find_seat() != new_seat:
		# Out of reach by now: stand up instead.
		stand_up()
		return
	_sit_down(new_seat, new_chair)


## The first seat in reach (index order), −1 for none.
func find_seat() -> int:
	var at := Vector2i(int(_player.controller.x), int(_player.controller.y))
	for index: int in seats.size():
		if Rect2i(seats[index] + SEAT_REACH.position, SEAT_REACH.size).has_point(at):
			return index
	return -1


## Whether a sit or stand request may go now: none pending and the last [constant SIT_GAP_MS] ago.
func can_request_sit() -> bool:
	return not _sit_pending and _player.field_time_ms - _sit_request_ms >= SIT_GAP_MS


func _is_still() -> bool:
	var controller: PlayerMovementController = _player.controller
	return (
		controller.foothold != null and controller.vx == 0.0 and controller.vy == 0.0
		and not _player.avatar.is_playing_once() and not controller.dead
	)


func _request_sit(new_seat: int, new_chair: int) -> void:
	_sit_request_ms = _player.field_time_ms
	_sit_pending = new_seat >= 0 or new_chair != 0
	_player.sit_requested.emit(new_seat, new_chair)


## The first chair held: the Set-up tab from slot 1.
func _get_first_chair() -> int:
	var slots: Dictionary = _player.inventory.get(ItemData.Tab.SETUP, { })
	var ordered: Array = slots.keys()
	ordered.sort()
	for slot: int in ordered:
		if slot > 0 and ItemData.is_chair(int(slots[slot][0])):
			return int(slots[slot][0])
	return 0


func _sit_down(new_seat: int, new_chair: int) -> void:
	sitting = true
	seat_id = new_seat
	if new_chair != _player.chair_id:
		_player.chair_id = new_chair
		_player.show_chair()


func _stand_local() -> void:
	sitting = false
	furniture_seated = false
	sit_action = &"sit"
	seat_id = -1
	_player.chair_id = 0
	_player.show_chair()
