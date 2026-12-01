## A drop on the field as the client shows it (CDropPool::Update, Classic World 0x1417F3FE0, the same as v83
## 0x504BFF): a new drop waits out its delay, flies in an arc from where it fell, drops the rest of the way
## straight down and bobs on the ground until it leaves. Its icon is the item's "iconRaw"; mesos pick theirs by
## the amount. It keeps its Pick-Up Rights ([DropRights]): a Contribution drop's priority ends by its own timer
## too, and a drop the local character has no rights on yet shows dimmed (drops.md 20c, 20f).
class_name DropView
extends Node2D

## The pick-up priority ended by the drop's own timer.
signal priority_ended

enum State {
	WAITING,
	ARC,
	FALL,
	GROUND,
	LEAVING,
}

## The arc: y = from.y − [constant ARC_SPEED]·t + [constant ARC_GRAVITY]·t² (t in seconds) for up to
## [constant ARC_MS], half the way across by [constant ARC_HALF_MS], the rest linearly.
const ARC_SPEED: float = 400.0
const ARC_GRAVITY: float = 400.0
const ARC_MS: int = 1000
const ARC_HALF_MS: int = 500
## How high the arc rises (shortens the arc onto higher ground).
const ARC_HEIGHT: int = 100
## A drop still above the ground when the arc ends falls straight at this speed (px/s).
const FALL_SPEED: float = 400.0
## On the ground it bobs by [constant BOB_HEIGHT]·sin(phase), the phase stepping this much per tick.
const BOB_HEIGHT: float = 3.0
const BOB_STEP: float = PI * 0.03
## An expired drop fades out over this long.
const FADE_OUT_MS: int = 1000
## A picked-up drop flies to the character over [constant PICKED_UP_MS] (drops.md 8): x linearly, y linearly plus an
## arc [constant PICKED_UP_ARC] px high at its middle, retargeted every tick; fully opaque until
## [constant PICKED_UP_OPAQUE_MS], then fading to [constant PICKED_UP_END_ALPHA].
const PICKED_UP_MS: int = 700
const PICKED_UP_ARC: float = 40.0
const PICKED_UP_OPAQUE_MS: int = 420
const PICKED_UP_END_ALPHA: float = 63.0 / 255.0
## Meso icons are items 9000000 + n, n by the amount (below 50, 100, 1000, or more).
const MESO_ICON: int = 9000000
const MESO_ICON_LIMITS: Array[int] = [50, 100, 1000]
## The drop sound plays at most this often, for every drop (drops.md 6).
const DROP_SOUND_GAP_MS: int = 300
## An item turns about its icon's center, clockwise, one full turn per this long, timed from when it entered
## (through its delay, the arc and the fall); it snaps upright on landing or leaving, mid-turn. Mesos (animated
## icons) and noRotateIcon items don't spin (drops.md 7a).
const SPIN_TURN_MS: float = 300.0
## The client ends a drop's pick-up priority itself this long after the time left the server named (drops.md 20c).
const PRIORITY_GRACE_MS: int = 1000
## A Contribution drop the local character can't loot yet is drawn at alpha 128 (drops.md 20f).
const DIMMED_ALPHA: float = 128.0 / 255.0

var id: int = 0
var item_id: int = 0
var meso: int = 0
var owner_id: int = 0
## Who may pick it up ([constant DropPackets.OWN_OWNER] and so on) and the object that dropped it (0 for none).
var own_type: int = DropPackets.OWN_OWNER
var source_id: int = 0
## Its Pick-Up Rights (the loot mode it fell under, its priority, the leader rule).
var rights := DropRights.new()
## Whether it shows dimmed ([constant DIMMED_ALPHA]).
var dimmed: bool = false:
	set(value):
		dimmed = value
		_spin.modulate.a = DIMMED_ALPHA if dimmed else 1.0
var state: State = State.WAITING
## Where it lands (on the ground, below the icon).
var landing := Vector2i.ZERO

