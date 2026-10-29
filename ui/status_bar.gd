## The status bar at the bottom of the screen (decomp/spec/ui.md "Status bar"; UI/StatusBar.img), on its scene
## (res://ui/<client>/StatusBar.tscn): the image's pieces plus the nodes [method build_extras] adds (the gauges' backs
## and numbers, the level, name and job, the alerts, the chat log, line and input, the submenus), all editable there.
## This script fills them in: the level, name and job, the HP / MP / EXP gauges with their numbers, the low HP / MP
## warnings and the AP / SP alerts, the chat strip with the chat log, and reports button clicks. The text refreshes
## every 200 ms; HP and MP slide to a new value over 240 ms.
class_name StatusBar
extends Control

## An item megaphone row of the chat log was pressed ([ChatLogView]).
signal item_link_clicked(link: Dictionary)
## A chat line's sender was right-clicked (at the window pixel [param at]), or a megaphone's whisper badge clicked.
signal sender_menu_wanted(sender: String, at: Vector2)
signal badge_whisper_wanted(sender: String)

## A button was clicked: its name without the "button:" prefix ("Equip", "Inven", "Stat" …).
signal button_clicked(button_name: String)

const UI_NAME: String = "StatusBar"
const SIZE := Vector2i(808, 73)
## The bar's frame: "backgrnd" (800 wide) only at 800 × 600, "backgrnd2" (808 wide) at every other resolution.
const SMALL_BACKGROUND: String = "backgrnd"
const WIDE_BACKGROUND: String = "backgrnd2"
const SMALL_WIDTH: int = 800
const REDRAW_MS: float = 200.0
const GAUGE_SLIDE_MS: float = 240.0
## Gauges: the gauge layer, the number's position and the suffix of their added nodes ("gauge/BackHp" — the
## "gaugeBack" stretched over the layer, drawn first — and "gauge/NumberHp").
const GAUGES: Dictionary = {
	"hp": ["gauge/layer:gaugeHp", "gauge/vector:posNumberHp", "Hp"],
	"mp": ["gauge/layer:gaugeMp", "gauge/vector:posNumberMp", "Mp"],
	"exp": ["gauge/layer:gaugeExp", "gauge/vector:posNumberExp", "Exp"],
}
const GAUGE_BACK: String = "gauge/canvas:gaugeBack"
const NUMBER_FONT: String = "gauge/number"
## Level digits: UI/Basic.img's "LevelNo".
const BASIC_UI: String = "Basic"
const LEVEL_FONT: String = "LevelNo"
const LEVEL_SPACING: int = 1
## Pieces hidden until used: the gauges this bar doesn't fill, the alerts, the submenus, the buttons that only show
## in some states (Controller with a gamepad, QuickSlotD with the quick slot out) and the chat's own pieces the log
## window draws or that aren't used yet (the edit box until typing starts, the target list, the resize strip and the
## strip's scroll bar; live CW screenshots show the log with Basic's "VScr4" and no resize strip).
const HIDDEN: Array[String] = [
	"gauge/layer:gaugeBarrier",
	"gauge/layer:gaugeEx",
	GAUGE_BACK,
	"alertHP",
	"alertMP",
	"alertNewMail",
	"alertAPSP",
	"lvNumber",
	"submenu",
	"button:Controller",
	"button:QuickSlotD",
	"chat/canvas:chatbackgrnd1",
	"chat/canvas:resize",
	"chat/canvas:chatedit",
	"chat/targetSelect",
	"chat/VScr",
]
## Pieces the image lists before the gauges but that draw over them: the gauges' shading ("layer:gaugeCover") and
## the low HP / MP warnings (assumed: the cover's shading only shows on top, as on live CW screenshots).
const OVER_GAUGES: Array[String] = ["layer:gaugeCover", "alertHP", "alertMP"]
## The chat strip collapsed (live CW screenshots): the gray line ("chatbackgrnd2") with the newest log line and the
## Prev / Next buttons on "scrollbg", and ChatLogMax. Expanded: the log window above, the white strip of
## "backgrnd1" with the chat target, and ChatLogMin.
const CHAT_COLLAPSED: Array[String] = [
	"chat/canvas:chatbackgrnd2",
	"chat/canvas:scrollbg",
	"chat/button:ChatPrev",
	"chat/button:ChatNext",
	"button:ChatLogMax",
]
const CHAT_EXPANDED: Array[String] = ["chat/button:ChatTargetSelect", "button:ChatLogMin"]
const CHAT_BACKGROUND: String = "chat/canvas:chatbackgrnd1"
## The collapsed line: GDI Arial 14 from "chat/vector:chatlog_lt", cut at "chat/vector:chatlog_rb" (its top and
## left measured on live CW screenshots; the cut is assumed), in its type's text color with no background or time.
const CHAT_LINE_FROM: String = "chat/vector:chatlog_lt"
const CHAT_LINE_TO: String = "chat/vector:chatlog_rb"
## The chat input's box (shown while typing) and its text area, which clips the text at "chatedit_rb" (a live
## screenshot cuts descenders there).
const CHAT_EDIT: String = "chat/canvas:chatedit"
const CHAT_EDIT_FROM: String = "chat/vector:chatedit_lt"
const CHAT_EDIT_TO: String = "chat/vector:chatedit_rb"
## The expanded log window's left edge and bottom on the bar: x + 4 (ui-drawing.md "Chat log resize"); its bottom
## on the bar's top border row, so its background darkens the bar's light top rows (live 2026-10-20 23-15-27; the
## spec's "+ 6" counts from CW's bar origin).
const CHAT_LOG_LEFT: int = 4
const CHAT_LOG_BOTTOM: int = 7
## Digit glyphs have no spacing of their own; one pixel between them is assumed.
const NUMBER_SPACING: int = 1
## The EXP text falls back to the bare percent when it would reach past this x (the EXP gauge's right edge).
const EXP_TEXT_RIGHT: int = 561
## Hovering the EXP gauge (between these vectors) shows "EXP: %s / %s" (decomp/spec/ui.md 35): the EXP shown and
## the next level's need, comma-grouped like the gauge text (assumed), in the one-line box at the cursor (assumed).
const EXP_HOVER_LT: String = "gauge/vector:ExpGaugeLeftTop"
const EXP_HOVER_RB: String = "gauge/vector:ExpGaugeRightBottom"
const EXP_TIP: String = "EXP: %s / %s"
## The low HP / MP warning fires below the HP / MP Warning option × this percent of the maximum (option 0: never;
## ui-windows.md 73b).
const WARNING_STEP_PERCENT: int = 5
## Name and job are cut at these widths (decomp/spec/ui.md 35), in GDI Arial 12, #EFEFEF (measured on live CW
## screenshots).
const NAME_WIDTH: int = 125
const JOB_WIDTH: int = 124
const TEXT_SIZE: int = 12
const TEXT_COLOR := Color8(239, 239, 239)
## Name and job are outlined in this color (solid on live CW screenshots, whatever the background).
const TEXT_OUTLINE := Color8(56, 62, 69)
## The chat target shown on its button while the chat is expanded (decomp/spec/ui.md 46: All first): Arial 12
## white, centered across the button (rounded down) and 2 px below its top (live CW screenshots).
const CHAT_TARGET: String = "All"
## The button's label by target: All, Buddy (SP 5961 "Friend"), Group (the group's name; none yet), Party.
const TARGET_LABELS: Array[String] = ["All", "Friend", "Group", "Party"]
const CHAT_TARGET_BUTTON: String = "chat/button:ChatTargetSelect"
const CHAT_TARGET_TOP: int = 2
## The new-mail alert and its unread count (decomp/spec/ui.md 37; ui-drawing.md "Status bar"): the count is in the
## gauges' digit font ("gauge/number", 1 px apart), centered (rounded down) on "vector:posRemainMailCount" from the
## alert's top-left, the glyph tops at the vector's y.
const MAIL_ALERT: String = "alertNewMail"
const MAIL_COUNT_AT: String = "vector:posRemainMailCount"
## The AP / SP alert sits at the button's top-right corner (its origin is relative to that corner; assumed).
const ALERT_BUTTONS: Dictionary = { "AlertAP": "button:Stat", "AlertSP": "button:Skill" }
## Job names by job id ([constant CharacterStats.JOB_NAMES]; kept for the buddy list).
const JOB_NAMES: Dictionary = CharacterStats.JOB_NAMES
## The nodes [method build_extras] adds.
const LEVEL: NodePath = ^"Level"
const NAME: NodePath = ^"Name"
const JOB: NodePath = ^"Job"
const AP_ALERT: NodePath = ^"AlertAP"
const SP_ALERT: NodePath = ^"AlertSP"
const MAIL_COUNT: NodePath = ^"MailCount"
const CHAT_LOG_VIEW: NodePath = ^"ChatLog"
const CHAT_LINE: NodePath = ^"chat/Line"
const CHAT_INPUT: NodePath = ^"chat/Input"
const CHAT_TARGET_LABEL: NodePath = ^"chat/button_ChatTargetSelect/Label"
const SUBMENUS: NodePath = ^"Submenus"

