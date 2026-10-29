## The stat window (decomp/spec/ui-windows.md "Stats", ui-drawing.md "Stats"; UI/CharacterStat.img), on its scene
## (res://ui/<client>/CharacterStat.tscn): the image's "Main" and "Detail" groups plus the nodes [method build_extras]
## adds (a text per field and the two job images). Main shows the name (cut to 112 px with "..."), the job
## ("Main/Job/main/<branch>" at "job", "Main/Job/sub/<branch>/<job>" at "job_sub", raw at the vector), level, HP / MP
## "cur/max", EXP "%lld (%d%%)", fame, STR..LUK and AP, in Arial 12 black, left-aligned at their vectors. Detail shows
## the derived values (ui-windows.md 16). STR..LUK show "total (base+n)" when the total isn't the AP stat
## ([method _set_ability]). Detail values (with buffs) are compared with the unbuffed ones: above in red as
## "total (+n)", below in blue as "total (−n)", so equipment never colors them; attack is red when it differs and never
## blue. Every AP button is enabled while AP > 0: + spends one
## point, "all" asks "How many AP would you like to use for %s?" (1 .. AP, AP offered), each through the exclusive
## request gate (500 ms from the last reply); the caps are the server's. Main and Detail match a live screenshot
## (2026-10-20, a level-2 beginner) pixel for pixel. Main opens centered the first time, then where it was left, and is
## dragged by its top 25 rows, snapping to the screen edges within 10 px. Detail ("backgrnd2" raw at (main.x + 181,
## main.y), its layout 58 px lower, "backgrnd" unused) follows Main, can't be dragged, is toggled by Main's detail
## button and closed by its own, and stays open across Main's closes and the next sessions (saved as uiOpt2).
## Hovering STR..LUK (their label, "Label_lt" to "Label_rb"; 139 × 14 from "strTT"… before 2026-10-21) or a Detail
## field (its "TT" vector + 61 × 14) for 500 ms shows
## its tooltip ([UiToolTip], SID_STAT_TOOL_TIP_*, decomp/notes/stat_tooltips.md) at the mouse + (20, 10), following the
## mouse; a new field restarts the delay and leaving hides it. Missing: the cut name's own tooltip.
class_name StatWindow
extends MapleWindow

