## The citizenship contract (characters.md "Citizenship" 5, 9; UI/Citizenship.img/contract, 434 × 350): the clerk's oath
## (67), transfer (68), reactivation (69), renunciation (70) and grade update (71). The background unrolls (8 frames),
## then shows the kind's title art at −origin, the town (Arial 20 bold #54280E) centered on (216, 66) over its
## "villageLine", the headline (SP 6085-6089; Arial 12, "#e" runs in Arial 14 bold) centered in (54, 72)-(378, 164)
## around y 113, and the terms (SP 6090-6093; Arial 13) in (65, 180)-(370, 264), 5 rows with a VScr4 bar at (366, 174).
## A grade update (characters.md 5 "Grade update (71) layout") has no town line or terms: its body (SP 6089) starts at
## (64, 72), wrapped at 324, 15 px a line, Arial 13 (its "#e" names Arial 13 bold, antialiased); the new badge at 2× on
## (102, 225), and beside it at x 155 "Citizen", "Appointed by" and "New rank assigned" (y 180, 208, 236), each over its
## value 13 px lower in Arial 13 bold: the town, the clerk and the grade. OK answers yes (both buttons disable), Cancel / Esc no. On a success the
## stamp plays at (312, 120) ((312, 213) for a grade update), and the window closes 2 s later. Its scene
## (res://ui/<client>/CitizenshipContractWindow.tscn, made by [method build_extras]) holds the unrolling background, the
## title, village line and town, the headline and terms (each with a regular and a bold template piece, copied once per
## laid-out piece), the grade update's badge and lines, the scroll bar, the buttons and the stamp.
class_name CitizenshipContractWindow
extends Control

signal answered(accepted: bool)

const UI_NAME: String = "Citizenship"
const SCENE_NAME: String = "CitizenshipContractWindow"
const ROOT: String = "contract/"
const HEADLINES: Dictionary[int, String] = {
	Citizenship.CONTRACT_OATH: "Do you solemnly swear to become a proud citizen of %s?",
	Citizenship.CONTRACT_TRANSFER: "Welcome to %s! Would you like to start your new citizenship here?",
	Citizenship.CONTRACT_REACTIVATION: "Welcome back! Would you like to resume your citizenship in %s?",
	Citizenship.CONTRACT_RENUNCIATION: "Are you sure you want to renounce your citizenship in %s?",
	Citizenship.CONTRACT_GRADE_UPDATE: (
		"Under the protection and authority of #e%s#n, your Citizenship grade has been officially "
		+ "upgraded.\r\nThis promotion recognizes your outstanding service and commitment to our community.\r\n"
		+ "Your influence in #e%s#n continues to grow alongside its prosperity."
	),
}
const TERMS: Dictionary[int, String] = {
	Citizenship.CONTRACT_OATH: (
		"#e[Terms & Conditions]#n\r\n- You may only contribute to one town at a time.\r\n"
		+ "- Your activity in this town begins now as a registered citizen.\r\n"
		+ "- You may renounce your citizenship at any time."
	),
	Citizenship.CONTRACT_TRANSFER: (
		"#e[Warning & Conditions]#n\r\n- Your journey in %s starts today!\r\n"
		+ "- Citizenship in %s (Grade, Home, and Perks) will be frozen.\r\n"
		+ "- A Meso fee will be charged if you choose to return to %s later."
	),
	Citizenship.CONTRACT_REACTIVATION: (
		"#e[Notice]#n\r\n- Reactivation Fee: %s Mesos\r\n"
		+ "- Your previous Grade and Perks will be fully restored.\r\n"
		+ "- If you have an active citizenship elsewhere, it will be frozen."
	),
	Citizenship.CONTRACT_RENUNCIATION: (
		"#e[Warning & Conditions]#n\r\n- Grade and Contribution will be locked until you return.\r\n"
		+ "- Home entry and Specialty Shop access will be suspended.\r\n"
		+ "- A Meso fee will be charged to return to %s later."
	),
}
const CITIZEN: String = "Citizen"
const APPOINTED_BY: String = "Appointed by"
const NEW_RANK: String = "New rank assigned"
const TOWN_COLOR := Color8(0x54, 0x28, 0x0E)
const TEXT_COLOR := Color8(0x11, 0x0C, 0x06)
const BADGE_SCALE: float = 2.0
const GRADE_TEXT_X: float = 155.0
const GRADE_TEXT_TOPS: Array[float] = [180.0, 208.0, 236.0]
const GRADE_VALUE_DROP: float = 13.0
const GRADE_BODY_AT := Vector2(64, 72)
const GRADE_BODY_WIDTH: int = 324
const GRADE_BODY_PITCH: int = 15
const CLOSE_AFTER_MS: int = 2000