@export var layout: UiLayoutData
var stats: CharacterStats
## EXP to the next level, by level (the client's own table).
var exp_table: ExpTableData
## The log the chat strip shows.
var chat_log: ChatLog:
	set(value):
		if chat_log != null:
			chat_log.changed.disconnect(_on_chat_log_changed)
		chat_log = value
		if chat_log != null:
			chat_log.changed.connect(_on_chat_log_changed)
		(get_node(CHAT_LOG_VIEW) as ChatLogView).chat_log = value
		_on_chat_log_changed()
var chat_expanded: bool = false
## The chat input's opening expanded the log (closing it collapses it again).
var _expanded_by_typing: bool = false
## The added nodes the field and the HUD use (looked up, so they work before the bar enters the tree).
var chat_input: ChatInput:
	get:
		return get_node_or_null(CHAT_INPUT) as ChatInput
var submenu: StatusSubmenu:
	get:
		return get_node_or_null(SUBMENUS) as StatusSubmenu

var _since_refresh_ms: float = REDRAW_MS
## HP and MP at the last redraw (the warning's test), by gauge.
var _redraw_values: Dictionary[String, int] = { }
## Per gauge: [shown ratio from, to, elapsed ms] (EXP doesn't slide).
var _slides: Dictionary = { "hp": [1.0, 1.0, GAUGE_SLIDE_MS], "mp": [1.0, 1.0, GAUGE_SLIDE_MS] }
var _last_hp: int = -1
var _last_mp: int = -1
## Per gauge: the cut of its layer it shows ([method _fill]).
var _cuts: Dictionary[String, AtlasTexture] = { }
## Per gauge: the width (in UI pixels) of the cut last shown; [method _fill] skips an unchanged one.
var _cut_widths: Dictionary[String, float] = { }
## The nodes updated every redraw, looked up once in [method _ready]: per gauge its layer, its full art and its number.
var _gauge_rects: Dictionary[String, TextureRect] = { }
var _gauge_art: Dictionary[String, Texture2D] = { }
var _numbers: Dictionary[String, UiDigitText] = { }
var _level_text: UiDigitText
var _name_text: UiText
var _job_text: UiText
## The log line the collapsed strip shows, −1 for the newest (decomp/spec/ui.md 45).
var _chat_preview: int = -1
## The EXP gauge's hover box, while the cursor is over the gauge.
var _exp_tip: TextToolTip