signal close_requested
## Spend [param amount] AP on [param stat] (a [CharacterStats] property).
signal ap_requested(stat: String, amount: int)
## The host asks for a number; [param on_value] gets it.
signal number_wanted(prompt: String, default: int, low: int, high: int, on_value: Callable)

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
## STR..LUK values fit 86 px (their 86 x 14 boxes at {stat}Value_lt).
const ABILITY_WIDTH: int = 86
const TEXT_WIDTH: int = 150
## Main's text fields: node name → vector.
const MAIN_FIELDS: Dictionary[String, String] = {
	"Name": "Main/vector:name",
	"Level": "Main/vector:level",
	"Hp": "Main/vector:hp",
	"Mp": "Main/vector:mp",
	"Exp": "Main/vector:exp",
	"Fame": "Main/vector:fame",
	"Str": "Main/vector:strValue_lt",
	"Dex": "Main/vector:dexValue_lt",
	"Int": "Main/vector:intValue_lt",
	"Luk": "Main/vector:lukValue_lt",
	"Ap": "Main/vector:ap",
}
const DETAIL_FIELDS: Dictionary[String, String] = {
	"Attack": "Detail/vector:attack",
	"Pdd": "Detail/vector:pdd",
	"Mad": "Detail/vector:mad",
	"Mdd": "Detail/vector:mdd",
	"Acc": "Detail/vector:acc",
	"Eva": "Detail/vector:eva",
	"Crt": "Detail/vector:crt",
	"Crd": "Detail/vector:crd",
	"Spd": "Detail/vector:spd",
	"Jmp": "Detail/vector:jmp",
}
const JOB_MAIN_PATH: String = "Main/Job/main"
const JOB_SUB_PATH: String = "Main/Job/sub"
## The AP buttons: [+ button, all button, stat, its name in the prompt].
const AP_BUTTONS: Array[Array] = [
	["Main/button:hpup", "Main/button:hpupall", "max_hp", "HP"],
	["Main/button:mpup", "Main/button:mpupall", "max_mp", "MP"],
	["Main/button:strup", "Main/button:strupall", "strength", "STR"],
	["Main/button:dexup", "Main/button:dexupall", "dexterity", "DEX"],
	["Main/button:intup", "Main/button:intupall", "intelligence", "INT"],
	["Main/button:lukup", "Main/button:lukupall", "luck", "LUK"],
]
const CLOSE_BUTTON: String = "Main/button:close"
const DETAIL_BUTTON: String = "Main/button:detail"
const HIDE_BUTTON: String = "Detail/button:hide"
const MAIN_BACKGROUND: String = "Main/backgrnd"
const DETAIL_BACKGROUND: String = "Detail/backgrnd2"
const UNUSED_DETAIL_BACKGROUND: String = "Detail/backgrnd"
## Detail's place against Main, and its layout's offset inside it.
const DETAIL_AT := Vector2(181, 0)
const DETAIL_LAYOUT_OFFSET := Vector2(0, 58)
## Main's drag strip: its top rows (the caption ends at 25).
const DRAG_HEIGHT: float = 25.0
const REQUEST_GAP_MS: int = 500
## SID_MSCW_ASK_STATUP_AP_AMOUNT, with the stat's name.
const AP_PROMPT: String = "How many AP would you like to use for %s?"
## The tooltips: [top-left vector, hit size or bottom-right vector, text] (StringTable SID_STAT_TOOL_TIP_*). STR..LUK
## are hit on their label only, from {stat}Label_lt up to (not including) {stat}Label_rb (2026-10-21 client).
const TOOL_TIPS: Array[Array] = [
	[
		"Main/vector:strLabel_lt",
		"Main/vector:strLabel_rb",
		"The main stat for Warriors. Increases damage dealt by Warriors, and "
		+ "slightly increases damage dealt by Archers and Thieves. Also increases Weapon Def.",
	],
	[
		"Main/vector:dexLabel_lt",
		"Main/vector:dexLabel_rb",
		"The main stat for Archers. Increases damage dealt by Archers, and "
		+ "slightly increases damage dealt by Warriors and Thieves. Also increases Accuracy for non-Magician classes.",
	],
	[
		"Main/vector:intLabel_lt",
		"Main/vector:intLabel_rb",
		"The main stat for Magicians. Slightly increases damage dealt and "
		+ "Accuracy for Magicians. Also increases Magic, and slightly increases Magic Def.",
	],
	[
		"Main/vector:lukLabel_lt",
		"Main/vector:lukLabel_rb",
		"The main stat for Thieves. Increases damage dealt by Thieves. Also "
		+ "increases Evasion, slightly increases Accuracy, and reduces EXP lost on death.",
	],
	[
		"Detail/vector:attackTT",
		Vector2(61, 14),
		"The range of possible damage dealt by a basic attack with the "
		+ "currently equipped weapon. The lower damage range can be increased through Mastery.",
	],
	["Detail/vector:WepDefTT", Vector2(61, 14), "Reduces damage taken from physical attacks."],
	["Detail/vector:magicTT", Vector2(61, 14), "Determines the damage dealt by magic attacks."],
	["Detail/vector:magicDefTT", Vector2(61, 14), "Reduces damage taken from magic attacks."],
	[
		"Detail/vector:AccTT",
		Vector2(61, 14),
		"Determines how often your attacks hit monsters. More Accuracy is "
		+ "required to successfully hit monsters with higher Evasion.",
	],
	[
		"Detail/vector:EvaTT",
		Vector2(61, 14),
		"Determines how often you evade physical attacks from monsters. More "
		+ "Evasion is required to successfully evade attacks from monsters with higher Accuracy.",
	],
	[
		"Detail/vector:CritRateTT",
		Vector2(61, 14),
		"Determines how often your attacks critically hit. Critical hits " + "deal more damage based on Crit. Damage.",
	],
	["Detail/vector:CritDamTT", Vector2(61, 14), "Determines the increased damage dealt by critical hits."],
	["Detail/vector:speedTT", Vector2(61, 14), "Determines how quickly your character moves."],
	["Detail/vector:jumpTT", Vector2(61, 14), "Determines how high your character jumps."],
]
const TOOL_TIP_DELAY_MS: int = 500
const TOOL_TIP_FROM_MOUSE := Vector2(20, 10)
## Jump as shown (decomp/spec/characters.md "Stat window display"; speed: [method CharacterStats.get_shown_speed]).
const SHOWN_JUMP_RANGE := Vector2i(80, 120)

