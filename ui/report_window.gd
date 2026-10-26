## The Report window (decomp/spec/social.md "Report"; UI/Report.img), on its scene (res://ui/<client>/ReportWindow.tscn,
## made by [method build_extras]): the 427 × 337 backgrnd (title, mascot, notice panel, label cells and details box
## baked in), the daily count (SP 2371, Arial 13 white, regular live; blank until the server sent a limit), the
## false-report notice, the Reason / Character Name / Details labels (fType 280), the reason combo (9 rows, the
## Options combo), the character combo (editable for chat reasons; gray and empty while no reason is chosen), the
## 4-row details box (Arial 11, live) and the reason's description (#24476B, centered). REPORT (OK) and
## Basic.img/BtClose (Cancel); Enter = OK outside the details box, Esc = Cancel. The checks run on OK in the spec's
## order; then the window closes and [signal submitted] goes out ([ReportClient] does the closed / yourself checks
## and the request). Checked pixel-exact against the live captures 2026-10-25 17-46-44 and 17-47-16.
class_name ReportWindow
extends Control

## OK passed the window's checks: [param reason] is the code, [param target] the plain name.
signal submitted(reason: int, target: String, details: String)
## A check's notice.
signal notice_wanted(text: String)
signal closed

const UI_NAME: String = "ReportWindow"
const ART_UI: String = "Report"
const BASIC_UI: String = "Basic"
const COMBO_HEIGHT: float = 17.0
const REPORT_SHIFT := Vector2(-2, 0)
## The character list's rows before it scrolls (the reason list's height).
const CHARACTER_ROWS: int = 9
## The typed name's edit in the character combo, placing its text where the live capture 2026-10-25 17-47-16 shows it.
const TYPED_AT := Vector2(8, 1)
## Combo index → reason code (social.md "Report" 2).
const CODES: Array[int] = [0, 1, 13, 8, 14, 5, 15, 7, 9]
## Each row's description line (SP 2341-2348; the default row has none).
const DESCRIPTIONS: Array[String] = [
	"",
	"Offensive or vulgar language",
	"Targeted abusive or disruptive behavior",
	"Sharing identifiable information about any player",
	"Repeated or excessive chat messages",
	"Exchange of goods or services for real money",
	"Use of name that violates naming guidelines",
	"Impersonating Nexon staff",
	"Suspected use of third-party program",
]
## Reasons that send no chat records and list the map's users instead.
const MAP_REASONS: Array[int] = [9, 13]
## The reason that also lists recently left users.
const RECENT_REASON: int = 9
const STRINGS: Dictionary[String, String] = {
	"SID_CLAIM_MSG_FALSEREPORT_TITLE": "False reports will result in penalties",
	"SID_CLAIM_MSG_FALSEREPORT_BODY": "The reporter may also be penalized if his or her conversations reveal misconduct.",
	"SID_CLAIM_REASON": "Reason",
	"SID_CLAIM_CHARACTER_NAME": "Character Name",
	"SID_CLAIM_DETAILS": "Details",
}
## SP 2371 (used / limit).
const DAILY_COUNT: String = "Daily Report Count: %d/%d"
## SP 2351.
const MOVED_ROW: String = "%s (moved %d min before)"
const NO_REASON: String = "Select the reason for the report."
const NO_CHARACTER: String = "Select the character to report."
const NO_DETAILS: String = "Please enter the reason for reporting."
## SP 2366: a pre-filled name the reason doesn't allow.
const NOT_REPORTABLE: String = "That character cannot be reported at this time."
## fType 280 (Arial 12 white) for the labels; the other boxes Arial 12 in their fontColor.
const LABEL_TYPE: int = 280
const TEXT_SIZE: int = 12
const DETAILS_SIZE: int = 11
## The details box's 11 px rows (mledit height).
const DETAILS_ROW: int = 11
const DETAILS_ROWS: int = 4
const TEXT_NODES: Array[String] = [
	"DailyReportCount",
	"FalseReportNoticeTitle",
	"FalseReportNoticeBody",
	"Reason",
	"CharacterName",
	"Details",
	"ReasonDetails",
]

## The senders of the attached chat records (oldest first, without yourself), the map's users, and the recently left
## users ([name, left at ms], newest first).
var chat_senders: Array[String] = []
var map_users: Array[String] = []
var recent_users: Array = []
## A name given by the entry point (the user menu's Claim), "" for none.
var prefilled: String = ""
## The clock the recently-left minutes count on (ms).
var get_now: Callable = func() -> int:
	return Time.get_ticks_msec()
