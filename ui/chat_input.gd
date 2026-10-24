## The chat input on the status bar's strip (decomp/spec/ui.md 44-47, decomp/spec/social.md "Chat"): Enter opens it,
## Enter sends the line and keeps it open; Enter on an empty line, Esc, Left / Right with nothing typed and a click
## on the world (not on a window) close it (live; decomp/spec/ui.md 47), and the arrow that closed it doesn't move
## the character until the key repeats ([signal arrow_closed]). It holds at most
## [constant MAX_LENGTH] characters and keeps the last [constant HISTORY_SIZE] lines for Up / Down. Sending follows
## the client's checks (see [method _submit]): the throttle refuses a 4th identical line in a row or a 4th line
## within [constant THROTTLE_WINDOW_MS] with a notice, then locks sending for [constant LOCKOUT_MS]; lines less than
## [constant SEND_GAP_MS] apart go back into the box.
## Measured on a live CW screenshot: GDI Arial 11 black from "chatedit_lt"; unlike the log and balloons, a glyph
## that reaches left of its pen (a negative A width, like "t") is drawn from the pen and advances that much
## further; the caret is 1 px wide, as tall as the font's ascent, at the pen. Assumed: the
## caret's 500 ms blink and scrolling to keep the caret in view.
class_name ChatInput
extends Control

## A line passed the checks: the field sends it as map chat.
signal submitted(text: String)
## A line for chat target [param to_target] other than All (1 Buddy, 2 Group, 3 Party).
signal group_submitted(to_target: int, text: String)
## A slash command other than the chat-target ones (social.md "Slash commands").
signal command_entered(line: String)
## The chat target changed (its button label follows).
signal target_changed(new_target: int)
## A refusal to show in a notice popup ("Too much chatting…").
signal notice_wanted(text: String)
## The box opened or closed.
signal typing_changed(typing: bool)
## Left / Right ([param keycode]) closed the empty box: that press doesn't walk (live: walking starts with the key's
## first repeat).
signal arrow_closed(keycode: Key)

const MAX_LENGTH: int = 70
const HISTORY_SIZE: int = 8
const SEND_GAP_MS: int = 200
const THROTTLE_LINES: int = 4
const THROTTLE_WINDOW_MS: int = 2000
const LOCKOUT_MS: int = 2800
const THROTTLE_RESET_MS: int = 30000
## StringPool 1337 (the line break joined with a space for the log).
const TOO_MUCH_CHATTING: String = "Too much chatting can disrupt\r\nother players' ability to play the game."
const FONT_SIZE: int = 11
const TEXT_COLOR := Color.BLACK
const CARET_BLINK_MS: int = 500
const SLASH: int = 47
## The chat-target slash commands and the target each picks (social.md "Slash commands").
const TARGET_COUNT: int = 5
const WHISPER_TARGET: int = 4
const TARGET_COMMANDS: Dictionary[String, int] = {"/all": 0, "/say": 0, "/s": 0, "/local": 0, "/buddy": 1, "/b": 1,
	"/friend": 1, "/f": 1, "/group": 2, "/gr": 2, "/party": 3, "/p": 3}

var typing: bool = false
## The chat target: 0 All, 1 Buddy, 2 Group, 3 Party, 4 Whisper (kept across opening and closing).
var target: int = 0
## The whisper partner shown on the button while the target is Whisper.
var whisper_name: String = ""
## Whether a target can be picked by Tab (set by the field; ui.md 46).
var is_target_enabled: Callable = func(candidate: int) -> bool: return candidate == 0
## Whether the box shows while unfocused (the expanded log keeps its edit bar; set by the status bar). A click on it
## then focuses it.
var shown_unfocused: bool = false:
	set(value):
		shown_unfocused = value
		visible = typing or value

var _text: String = ""
var _caret: int = 0
var _scroll: float = 0.0
var _font: Font
var _blink_ms: float = 0.0
## Sent lines, newest last, and where Up / Down is in them (its size when on the line being typed).
var _history: PackedStringArray = PackedStringArray()
var _history_index: int = 0
var _last_send_ms: int = -SEND_GAP_MS
## The throttle's memory: when the last lines that passed went out (newest last), the identical lines in a row, and
## when the identical list last reset.
var _pass_times: Array[int] = []
var _identical: PackedStringArray = PackedStringArray()
var _identical_since_ms: int = 0
var _locked_until_ms: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	_font = Assets.ui_font(FONT_SIZE)
	if _font == null:
		_font = ThemeDB.fallback_font


func get_text() -> String:
	return _text