## The contract was signed: the stamp plays and it closes [constant CLOSE_AFTER_MS] later.
var signed: bool = false
const LINE_HEIGHT: int = 14
const HEADLINE_SIZE: int = 12
const TERMS_SIZE: int = 13
const TOWN_SIZE: int = 20
## The town name's line (Arial 20 bold) below town_pt.
const TOWN_HEIGHT: float = 24.0
const WINDOW_SIZE := Vector2(434, 350)
const BACKGROUND: NodePath = ^"Background"
const CONTENT: NodePath = ^"Content"
const TITLE: NodePath = ^"Content/Title"
const TOWN: NodePath = ^"Content/Town"
const HEADLINE: NodePath = ^"Content/Headline"
const TERMS_GROUP: NodePath = ^"Content/Terms"
const GRADE: NodePath = ^"Content/Grade"
const SCROLL: NodePath = ^"Scroll"
const BUTTONS: Array[NodePath] = [^"OK", ^"Cancel"]
const STAMP: NodePath = ^"Stamp"
## The template pieces of the headline and terms groups (hidden; copied per laid-out piece).
const REGULAR_PIECE: NodePath = ^"Regular"
const BOLD_PIECE: NodePath = ^"Bold"

var kind: int = Citizenship.CONTRACT_OATH
## The town, the old town (a transfer), the grade, the fee (a reactivation) and the clerk's name.
var town: int = 0
var old_town: int = 0
var grade: int = 0
var fee: int = 0
var clerk_name: String = ""
var _layout: UiLayoutData
var _terms_first: int = 0
var _terms_scroll: UiScrollBar
var _unrolled: bool = false
var _buttons: Array[TextureButton] = []
## The terms' copied pieces and the line each is on.
var _term_pieces: Array[UiText] = []
var _term_lines: Array[int] = []


static func create(contract_kind: int) -> CitizenshipContractWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as CitizenshipContractWindow
	if window == null:
		window = CitizenshipContractWindow.new()
		window.build_extras()
	window.kind = contract_kind
	return window


## Adds the window's nodes (saved with its scene): the background roll, the contents (hidden until unrolled), the
## terms' scroll bar, OK / Cancel and the stamp.
func build_extras() -> void:
	size = WINDOW_SIZE
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background := UiAnimation.new()
	background.name = String(BACKGROUND)
	background.animation = layout.get_animation(ROOT + "backgrnd")
	background.looping = false
	background.keep_last = true
	add_child(background)
	var content := Control.new()
	content.name = String(CONTENT)
	content.size = size
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.visible = false
	add_child(content)
	var title := TextureRect.new()
	title.name = "Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(title)
	var line: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "villageLine")
	line.name = "VillageLine"
	var line_art: SpriteData = layout.get_canvas(ROOT + "villageLine")
	if line_art != null:
		line.position = -Vector2(line_art.origin)
	content.add_child(line)
	var town_text: UiText = _make_text("Town", TOWN_SIZE, TOWN_COLOR, true)
	town_text.position.y = layout.get_vector(ROOT + "vector:town_pt").y
	content.add_child(town_text)
	content.add_child(_make_piece_group("Headline", HEADLINE_SIZE))
	content.add_child(_make_piece_group("Terms", TERMS_SIZE))
	var grade_group := Control.new()
	grade_group.name = "Grade"
	grade_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(grade_group)
	var badge := TextureRect.new()
	badge.name = "Badge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_SCALE
	grade_group.add_child(badge)
	for index: int in GRADE_TEXT_TOPS.size():
		var grade_line: UiText = _make_text("Line%d" % index, TERMS_SIZE, TEXT_COLOR)
		grade_line.position = Vector2(GRADE_TEXT_X, GRADE_TEXT_TOPS[index])
		grade_group.add_child(grade_line)
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = "VScr4"
	scroll.position = Vector2(layout.get_vector(ROOT + "scroll:body2/lt"))
	scroll.size = Vector2(15, int(layout.get_value(ROOT + "scroll:body2/length", 100)))
	scroll.visible = false
	add_child(scroll)
	for index: int in BUTTONS.size():
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + ["button:ok", "button:cancel"][index])
		button.name = String(BUTTONS[index])
		button.visible = false
		add_child(button)
	var stamp := UiAnimation.new()
	stamp.name = String(STAMP)
	stamp.animation = layout.get_animation(ROOT + "stamp")
	stamp.looping = false
	stamp.keep_last = true
	stamp.playing = false
	stamp.visible = false
	add_child(stamp)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: UiAnimation = get_node(BACKGROUND)
	background.finished.connect(_on_unrolled)
	background.play_once()
	_terms_scroll = get_node(SCROLL)
	_terms_scroll.scrolled.connect(
		func(first: int) -> void:
			_terms_first = first
			_show_term_lines(),
	)
	for index: int in BUTTONS.size():
		var button: TextureButton = get_node(BUTTONS[index])
		var accept: bool = index == 0
		button.pressed.connect(
			func() -> void:
				_answer(accept),
		)
		_buttons.append(button)
	_fill_contents()