@export var layout: UiLayoutData
var stats: CharacterStats
## The client's exclusive request gate, shared with the rest of the HUD.
var gate := ExclusiveGate.new()
## The EXP table, for the EXP percent.
var exp_table: ExpTableData
## The worn weapon's item id (0 for none) and its ammo's attack, for the attack range (set by the host).
var get_weapon_id: Callable = func() -> int:
	return 0
## The weapon attack of the ammunition shots would use (the first fitting Use-tab stack; 0 for none), asked on
## each refresh (CUIStat__CalcDamageRange_q → HasBullet).
var get_projectile_attack: Callable = func() -> int:
	return 0

## Where tooltips draw (the HUD's top layer; set by the host), the one shown and the field hovered since when.
var tool_tip_layer: Control
var _tool_tip: UiToolTip
var _hovered: int = -1
var _hovered_since_ms: int = 0


func _init() -> void:
	drag_height = DRAG_HEIGHT


static func create() -> StatWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as StatWindow
	if window != null:
		return window
	window = StatWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the nodes the image doesn't have, so the scene holds them: a text per field, the two job images; the job
## image sets and Detail's unused background are hidden, and Detail is placed beside Main.
func build_extras() -> void:
	var main: Control = get_node(MAIN)
	var detail: Control = get_node(DETAIL)
	var main_background: SpriteData = layout.get_canvas(MAIN_BACKGROUND)
	main.size = main_background.texture.get_size() if main_background != null else Vector2.ZERO
	size = main.size
	var detail_background: SpriteData = layout.get_canvas(DETAIL_BACKGROUND)
	if detail_background != null:
		detail.size = detail_background.texture.get_size() - DETAIL_LAYOUT_OFFSET
	# The pieces sit at −origin: "backgrnd2" (origin (0, 58)) lands at the window's top, the rest 58 px lower.
	detail.position = DETAIL_AT + DETAIL_LAYOUT_OFFSET
	detail.visible = false
	var unused: CanvasItem = get_node_or_null(UiSceneBuilder.get_node_path(UNUSED_DETAIL_BACKGROUND)) as CanvasItem
	if unused != null:
		unused.visible = false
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
		text.size = Vector2(TEXT_WIDTH, FONT_SIZE + 2)
		texts.add_child(text)


