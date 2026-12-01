## Keys converted animations ([SpriteAnimationData]) into Godot [Animation]s for a scene's AnimationPlayer, and
## reads them back. Each frame is a key at the time it starts (frames last their delay, at least 1 ms) on a
## track for the [code]Sprite[/code] node's texture and one for its offset (minus the frame's origin); the
## animation's own properties (e.g. "zigzag") are its "properties" metadata.
class_name SpriteAnimationBaker
extends RefCounted

## The sprite node the tracks animate, relative to the AnimationPlayer's root.
const SPRITE_PATH: String = "Sprite"
const PROPERTIES_META: StringName = &"properties"
## Kept in a frame's properties when its delay is 0 (frames are keyed at least 1 ms apart).
const ZERO_DELAY_PROPERTY: String = "delay"


## Returns [param source] keyed frame by frame. [param unfold_zigzag] keys a "zigzag" animation's way back too
## (without repeating the ends, like [SpriteAnimationPlayer]), for playing it as a timeline;
## [param alpha_track] keys each frame's starting opacity on the sprite; [param properties_path], when set,
## keys each frame's other properties ("lt", "rb", "head", "a0", ...) as a [Dictionary] on that property.
static func bake(
	source: SpriteAnimationData,
	unfold_zigzag: bool = false,
	alpha_track: bool = false,
	properties_path: NodePath = ^"",
) -> Animation:
	var order: Array[int] = []
	for index: int in source.frames.size():
		order.append(index)
	if unfold_zigzag and int(source.get_property("zigzag", 0)) != 0:
		for index: int in range(source.frames.size() - 2, 0, -1):
			order.append(index)
	var animation := Animation.new()
	animation.set_meta(PROPERTIES_META, source.properties.duplicate(true))
	var texture_track: int = _add_track(animation, NodePath(SPRITE_PATH + ":texture"))
	var offset_track: int = _add_track(animation, NodePath(SPRITE_PATH + ":offset"))
	var faded: bool = alpha_track and source.frames.any(
			func(frame: SpriteData) -> bool:
				return frame.properties.has("a0"),
		)
	var alpha: int = _add_track(animation, NodePath(SPRITE_PATH + ":modulate:a")) if faded else -1
	var properties: int = _add_track(animation, properties_path) if not properties_path.is_empty() else -1
	var time_ms: int = 0
	for index: int in order:
		var frame: SpriteData = source.frames[index]
		var time: float = time_ms / 1000.0
		animation.track_insert_key(texture_track, time, frame.texture)
		animation.track_insert_key(offset_track, time, -Vector2(frame.origin))
		if alpha >= 0:
			# Logic-driven frames show their starting opacity (see SpriteAnimationPlayer.get_frame_alpha).
			animation.track_insert_key(alpha, time, SpriteAnimationPlayer.get_frame_alpha(frame, 0.0))
		if properties >= 0:
			var frame_properties: Dictionary = frame.properties.duplicate(true)
			if frame.delay <= 0:
				frame_properties[ZERO_DELAY_PROPERTY] = frame.delay
			animation.track_insert_key(properties, time, frame_properties)
		time_ms += maxi(frame.delay, 1)
	animation.length = time_ms / 1000.0
	return animation


## Reads [param animation] (keyed by [method bake] without unfolding) back as frames: each texture key is a
## frame lasting until the next key (the last until the end), with its origin from the offset key and its
## properties from the [param properties_path] track.
static func unbake(animation: Animation, properties_path: NodePath = ^"") -> SpriteAnimationData:
	var result := SpriteAnimationData.new()
	result.properties = (animation.get_meta(PROPERTIES_META, { }) as Dictionary).duplicate(true)
	var texture_track: int = animation.find_track(NodePath(SPRITE_PATH + ":texture"), Animation.TYPE_VALUE)
	if texture_track < 0:
		return result
	var offset_track: int = animation.find_track(NodePath(SPRITE_PATH + ":offset"), Animation.TYPE_VALUE)
	var properties: int = (
		animation.find_track(properties_path, Animation.TYPE_VALUE) if not properties_path.is_empty() else -1
	)
	var count: int = animation.track_get_key_count(texture_track)
	for key: int in count:
		var time: float = animation.track_get_key_time(texture_track, key)
		var end: float = animation.track_get_key_time(texture_track, key + 1) if key + 1 < count else animation.length
		var frame := SpriteData.new()
		frame.texture = animation.track_get_key_value(texture_track, key)
		frame.delay = roundi((end - time) * 1000.0)
		if offset_track >= 0:
			frame.origin = -Vector2i((_value_at(animation, offset_track, time) as Vector2).round())
		if properties >= 0:
			frame.properties = (_value_at(animation, properties, time) as Dictionary).duplicate(true)
			if frame.properties.has(ZERO_DELAY_PROPERTY):
				frame.delay = int(frame.properties[ZERO_DELAY_PROPERTY])
				frame.properties.erase(ZERO_DELAY_PROPERTY)
		result.frames.append(frame)
	return result


static func _add_track(animation: Animation, path: NodePath) -> int:
	var track: int = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, path)
	animation.value_track_set_update_mode(track, Animation.UPDATE_DISCRETE)
	animation.track_set_interpolation_loop_wrap(track, false)
	return track


## The value of discrete [param track] at [param time]: its key at or before it.
static func _value_at(animation: Animation, track: int, time: float) -> Variant:
	var key: int = animation.track_find_key(track, time, Animation.FIND_MODE_APPROX)
	if key < 0:
		key = animation.track_find_key(track, time)
	return animation.track_get_key_value(track, key) if key >= 0 else null