func _on_unrolled() -> void:
	_unrolled = true
	(get_node(CONTENT) as CanvasItem).visible = true
	_terms_scroll.visible = kind != Citizenship.CONTRACT_GRADE_UPDATE
	for button: TextureButton in _buttons:
		button.visible = true


func _answer(accept: bool) -> void:
	if not _unrolled:
		return
	for button: TextureButton in _buttons:
		button.disabled = true
	answered.emit(accept)
	if not accept:
		queue_free()


## The server's result (72): a success plays the stamp and closes 2 s later; a failure closes at once.
func show_result(success: bool) -> void:
	if not success:
		queue_free()
		return
	signed = true
	var stamp: UiAnimation = get_node(STAMP)
	var key: String = "stampPos/vector:4" if kind == Citizenship.CONTRACT_GRADE_UPDATE else "stampPos/vector:0"
	stamp.position = Vector2(_layout.get_vector(ROOT + key))
	stamp.play_once()
	get_tree().create_timer(CLOSE_AFTER_MS / 1000.0).timeout.connect(queue_free)


static func _make_text(text_name: String, font_size: int, color: Color, bold: bool = false) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size, bold)
	line.font_size = font_size
	line.color = color
	return line


## A group holding a hidden regular and bold template piece in [param font_size].
static func _make_piece_group(group_name: String, font_size: int) -> Control:
	var group := Control.new()
	group.name = group_name
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for bold: bool in [false, true]:
		var piece: UiText = _make_text(String(BOLD_PIECE if bold else REGULAR_PIECE), font_size, TEXT_COLOR, bold)
		piece.visible = false
		group.add_child(piece)
	return group


func _town_name(which: int) -> String:
	return Citizenship.TOWN_NAMES.get(which, "")


