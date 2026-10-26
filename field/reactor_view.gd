## A reactor on the field (decomp/spec/field.md "Reactors"): it fades in over 800 ms on entering and may be hit 800 ms
## after; a hit plays the old state's hit animation once, then the new state's idle, which plays once and holds.
## On leaving it plays the old state's hit animation 400 ms later, then goes (no fade). It draws in the life
## container of the layer of the foothold whose midpoint is nearest, keyed −10 · zMass + 29990 (map-rendering.md).
## Assumed: its hit box is its current frame's bounds (live reactors have no lt / rb).
class_name ReactorView
extends Node2D

const LEAVE_HIT_MS: int = 400

var object_id: int
var template: ReactorTemplate
var state: int = 0
var flipped: bool = false
## Field ms when it may be hit again.
var next_hit_ms: int = 0
## True while a hit (ours or the server's) is playing or pending.
var busy: bool = false
## A sent hit that fired no event keeps it busy until this field ms (its hit timer), then it is idle again.
var _busy_until_ms: int = -1

var _entered_ms: int = 0
## The frames playing and when they started; [member _hold] keeps the last one.
var _frames: Array[SpriteData] = []
var _frames_ms: int = 0
## A pending animation: [start ms, frames, then-state, leave after].
var _pending: Array = []
var _leaving: bool = false
var _now_ms: int = 0


## Sets up the reactor entering at field time [param now_ms].
func enter(reactor_template: ReactorTemplate, at: Vector2i, start_state: int, is_flipped: bool, now_ms: int) -> void:
	template = reactor_template
	position = Vector2(at)
	state = start_state
	flipped = is_flipped
	_entered_ms = now_ms
	_now_ms = now_ms
	next_hit_ms = now_ms + ReactorTemplate.ENTER_FADE_MS
	_show_idle(now_ms)


## Whether a hit may be sent now: idle, past its next-hit time and hittable.
func can_be_hit(now_ms: int) -> bool:
	return not busy and not _leaving and now_ms >= next_hit_ms and template.is_hittable(state)


## The current frame's box in world coordinates.
func get_box() -> Rect2i:
	var frame: SpriteData = _current_frame()
	if frame == null:
		return Rect2i()
	var size := Vector2i(frame.texture.get_size())
	var left: int = -frame.origin.x if not flipped else frame.origin.x - size.x
	return Rect2i(Vector2i(position) + Vector2i(left, -frame.origin.y), size)


## A hit we sent: plays the predicted event's animation after [param delay_ms] and moves to its state.
func predict_hit(event: int, delay_ms: int, now_ms: int) -> void:
	busy = true
	if event < 0:
		# No event fires: back to idle when the hit timer runs out (Phase 3 audit LIF-01).
		_busy_until_ms = now_ms + delay_ms
		return
	var next: int = int(template.get_events(state)[event]["state"])
	_queue_hit(event, next, now_ms + delay_ms, false)


## The server changed the state: unless our own hit is already showing it, the old state's hit plays after
## [param hit_delay_ms].
func change_state(new_state: int, hit_delay_ms: int, event: int, next_hit_in_ms: int, own: bool, now_ms: int) -> void:
	next_hit_ms = now_ms + next_hit_in_ms
	if own and not _pending.is_empty():
		_pending[2] = new_state
		return
	if new_state == state and not own:
		return
	_queue_hit(maxi(event, 0), new_state, now_ms + hit_delay_ms, false)


## The server removed it, now in [param last_state]: the old state's hit 400 ms later, then it goes.
func leave(last_state: int, now_ms: int) -> void:
	_leaving = true
	var hit: SpriteAnimationData = template.get_hit(state, 0)
	if hit == null:
		queue_free()
		return
	_pending = [now_ms + LEAVE_HIT_MS, hit.frames, last_state, true]


func _queue_hit(event: int, next: int, start_ms: int, then_leave: bool) -> void:
	var hit: SpriteAnimationData = template.get_hit(state, event)
	_pending = [start_ms, hit.frames if hit != null else ([] as Array[SpriteData]), next, then_leave]


## Advances to field time [param now_ms].
func tick(now_ms: int) -> void:
	_now_ms = now_ms
	modulate.a = clampf(float(now_ms - _entered_ms) / ReactorTemplate.ENTER_FADE_MS, 0.0, 1.0)
	if _busy_until_ms >= 0 and now_ms >= _busy_until_ms and _pending.is_empty():
		_busy_until_ms = -1
		busy = false
	if not _pending.is_empty() and int(_pending[0]) >= 0 and now_ms >= int(_pending[0]):
		var frames: Array[SpriteData] = []
		frames.assign(_pending[1])
		# A hit animation plays its own template's Sound/Reactor.img/<id>/<old state>/Hit at the distance volume;
		# no animation, no sound (field.md "Reactors"; RE 2026-10-23, Phase 3 audit AUD-01).
		if not frames.is_empty():
			Sfx.play(self, "Reactor/%d/%d/Hit" % [template.id, state], 0, position)
		_frames = frames
		_frames_ms = int(_pending[0])
		var then_state: int = _pending[2]
		var then_leave: bool = _pending[3]
		_pending = [-1, [], then_state, then_leave]
	if _pending.size() == 4 and int(_pending[0]) == -1 and now_ms - _frames_ms >= _total_ms(_frames):
		var then_leave: bool = _pending[3]
		state = _pending[2]
		_pending.clear()
		busy = false
		if then_leave:
			queue_free()
			return
		_show_idle(now_ms)
	queue_redraw()


func _show_idle(now_ms: int) -> void:
	_frames = template.get_idle(state)
	_frames_ms = now_ms


static func _total_ms(frames: Array[SpriteData]) -> int:
	var total: int = 0
	for frame: SpriteData in frames:
		total += maxi(frame.delay, 1)
	return total


## How far (0 to 1) into the showing frame playback is (1 on the held last frame).
func _current_frame_progress() -> float:
	var at: int = _now_ms - _frames_ms
	for frame: SpriteData in _frames:
		var delay: int = maxi(frame.delay, 1)
		if at < delay:
			return float(at) / delay
		at -= delay
	return 1.0


## The frame showing: the frames play once and hold the last.
func _current_frame() -> SpriteData:
	if _frames.is_empty():
		return null
	var at: int = _now_ms - _frames_ms
	for frame: SpriteData in _frames:
		at -= maxi(frame.delay, 1)
		if at < 0:
			return frame
	return _frames[-1]


func _draw() -> void:
	var frame: SpriteData = _current_frame()
	if frame == null:
		return
	if flipped:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	# The frame's a0 / a1 fade (flower and herb breaks fade out; Phase 3 audit LIF-02).
	draw_texture(
		frame.texture,
		-Vector2(frame.origin),
		Color(1, 1, 1, SpriteAnimationPlayer.get_frame_alpha(frame, _current_frame_progress())),
	)
