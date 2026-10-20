## The status bar at the bottom of the screen (decomp/spec/ui.md "Status bar"; UI/StatusBar.img). Its pieces are
## the scene [UiSceneBuilder] makes from the image (res://ui/<client>/StatusBar.tscn, or built on the spot); this
## script fills in what changes: the level, name and job, the HP / MP / EXP gauges with their numbers, the low HP /
## MP warnings and the AP / SP alerts, the chat strip with the chat log, and reports button clicks. The text
## refreshes every 200 ms; HP and MP slide to a new value over 240 ms.
class_name StatusBar
extends Control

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
## Gauge pieces: the gauge layers, their back ("gaugeBack" stretched over each) and the number positions.
const GAUGES: Dictionary = {
	"hp": ["gauge/layer:gaugeHp", "gauge/vector:posNumberHp"],
	"mp": ["gauge/layer:gaugeMp", "gauge/vector:posNumberMp"],
	"exp": ["gauge/layer:gaugeExp", "gauge/vector:posNumberExp"],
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
## Pieces the image lists before the gauges but that draw over them: the gauges' shading ("layer:gaugeCover") and
## the low HP / MP warnings (assumed: the cover's shading only shows on top, as on live CW screenshots).
const OVER_GAUGES: Array[String] = ["layer:gaugeCover", "alertHP", "alertMP"]
const HIDDEN: Array[String] = ["gauge/layer:gaugeBarrier", "gauge/layer:gaugeEx", GAUGE_BACK, "alertHP", "alertMP",
		"alertNewMail", "alertAPSP", "lvNumber", "submenu", "button:Controller", "button:QuickSlotD",
		"chat/canvas:chatbackgrnd1", "chat/canvas:resize", "chat/canvas:chatedit", "chat/targetSelect", "chat/VScr"]
## The chat strip collapsed (live CW screenshots): the gray line ("chatbackgrnd2") with the newest log line and the
## Prev / Next buttons on "scrollbg", and ChatLogMax. Expanded: the log window above, the white strip of
## "backgrnd1" with the chat target, and ChatLogMin.
const CHAT_COLLAPSED: Array[String] = ["chat/canvas:chatbackgrnd2", "chat/canvas:scrollbg", "chat/button:ChatPrev",
		"chat/button:ChatNext", "button:ChatLogMax"]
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
## The expanded log window's left edge and bottom on the bar (live CW screenshots).
const CHAT_LOG_LEFT: int = 4
const CHAT_LOG_BOTTOM: int = 4
## Digit glyphs have no spacing of their own; one pixel between them is assumed.
const NUMBER_SPACING: int = 1
## The EXP text falls back to the bare percent when it would reach past this x (the EXP gauge's right edge).
const EXP_TEXT_RIGHT: int = 561
## The low HP / MP warning fires below this share of the maximum (the HP / MP warning option × 5 %; the option's
## default isn't in the spec, 20 % is assumed).
const LOW_WARNING_PERCENT: int = 20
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
const CHAT_TARGET_BUTTON: String = "chat/button:ChatTargetSelect"
const CHAT_TARGET_TOP: int = 2
## The new-mail alert and its unread count (decomp/spec/ui.md 37). Measured on a live CW screenshot: the count is
## GDI Arial 9 white, centered (rounded down) on "vector:posRemainMailCount" from the alert's top-left, its ink top
## at the vector's y (the cell [constant MAIL_COUNT_RAISE] px above it).
const MAIL_ALERT: String = "alertNewMail"
const MAIL_COUNT_AT: String = "vector:posRemainMailCount"
const MAIL_COUNT_SIZE: int = 9
const MAIL_COUNT_RAISE: int = 2
## The AP / SP alert sits at the button's top-right corner (its origin is relative to that corner; assumed).
const ALERT_BUTTONS: Array[String] = ["button:Stat", "button:Skill"]
## Job names by job id: the client's job-name lookup (StringPool 32-73, read by 0x1402F7050).
const JOB_NAMES: Dictionary = {
	0: "Beginner", 100: "Swordsman", 110: "Fighter", 120: "Page", 130: "Spearman", 200: "Magician",
	210: "Wizard (Fire,Poison)", 220: "Wizard (Ice,Lightning)", 230: "Cleric", 300: "Archer", 310: "Hunter",
	320: "Crossbowman", 400: "Rogue", 410: "Assassin", 420: "Bandit",
}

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
		_chat_view.chat_log = value
		chat_input.chat_log = value
		_on_chat_log_changed()
var chat_expanded: bool = false
var chat_input := ChatInput.new()
var submenu := StatusSubmenu.new()

var _since_refresh_ms: float = REDRAW_MS
## Per gauge: [shown ratio from, to, elapsed ms] (EXP doesn't slide), its back rect and its number text.
var _slides: Dictionary = {"hp": [1.0, 1.0, GAUGE_SLIDE_MS], "mp": [1.0, 1.0, GAUGE_SLIDE_MS]}
var _gauge_backs: Dictionary = {}
var _gauge_numbers: Dictionary = {}
var _last_hp: int = -1
var _last_mp: int = -1
var _level := UiDigitText.new()
var _name_label := UiText.new()
var _job_label := UiText.new()
var _ap_alert: UiAnimation
var _sp_alert: UiAnimation
var _chat_view := ChatLogView.new()
var _chat_line := UiText.new()
## The log line the collapsed strip shows, −1 for the newest (decomp/spec/ui.md 45).
var _chat_preview: int = -1
var _mail_count := UiText.new()


## A status bar for the current client: its saved scene, else one built from the converted image.
static func create() -> StatusBar:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	var bar: StatusBar = load(path).instantiate() as StatusBar if ResourceLoader.exists(path) else StatusBar.new()
	if bar.layout == null:
		bar.layout = Assets.ui_layout(UI_NAME)
	return bar


func _ready() -> void:
	if layout == null:
		return
	if get_child_count() == 0:
		UiSceneBuilder.build(layout, self)
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for path: String in HIDDEN:
		var path_hidden: CanvasItem = get_piece(path)
		if path_hidden != null:
			path_hidden.visible = false
	var gauges: CanvasItem = get_piece("gauge")
	for path: String in OVER_GAUGES:
		var over: CanvasItem = get_piece(path)
		if over != null and gauges != null:
			move_child(over, gauges.get_index())
	update_resolution()
	_set_up_gauges()
	_set_up_texts()
	_set_up_alerts()
	_set_up_chat()
	_set_up_mail_alert()
	# Last, so the open submenu takes the keys before the chat input.
	submenu.setup(self)
	add_child(submenu)
	for path: String in layout.buttons:
		var button: TextureButton = get_piece(path) as TextureButton
		if button != null:
			button.pressed.connect(button_clicked.emit.bind(path.trim_prefix("button:")))


## The piece at image path [param path], or null.
func get_piece(path: String) -> CanvasItem:
	return get_node_or_null(UiSceneBuilder.get_node_path(path)) as CanvasItem


## Each gauge gets its back ("gaugeBack" stretched over it, drawn first) and its number text.
func _set_up_gauges() -> void:
	var back: SpriteData = layout.get_canvas(GAUGE_BACK)
	var font: Dictionary = layout.get_set(NUMBER_FONT)
	for gauge: String in GAUGES:
		var rect: TextureRect = get_piece(GAUGES[gauge][0]) as TextureRect
		if rect == null:
			continue
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		if back != null:
			var back_rect := TextureRect.new()
			back_rect.texture = back.texture
			back_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			back_rect.stretch_mode = TextureRect.STRETCH_SCALE
			back_rect.position = rect.position
			# Stretched over the gauge's own rect (decomp/spec/ui.md 33; live CW shows the bar under its last rows).
			back_rect.size = rect.texture.get_size()
			back_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rect.add_sibling(back_rect)
			rect.get_parent().move_child(back_rect, rect.get_index())
			_gauge_backs[gauge] = back_rect
		var number := UiDigitText.new()
		number.glyphs = font
		number.spacing = NUMBER_SPACING
		number.position = Vector2(layout.get_vector(GAUGES[gauge][1]))
		rect.get_parent().add_child(number)
		_gauge_numbers[gauge] = number


func _set_up_texts() -> void:
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	_level.glyphs = basic.get_set(LEVEL_FONT) if basic != null else layout.get_set("lvNumber")
	_level.spacing = LEVEL_SPACING
	add_child(_level)
	var font: Font = Assets.ui_font(TEXT_SIZE)
	if font == null:
		font = ThemeDB.fallback_font
	for entry: Array in [[_name_label, "vector:posName", NAME_WIDTH], [_job_label, "vector:posJob", JOB_WIDTH]]:
		var text: UiText = entry[0]
		text.font = font
		text.font_size = TEXT_SIZE
		text.color = TEXT_COLOR
		text.outline_color = TEXT_OUTLINE
		text.max_width = entry[2]
		text.position = Vector2(layout.get_vector(entry[1]))
		add_child(text)
	var target: TextureButton = get_piece(CHAT_TARGET_BUTTON) as TextureButton
	if target != null and target.texture_normal != null:
		var label := UiText.new()
		label.font = font
		label.font_size = TEXT_SIZE
		label.text = CHAT_TARGET
		var width: float = font.get_string_size(CHAT_TARGET, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
		label.position = Vector2(floorf((target.texture_normal.get_width() - width) / 2.0), CHAT_TARGET_TOP)
		target.add_child(label)


## The collapsed line over the gray strip and the log window under the whole bar.
func _set_up_chat() -> void:
	var background: SpriteData = layout.get_canvas(CHAT_BACKGROUND)
	_chat_view.background = background.texture if background != null else null
	_chat_view.position = Vector2(CHAT_LOG_LEFT, CHAT_LOG_BOTTOM - _chat_view.size.y)
	add_child(_chat_view)
	move_child(_chat_view, 0)
	_chat_line.font = Assets.ui_font(ChatLogView.FONT_SIZE)
	_chat_line.font_size = ChatLogView.FONT_SIZE
	var from := Vector2(layout.get_vector(CHAT_LINE_FROM))
	_chat_line.position = from
	_chat_line.max_width = int(layout.get_vector(CHAT_LINE_TO).x - from.x)
	var strip: CanvasItem = get_piece(CHAT_COLLAPSED[0])
	if strip != null:
		strip.add_sibling(_chat_line)
	else:
		add_child(_chat_line)
	var actions: Dictionary = {
		"button:ChatLogMax": set_chat_expanded.bind(true), "button:ChatLogMin": set_chat_expanded.bind(false),
		"chat/button:ChatPrev": _step_chat_preview.bind(-1), "chat/button:ChatNext": _step_chat_preview.bind(1),
	}
	for path: String in actions:
		var button: TextureButton = get_piece(path) as TextureButton
		if button != null:
			button.pressed.connect(actions[path])
	chat_input.position = Vector2(layout.get_vector(CHAT_EDIT_FROM))
	chat_input.size = Vector2(layout.get_vector(CHAT_EDIT_TO)) - chat_input.position
	var edit: CanvasItem = get_piece(CHAT_EDIT)
	if edit != null:
		edit.add_sibling(chat_input)
	else:
		add_child(chat_input)
	chat_input.typing_changed.connect(_on_typing_changed)
	set_chat_expanded(chat_expanded)


## Switches the chat strip between its one-line and log-window states (decomp/spec/ui.md 45).
func set_chat_expanded(expanded: bool) -> void:
	chat_expanded = expanded
	for path: String in CHAT_COLLAPSED:
		var piece: CanvasItem = get_piece(path)
		if piece != null:
			piece.visible = not expanded
	for path: String in CHAT_EXPANDED:
		var piece: CanvasItem = get_piece(path)
		if piece != null:
			piece.visible = expanded
	_chat_line.visible = not expanded and not chat_input.typing
	_chat_view.visible = expanded


## While typing the edit box shows over the strip, hiding the collapsed line (assumed).
func _on_typing_changed(typing: bool) -> void:
	var edit: CanvasItem = get_piece(CHAT_EDIT)
	if edit != null:
		edit.visible = typing
	_chat_line.visible = not chat_expanded and not typing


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
	var line: Array = lines[index] if index >= 0 else [ChatLog.NORMAL, ""]
	_chat_line.text = line[1]
	_chat_line.color = ChatLog.get_text_color(line[0])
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


func _set_up_mail_alert() -> void:
	_mail_count.font = Assets.ui_font(MAIL_COUNT_SIZE)
	_mail_count.font_size = MAIL_COUNT_SIZE
	_mail_count.visible = false
	add_child(_mail_count)


## Shows the new-mail alert with [param count] unread mails, hides it at 0.
func set_unread_mail(count: int) -> void:
	var alert: CanvasItem = get_piece(MAIL_ALERT)
	if alert != null:
		alert.visible = count > 0
	_mail_count.visible = count > 0
	_mail_count.text = str(count)
	if _mail_count.font != null:
		var width: float = _mail_count.font.get_string_size(_mail_count.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				MAIL_COUNT_SIZE).x
		var blink: SpriteAnimationData = layout.get_animation(MAIL_ALERT)
		var corner := Vector2.ZERO
		if blink != null and not blink.frames.is_empty():
			corner = -Vector2(blink.frames[0].origin)
		var at: Vector2 = corner + Vector2(layout.get_vector(MAIL_COUNT_AT))
		_mail_count.position = Vector2(at.x - floorf(width / 2.0), at.y - MAIL_COUNT_RAISE)


## The blinking AP / SP alert, one on Stat and one on Skill (decomp/spec/ui.md 37).
func _set_up_alerts() -> void:
	var blink: SpriteAnimationData = layout.get_animation("alertAPSP")
	var alerts: Array[UiAnimation] = []
	for path: String in ALERT_BUTTONS:
		var button: TextureButton = get_piece(path) as TextureButton
		var alert := UiAnimation.new()
		alert.animation = blink
		alert.visible = false
		if button != null and button.texture_normal != null:
			alert.position = button.position + Vector2(button.texture_normal.get_width(), 0.0)
		add_child(alert)
		alerts.append(alert)
	_ap_alert = alerts[0]
	_sp_alert = alerts[1]


func _process(delta: float) -> void:
	if layout == null or stats == null:
		return
	var elapsed_ms: float = delta * 1000.0
	_track_vital("hp", stats.hp, stats.total_max_hp, elapsed_ms)
	_track_vital("mp", stats.mp, stats.total_max_mp, elapsed_ms)
	_since_refresh_ms += elapsed_ms
	if _since_refresh_ms >= REDRAW_MS:
		_since_refresh_ms = 0.0
		_refresh()


## Follows HP or MP: a change slides the gauge to the new ratio over 240 ms, and a drop below the warning share
## plays the low HP / MP warning (decomp/spec/ui.md 33-34).
func _track_vital(gauge: String, value: int, maximum: int, elapsed_ms: float) -> void:
	var slide: Array = _slides[gauge]
	slide[2] += elapsed_ms
	var last: int = _last_hp if gauge == "hp" else _last_mp
	if value != last:
		var target: float = clampf(float(value) / maximum, 0.0, 1.0) if maximum > 0 else 0.0
		slide[0] = target if last < 0 else _slid(slide)
		slide[1] = target
		slide[2] = GAUGE_SLIDE_MS if last < 0 else 0.0
		if last >= 0 and value < last and value * 100 < maximum * LOW_WARNING_PERCENT:
			var warning: UiAnimation = get_piece("alertHP" if gauge == "hp" else "alertMP") as UiAnimation
			if warning != null:
				warning.play_once()
		if gauge == "hp":
			_last_hp = value
		else:
			_last_mp = value
	_fill(gauge, _slid(slide))


static func _slid(slide: Array) -> float:
	return lerpf(slide[0], slide[1], clampf(slide[2] / GAUGE_SLIDE_MS, 0.0, 1.0))


## Shows [param ratio] of the gauge: the gauge layer cut to that width.
func _fill(gauge: String, ratio: float) -> void:
	var rect: TextureRect = get_piece(GAUGES[gauge][0]) as TextureRect
	if rect == null or rect.texture == null:
		return
	var full: Texture2D = layout.get_canvas(GAUGES[gauge][0]).texture
	var width: float = floorf(full.get_width() * ratio)
	rect.visible = width > 0.0
	if width <= 0.0:
		return
	var cut: AtlasTexture = rect.texture as AtlasTexture
	if cut == null:
		cut = AtlasTexture.new()
		cut.atlas = full
		rect.texture = cut
	cut.region = Rect2(0.0, 0.0, width, full.get_height())
	rect.size = Vector2(width, full.get_height())


## The texts and the EXP gauge, at the bar's 200 ms redraw.
func _refresh() -> void:
	_gauge_numbers["hp"].text = "[%d/%d]" % [stats.hp, stats.total_max_hp]
	_gauge_numbers["mp"].text = "[%d/%d]" % [stats.mp, stats.total_max_mp]
	var ratio: float = _get_exp_ratio()
	_fill("exp", ratio)
	_gauge_numbers["exp"].text = _get_exp_text(ratio)
	_level.text = str(stats.level)
	_place_level()
	_name_label.text = stats.character_name
	_job_label.text = JOB_NAMES.get(stats.job, "")
	_ap_alert.visible = stats.ap > 0
	var unspent: int = 0
	for points: int in stats.sp.values():
		unspent += points
	_sp_alert.visible = unspent > 0


## The level's digits are 1 px apart, their top at "vector:posNumberLv" and centered where a single digit would
## stand from it (measured on 33 live CW screenshots: level 9 spans x 56-67, levels 14-30 x 50-73, all from y 49).
func _place_level() -> void:
	var digit_width: int = 0
	for glyph: SpriteData in _level.glyphs.values():
		if glyph.texture != null:
			digit_width = maxi(digit_width, glyph.texture.get_width())
	var width: int = _level.measure(_level.text) - LEVEL_SPACING
	var at := Vector2(layout.get_vector("vector:posNumberLv"))
	_level.position = Vector2(at.x + floorf((digit_width - width) / 2.0), at.y)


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


## EXP toward the next level as a share of what it needs (0 at the cap).
func _get_exp_ratio() -> float:
	var needed: int = exp_table.get_exp_to_next(stats.level) if exp_table != null else -1
	return clampf(float(stats.experience) / needed, 0.0, 1.0) if needed > 0 else 0.0


## "EXP[percent%]", or just "[percent%]" when that would be too wide; below the next level the percent never
## prints as 100.00 (decomp/spec/ui.md 33).
func _get_exp_text(ratio: float) -> String:
	var percent: String = "%.2f" % (ratio * 100.0)
	if percent == "100.00" and exp_table != null and stats.level < exp_table.get_max_level():
		percent = "99.99"
	var full: String = "%d[%s%%]" % [stats.experience, percent]
	var number: UiDigitText = _gauge_numbers["exp"]
	return full if number.position.x + number.measure(full) <= EXP_TEXT_RIGHT else "[%s%%]" % percent