## Fills the contents for the kind: the title, the town, the headline, and the terms or the grade update.
func _fill_contents() -> void:
	var title_art: SpriteAnimationData = _layout.get_animation(ROOT + "title")
	var index: int = clampi(kind - Citizenship.CONTRACT_OATH, 0, 4)
	var title: TextureRect = get_node(TITLE)
	var frame: SpriteData = title_art.frames[index] if title_art != null and index < title_art.frames.size() else null
	title.visible = frame != null
	if frame != null:
		title.texture = frame.texture
		title.position = -Vector2(frame.origin)
		title.size = frame.texture.get_size()
	var town_text: UiText = get_node(TOWN)
	var grade_update: bool = kind == Citizenship.CONTRACT_GRADE_UPDATE
	town_text.visible = not grade_update
	(get_node(^"Content/VillageLine") as CanvasItem).visible = not grade_update
	town_text.text = _town_name(town)
	if town_text.font != null:
		var width: float = town_text.font.get_string_size(town_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TOWN_SIZE).x
		town_text.position.x = floorf(_layout.get_vector(ROOT + "vector:town_pt").x - width / 2.0)
	var colors: Array = DialogText.COLORS.duplicate()
	colors[0] = TEXT_COLOR
	var headline: String = HEADLINES[kind]
	if kind == Citizenship.CONTRACT_GRADE_UPDATE:
		headline = headline % [clerk_name, _town_name(town)]
	else:
		headline = headline % _town_name(town)
	if grade_update:
		_fill_grade_body(
			DialogText.layout(
				headline,
				GRADE_BODY_WIDTH,
				0,
				DialogText.DEFAULT_COLOR,
				{ "colors": colors, "font_size": TERMS_SIZE, "line_height": GRADE_BODY_PITCH },
			)["pieces"]
		)
		(get_node(GRADE) as CanvasItem).visible = true
		_fill_grade()
		return
	var body_lt := Vector2(_layout.get_vector(ROOT + "vector:body_lt"))
	var body_rb := Vector2(_layout.get_vector(ROOT + "vector:body_rb"))
	_fill_headline(
		DialogText.layout(headline, int(body_rb.x - body_lt.x), 0, DialogText.DEFAULT_COLOR, { "colors": colors })[
			"pieces"
		],
		Vector2(_layout.get_vector(ROOT + "vector:body_pt")),
		body_lt,
		body_rb,
	)
	(get_node(GRADE) as CanvasItem).visible = kind == Citizenship.CONTRACT_GRADE_UPDATE
	(get_node(TERMS_GROUP) as CanvasItem).visible = kind != Citizenship.CONTRACT_GRADE_UPDATE
	if kind == Citizenship.CONTRACT_GRADE_UPDATE:
		_fill_grade()
	elif TERMS.has(kind):
		var terms: String = TERMS[kind]
		match kind:
			Citizenship.CONTRACT_TRANSFER:
				terms = terms % [_town_name(town), _town_name(old_town), _town_name(old_town)]
			Citizenship.CONTRACT_REACTIVATION:
				terms = terms % TextFormat.group_digits(fee)
			Citizenship.CONTRACT_RENUNCIATION:
				terms = terms % _town_name(town)
		var terms_lt := Vector2(_layout.get_vector(ROOT + "vector:body2_lt"))
		var terms_rb := Vector2(_layout.get_vector(ROOT + "vector:body2_rb"))
		_fill_terms(
			DialogText.layout(
				terms,
				int(terms_rb.x - terms_lt.x),
				0,
				DialogText.DEFAULT_COLOR,
				{ "colors": colors, "font_size": TERMS_SIZE, "line_height": LINE_HEIGHT + 1 },
			)["pieces"]
		)


## A copy of [param group]'s template piece for [param piece], shown.
static func _add_piece(group: Control, piece: DialogText.Piece) -> UiText:
	var copy: UiText = group.get_node(BOLD_PIECE if piece.bold else REGULAR_PIECE).duplicate() as UiText
	copy.name = "Piece%d" % group.get_child_count()
	copy.text = piece.text
	copy.color = piece.color
	copy.visible = true
	group.add_child(copy)
	return copy


## The headline: each line centered on x [param center].x, the block centered on y [param center].y.
func _fill_headline(pieces: Array, center: Vector2, top_left: Vector2, bottom_right: Vector2) -> void:
	if pieces.is_empty():
		return
	var lines: Dictionary[int, Array] = { }
	for piece: DialogText.Piece in pieces:
		lines.get_or_add(piece.rect.position.y, []).append(piece)
	var tops: Array = lines.keys()
	tops.sort()
	var height: float = float(tops[-1]) + LINE_HEIGHT - float(tops[0])
	# Centered on y 113, but never over the town name (the grade update's long headline runs on toward the badge).
	var lowest: float = maxf(top_left.y, Vector2(_layout.get_vector(ROOT + "vector:town_pt")).y + TOWN_HEIGHT)
	var top: float = maxf(minf(center.y - height / 2.0, bottom_right.y - height), lowest)
	var group: Control = get_node(HEADLINE)
	for line_top: int in tops:
		var line: Array = lines[line_top]
		var right: float = 0.0
		for piece: DialogText.Piece in line:
			right = maxf(right, piece.rect.end.x)
		var x0: float = floorf(center.x - right / 2.0)
		for piece: DialogText.Piece in line:
			if piece.kind == DialogText.Kind.TEXT:
				_add_piece(group, piece).position = Vector2(x0 + piece.rect.position.x, top + line_top - tops[0])


