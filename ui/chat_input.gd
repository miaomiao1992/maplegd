## The chat input on the status bar's strip (decomp/spec/ui.md 44-47, decomp/spec/social.md "Chat"): Enter opens it,
## Enter sends the line and closes it (an empty line just closes it), Esc closes it. It holds at most
## [constant MAX_LENGTH] characters and keeps the last [constant HISTORY_SIZE] lines for Up / Down. Sending follows
## the client's checks: lines less than [constant SEND_GAP_MS] apart stay in the box, and the throttle refuses a 4th
## identical line in a row or a 4th line within [constant THROTTLE_WINDOW_MS], then locks sending for
## [constant LOCKOUT_MS].
## Measured on a live CW screenshot: GDI Arial 11 black from "chatedit_lt"; unlike the log and balloons, a glyph
## that reaches left of its pen (a negative A width, like "t") is drawn from the pen and advances that much
## further; the caret is 1 px wide, as tall as the font's ascent, at the pen. Assumed: Enter closing the box after
## a send, Esc keeping the text, the caret's 500 ms blink, scrolling to keep the caret in view, and the refusal
## shown as a system line in the log.
class_name ChatInput
extends Control

## A line passed the checks: the field sends it as map chat.
signal submitted(text: String)
## The box opened or closed.
signal typing_changed(typing: bool)

const MAX_LENGTH: int = 70
const HISTORY_SIZE: int = 8
const SEND_GAP_MS: int = 200
const THROTTLE_LINES: int = 4
const THROTTLE_WINDOW_MS: int = 2000
const LOCKOUT_MS: int = 2800
const THROTTLE_RESET_MS: int = 30000
## StringPool 1337 (the line break joined with a space for the log).
const TOO_MUCH_CHATTING: String = "Too much chatting can disrupt other players' ability to play the game."
const FONT_SIZE: int = 11
const TEXT_COLOR := Color.BLACK
const CARET_BLINK_MS: int = 500

var typing: bool = false
## The log refusals go to.
var chat_log: ChatLog

var _text: String = ""
var _caret: int = 0
var _scroll: float = 0.0
var _font: Font
var _blink_ms: float = 0.0
## Sent lines, newest last, and where Up / Down is in them (its size when on the line being typed).
var _history: PackedStringArray = PackedStringArray()
var _history_index: int = 0
var _last_send_ms: int = -SEND_GAP_MS
## The throttle's recent lines: [time ms, text], oldest first.
var _recent: Array[Array] = []
var _recent_since_ms: int = 0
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


## Closes the box, keeping what was typed.
func close() -> void:
	if not typing:
		return
	typing = false
	visible = false
	typing_changed.emit(false)


func _process(delta: float) -> void:
	if typing:
		_blink_ms += delta * 1000.0
		queue_redraw()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not _is_shown():
		return
	if not typing:
		if not key.echo and _is_enter(key):
			open()
			get_viewport().set_input_as_handled()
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
		KEY_LEFT:
			_caret = maxi(_caret - 1, 0)
		KEY_RIGHT:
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
			# Tab cycles the chat targets that are available (decomp/spec/ui.md 46); only All is, so far.
			pass
		_:
			if key.keycode == KEY_V and key.is_command_or_control_pressed():
				_insert(DisplayServer.clipboard_get().replace("\r", "").replace("\n", " "))
			elif key.unicode >= 32 and not key.is_command_or_control_pressed():
				_insert(char(key.unicode))
	_blink_ms = 0.0
	queue_redraw()


func _insert(typed: String) -> void:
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
func _submit() -> void:
	if _text.strip_edges().is_empty():
		_text = ""
		_caret = 0
		close()
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_send_ms < SEND_GAP_MS or now < _locked_until_ms:
		return
	var line: String = _text
	_remember(line)
	if line.begins_with("/"):
		# Slash commands (decomp/spec/social.md): the chat-target ones only pick All, the only target so far; the
		# others need systems the clone doesn't have, and unknown ones are swallowed for non-admins.
		_clear_and_close()
		return
	if not _throttle_allows(line, now):
		_locked_until_ms = now + LOCKOUT_MS
		if chat_log != null:
			chat_log.add_line(TOO_MUCH_CHATTING, ChatLog.SYSTEM)
		return
	_last_send_ms = now
	_clear_and_close()
	submitted.emit(line)


func _clear_and_close() -> void:
	_text = ""
	_caret = 0
	_scroll = 0.0
	close()


## Adds [param line] to the history unless it repeats the newest entry.
func _remember(line: String) -> void:
	if _history.is_empty() or _history[-1] != line:
		_history.append(line)
		if _history.size() > HISTORY_SIZE:
			_history.remove_at(0)


## The throttle (ChatThrottle__Check_q): refuses a 4th identical line in a row, or a 4th line within the window of
## the line 4 back. Its history clears every 30 s. The 4000 ms window of maps with more than 80 users isn't used:
## other users aren't counted yet.
func _throttle_allows(line: String, now: int) -> bool:
	if now - _recent_since_ms >= THROTTLE_RESET_MS:
		_recent.clear()
		_recent_since_ms = now
	var count: int = _recent.size()
	if count >= THROTTLE_LINES - 1:
		var repeated: bool = true
		for index: int in range(count - (THROTTLE_LINES - 1), count):
			if _recent[index][1] != line:
				repeated = false
		var oldest: int = _recent[count - (THROTTLE_LINES - 1)][0]
		if repeated or now - oldest < THROTTLE_WINDOW_MS:
			return false
	_recent.append([now, line])
	if _recent.size() > THROTTLE_LINES:
		_recent.pop_front()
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