## The plain names behind the character rows.
var _row_names: Array[String] = []
var _all_rows: Array[String] = []
var _all_names: Array[String] = []
## The details as last accepted (to undo a change past the rows).
var _details_text: String = ""


## A new window (from its scene when saved).
static func create() -> ReportWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as ReportWindow
	var window := ReportWindow.new()
	window.name = UI_NAME
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene).
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(ART_UI)
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back: TextureRect = UiSceneBuilder.make_canvas(layout, "backgrnd")
	back.name = "Back"
	add_child(back)
	size = back.size
	for text_name: String in TEXT_NODES:
		add_child(_make_text(layout, "staticText:" + text_name, text_name))
	for combo_name: String in ["Reason", "CharacterList"]:
		var path: String = "combo:" + combo_name
		var combo := OptionsComboBox.new()
		combo.name = combo_name
		var lt := Vector2(layout.get_vector(path + "/lt"))
		combo.position = lt
		combo.size = Vector2(float(layout.get_vector(path + "/rb").x) - lt.x, COMBO_HEIGHT)
		combo.text_at = Vector2(
			float(layout.get_value(path + "/textLeft", 8)),
			float(layout.get_value(path + "/textTop", 2)),
		)
		combo.font_size = 11
		var items := PackedStringArray()
		var row: int = 0
		while layout.values.has("%s/contents/%s/%d/string" % [path, combo_name, row]):
			items.append(str(layout.get_value("%s/contents/%s/%d/string" % [path, combo_name, row])))
			row += 1
		combo.items = items if combo_name == "Reason" else PackedStringArray()
		combo.disabled = combo_name != "Reason"
		# A full map's names scroll (CW's list runs off the screen; the user's call).
		combo.max_rows = CHARACTER_ROWS if combo_name == "CharacterList" else 0
		add_child(combo)
	# The character combo's typed name (chat reasons), over its text.
	var typed := LineEdit.new()
	typed.name = "Typed"
	var character: OptionsComboBox = get_node(^"CharacterList")
	typed.position = character.position + TYPED_AT
	typed.size = Vector2(character.size.x - OptionsComboBox.ARROW - character.text_at.x, COMBO_HEIGHT)
	_style_edit(typed, 11)
	typed.visible = false
	add_child(typed)
	var details := TextEdit.new()
	details.name = "Details"
	var details_lt := Vector2(layout.get_vector("mledit:ReasonText/lt"))
	details.position = details_lt
	details.size = Vector2(layout.get_vector("mledit:ReasonText/rb")) - details_lt
	add_child(details)
	_style_details(details)
	# The wrapped rows, drawn over the edit (its own text is transparent: a TextEdit's 11 px rows would clip the
	# glyphs' tops); made again on every change. Live 2026-10-25 17-47-16 matches them at the mledit's lt.
	var rows := Control.new()
	rows.name = "DetailsRows"
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.position = details_lt
	add_child(rows)
	var report: TextureButton = UiSceneBuilder.make_button(layout, "button:Report")
	report.name = "Report"
	# Live it stands 2 px left of BtPos (354, 310): the 2026-10-25 17-46-44 capture matches exactly at (352, 310).
	report.position = Vector2(layout.get_vector("BtPos")) + REPORT_SHIFT
	add_child(report)
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, "BtClose")
		close.name = "Close"
		close.position = Vector2(layout.get_vector("vector:CloseButton"))
		add_child(close)


func _make_text(layout: UiLayoutData, path: String, text_name: String) -> UiStaticText:
	var text := UiStaticText.new()
	text.name = "Text" + text_name
	var lt := Vector2(layout.get_vector(path + "/lt"))
	text.position = lt
	text.size = Vector2(layout.get_vector(path + "/rb")) - lt
	# The daily count's fontStyle "b" isn't applied live (the capture's count is regular Arial 13).
	var bold: bool = false
	var font_size: int = int(layout.get_value(path + "/fontHeight", TEXT_SIZE))
	text.font = Assets.ui_font(font_size, bold)
	text.font_size = font_size
	var argb: String = str(
		layout.get_value(
			path + "/fontColor",
			("FFFFFFFF"
				if int(layout.get_value(path + "/fType", 0)) == LABEL_TYPE
				else "FF000000"),
		)
	)
	text.color = Color.from_string(argb.substr(2) + argb.substr(0, 2), Color.BLACK)
	text.align_horizontal = int(layout.get_value(path + "/alignHorizontal", 0))
	text.align_vertical = int(layout.get_value(path + "/alignVertical", 0))
	text.line_margin = int(layout.get_value(path + "/lineMargin", 0))
	text.text = STRINGS.get(str(layout.get_value(path + "/SID", "")), "")
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return text