## The grade update's body: left-aligned from [constant GRADE_BODY_AT] in the terms' 13 px pieces (bold antialiased).
func _fill_grade_body(pieces: Array) -> void:
	var group: Control = get_node(TERMS_GROUP)
	group.position = Vector2.ZERO
	group.visible = true
	for piece: DialogText.Piece in pieces:
		if piece.kind != DialogText.Kind.TEXT:
			continue
		var copy: UiText = _add_piece(group, piece)
		if piece.bold:
			copy.font = Assets.ui_font(TERMS_SIZE, true, "arial", true)
		copy.position = GRADE_BODY_AT + Vector2(piece.rect.position)


## The terms' pieces, each on its line; [method _show_term_lines] shows the rows scrolled to.
func _fill_terms(pieces: Array) -> void:
	var tops: Array[int] = []
	for piece: DialogText.Piece in pieces:
		if not piece.rect.position.y in tops:
			tops.append(piece.rect.position.y)
	var group: Control = get_node(TERMS_GROUP)
	group.position = Vector2(_layout.get_vector(ROOT + "vector:body2_lt"))
	for piece: DialogText.Piece in pieces:
		if piece.kind != DialogText.Kind.TEXT:
			continue
		var copy: UiText = _add_piece(group, piece)
		copy.position.x = piece.rect.position.x
		_term_pieces.append(copy)
		_term_lines.append(tops.find(piece.rect.position.y))
	_terms_scroll.set_range(tops.size(), int(_layout.get_value(ROOT + "body2_Row", 5)), 0)
	_show_term_lines()


func _show_term_lines() -> void:
	var rows: int = int(_layout.get_value(ROOT + "body2_Row", 5))
	for index: int in _term_pieces.size():
		var piece: UiText = _term_pieces[index]
		var line: int = _term_lines[index]
		piece.visible = line >= _terms_first and line < _terms_first + rows
		piece.position.y = (line - _terms_first) * (LINE_HEIGHT + 1)


func _fill_grade() -> void:
	var group: Control = get_node(GRADE)
	var badge: SpriteData = _layout.get_canvas("badge/%d" % clampi(grade - 1, 0, 9))
	var badge_rect: TextureRect = group.get_node(^"Badge")
	badge_rect.visible = badge != null
	if badge != null:
		var drawn: Vector2 = badge.texture.get_size() * BADGE_SCALE
		badge_rect.texture = badge.texture
		badge_rect.position = Vector2(_layout.get_vector(ROOT + "vector:badge")) - drawn / 2.0
		badge_rect.size = drawn
	var labels: Array[String] = [CITIZEN, APPOINTED_BY, NEW_RANK]
	var values: Array[String] = [_town_name(town), clerk_name, Citizenship.get_grade_name(grade)]
	var template: UiText = get_node(TERMS_GROUP).get_node(BOLD_PIECE)
	for index: int in labels.size():
		var label: UiText = group.get_node("Line%d" % index)
		label.text = labels[index]
		label.position = Vector2(GRADE_TEXT_X, GRADE_TEXT_TOPS[index])
		var value: UiText = template.duplicate() as UiText
		value.name = "Value%d" % index
		value.font = Assets.ui_font(TERMS_SIZE, true, "arial", true)
		value.text = values[index]
		value.position = label.position + Vector2(0, GRADE_VALUE_DROP)
		value.visible = true
		group.add_child(value)


## The wheel anywhere over the contract scrolls the terms a row a notch (the bar takes the wheel over itself; the user,
## 2026-10-30: like the NPC dialog, whose wheel scrolls its text from anywhere over it).
func _gui_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel == null or not wheel.pressed or not wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	if _terms_scroll != null and _terms_scroll.visible and _terms_scroll.is_scrollable():
		scroll_terms_to(_terms_scroll.first + (1 if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
	accept_event()


## Shows the terms from row [param first] (clamped), moving the bar's thumb with them.
func scroll_terms_to(first: int) -> void:
	_terms_scroll.set_range(_terms_scroll.total, _terms_scroll.page, first)
	_terms_first = _terms_scroll.first
	_show_term_lines()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_answer(false)
		get_viewport().set_input_as_handled()