var _from := Vector2.ZERO
## Where the bottom of the icon is now.
var _point := Vector2.ZERO
var _delay_ms: int = 0
var _arc_ms: int = ARC_MS
var _elapsed_ms: int = 0
var _phase: float = 0.0
var _icon_height: int = 0
var _sprite := SpriteAnimationPlayer.new()
## The icon's pivot (its center), turned while the item spins.
var _spin := Node2D.new()
var _spins: bool = false
## How long since it entered (the spin's clock).
var _flight_ms: int = 0
## The spin's angle clock: [member _flight_ms] advanced every rendered frame between ticks, so the turn is smooth
## rather than one step per 30 ms tick.
var _spin_ms: float = 0.0
## Where a leaving drop flies to, or null.
var _leave_target: Node2D
## Where a picked-up drop started its flight.
var _leave_from := Vector2.ZERO
## How long until the pick-up priority ends by itself (while [member DropRights.priority_over] is false).
var _priority_left_ms: int = 0


## Sets the drop up from its DROP_ENTER_FIELD [param message]: a new drop flies in after its delay, one already
## there lies on the ground.
func setup(message: Dictionary) -> void:
	id = int(message["id"])
	item_id = int(message["item_id"])
	meso = int(message["meso"])
	owner_id = int(message["owner_id"])
	own_type = int(message.get("own_type", DropPackets.OWN_OWNER))
	source_id = int(message.get("source_id", 0))
	rights = DropRights.from_message(message, own_type % 3)
	_priority_left_ms = int(message.get("priority_ms", 0)) + PRIORITY_GRACE_MS
	landing = Vector2i(int(message["x"]), int(message["y"]))
	var item: ItemData = Assets.item(_get_meso_icon(meso) if meso > 0 else item_id)
	_spins = meso == 0 and item != null and int(item.info.get("noRotateIcon", 0)) == 0
	if item != null and item.icon_raw != null:
		_sprite.animation = item.icon_raw
		var first: SpriteData = item.icon_raw.frames[0] if not item.icon_raw.frames.is_empty() else null
		if first != null and first.texture != null:
			var size: Vector2i = first.texture.get_size()
			_icon_height = size.y
			# The icon stands centered on its point (its top-left on whole pixels); it turns about its exact center, so
			# an odd-sized icon doesn't wobble half a pixel as it turns.
			@warning_ignore("integer_division")
			var corner := Vector2(-(size.x / 2), -size.y)
			_spin.position = corner + Vector2(size) / 2.0
			_sprite.position = Vector2(first.origin) + corner - _spin.position
	_spin.name = &"Spin"
	add_child(_spin)
	_spin.add_child(_sprite)
	if int(message["enter_type"]) == DropPackets.ENTER_NEW:
		_from = Vector2(int(message["from_x"]), int(message["from_y"]))
		_point = _from
		_delay_ms = int(message["delay_ms"])
		var raise: int = landing.y + ARC_HEIGHT - int(_from.y)
		if landing.y < _from.y and raise >= 0:
			_arc_ms = mini(ARC_MS, 30 * (floori(sqrt(raise * 2.5)) + 1) + ARC_HALF_MS)
		state = State.WAITING
		visible = false
	else:
		_land()
	_show()


## The point the pickup box is tested against: the icon's center.
func get_pick_point() -> Vector2i:
	@warning_ignore("integer_division")
	return landing - Vector2i(0, _icon_height / 2)


## Whether it lies on the ground and can be picked up.
func is_pickable() -> bool:
	return state == State.GROUND


## Leaves the field (DROP_LEAVE_FIELD): expiring fades it out, being picked up flies it to [param picker]
## (if any), anything else removes it at once.
func leave(leave_type: int, picker: Node2D = null) -> void:
	_set_upright()
	if leave_type == DropPackets.LEAVE_EXPIRE or (leave_type == DropPackets.LEAVE_PICKED_UP and picker != null):
		state = State.LEAVING
		_elapsed_ms = 0
		_leave_target = picker if leave_type == DropPackets.LEAVE_PICKED_UP else null
		_leave_from = _point
		visible = true
	else:
		queue_free()


## The pick-up priority is over (the server said so, or the drop's own timer ran out).
func end_priority() -> void:
	rights.priority_over = true