## A flat black Arial edit with no box of its own (the art draws it).
static func _style_edit(edit: LineEdit, font_size: int) -> void:
	edit.flat = true
	edit.add_theme_font_override(&"font", Assets.ui_font(font_size))
	edit.add_theme_font_size_override(&"font_size", font_size)
	edit.add_theme_color_override(&"font_color", Color.BLACK)
	edit.add_theme_color_override(&"caret_color", Color.BLACK)
	var empty := StyleBoxEmpty.new()
	for style: StringName in [&"normal", &"focus", &"read_only"]:
		edit.add_theme_stylebox_override(style, empty)
	edit.notification(Control.NOTIFICATION_THEME_CHANGED)


## The details box's edit: wrapped at its 274 px width in Arial 11 (live) at 11 px rows; its text is transparent
## (the rows are [method _show_details]'s) and only its caret shows.
static func _style_details(details: TextEdit) -> void:
	details.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	details.scroll_fit_content_height = false
	details.add_theme_font_override(&"font", Assets.ui_font(DETAILS_SIZE))
	details.add_theme_font_size_override(&"font_size", DETAILS_SIZE)
	details.add_theme_color_override(&"font_color", Color.TRANSPARENT)
	details.add_theme_color_override(&"font_selected_color", Color.TRANSPARENT)
	details.add_theme_color_override(&"caret_color", Color.BLACK)
	var font: Font = Assets.ui_font(DETAILS_SIZE)
	var height: int = int(font.get_height(DETAILS_SIZE)) if font != null else DETAILS_ROW
	details.add_theme_constant_override(&"line_spacing", DETAILS_ROW - height)
	var empty := StyleBoxEmpty.new()
	for style: StringName in [&"normal", &"focus", &"read_only"]:
		details.add_theme_stylebox_override(style, empty)


func _ready() -> void:
	var typed: LineEdit = get_node(^"Typed")
	_style_edit(typed, 11)
	# A LineEdit saves taller than set (the default theme's height): back to the combo's.
	typed.size = Vector2(typed.size.x, COMBO_HEIGHT)
	var details: TextEdit = get_node(^"Details")
	_style_details(details)
	details.text_changed.connect(_on_details_changed)
	_show_details()
	(get_node(^"Reason") as OptionsComboBox).selected.connect(_on_reason)
	(get_node(^"CharacterList") as OptionsComboBox).selected.connect(_on_character)
	(get_node(^"Typed") as LineEdit).text_changed.connect(_on_typed)
	(get_node(^"Report") as TextureButton).pressed.connect(_confirm)
	(get_node(^"Close") as TextureButton).pressed.connect(_cancel)
	(get_node(^"TextReasonDetails") as UiStaticText).text = ""


## The box holds at most 4 wrapped rows (maxRow): a change past them is undone.
func _on_details_changed() -> void:
	var details: TextEdit = get_node(^"Details")
	if _count_rows(details) > DETAILS_ROWS:
		var caret: int = details.get_caret_column()
		details.text = _details_text
		details.set_caret_column(mini(caret, details.get_line(details.get_caret_line()).length()))
	_details_text = details.text
	_show_details()


static func _count_rows(details: TextEdit) -> int:
	var rows: int = 0
	for line: int in details.get_line_count():
		rows += details.get_line_wrap_count(line) + 1
	return rows


## Draws the edit's wrapped rows as text nodes, one per 11 px row.
func _show_details() -> void:
	var details: TextEdit = get_node(^"Details")
	var holder: Control = get_node(^"DetailsRows")
	UiNodeCanvas.clear(holder)
	var font: Font = Assets.ui_font(DETAILS_SIZE)
	if font == null:
		return
	var row: int = 0
	for line: int in details.get_line_count():
		for part: String in details.get_line_wrapped_text(line):
			if row >= DETAILS_ROWS:
				return
			# Each row is kept to its 11 px.
			var clip := Control.new()
			clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			clip.clip_contents = true
			clip.position = Vector2(0, DETAILS_ROW * row)
			clip.size = Vector2(details.size.x, DETAILS_ROW)
			var shown := UiText.new()
			shown.font = font
			shown.font_size = DETAILS_SIZE
			shown.color = Color.BLACK
			shown.text = part
			clip.add_child(shown)
			holder.add_child(clip)
			row += 1


## Shows the daily count once the server sent it ([param limit] < 0: not yet, left blank).
func set_count(used: int, limit: int) -> void:
	(get_node(^"TextDailyReportCount") as UiStaticText).text = "" if limit < 0 else DAILY_COUNT % [used, limit]