## Picks chat target [param new_target] (the target dropdown): the box opens empty and focused.
func select_target(new_target: int) -> void:
	target = new_target
	target_changed.emit(target)
	_text = ""
	_caret = 0
	_scroll = 0.0
	open()
	queue_redraw()


## Opens the box for typing.
func open() -> void:
	if typing:
		return
	typing = true
	visible = true
	_blink_ms = 0.0
	_history_index = _history.size()
	queue_redraw()
	typing_changed.emit(true)


## Closes the box, clearing what was typed (live; decomp/spec/ui.md 47).
func close() -> void:
	if not typing:
		return
	typing = false
	_text = ""
	_caret = 0
	_scroll = 0.0
	visible = shown_unfocused
	queue_redraw()
	typing_changed.emit(false)


func _process(delta: float) -> void:
	if typing:
		_blink_ms += delta * 1000.0
		queue_redraw()


func _input(event: InputEvent) -> void:
	# A click on the world closes the box (the user's live check); a click on any window (the chat log, the status
	# bar, the inventory...) keeps it open, as CW's windows never take the focus (decomp/spec/ui.md 47).
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		var inside: bool = Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
		if typing and not inside and get_viewport().gui_get_hovered_control() == null:
			close()
		elif not typing and inside and visible and _is_shown():
			# A click on the shown edit bar focuses it.
			open()
			get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or not _is_shown():
		return
	if not typing:
		# Enter or '/' opens the box ('/' typed into it).
		if not key.echo and (_is_enter(key) or key.unicode == SLASH):
			open()
			if key.unicode == SLASH:
				_insert(char(SLASH))
			get_viewport().set_input_as_handled()
		return
	# F1-F12 pass through while typing: faces bound to them still play (decomp/spec/ui-windows.md "Keys in play").
	if key.physical_keycode >= KEY_F1 and key.physical_keycode <= KEY_F12:
		return
	_handle_key(key)
	get_viewport().set_input_as_handled()


## The box can open while the status bar shows.
func _is_shown() -> bool:
	var parent: CanvasItem = get_parent() as CanvasItem
	return parent != null and parent.is_visible_in_tree()


static func _is_enter(key: InputEventKey) -> bool:
	return key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER


func _handle_key(key: InputEventKey) -> void:
	if _is_enter(key):
		if not key.echo:
			_submit()
		return
	match key.keycode:
		KEY_ESCAPE:
			close()
		KEY_BACKSPACE:
			if _caret > 0:
				_text = _text.erase(_caret - 1)
				_caret -= 1
		KEY_DELETE:
			_text = _text.erase(_caret)
		KEY_LEFT, KEY_RIGHT:
			# With nothing typed the arrows give the keys back to the character.
			if _text.is_empty():
				close()
				arrow_closed.emit(key.keycode)
			elif key.keycode == KEY_LEFT:
				_caret = maxi(_caret - 1, 0)
			else:
				_caret = mini(_caret + 1, _text.length())
		KEY_HOME:
			_caret = 0
		KEY_END:
			_caret = _text.length()
		KEY_UP:
			_browse_history(-1)
		KEY_DOWN:
			_browse_history(1)
		KEY_TAB:
			# Tab cycles All → Buddy → Group → Party → Whisper, skipping the ones not available (ui.md 46).
			for step: int in range(1, TARGET_COUNT + 1):
				var candidate: int = (target + step) % TARGET_COUNT
				if is_target_enabled.call(candidate):
					target = candidate
					target_changed.emit(target)
					break
		_:
			if key.keycode == KEY_V and key.is_command_or_control_pressed():
				_insert(DisplayServer.clipboard_get().replace("\r", "").replace("\n", " "))
			elif key.unicode >= 32 and not key.is_command_or_control_pressed():
				_insert(char(key.unicode))
	_blink_ms = 0.0
	queue_redraw()


## Inserts [param typed] at the caret, keeping only what can be typed ([TextFilter]).
func _insert(typed: String) -> void:
	typed = TextFilter.keep_typable(typed)
	var room: int = MAX_LENGTH - _text.length()
	if room <= 0:
		return
	typed = typed.left(room)
	_text = _text.insert(_caret, typed)
	_caret += typed.length()


func _browse_history(step: int) -> void:
	if _history.is_empty():
		return
	_history_index = clampi(_history_index + step, 0, _history.size())
	_text = _history[_history_index] if _history_index < _history.size() else ""
	_caret = _text.length()