## Advances the drop by one tick of [param elapsed_ms].
func tick(elapsed_ms: int) -> void:
	if not rights.priority_over:
		_priority_left_ms -= elapsed_ms
		if _priority_left_ms <= 0:
			end_priority()
			priority_ended.emit()
	match state:
		State.WAITING:
			_elapsed_ms += elapsed_ms
			_flight_ms += elapsed_ms
			if _elapsed_ms >= _delay_ms:
				state = State.ARC
				_elapsed_ms = 0
				visible = true
				# The "DropItem" sound as the arc starts, at most every 300 ms (drops.md 6).
				var item: ItemData = Assets.item(item_id) if meso == 0 else null
				if item == null or int(item.info.get("noSound", 0)) == 0:
					# At the distance volume (audio.md 9; Phase 3 audit AUD-04).
					Sfx.play(self, "Game/DropItem", DROP_SOUND_GAP_MS, position)
		State.ARC:
			_elapsed_ms += elapsed_ms
			_flight_ms += elapsed_ms
			var arc_ms: int = mini(_elapsed_ms, _arc_ms)
			var t: float = arc_ms / 1000.0
			var across: float = (
				0.5 * arc_ms / ARC_HALF_MS
				if arc_ms <= ARC_HALF_MS
				else 0.5 + 0.5 * (arc_ms - ARC_HALF_MS) / maxf(_arc_ms - ARC_HALF_MS, 1.0)
			)
			_point = Vector2(lerpf(_from.x, landing.x, across), _from.y - ARC_SPEED * t + ARC_GRAVITY * t * t)
			if _elapsed_ms >= _arc_ms:
				if _point.y < landing.y:
					state = State.FALL
				else:
					_land()
		State.FALL:
			_flight_ms += elapsed_ms
			_point.y += FALL_SPEED * elapsed_ms / 1000.0
			if _point.y >= landing.y:
				_land()
		State.GROUND:
			_phase += BOB_STEP
		State.LEAVING:
			_elapsed_ms += elapsed_ms
			if _leave_target != null and is_instance_valid(_leave_target):
				_fly_to_picker()
			else:
				modulate.a = 1.0 - minf(float(_elapsed_ms) / FADE_OUT_MS, 1.0)
			if _elapsed_ms >= (PICKED_UP_MS if _leave_target != null else FADE_OUT_MS):
				queue_free()
				return
	_show()


## One tick of a picked-up drop's flight to the character, toward where it is now.
func _fly_to_picker() -> void:
	var t: float = minf(_elapsed_ms, PICKED_UP_MS)
	var progress: float = t / PICKED_UP_MS
	var half: float = PICKED_UP_MS / 2.0
	var arc: float = PICKED_UP_ARC * (t - half) * (t - half) / (half * half) - PICKED_UP_ARC
	_point = _leave_from.lerp(_leave_target.position, progress) + Vector2(0.0, arc)
	if t > PICKED_UP_OPAQUE_MS:
		modulate.a = lerpf(1.0, PICKED_UP_END_ALPHA, (t - PICKED_UP_OPAQUE_MS) / (PICKED_UP_MS - PICKED_UP_OPAQUE_MS))


func _land() -> void:
	state = State.GROUND
	_point = Vector2(landing)
	_set_upright()


func _show() -> void:
	if _is_spinning():
		# A tick catches the frame clock up, never back (the frames may have run ahead of it).
		_spin_ms = maxf(_spin_ms, _flight_ms)
		_turn()
	var bob: float = BOB_HEIGHT * sin(_phase) if state == State.GROUND else 0.0
	position = Vector2(roundi(_point.x), roundi(_point.y + bob))


func _process(delta: float) -> void:
	if _is_spinning():
		# At most a tick ahead of the tick clock, so a stalled field doesn't keep turning it.
		_spin_ms = minf(_spin_ms + delta * 1000.0, _flight_ms + GameClock.TICK_MS)
		_turn()


func _is_spinning() -> bool:
	return _spins and (state == State.WAITING or state == State.ARC or state == State.FALL)


## Turns the icon to the spin clock's angle. A turned icon is sampled smoothly: point-sampled, its outline breaks
## into jagged dots once the world view is stretched; upright it's sharp again.
func _turn() -> void:
	_spin.rotation = TAU * fposmod(_spin_ms, SPIN_TURN_MS) / SPIN_TURN_MS
	_spin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _set_upright() -> void:
	_spin.rotation = 0.0
	_spin.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE


static func _get_meso_icon(amount: int) -> int:
	var index: int = 0
	while index < MESO_ICON_LIMITS.size() and amount >= MESO_ICON_LIMITS[index]:
		index += 1
	return MESO_ICON + index