## A status bar for the current client: its saved scene, else one built from the converted image.
static func create() -> StatusBar:
	var bar := UiSceneBuilder.instantiate(UI_NAME) as StatusBar
	if bar != null:
		return bar
	bar = StatusBar.new()
	bar.layout = Assets.ui_layout(UI_NAME)
	if bar.layout != null:
		UiSceneBuilder.build(bar.layout, bar)
		bar.build_extras()
	return bar


## Adds the nodes the image doesn't have, so the scene holds them, and sets the pieces' starting look (hidden pieces,
## the gauge shading moved over the gauges).
func build_extras() -> void:
	for path: String in HIDDEN:
		var piece: CanvasItem = get_piece(path)
		if piece != null:
			piece.visible = false
	var gauges: CanvasItem = get_piece("gauge")
	for path: String in OVER_GAUGES:
		var over: CanvasItem = get_piece(path)
		if over != null and gauges != null:
			move_child(over, gauges.get_index())
	_build_gauges()
	_build_texts()
	_build_alerts()
	_build_chat()
	var submenu_root: Control = get_piece("submenu") as Control
	if submenu_root != null:
		StatusSubmenu.build_background(layout, submenu_root)
	# Last, so the open submenu takes the keys before the chat input.
	var submenus := StatusSubmenu.new()
	submenus.name = String(SUBMENUS)
	add_child(submenus)