## Sends the line if the client's checks let it (decomp/spec/social.md "Sending map chat"); a refused or too-early
## line stays in the box.
## Enter in the order of CUIChat__OnEnter_q: the box empties, trailing spaces go, a slash line skips the checks, a
## normal line goes through the throttle (refused: a notice; remembered only on a pass), then the 200 ms All-target
## gap, which alone puts the text back. During the throttle's lockout a normal line is dropped silently.
func _submit() -> void:
	var now: int = Time.get_ticks_msec()
	var line: String = _text.rstrip(" \t\r\n")
	_text = ""
	_caret = 0
	_scroll = 0.0
	if line.is_empty():
		close()
		return
	if line.begins_with("/"):
		# Slash commands (decomp/spec/social.md): the chat-target ones switch the target; the rest go to the field
		# (unknown ones are swallowed for non-admins).
		_remember(line)
		var command: String = line.to_lower()
		if TARGET_COMMANDS.has(command):
			select_target(TARGET_COMMANDS[command])
		else:
			command_entered.emit(line)
		return
	if now < _locked_until_ms:
		# The throttle drops a line silently during its lockout.
		close()
		return
	if not _throttle_allows(line, now):
		_locked_until_ms = now + LOCKOUT_MS
		close()
		notice_wanted.emit(TOO_MUCH_CHATTING)
		return
	_remember(line)
	if now - _last_send_ms < SEND_GAP_MS:
		_text = line
		_caret = line.length()
		return
	# Buddy and group chat need those systems (not built yet); party lines go out through the party.
	if target != 0:
		_last_send_ms = now
		group_submitted.emit(target, line)
		return
	_last_send_ms = now
	# The box stays open for the next line (live).
	submitted.emit(line)


## Adds [param line] to the history unless it repeats the newest entry.
func _remember(line: String) -> void:
	if _history.is_empty() or _history[-1] != line:
		_history.append(line)
		if _history.size() > HISTORY_SIZE:
			_history.remove_at(0)


## The throttle (ChatThrottle__Check_q): refuses a 4th identical line in a row, or a 4th line within the window of
## the line 3 passes back. On a pass it remembers the line; the identical-line list (only it) clears every 30 s. The
## 4000 ms window of maps with more than 80 users isn't used: other users aren't counted yet.
func _throttle_allows(line: String, now: int) -> bool:
	var repeated: bool = _identical.size() >= THROTTLE_LINES - 1
	for previous: String in _identical:
		repeated = repeated and previous == line
	var crowded: bool = _pass_times.size() >= THROTTLE_LINES - 1 \
			and now - _pass_times[_pass_times.size() - (THROTTLE_LINES - 1)] < THROTTLE_WINDOW_MS
	if repeated or crowded:
		return false
	if now - _identical_since_ms >= THROTTLE_RESET_MS:
		_identical.clear()
		_identical_since_ms = now
	if not _identical.is_empty() and _identical[-1] != line:
		_identical.clear()
	_identical.append(line)
	if _identical.size() > THROTTLE_LINES - 1:
		_identical.remove_at(0)
	_pass_times.append(now)
	if _pass_times.size() > THROTTLE_LINES - 1:
		_pass_times.remove_at(0)
	return true


## The pen position after the first [param count] characters.
func _measure(count: int) -> float:
	var width: float = 0.0
	for index: int in count:
		width += _get_advance(_text.unicode_at(index))
	return width


func _get_advance(code: int) -> float:
	return _font.get_char_size(code, FONT_SIZE).x + _get_overhang(code)


## How far the glyph reaches left of its pen (its negative left bearing), 0 for most.
func _get_overhang(code: int) -> float:
	var file := _font as FontFile
	if file == null:
		return 0.0
	return maxf(-file.get_glyph_offset(0, Vector2i(FONT_SIZE, 0), code).x, 0.0)


func _draw() -> void:
	var caret_x: float = _measure(_caret)
	# Keep the caret in view.
	if caret_x - _scroll > size.x - 1.0:
		_scroll = caret_x - (size.x - 1.0)
	elif caret_x < _scroll:
		_scroll = caret_x
	var ascent: float = _font.get_ascent(FONT_SIZE)
	var pen: float = -_scroll
	for index: int in _text.length():
		var code: int = _text.unicode_at(index)
		draw_char(_font, Vector2(pen + _get_overhang(code), ascent), char(code), FONT_SIZE, TEXT_COLOR)
		pen += _get_advance(code)
	if typing and int(_blink_ms / CARET_BLINK_MS) % 2 == 0:
		draw_rect(Rect2(caret_x - _scroll, 0.0, 1.0, ascent), TEXT_COLOR)
