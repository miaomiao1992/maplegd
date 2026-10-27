## The screenshot key (key function 47, ScrLk by default; decomp/spec/ui-windows.md 73b): a shot is the whole screen
## with the UI, saved as Maple_<YYMMDD_hhmmss> (another one in the same second gets "(1)", …) in the Options window's
## format (1 .jpg, 2 .png) and folder (0 user://screenshots, 1 the Desktop, 2 "C:"), with no feedback. A press within
## 500 ms of the last does nothing; the 4th press in a row each within 1000 ms of the one before is refused (SP 2047).
## Burst mode takes the count's shots 300 ms apart as Maple_C_<time>_<n> (one timestamp); a press during a burst is
## refused. A shot is the whole window, the UI and the game cursor included (live shots, per the user). Auto shots
## (Maple_A_<time>) come from the server (on a level up or a job change) after its delay. Assumed (M): the local clock
## stands in for the server's.
class_name Screenshots
extends Node

## A refusal for the chat (SP 2047, type 11).
signal refused(text: String)

const KEY_GATE_MS: int = 500
const RAPID_MS: int = 1000
const RAPID_LIMIT: int = 4
const BURST_INTERVAL_MS: int = 300
const REFUSED: String = "You cannot take screenshots at this moment. Please try again later."
const FORMAT_JPEG: int = 1
const JPEG_QUALITY: float = 0.9
const SHOT_NAME: String = "Maple_%s"
const BURST_NAME: String = "Maple_C_%s_%d"
const AUTO_NAME: String = "Maple_A_%s"
const LOCATION_DESKTOP: int = 1
const LOCATION_C: int = 2
## Where "MapleStory Folder" shots go.
const GAME_FOLDER: String = "user://screenshots"

var _last_press_ms: int = -KEY_GATE_MS
var _rapid_count: int = 0
var _bursting: bool = false


## The screenshot key was pressed at [param now_ms].
func press(now_ms: int) -> void:
	if now_ms - _last_press_ms < KEY_GATE_MS:
		return
	_rapid_count = _rapid_count + 1 if now_ms - _last_press_ms < RAPID_MS else 1
	_last_press_ms = now_ms
	if _rapid_count >= RAPID_LIMIT or _bursting:
		refused.emit(REFUSED)
		return
	var options: GameOptions = GameOptions.get_options()
	var stamp: String = _get_stamp()
	if not options.is_on(GameOptions.SHOT_BURST):
		_save(SHOT_NAME % stamp)
		return
	_bursting = true
	for index: int in options.get_value(GameOptions.SHOT_COUNT):
		if index > 0:
			await get_tree().create_timer(BURST_INTERVAL_MS / 1000.0).timeout
			if not is_inside_tree():
				return
		_save(BURST_NAME % [stamp, index + 1])
	_bursting = false


## Saves what the screen shows as [param file_name] (no extension) in the chosen folder and format; nothing without
## a real display (headless: no rendering to read back).
func _save(file_name: String) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var texture: ViewportTexture = get_viewport().get_texture()
	if texture == null:
		return
	var image: Image = texture.get_image()
	if image == null:
		return
	var options: GameOptions = GameOptions.get_options()
	var extension: String = ".jpg" if options.get_value(GameOptions.SHOT_FORMAT) == FORMAT_JPEG else ".png"
	var path: String = get_free_path(
		get_folder(options.get_value(GameOptions.SHOT_LOCATION)).path_join(file_name),
		extension,
	)
	if extension == ".jpg":
		image.save_jpg(path, JPEG_QUALITY)
	else:
		image.save_png(path)


## [param base] + [param extension], or, when that file exists, base(1), base(2) … (live: shots within one second,
## e.g. Maple_A_260318_225156(1).png).
static func get_free_path(base: String, extension: String) -> String:
	var path: String = base + extension
	var copy: int = 0
	while FileAccess.file_exists(path):
		copy += 1
		path = "%s(%d)%s" % [base, copy, extension]
	return path


## The folder of Screenshot Location [param location]: "MapleStory Folder" is the clone's own
## [constant GAME_FOLDER] (made when missing; the user's choice), else the Desktop or C:.
static func get_folder(location: int) -> String:
	if location == LOCATION_DESKTOP:
		return OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	if location == LOCATION_C:
		return "C:/"
	var folder: String = ProjectSettings.globalize_path(GAME_FOLDER)
	DirAccess.make_dir_recursive_absolute(folder)
	return folder


## A server-asked auto shot (Maple_A_<time>) after [param delay_ms] (≤ 0: now), when Auto Screenshot is on.
func take_auto(delay_ms: int) -> void:
	if not GameOptions.get_options().is_on(GameOptions.SHOT_AUTO):
		return
	if delay_ms > 0:
		await get_tree().create_timer(delay_ms / 1000.0).timeout
		if not is_inside_tree():
			return
	_save(AUTO_NAME % _get_stamp())


## YYMMDD_hhmmss now.
static func _get_stamp() -> String:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	return "%02d%02d%02d_%02d%02d%02d" % [
		int(now["year"]) % 100,
		now["month"],
		now["day"],
		now["hour"],
		now["minute"],
		now["second"],
	]