## Each gauge gets its back ("gaugeBack" stretched over the gauge's own rect, drawn first: decomp/spec/ui.md 33;
## live CW shows the bar under its last rows) and its number text.
func _build_gauges() -> void:
	var back: SpriteData = layout.get_canvas(GAUGE_BACK)
	for gauge: String in GAUGES:
		var rect: TextureRect = get_piece(GAUGES[gauge][0]) as TextureRect
		if rect == null:
			continue
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		if back != null:
			var back_rect: TextureRect = UiSceneBuilder.make_canvas(layout, GAUGE_BACK)
			back_rect.name = "Back" + GAUGES[gauge][2]
			back_rect.position = rect.position
			back_rect.size = rect.texture.get_size()
			rect.add_sibling(back_rect)
			rect.get_parent().move_child(back_rect, rect.get_index())
		var number := UiDigitText.new()
		number.name = "Number" + GAUGES[gauge][2]
		number.glyphs = layout.get_set(NUMBER_FONT)
		number.spacing = NUMBER_SPACING
		number.position = Vector2(layout.get_vector(GAUGES[gauge][1]))
		rect.get_parent().add_child(number)


func _build_texts() -> void:
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	var level := UiDigitText.new()
	level.name = String(LEVEL)
	level.glyphs = basic.get_set(LEVEL_FONT) if basic != null else layout.get_set("lvNumber")
	level.spacing = LEVEL_SPACING
	add_child(level)
	var font: Font = Assets.ui_font(TEXT_SIZE)
	for entry: Array in [[NAME, "vector:posName", NAME_WIDTH], [JOB, "vector:posJob", JOB_WIDTH]]:
		var text := UiText.new()
		text.name = String(entry[0])
		text.font = font
		text.font_size = TEXT_SIZE
		text.color = TEXT_COLOR
		text.outline_color = TEXT_OUTLINE
		text.max_width = entry[2]
		text.position = Vector2(layout.get_vector(entry[1]))
		add_child(text)
	var mail_count := UiDigitText.new()
	mail_count.name = String(MAIL_COUNT)
	mail_count.glyphs = layout.get_set(NUMBER_FONT)
	mail_count.spacing = NUMBER_SPACING
	mail_count.visible = false
	add_child(mail_count)


## The blinking AP / SP alert, one on Stat and one on Skill (decomp/spec/ui.md 37).
func _build_alerts() -> void:
	for alert_name: String in ALERT_BUTTONS:
		var button: TextureButton = get_piece(ALERT_BUTTONS[alert_name]) as TextureButton
		var alert := UiAnimation.new()
		alert.name = alert_name
		alert.animation = layout.get_animation("alertAPSP")
		alert.visible = false
		if button != null and button.texture_normal != null:
			alert.position = button.position + Vector2(button.texture_normal.get_width(), 0.0)
		add_child(alert)