func get_reason() -> int:
	return CODES[(get_node(^"Reason") as OptionsComboBox).index]


func get_details() -> String:
	return (get_node(^"Details") as TextEdit).text


## The character rows the reason gives (social.md "Report" 3), rebuilt on every reason change.
func _on_reason(index: int) -> void:
	var code: int = CODES[index]
	(get_node(^"TextReasonDetails") as UiStaticText).text = DESCRIPTIONS[index]
	var rows: Array[String] = []
	var names: Array[String] = []
	if code != 0:
		var candidates: Array[String] = map_users.duplicate() if code in MAP_REASONS else chat_senders.duplicate()
		if code in MAP_REASONS:
			candidates.sort_custom(
				func(a: String, b: String) -> bool:
					return a.to_utf8_buffer().hex_encode() < b.to_utf8_buffer().hex_encode(),
			)
		for candidate: String in candidates:
			if prefilled.is_empty() or candidate == prefilled:
				rows.append(candidate)
				names.append(candidate)
		if code == RECENT_REASON:
			for entry: Array in recent_users:
				if prefilled.is_empty() or str(entry[0]) == prefilled:
					@warning_ignore("integer_division")
					rows.append(MOVED_ROW % [str(entry[0]), (int(get_now.call()) - int(entry[1])) / 60000])
					names.append(str(entry[0]))
		if not prefilled.is_empty() and names.is_empty():
			notice_wanted.emit(NOT_REPORTABLE)
	_all_rows = rows
	_all_names = names
	_show_rows(rows, names)
	var editable: bool = code != 0 and code not in MAP_REASONS
	var typed: LineEdit = get_node(^"Typed")
	typed.visible = editable
	typed.text = names[0] if not prefilled.is_empty() and not names.is_empty() else ""
	var character: OptionsComboBox = get_node(^"CharacterList")
	character.disabled = code == 0
	character.index = 0 if not prefilled.is_empty() and not names.is_empty() else -1
	character.refresh()
	if editable:
		(get_node(^"CharacterList/Text") as Control).visible = false


func _show_rows(rows: Array[String], names: Array[String]) -> void:
	_row_names = names
	var character: OptionsComboBox = get_node(^"CharacterList")
	character.items = PackedStringArray(rows)


func _on_character(index: int) -> void:
	var typed: LineEdit = get_node(^"Typed")
	if index >= 0 and index < _row_names.size():
		typed.text = _row_names[index]
		typed.caret_column = typed.text.length()


## Typing reopens the dropdown on every change with the rows that contain the text (case-sensitive), the selection
## back on the first row; focus stays in the box (social.md "Report" 3).
func _on_typed(text: String) -> void:
	var rows: Array[String] = []
	var names: Array[String] = []
	for index: int in _all_names.size():
		if text in _all_rows[index]:
			rows.append(_all_rows[index])
			names.append(_all_names[index])
	_show_rows(rows, names)
	var character: OptionsComboBox = get_node(^"CharacterList")
	character.index = 0
	character.refresh()
	if character.is_list_open():
		character.close_list()
	if not rows.is_empty():
		character.open_list(false)


## The chosen character's plain name ("" when none, or a typed name matching no row).
func get_target() -> String:
	var typed: LineEdit = get_node(^"Typed")
	if typed.visible:
		for row_name: String in _all_names:
			if row_name == typed.text:
				return row_name
		return ""
	var index: int = (get_node(^"CharacterList") as OptionsComboBox).index
	return _row_names[index] if index >= 0 and index < _row_names.size() else ""


## OK: the reason, the character, the details (social.md "Report" 4), then the window closes and asks to send.
func _confirm() -> void:
	if get_reason() == 0:
		notice_wanted.emit(NO_REASON)
		return
	var target: String = get_target()
	if target.is_empty():
		notice_wanted.emit(NO_CHARACTER)
		return
	if get_details().rstrip(" \t\r\n").is_empty():
		notice_wanted.emit(NO_DETAILS)
		return
	var reason: int = get_reason()
	var details: String = get_details()
	queue_free()
	closed.emit()
	submitted.emit(reason, target, details)


func _cancel() -> void:
	queue_free()
	closed.emit()


## Enter = OK (not inside the details box), Esc = Cancel; only while this is the topmost modal.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not is_visible_in_tree():
		return
	var blocker: Node = get_parent()
	var host: Node = blocker.get_parent() if blocker != null else null
	if host != null and blocker.get_index() != host.get_child_count() - 1:
		return
	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_cancel()
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER] and not (get_node(^"Details") as TextEdit).has_focus():
		get_viewport().set_input_as_handled()
		_confirm()
