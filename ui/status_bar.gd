## The status bar at the bottom of the screen (decomp/spec/ui.md "Status bar"; UI/StatusBar.img). Its pieces are
## the scene [UiSceneBuilder] makes from the image (res://ui/<client>/StatusBar.tscn, or built on the spot); this
## script fills in what changes: the level, name and job, the HP / MP / EXP gauges with their numbers, the low HP /
## MP warnings and the AP / SP alerts, and reports button clicks. The text refreshes every 200 ms; HP and MP slide
## to a new value over 240 ms.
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
## in some states (Controller with a gamepad, QuickSlotD with the quick slot out, ChatLogMin with the log expanded)
## and the chat's typing and expanded pieces (the edit box, the target list, the resize strip and the scrollbar).
## The collapsed chat shows its line ("chatbackgrnd2"), the chat target ("All") and the Prev / Next buttons on
## "scrollbg".
## Pieces the image lists before the gauges but that draw over them: the gauges' shading ("layer:gaugeCover") and
## the low HP / MP warnings (assumed: the cover's shading only shows on top, as on live CW screenshots).
const OVER_GAUGES: Array[String] = ["layer:gaugeCover", "alertHP", "alertMP"]
const HIDDEN: Array[String] = ["gauge/layer:gaugeBarrier", "gauge/layer:gaugeEx", GAUGE_BACK, "alertHP", "alertMP",
		"alertNewMail", "alertAPSP", "lvNumber", "submenu", "button:Controller", "button:QuickSlotD",
		"button:ChatLogMin", "chat/canvas:chatbackgrnd1", "chat/canvas:resize", "chat/canvas:chatedit",
		"chat/targetSelect", "chat/VScr"]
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
## The chat target shown on its button while the chat is collapsed (decomp/spec/ui.md 46: All first).
const CHAT_TARGET: String = "All"
const CHAT_TARGET_BUTTON: String = "chat/button:ChatTargetSelect"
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
		var path_hidden: CanvasItem = _piece(path)
		if path_hidden != null:
			path_hidden.visible = false
	var gauges: CanvasItem = _piece("gauge")
	for path: String in OVER_GAUGES:
		var over: CanvasItem = _piece(path)
		if over != null and gauges != null:
			move_child(over, gauges.get_index())
	update_resolution()
	_set_up_gauges()
	_set_up_texts()
	_set_up_alerts()
	for path: String in layout.buttons:
		var button: TextureButton = _piece(path) as TextureButton
		if button != null:
			button.pressed.connect(button_clicked.emit.bind(path.trim_prefix("button:")))


## The piece at image path [param path], or null.
func _piece(path: String) -> CanvasItem:
	return get_node_or_null(UiSceneBuilder.get_node_path(path)) as CanvasItem


## Each gauge gets its back ("gaugeBack" stretched over it, drawn first) and its number text.
func _set_up_gauges() -> void:
	var back: SpriteData = layout.get_canvas(GAUGE_BACK)
	var font: Dictionary = layout.get_set(NUMBER_FONT)
	for gauge: String in GAUGES:
		var rect: TextureRect = _piece(GAUGES[gauge][0]) as TextureRect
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
	var settings := LabelSettings.new()
	settings.font = Assets.ui_font(TEXT_SIZE)
	if settings.font == null:
		settings.font = ThemeDB.fallback_font
	settings.font_size = TEXT_SIZE
	settings.font_color = TEXT_COLOR
	for entry: Array in [[_name_label, "vector:posName", NAME_WIDTH], [_job_label, "vector:posJob", JOB_WIDTH]]:
		var text: UiText = entry[0]
		text.font = settings.font
		text.font_size = TEXT_SIZE
		text.color = TEXT_COLOR
		text.outline_color = TEXT_OUTLINE
		text.max_width = entry[2]
		text.position = Vector2(layout.get_vector(entry[1]))
		add_child(text)
	var target: TextureButton = _piece(CHAT_TARGET_BUTTON) as TextureButton
	if target != null:
		var target_label := Label.new()
		target_label.label_settings = settings
		target_label.text = CHAT_TARGET
		target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		target_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		target_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		target_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		target.add_child(target_label)


## The blinking AP / SP alert, one on Stat and one on Skill (decomp/spec/ui.md 37).
func _set_up_alerts() -> void:
	var blink: SpriteAnimationData = layout.get_animation("alertAPSP")
	var alerts: Array[UiAnimation] = []
	for path: String in ALERT_BUTTONS:
		var button: TextureButton = _piece(path) as TextureButton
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
			var warning: UiAnimation = _piece("alertHP" if gauge == "hp" else "alertMP") as UiAnimation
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
	var rect: TextureRect = _piece(GAUGES[gauge][0]) as TextureRect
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
	var small_frame: CanvasItem = _piece(SMALL_BACKGROUND)
	var wide_frame: CanvasItem = _piece(WIDE_BACKGROUND)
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