## The log window (under the whole bar), the collapsed line over the gray strip, the input over the edit box and the
## chat target's label.
func _build_chat() -> void:
	var view := ChatLogView.new()
	view.name = String(CHAT_LOG_VIEW)
	var background: SpriteData = layout.get_canvas(CHAT_BACKGROUND)
	view.background = background.texture if background != null else null
	view.position = Vector2(CHAT_LOG_LEFT, CHAT_LOG_BOTTOM - view.size.y)
	view.visible = false
	view.build()
	add_child(view)
	move_child(view, 0)
	var line := UiText.new()
	line.name = String(CHAT_LINE).get_file()
	line.font = Assets.ui_font(ChatLogView.FONT_SIZE)
	line.font_size = ChatLogView.FONT_SIZE
	var from := Vector2(layout.get_vector(CHAT_LINE_FROM))
	line.position = from
	line.max_width = int(layout.get_vector(CHAT_LINE_TO).x - from.x)
	get_piece(CHAT_COLLAPSED[0]).add_sibling(line)
	var input := ChatInput.new()
	input.name = String(CHAT_INPUT).get_file()
	input.position = Vector2(layout.get_vector(CHAT_EDIT_FROM))
	input.size = Vector2(layout.get_vector(CHAT_EDIT_TO)) - input.position
	get_piece(CHAT_EDIT).add_sibling(input)
	var target: TextureButton = get_piece(CHAT_TARGET_BUTTON) as TextureButton
	var font: Font = Assets.ui_font(TEXT_SIZE)
	if target != null and target.texture_normal != null and font != null:
		var label := UiText.new()
		label.name = String(CHAT_TARGET_LABEL).get_file()
		label.font = font
		label.font_size = TEXT_SIZE
		label.text = CHAT_TARGET
		var width: float = font.get_string_size(CHAT_TARGET, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
		label.position = Vector2(floorf((target.texture_normal.get_width() - width) / 2.0), CHAT_TARGET_TOP)
		target.add_child(label)


func _ready() -> void:
	if layout == null:
		return
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gauge: String in GAUGES:
		_gauge_rects[gauge] = get_piece(GAUGES[gauge][0]) as TextureRect
		var art: SpriteData = layout.get_canvas(GAUGES[gauge][0])
		_gauge_art[gauge] = art.texture if art != null else null
		_numbers[gauge] = get_node_or_null("gauge/Number" + GAUGES[gauge][2]) as UiDigitText
	_level_text = get_node(LEVEL)
	_name_text = get_node(NAME)
	_job_text = get_node(JOB)
	# The new-mail alert draws over the Mailbox button (HUD-10; audit P56-09): the saved scene has it under.
	var alert: Node = get_piece(MAIL_ALERT)
	var mailbox: Node = get_node_or_null(^"button_Mailbox")
	if alert != null and mailbox != null and alert.get_index() < mailbox.get_index():
		move_child(alert, mailbox.get_index())
	# The chat log view's line actions (connected here: the view comes from the saved scene).
	var view := get_node_or_null(CHAT_LOG_VIEW) as ChatLogView
	if view != null:
		view.item_link_clicked.connect(
			func(link: Dictionary) -> void:
				item_link_clicked.emit(link),
		)
		view.sender_menu_wanted.connect(
			func(sender: String, at: Vector2) -> void:
				sender_menu_wanted.emit(sender, view.get_global_transform_with_canvas() * at),
		)
		view.badge_whisper_wanted.connect(
			func(sender: String) -> void:
				badge_whisper_wanted.emit(sender),
		)
	_add_exp_hover()
	update_resolution()
	var actions: Dictionary = {
		"button:ChatLogMax": set_chat_expanded.bind(true),
		"button:ChatLogMin": set_chat_expanded.bind(false),
		"chat/button:ChatPrev": _step_chat_preview.bind(-1),
		"chat/button:ChatNext": _step_chat_preview.bind(1),
	}
	for path: String in actions:
		var button: TextureButton = get_piece(path) as TextureButton
		if button != null:
			button.pressed.connect(actions[path])
	chat_input.typing_changed.connect(_on_typing_changed)
	chat_input.target_changed.connect(_show_target)
	_add_target_menu()
	set_chat_expanded(chat_expanded)
	submenu.setup(self)
	for path: String in layout.buttons:
		var button: TextureButton = get_piece(path) as TextureButton
		if button != null:
			button.pressed.connect(button_clicked.emit.bind(path.trim_prefix("button:")))


## The EXP gauge's hover area (made once): over it the EXP box follows the cursor.
func _add_exp_hover() -> void:
	var gauge := get_node_or_null(^"gauge") as Control
	if gauge == null or gauge.has_node(^"ExpHover"):
		return
	var lt := Vector2(layout.get_vector(EXP_HOVER_LT))
	var rb := Vector2(layout.get_vector(EXP_HOVER_RB))
	var hover := Control.new()
	hover.name = "ExpHover"
	hover.position = lt - gauge.position
	hover.size = rb - lt
	hover.mouse_filter = Control.MOUSE_FILTER_STOP
	gauge.add_child(hover)
	hover.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseMotion:
				_show_exp_tip(),
	)
	hover.mouse_exited.connect(
		func() -> void:
			if is_instance_valid(_exp_tip):
				_exp_tip.visible = false,
	)


## Shows the EXP box at the cursor.
func _show_exp_tip() -> void:
	if stats == null:
		return
	if not is_instance_valid(_exp_tip):
		_exp_tip = TextToolTip.new()
		_exp_tip.top_level = true
		add_child(_exp_tip)
	var needed: int = exp_table.get_exp_to_next(stats.level) if exp_table != null else 0
	var text: String = EXP_TIP % [TextFormat.group_digits(_get_shown_exp()), TextFormat.group_digits(maxi(needed, 0))]
	var cursor: Vector2 = get_global_mouse_position()
	_exp_tip.show_name(text, cursor)
	# The gauge sits at the screen's bottom edge, so the box (20 px under the cursor) went off-screen: it goes above
	# the cursor instead when it doesn't fit (M).
	var bottom: float = get_viewport().get_visible_rect().end.y
	var box_height: float = _exp_tip.size.y * _exp_tip.scale.y
	if _exp_tip.global_position.y + box_height > bottom:
		_exp_tip.global_position.y = floorf(
			cursor.y - box_height - TextToolTip.CURSOR_OFFSET.y * _exp_tip.scale.y / 2.0
		)


