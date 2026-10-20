## The stat window (decomp/spec/ui-windows.md "Stats", ui-drawing.md "Stats"; UI/CharacterStat.img), on its scene
## (res://ui/<client>/CharacterStat.tscn): the image's "Main" and "Detail" groups plus the nodes
## [method build_extras] adds (a text per field and the two job images). Main shows the name (cut to 112 px), the
## job ("Main/Job/main/<branch>" at "job", "Main/Job/sub/<branch>/<job>" at "job_sub", raw at the vector), level,
## HP / MP "cur/max", EXP "%lld (%d%%)", fame, STR..LUK and AP, in Arial 12 black at their vectors; a stat above
## its base reads "total (+bonus)" in red, below it "total (−n)" in blue. Detail shows the derived values
## (ui-windows.md 16) the same way. Every AP button is enabled while AP > 0: + spends one point, "all" asks how
## many (1 .. AP, AP offered), each through the exclusive request gate (500 ms). The window is dragged by its title
## bar; Detail follows Main.
## Assumed until the RE answers: where Detail sits (Main's right edge − 4, its frame bottom-aligned with Main's), the
## title bar's drag region, the first position and the AP prompt's text.
class_name StatWindow
extends Control

signal close_requested
## Spend [param amount] AP on [param stat] (a [CharacterStats] property).
signal ap_requested(stat: String, amount: int)
## The host asks for a number; [param on_value] gets it.
signal number_wanted(prompt: String, default: int, low: int, high: int, selected: bool, on_value: Callable)

const UI_NAME: String = "CharacterStat"
const MAIN: NodePath = ^"Main"
const DETAIL: NodePath = ^"Detail"
const MAIN_TEXTS: NodePath = ^"Main/Texts"
const DETAIL_TEXTS: NodePath = ^"Detail/Texts"
const JOB_MAIN: NodePath = ^"Main/JobMain"
const JOB_SUB: NodePath = ^"Main/JobSub"
const FONT_SIZE: int = 12
const TEXT_COLOR := Color.BLACK
const ABOVE_BASE_COLOR := Color(1, 0, 0)
const BELOW_BASE_COLOR := Color(0, 0, 1)
const NAME_WIDTH: int = 112
const NAME_CUT: String = "..."
## Main's text fields: node name → vector.
const MAIN_FIELDS: Dictionary[String, String] = {"Name": "Main/vector:name", "Level": "Main/vector:level",
		"Hp": "Main/vector:hp", "Mp": "Main/vector:mp", "Exp": "Main/vector:exp", "Fame": "Main/vector:fame",
		"Str": "Main/vector:str", "Dex": "Main/vector:dex", "Int": "Main/vector:int", "Luk": "Main/vector:luk",
		"Ap": "Main/vector:ap"}
const DETAIL_FIELDS: Dictionary[String, String] = {"Attack": "Detail/vector:attack", "Pdd": "Detail/vector:pdd",
		"Mad": "Detail/vector:mad", "Mdd": "Detail/vector:mdd", "Acc": "Detail/vector:acc",
		"Eva": "Detail/vector:eva", "Crt": "Detail/vector:crt", "Crd": "Detail/vector:crd",
		"Spd": "Detail/vector:spd", "Jmp": "Detail/vector:jmp"}
const JOB_MAIN_PATH: String = "Main/Job/main"
const JOB_SUB_PATH: String = "Main/Job/sub"
## The AP buttons: [+ button, all button, stat].
const AP_BUTTONS: Array[Array] = [["Main/button:hpup", "Main/button:hpupall", "max_hp"],
		["Main/button:mpup", "Main/button:mpupall", "max_mp"], ["Main/button:strup", "Main/button:strupall", "strength"],
		["Main/button:dexup", "Main/button:dexupall", "dexterity"],
		["Main/button:intup", "Main/button:intupall", "intelligence"],
		["Main/button:lukup", "Main/button:lukupall", "luck"]]
const CLOSE_BUTTON: String = "Main/button:close"
const DETAIL_BUTTON: String = "Main/button:detail"
const HIDE_BUTTON: String = "Detail/button:hide"
const MAIN_BACKGROUND: String = "Main/backgrnd"
const DETAIL_BACKGROUND: String = "Detail/backgrnd"
const DETAIL_BACKGROUND_TALL: String = "Detail/backgrnd2"
## Detail's place against Main (assumed: its right edge − 4; its 223 px frame at the bottom of a 281 px window).
const DETAIL_OVERLAP: int = 4
const DETAIL_LAYOUT_OFFSET := Vector2(0, 58)
const DRAG_REGION := Rect2(0, 0, 185, 20)
const DEFAULT_POSITION := Vector2(240, 60)
const REQUEST_GAP_MS: int = 500
const AP_PROMPT: String = "How many AP would you like to use?"
## Speed and jump as shown (decomp/spec/characters.md "Stat window display").
const SHOWN_SPEED_RANGE := Vector2i(30, 140)
const SHOWN_JUMP_RANGE := Vector2i(80, 120)