func _ready() -> void:
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var main: Control = get_node(MAIN)
	main.mouse_filter = Control.MOUSE_FILTER_STOP
	main.gui_input.connect(_on_main_input)
	(get_node(DETAIL) as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	visibility_changed.connect(_place_first_time)
	visibility_changed.connect(_hide_tool_tip)
	_connect(CLOSE_BUTTON, close_requested.emit)
	_connect(DETAIL_BUTTON, toggle_detail)
	_connect(HIDE_BUTTON, toggle_detail)
	for entry: Array in AP_BUTTONS:
		_connect(entry[0], _spend.bind(entry[2], 1))
		_connect(entry[1], _ask_amount.bind(entry[2], entry[3]))
	refresh()


func _connect(path: String, action: Callable) -> void:
	var button := get_node_or_null(UiSceneBuilder.get_node_path(path)) as TextureButton
	if button != null:
		button.pressed.connect(action)


func _process(_delta: float) -> void:
	if not visible or layout == null:
		return
	var hovered: int = _get_hovered_tool_tip()
	var now: int = Time.get_ticks_msec()
	if hovered != _hovered:
		_hovered = hovered
		_hovered_since_ms = now
		_hide_tool_tip()
	if _hovered < 0 or now - _hovered_since_ms < TOOL_TIP_DELAY_MS or tool_tip_layer == null:
		return
	if _tool_tip == null:
		_tool_tip = UiToolTip.show_text(TOOL_TIPS[_hovered][2])
		tool_tip_layer.add_child(_tool_tip)
	_tool_tip.position = position + get_local_mouse_position() + TOOL_TIP_FROM_MOUSE


## The tooltip field under the mouse, -1 for none (or when another window covers this one).
func _get_hovered_tool_tip() -> int:
	var hovered: Control = get_viewport().gui_get_hovered_control()
	if hovered == null or not is_ancestor_of(hovered):
		return -1
	var mouse: Vector2 = get_local_mouse_position()
	for index: int in TOOL_TIPS.size():
		var vector: String = TOOL_TIPS[index][0]
		var group: Control = get_node(NodePath(vector.get_slice("/", 0)))
		if not group.visible:
			continue
		var corner := Vector2(layout.get_vector(vector))
		var extent: Variant = TOOL_TIPS[index][1]
		var hit_size: Vector2 = Vector2(layout.get_vector(extent)) - corner if extent is String else extent
		var rect := Rect2(group.position + corner, hit_size)
		if rect.has_point(mouse):
			return index
	return -1


func _hide_tool_tip() -> void:
	if is_instance_valid(_tool_tip):
		_tool_tip.queue_free()
	_tool_tip = null


## Centers Main on the screen the first time the window shows.
func _place_first_time() -> void:
	var parent := get_parent() as Control
	if placed or not visible or parent == null:
		return
	placed = true
	position = ((parent.size - size) / 2.0).floor()


## Shows or hides the Detail page; whether it's open is saved (uiOpt2, the window's option), so it opens that way
## again next time (live, the user 2026-10-28).
func toggle_detail() -> void:
	var detail: Control = get_node(DETAIL)
	detail.visible = not detail.visible
	if get_parent() != null:
		WindowPlacement.save_option(WindowPlacement.Id.STATS, get_saved_option(), WindowPlacement.get_screen(self))
	refresh()


## Whether the Detail page is open (the saved option).
func get_saved_option() -> Variant:
	return (get_node(DETAIL) as CanvasItem).visible


## Opens the Detail page when it was left open (none saved: it stays as it is).
func apply_saved_option(value: Variant) -> void:
	if value == null or bool(value) == (get_node(DETAIL) as CanvasItem).visible:
		return
	(get_node(DETAIL) as CanvasItem).visible = bool(value)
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
	# The AP stat against the total (buffs don't change STR..LUK yet, so the total is the equipped one).
	_set_ability(main, "Str", stats.strength, stats.total_strength, stats.total_strength)
	_set_ability(main, "Dex", stats.dexterity, stats.total_dexterity, stats.total_dexterity)
	_set_ability(main, "Int", stats.intelligence, stats.total_intelligence, stats.total_intelligence)
	_set_ability(main, "Luk", stats.luck, stats.total_luck, stats.total_luck)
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
	# Red while a buff changes the weapon attack or attack power (Rage's IndiePAD …), never blue (ui-drawing.md "Stats";
	# Phase 4 audit STAT-04).
	var buffed: bool = (
		stats.attack_power != int(stats.unbuffed.get("attack_power", stats.attack_power))
		or stats.weapon_attack != int(stats.unbuffed.get("weapon_attack", stats.weapon_attack))
	)
	_set_text(detail, "Attack", "%d - %d" % [attack.x, attack.y], ABOVE_BASE_COLOR if buffed else TEXT_COLOR)
	for entry: Array in [
		["Pdd", "physical_defense"],
		["Mad", "magic_attack"],
		["Mdd", "magic_defense"],
		["Acc", "accuracy"],
		["Eva", "avoidability"],
	]:
		_set_compared(
			detail,
			entry[0],
			int(stats.get(entry[1])),
			int(stats.unbuffed.get(entry[1], stats.get(entry[1]))),
		)
	_set_compared(detail, "Crt", stats.critical_rate, stats.critical_rate, "%")
	_set_compared(detail, "Crd", stats.critical_damage + 100, stats.critical_damage + 100, "%")
	# Speed and jump compare the clamped (speed: then less Dark Sight's penalty) value with the unclamped unbuffed one
	# (characters.md, stat display).
	_set_compared(
		detail,
		"Spd",
		stats.get_shown_speed(),
		int(stats.unbuffed.get("total_speed", stats.total_speed)),
		"%",
	)
	_set_compared(
		detail,
		"Jmp",
		clampi(stats.total_jump, SHOWN_JUMP_RANGE.x, SHOWN_JUMP_RANGE.y),
		int(stats.unbuffed.get("total_jump", stats.total_jump)),
		"%",
	)


## The attack range shown (decomp/spec/characters.md "Stat window attack range").
func get_attack_range() -> Vector2i:
	return DamageFormulas.get_shown_attack_range(stats, get_weapon_id.call(), get_projectile_attack.call())


func _set_text(texts: Node, field: String, value: String, color: Color = TEXT_COLOR) -> void:
	var text: UiText = texts.get_node(field)
	text.text = value
	text.color = color


## [param shown] in black when it equals [param unbuffed], "shown (+n)" in red above it, "shown (−n)" in blue
## below it.
func _set_compared(texts: Node, field: String, shown: int, unbuffed: int, unit: String = "") -> void:
	if shown > unbuffed:
		_set_text(texts, field, "%d%s (+%d%s)" % [shown, unit, shown - unbuffed, unit], ABOVE_BASE_COLOR)
	elif shown < unbuffed:
		_set_text(texts, field, "%d%s (%d%s)" % [shown, unit, shown - unbuffed, unit], BELOW_BASE_COLOR)
	else:
		_set_text(texts, field, "%d%s" % [shown, unit])


## STR..LUK (ui-drawing.md "Stats" STR–LUK row): the [param total] alone when it equals the AP stat [param base],
## else "total (base+n)" / "total (base-n)"; red above [param equipped] (the total with equipment, no buffs), blue
## below it, else black, so an equipment bonus stays black. Wider than [constant ABILITY_WIDTH] px it shows
## "total (+...)" / "total (-...)" (the full part's hover box isn't made yet).
func _set_ability(texts: Node, field: String, base: int, total: int, equipped: int) -> void:
	var color: Color = ABOVE_BASE_COLOR if total > equipped else BELOW_BASE_COLOR if total < equipped else TEXT_COLOR
	if total == base:
		_set_text(texts, field, str(total), color)
		return
	var mark: String = "+" if total > base else "-"
	var text: String = "%d (%d%s%d)" % [total, base, mark, absi(total - base)]
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font != null and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > ABILITY_WIDTH:
		text = "%d (%s...)" % [total, mark]
	_set_text(texts, field, text, color)


## [param text] cut with "..." to [constant NAME_WIDTH] px.
func _cut_name(text: String) -> String:
	return TextFormat.cut_to_width(text, Assets.ui_font(FONT_SIZE), FONT_SIZE, NAME_WIDTH)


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


## The canvas named [param frame_name] under [param path].
func _get_frame(path: String, frame_name: String) -> Texture2D:
	var frame: SpriteData = layout.get_named_frame(path, frame_name)
	return frame.texture if frame != null else null


func _spend(stat: String, amount: int) -> void:
	if stats == null or stats.ap <= 0 or amount < 1:
		return
	if not gate.begin(stats.hp > 0, REQUEST_GAP_MS):
		return
	ap_requested.emit(stat, amount)


func _ask_amount(stat: String, stat_name: String) -> void:
	if stats == null or stats.ap <= 0:
		return
	number_wanted.emit(
		AP_PROMPT % stat_name,
		stats.ap,
		1,
		stats.ap,
		func(amount: int) -> void:
			_spend(stat, amount),
	)


func _on_main_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		end_drag()
		if button.pressed:
			try_start_drag(button.position)
	drag_to(event as InputEventMouseMotion)