## The piece at image path [param path], or null.
func get_piece(path: String) -> CanvasItem:
	return get_node_or_null(UiSceneBuilder.get_node_path(path)) as CanvasItem


## Switches the chat strip between its one-line and log-window states (decomp/spec/ui.md 45).
func set_chat_expanded(expanded: bool) -> void:
	chat_expanded = expanded
	# The log buttons decide from now on.
	if not chat_input.typing:
		_expanded_by_typing = false
	for path: String in CHAT_COLLAPSED:
		var piece: CanvasItem = get_piece(path)
		if piece != null:
			piece.visible = not expanded
	for path: String in CHAT_EXPANDED:
		var piece: CanvasItem = get_piece(path)
		if piece != null:
			piece.visible = expanded
	(get_node(CHAT_LINE) as CanvasItem).visible = not expanded and not chat_input.typing
	(get_node(CHAT_LOG_VIEW) as CanvasItem).visible = expanded
	_show_edit_bar()


## The edit's bordered backdrop ("chatedit") shows only while focused (live; the bar's own white field shows
## otherwise); the input stays clickable while the log is expanded.
func _show_edit_bar() -> void:
	var edit: CanvasItem = get_piece(CHAT_EDIT)
	if edit != null:
		edit.visible = chat_input.typing
	chat_input.shown_unfocused = chat_expanded


## The chat target dropdown, straight above the target button, which opens it; a pick sets the target and its
## label (ui-drawing.md "Chat target dropdown").
func _add_target_menu() -> void:
	var button: TextureButton = get_piece(CHAT_TARGET_BUTTON) as TextureButton
	if button == null:
		return
	var menu := ChatTargetMenu.new()
	menu.name = "TargetMenu"
	menu.layout = layout
	menu.position = button.position - Vector2(0, menu.size.y)
	button.add_sibling(menu)
	button.pressed.connect(
		func() -> void:
			menu.visible = true,
	)
	menu.chosen.connect(
		func(picked: int) -> void:
			chat_input.select_target(picked)
			_show_target(picked),
	)


## Shows target [param target]'s label on the button, centered.
func _show_target(target: int) -> void:
	var label: UiText = get_node_or_null(CHAT_TARGET_LABEL) as UiText
	var button: TextureButton = get_piece(CHAT_TARGET_BUTTON) as TextureButton
	if label == null or button == null or button.texture_normal == null:
		return
	# The whisper target shows its partner's name.
	label.text = chat_input.whisper_name if target == ChatInput.WHISPER_TARGET else TARGET_LABELS[target]
	var width: float = label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
	label.position = Vector2(floorf((button.texture_normal.get_width() - width) / 2.0), CHAT_TARGET_TOP)


## While typing the edit box shows over the strip, hiding the collapsed line (assumed). Opening it while the chat
## is collapsed expands the log, and closing it (any way) collapses the log again only if the opening expanded it; a
## log already expanded stays (live; ui.md 47).
func _on_typing_changed(typing: bool) -> void:
	if typing and not chat_expanded:
		_expanded_by_typing = true
		set_chat_expanded(true)
	elif not typing and _expanded_by_typing:
		_expanded_by_typing = false
		set_chat_expanded(false)
	_show_edit_bar()
	(get_node(CHAT_LINE) as CanvasItem).visible = not chat_expanded and not typing


## A new line shows in the collapsed strip at once.
func _on_chat_log_changed() -> void:
	_chat_preview = -1
	_show_chat_preview()


## ChatPrev / ChatNext: one line older or newer.
func _step_chat_preview(step: int) -> void:
	if chat_log == null or chat_log.lines.is_empty():
		return
	var last: int = chat_log.lines.size() - 1
	var shown: int = last if _chat_preview < 0 else _chat_preview
	_chat_preview = clampi(shown + step, 0, last)
	if _chat_preview == last:
		_chat_preview = -1
	_show_chat_preview()


