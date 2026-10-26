## The background music (decomp/spec/audio.md "BGM"): one track at a time, changed by crossfading. A request for the
## track already playing keeps it going; a new one starts at once (at full volume with no fade-in) while the old one
## fades out; an empty name fades the current one out. Map BGM: looped, fade-out 300 ms, fade-in 0. It plays on
## the BGM bus, whose volume is the BGM setting's ([method Sfx.apply_buses]); the player's own volume is only the
## fades and the music mute. Assumed: linear fades.
class_name Bgm
extends Node

## A map's BGM request: the old track fades out over this long.
const MAP_FADE_OUT_MS: int = 300

var track: String = ""
## Silenced by a window that mutes the music (the crate result: items.md 10); the track keeps playing.
var muted: bool = false
var _player: AudioStreamPlayer


## Plays [param track_name] looped: the old track fades out over [param fade_out_ms], the new one fades in over
## [param fade_in_ms] (0: full volume at once).
func play(track_name: String, fade_out_ms: int = MAP_FADE_OUT_MS, fade_in_ms: int = 0) -> void:
	if track_name == track and _player != null and _player.playing:
		return
	track = track_name
	if _player != null:
		_fade_out(_player, fade_out_ms)
		_player = null
	var stream: AudioStream = Assets.sound(track_name) if not track_name.is_empty() else null
	if stream == null or DisplayServer.get_name() == "headless":
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.bus = Sfx.BGM_BUS
	add_child(_player)
	var volume: float = _get_volume()
	if fade_in_ms > 0:
		_player.volume_db = linear_to_db(0.0001)
		create_tween().tween_method(_set_linear.bind(_player), 0.0001, volume, fade_in_ms / 1000.0)
	else:
		_player.volume_db = linear_to_db(maxf(volume, 0.0001))
	_player.play()


## Applies the music mute to the playing track (the BGM setting itself is the bus's).
func refresh_volume() -> void:
	if _player != null:
		_player.volume_db = linear_to_db(maxf(_get_volume(), 0.0001))


## Mutes the track at once, or brings it back over [param fade_in_ms].
func set_muted(mute: bool, fade_in_ms: int = 0) -> void:
	muted = mute
	if _player == null:
		return
	if mute or fade_in_ms <= 0:
		refresh_volume()
		return
	create_tween().tween_method(_set_linear.bind(_player), 0.0001, maxf(_get_volume(), 0.0001), fade_in_ms / 1000.0)


func _get_volume() -> float:
	return 0.0 if muted else 1.0


func _fade_out(player: AudioStreamPlayer, fade_ms: int) -> void:
	if fade_ms <= 0:
		player.queue_free()
		return
	var tween: Tween = create_tween()
	tween.tween_method(_set_linear.bind(player), db_to_linear(player.volume_db), 0.0001, fade_ms / 1000.0)
	tween.tween_callback(player.queue_free)


static func _set_linear(volume: float, player: AudioStreamPlayer) -> void:
	if is_instance_valid(player):
		player.volume_db = linear_to_db(volume)