@export var layout: UiLayoutData
var stats: CharacterStats
## The client's exclusive request gate, shared with the rest of the HUD.
var gate := ExclusiveGate.new()
## The EXP table, for the EXP percent.
var exp_table: ExpTableData
## The worn weapon's item id (0 for none) and its ammo's attack, for the attack range (set by the host).
var weapon_id: int = 0
var projectile_attack: int = 0

var _dragging: bool = false
var _drag_offset := Vector2.ZERO


static func create() -> StatWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as StatWindow
	var window := StatWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the nodes the image doesn't have, so the scene holds them: a text per field, the two job images; the job
## image sets and Detail's second background are hidden, and Detail is placed beside Main.
func build_extras() -> void:
	var main: Control = get_node(MAIN)
	var detail: Control = get_node(DETAIL)
	var main_background: SpriteData = layout.get_canvas(MAIN_BACKGROUND)
	main.size = main_background.texture.get_size() if main_background != null else Vector2.ZERO
	size = main.size
	var detail_background: SpriteData = layout.get_canvas(DETAIL_BACKGROUND)
	detail.size = detail_background.texture.get_size() if detail_background != null else Vector2.ZERO
	detail.position = Vector2(main.size.x - DETAIL_OVERLAP, 0) + DETAIL_LAYOUT_OFFSET
	detail.visible = false
	var tall: CanvasItem = get_node_or_null(UiSceneBuilder.get_node_path(DETAIL_BACKGROUND_TALL)) as CanvasItem
	if tall != null:
		tall.visible = false
	(main.get_node(^"Job") as CanvasItem).visible = false
	for entry: Array in [[JOB_MAIN, "Main/vector:job"], [JOB_SUB, "Main/vector:job_sub"]]:
		var rect := TextureRect.new()
		rect.name = String(entry[0]).get_file()
		rect.position = Vector2(layout.get_vector(entry[1]))
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main.add_child(rect)
	_add_texts(main, MAIN_TEXTS, MAIN_FIELDS)
	_add_texts(detail, DETAIL_TEXTS, DETAIL_FIELDS)


func _add_texts(parent: Control, path: NodePath, fields: Dictionary[String, String]) -> void:
	var texts := Control.new()
	texts.name = String(path).get_file()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(texts)
	for field: String in fields:
		var text := UiText.new()
		text.name = field
		text.font = Assets.ui_font(FONT_SIZE)
		text.font_size = FONT_SIZE
		text.color = TEXT_COLOR
		text.position = Vector2(layout.get_vector(fields[field]))
		text.size = Vector2(NAME_WIDTH + 40, FONT_SIZE + 2)
		texts.add_child(text)