func _show_chat_preview() -> void:
	var lines: Array[Array] = []
	if chat_log != null:
		lines = chat_log.lines
	var index: int = lines.size() - 1 if _chat_preview < 0 else _chat_preview
	var line: Array = lines[index] if index >= 0 else [ChatType.NORMAL, ""]
	var chat_line: UiText = get_node(CHAT_LINE)
	chat_line.text = line[1]
	chat_line.color = ChatLog.get_text_color(line[0])
	# Prev stops at the oldest line, Next at the newest (Next shows disabled on live CW screenshots).
	var prev: TextureButton = get_piece("chat/button:ChatPrev") as TextureButton
	var next: TextureButton = get_piece("chat/button:ChatNext") as TextureButton
	if prev != null:
		prev.disabled = index <= 0
	if next != null:
		next.disabled = index < 0 or index >= lines.size() - 1


## Whether the bar has the keyboard (typing, or a submenu open): the character reads no keys meanwhile.
func is_capturing_keys() -> bool:
	return chat_input.typing or not submenu.shown.is_empty()


## Shows the new-mail alert with [param count] unread mails, hides it at 0.
func set_unread_mail(count: int) -> void:
	var alert: CanvasItem = get_piece(MAIL_ALERT)
	if alert != null:
		alert.visible = count > 0
	var mail_count: UiDigitText = get_node(MAIL_COUNT)
	mail_count.visible = count > 0
	mail_count.text = str(count)
	@warning_ignore("integer_division")
	var width: int = (mail_count.measure(mail_count.text) - NUMBER_SPACING) / 2
	var blink: SpriteAnimationData = layout.get_animation(MAIL_ALERT)
	var corner := Vector2.ZERO
	if blink != null and not blink.frames.is_empty():
		corner = -Vector2(blink.frames[0].origin)
	var at: Vector2 = corner + Vector2(layout.get_vector(MAIL_COUNT_AT))
	mail_count.position = Vector2(at.x - width, at.y)


func _process(delta: float) -> void:
	if layout == null or stats == null:
		return
	var elapsed_ms: float = delta * 1000.0
	_track_vital("hp", stats.hp, stats.total_max_hp, elapsed_ms)
	_track_vital("mp", stats.mp, stats.total_max_mp, elapsed_ms)
	_since_refresh_ms += elapsed_ms
	if _since_refresh_ms >= REDRAW_MS:
		_since_refresh_ms = 0.0
		_check_warning("hp", stats.hp, stats.total_max_hp)
		_check_warning("mp", stats.mp, stats.total_max_mp)
		_refresh()


## Follows HP or MP: a change slides the gauge to the new ratio over 240 ms (decomp/spec/ui.md 33-34).
func _track_vital(gauge: String, value: int, maximum: int, elapsed_ms: float) -> void:
	var slide: Array = _slides[gauge]
	slide[2] += elapsed_ms
	var last: int = _last_hp if gauge == "hp" else _last_mp
	if value != last:
		var target: float = clampf(float(value) / maximum, 0.0, 1.0) if maximum > 0 else 0.0
		slide[0] = target if last < 0 else _slid(slide)
		slide[1] = target
		slide[2] = GAUGE_SLIDE_MS if last < 0 else 0.0
		if gauge == "hp":
			_last_hp = value
		else:
			_last_mp = value
	_fill(gauge, _slid(slide))


## The low HP / MP warning, tested at the bar's 200 ms redraw (ui-windows.md 73b): it plays when the value dropped
## since the last redraw and is under the warning share, so two hits within one redraw play it once.
func _check_warning(gauge: String, value: int, maximum: int) -> void:
	var last: int = int(_redraw_values.get(gauge, -1))
	_redraw_values[gauge] = value
	var warning_percent: int = WARNING_STEP_PERCENT * GameOptions.get_options().get_value(gauge + "_warning")
	if last >= 0 and value < last and value * 100 < maximum * warning_percent:
		var warning: UiAnimation = get_piece("alertHP" if gauge == "hp" else "alertMP") as UiAnimation
		if warning != null:
			warning.play_once()


static func _slid(slide: Array) -> float:
	return lerpf(slide[0], slide[1], clampf(slide[2] / GAUGE_SLIDE_MS, 0.0, 1.0))


## Shows [param ratio] of the gauge: the gauge layer cut to that width (nothing to do when the cut is unchanged).
func _fill(gauge: String, ratio: float) -> void:
	var rect: TextureRect = _gauge_rects.get(gauge)
	if rect == null or rect.texture == null:
		return
	var full: Texture2D = _gauge_art[gauge]
	# Cropped from the right, rounded at device pixels (live 2× readings; the rounding itself is in Gr2D).
	var ui_scale: float = get_global_transform_with_canvas().get_scale().x
	var width: float = roundf(full.get_width() * ratio * ui_scale) / ui_scale
	var shown: bool = ratio > 0.0 and width > 0.0
	if shown and rect.visible and _cut_widths.get(gauge, -1.0) == width:
		return
	rect.visible = shown
	if not rect.visible:
		return
	_cuts[gauge] = TextureCut.cut(full, Rect2(0.0, 0.0, width, full.get_height()), _cuts.get(gauge))
	_cut_widths[gauge] = width
	rect.texture = _cuts[gauge]
	rect.size = Vector2(width, full.get_height())


func _get_number(gauge: String) -> UiDigitText:
	return _numbers[gauge]


## The texts and the EXP gauge, at the bar's 200 ms redraw.
func _refresh() -> void:
	_get_number("hp").text = "[%d/%d]" % [stats.hp, stats.total_max_hp]
	_get_number("mp").text = "[%d/%d]" % [stats.mp, stats.total_max_mp]
	var ratio: float = _get_exp_ratio()
	_fill("exp", ratio)
	_get_number("exp").text = _get_exp_text(ratio)
	_level_text.text = str(stats.level)
	_place_level()
	_name_text.text = stats.character_name
	_job_text.text = CharacterStats.JOB_NAMES.get(stats.job, "")
	(get_node(AP_ALERT) as CanvasItem).visible = stats.ap > 0
	var unspent: int = 0
	for book: int in CharacterGrowth.get_books(stats.job):
		unspent += CharacterGrowth.get_book_sp(stats, book)
	(get_node(SP_ALERT) as CanvasItem).visible = unspent > 0


## The level's digits are 1 px apart, their top at "vector:posNumberLv" and centered where a single digit would
## stand from it (measured on 33 live CW screenshots: level 9 spans x 56-67, levels 14-30 x 50-73, all from y 49).
func _place_level() -> void:
	var level: UiDigitText = _level_text
	var digit_width: int = 0
	for glyph: SpriteData in level.glyphs.values():
		if glyph.texture != null:
			digit_width = maxi(digit_width, glyph.texture.get_width())
	var width: int = level.measure(level.text) - LEVEL_SPACING
	var at := Vector2(layout.get_vector("vector:posNumberLv"))
	level.position = Vector2(at.x + floorf((digit_width - width) / 2.0), at.y)


## Shows the frame for the current resolution and takes its width (decomp/spec/ui.md 32).
func update_resolution() -> void:
	var small: bool = ScreenResolution.resolution == ScreenResolution.V83_RESOLUTION
	var small_frame: CanvasItem = get_piece(SMALL_BACKGROUND)
	var wide_frame: CanvasItem = get_piece(WIDE_BACKGROUND)
	if small_frame != null:
		small_frame.visible = small
	if wide_frame != null:
		wide_frame.visible = not small
	size = Vector2(SMALL_WIDTH if small else SIZE.x, SIZE.y)


## The EXP shown: clamped to one below the next level's need (sb_range.c), so the bar never shows a full level.
func _get_shown_exp() -> int:
	var needed: int = exp_table.get_exp_to_next(stats.level) if exp_table != null else -1
	return mini(stats.experience, needed - 1) if needed > 0 else stats.experience


## EXP toward the next level as a share of what it needs (0 at the cap).
func _get_exp_ratio() -> float:
	var needed: int = exp_table.get_exp_to_next(stats.level) if exp_table != null else -1
	return clampf(float(_get_shown_exp()) / needed, 0.0, 1.0) if needed > 0 else 0.0


## "EXP[percent%]", or just "[percent%]" when that would be too wide; below the next level the percent never
## prints as 100.00 (decomp/spec/ui.md 33).
func _get_exp_text(ratio: float) -> String:
	var percent: String = "%.2f" % (ratio * 100.0)
	if percent == "100.00" and exp_table != null and stats.level < exp_table.get_max_level():
		percent = "99.99"
	# Comma-grouped (the "," glyph of "gauge/number"; live "18,076[18.89%]"), and the grouped string is measured.
	var full: String = "%s[%s%%]" % [TextFormat.group_digits(_get_shown_exp()), percent]
	var number: UiDigitText = _get_number("exp")
	return full if number.position.x + number.measure(full) <= EXP_TEXT_RIGHT else "[%s%%]" % percent