func _ready() -> void:
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	(get_node(MAIN) as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(get_node(MAIN) as Control).gui_input.connect(_on_main_input)
	(get_node(DETAIL) as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	position = DEFAULT_POSITION
	_connect(CLOSE_BUTTON, close_requested.emit)
	_connect(DETAIL_BUTTON, toggle_detail)
	_connect(HIDE_BUTTON, toggle_detail)
	for entry: Array in AP_BUTTONS:
		_connect(entry[0], _spend.bind(entry[2], 1))
		_connect(entry[1], _ask_amount.bind(entry[2]))
	refresh()


func _connect(path: String, action: Callable) -> void:
	var button := get_node_or_null(UiSceneBuilder.get_node_path(path)) as TextureButton
	if button != null:
		button.pressed.connect(action)


## Shows or hides the Detail page.
func toggle_detail() -> void:
	var detail: Control = get_node(DETAIL)
	detail.visible = not detail.visible
	refresh()


## Shows [member stats] again.
func refresh() -> void:
	if not is_node_ready() or stats == null:
		return
	var main: Node = get_node(MAIN_TEXTS)
	_set_text(main, "Name", _cut_name(stats.character_name))
	_set_text(main, "Level", str(stats.level))
	_set_text(main, "Hp", "%d/%d" % [stats.hp, stats.total_max_hp])
	_set_text(main, "Mp", "%d/%d" % [stats.mp, stats.total_max_mp])
	_set_text(main, "Exp", "%d (%d%%)" % [stats.experience, _get_exp_percent()])
	_set_text(main, "Fame", str(stats.fame))
	_set_compared(main, "Str", stats.total_strength, stats.strength)
	_set_compared(main, "Dex", stats.total_dexterity, stats.dexterity)
	_set_compared(main, "Int", stats.total_intelligence, stats.intelligence)
	_set_compared(main, "Luk", stats.total_luck, stats.luck)
	_set_text(main, "Ap", str(stats.ap))
	for entry: Array in AP_BUTTONS:
		for path: String in [entry[0], entry[1]]:
			var button := get_node_or_null(UiSceneBuilder.get_node_path(path)) as TextureButton
			if button != null:
				button.disabled = stats.ap <= 0
	_show_job()
	if (get_node(DETAIL) as CanvasItem).visible:
		_show_detail()


func _show_detail() -> void:
	var detail: Node = get_node(DETAIL_TEXTS)
	var attack: Vector2i = get_attack_range()
	_set_text(detail, "Attack", "%d - %d" % [attack.x, attack.y])
	_set_text(detail, "Pdd", str(stats.physical_defense))
	_set_text(detail, "Mad", str(stats.magic_attack))
	_set_text(detail, "Mdd", str(stats.magic_defense))
	_set_text(detail, "Acc", str(stats.accuracy))
	_set_text(detail, "Eva", str(stats.avoidability))
	_set_compared(detail, "Crt", stats.critical_rate, CharacterStats.BASE_CRITICAL_RATE, "%")
	_set_compared(detail, "Crd", stats.critical_damage + 100, CharacterStats.BASE_CRITICAL_DAMAGE + 100, "%")
	_set_compared(detail, "Spd", clampi(stats.total_speed, SHOWN_SPEED_RANGE.x, SHOWN_SPEED_RANGE.y),
			CharacterStats.BASE_SPEED, "%")
	_set_compared(detail, "Jmp", clampi(stats.total_jump, SHOWN_JUMP_RANGE.x, SHOWN_JUMP_RANGE.y),
			CharacterStats.BASE_JUMP, "%")


## The attack range shown (decomp/spec/characters.md "Stat window attack range").
func get_attack_range() -> Vector2i:
	return DamageFormulas.get_shown_attack_range(stats, weapon_id, projectile_attack)


func _set_text(texts: Node, field: String, value: String, color: Color = TEXT_COLOR) -> void:
	var text: UiText = texts.get_node(field)
	text.text = value
	text.color = color


## "total" in black at its base, "total (+bonus)" in red above it, "total (−n)" in blue below it.
func _set_compared(texts: Node, field: String, total: int, base: int, unit: String = "") -> void:
	if total > base:
		_set_text(texts, field, "%d%s (+%d%s)" % [total, unit, total - base, unit], ABOVE_BASE_COLOR)
	elif total < base:
		_set_text(texts, field, "%d%s (%d%s)" % [total, unit, total - base, unit], BELOW_BASE_COLOR)
	else:
		_set_text(texts, field, "%d%s" % [total, unit])


## [param text] cut with "..." to [constant NAME_WIDTH] px.
func _cut_name(text: String) -> String:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x <= NAME_WIDTH:
		return text
	var shown: String = text
	while shown.length() > 1 and font.get_string_size(shown + NAME_CUT, HORIZONTAL_ALIGNMENT_LEFT, -1,
			FONT_SIZE).x > NAME_WIDTH:
		shown = shown.left(-1)
	return shown + NAME_CUT


func _get_exp_percent() -> int:
	var needed: int = exp_table.get_exp_to_next(stats.level) if exp_table != null else -1
	@warning_ignore("integer_division")
	return mini(stats.experience, needed - 1) * 100 / needed if needed > 0 else 0


## The job images: "main/<branch>" and "sub/<branch>/<job>", picked by name from the image's order.
func _show_job() -> void:
	@warning_ignore("integer_division")
	var branch: int = stats.job % 1000 / 100
	(get_node(JOB_MAIN) as TextureRect).texture = _get_frame(JOB_MAIN_PATH, str(branch))
	(get_node(JOB_SUB) as TextureRect).texture = _get_frame("%s/%d" % [JOB_SUB_PATH, branch], str(stats.job))


## Frame [param frame_name] of animation [param path] (its frames keep the image's order).
func _get_frame(path: String, frame_name: String) -> Texture2D:
	var animation: SpriteAnimationData = layout.get_animation(path)
	if animation == null:
		return null
	var index: int = 0
	for entry: String in layout.order:
		if entry.get_base_dir() == path:
			if entry.get_file() == frame_name:
				return animation.frames[index].texture if index < animation.frames.size() else null
			index += 1
	return null


func _spend(stat: String, amount: int) -> void:
	if stats == null or stats.ap < amount or amount < 1:
		return
	if not gate.begin(stats.hp > 0, REQUEST_GAP_MS):
		return
	ap_requested.emit(stat, amount)


func _ask_amount(stat: String) -> void:
	if stats == null or stats.ap <= 0:
		return
	number_wanted.emit(AP_PROMPT, stats.ap, 1, stats.ap, true, func(amount: int) -> void: _spend(stat, amount))


func _on_main_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed and DRAG_REGION.has_point(button.position)
		_drag_offset = button.position
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		position = (position + motion.position - _drag_offset).round()
