## The citizenship contract (characters.md "Citizenship" 5, 9; UI/Citizenship.img/contract, 434 × 350): the clerk's
## oath (67), transfer (68), reactivation (69), renunciation (70) and grade update (71). The background unrolls
## (8 frames), then shows the kind's title art at −origin, the town (Arial 20 bold #54280E) centered on (216, 66)
## over its "villageLine", the headline (SP 6085-6089; Arial 12, "#e" runs in Arial 14 bold) centered in
## (54, 72)-(378, 164) around y 113, and the terms (SP 6090-6093; Arial 13) in (65, 180)-(370, 264), 5 rows with a
## VScr4 bar at (366, 174). A grade update has no terms: the new badge at 2× on (102, 225) with "Citizen", "Appointed by"
## and "New rank assigned" beside it (their places aren't read: L). OK answers yes (both buttons disable), Cancel / Esc
## no. On a success the stamp plays at (312, 120) ((312, 213) for a grade update), and the window closes 2 s later.
class_name CitizenshipContractWindow
extends Control

signal answered(accepted: bool)

const UI_NAME: String = "Citizenship"
const ROOT: String = "contract/"
const OATH: int = 67
const TRANSFER: int = 68
const REACTIVATION: int = 69
const RENUNCIATION: int = 70
const GRADE_UPDATE: int = 71
const HEADLINES: Dictionary[int, String] = {
	OATH: "Do you solemnly swear to become a proud citizen of %s?",
	TRANSFER: "Welcome to %s! Would you like to start your new citizenship here?",
	REACTIVATION: "Welcome back! Would you like to resume your citizenship in %s?",
	RENUNCIATION: "Are you sure you want to renounce your citizenship in %s?",
	GRADE_UPDATE: "Under the protection and authority of #e%s#n, your Citizenship grade has been officially upgraded.\r\nThis promotion recognizes your outstanding service and commitment to our community.\r\nYour influence in #e%s#n continues to grow alongside its prosperity.",
}
const TERMS: Dictionary[int, String] = {
	OATH: "#e[Terms & Conditions]#n\r\n- You may only contribute to one town at a time.\r\n- Your activity in this town begins now as a registered citizen.\r\n- You may renounce your citizenship at any time.",
	TRANSFER: "#e[Warning & Conditions]#n\r\n- Your journey in %s starts today!\r\n- Citizenship in %s (Grade, Home, and Perks) will be frozen.\r\n- A Meso fee will be charged if you choose to return to %s later.",
	REACTIVATION: "#e[Notice]#n\r\n- Reactivation Fee: %s Mesos\r\n- Your previous Grade and Perks will be fully restored.\r\n- If you have an active citizenship elsewhere, it will be frozen.",
	RENUNCIATION: "#e[Warning & Conditions]#n\r\n- Grade and Contribution will be locked until you return.\r\n- Home entry and Specialty Shop access will be suspended.\r\n- A Meso fee will be charged to return to %s later.",
}
const CITIZEN: String = "Citizen"
const APPOINTED_BY: String = "Appointed by"
const NEW_RANK: String = "New rank assigned"
const TOWN_COLOR := Color8(0x54, 0x28, 0x0E)
const TEXT_COLOR := Color8(0x11, 0x0C, 0x06)
const BADGE_SCALE: float = 2.0
const GRADE_TEXT_X: float = 220.0
const GRADE_TEXT_TOPS: Array[float] = [214.0, 236.0, 258.0]
const CLOSE_AFTER_MS: int = 2000
const LINE_HEIGHT: int = 14
## The town name's line (Arial 20 bold) below town_pt.
const TOWN_HEIGHT: float = 24.0

var kind: int = OATH
## The town, the old town (a transfer), the grade, the fee (a reactivation) and the clerk's name.
var town: int = 0
var old_town: int = 0
var grade: int = 0
var fee: int = 0
var clerk_name: String = ""
var _layout: UiLayoutData
var _background: UiAnimation
var _layer: Control
var _headline: Array = []
var _terms: Array = []
var _terms_first: int = 0
var _terms_scroll: UiScrollBar
var _unrolled: bool = false
var _stamp: UiAnimation
var _buttons: Array[TextureButton] = []


static func create(contract_kind: int) -> CitizenshipContractWindow:
	var window := CitizenshipContractWindow.new()
	window.kind = contract_kind
	return window


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	size = Vector2(434, 350)
	_background = UiAnimation.new()
	_background.animation = _layout.get_animation(ROOT + "backgrnd")
	_background.looping = false
	_background.keep_last = true
	_background.finished.connect(_on_unrolled)
	add_child(_background)
	_background.play_once()
	_layer = Control.new()
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.draw.connect(_draw_contents)
	_layer.visible = false
	add_child(_layer)
	_terms_scroll = UiScrollBar.new()
	_terms_scroll.pieces = "VScr4"
	_terms_scroll.position = Vector2(_layout.get_vector(ROOT + "scroll:body2/lt"))
	_terms_scroll.size = Vector2(15, int(_layout.get_value(ROOT + "scroll:body2/length", 100)))
	_terms_scroll.visible = false
	_terms_scroll.scrolled.connect(func(first: int) -> void:
		_terms_first = first
		_layer.queue_redraw())
	add_child(_terms_scroll)
	for entry: Array in [["button:ok", true], ["button:cancel", false]]:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + entry[0])
		Hud.add_button_sounds(button)
		button.visible = false
		add_child(button)
		var accept: bool = entry[1]
		button.pressed.connect(func() -> void: _answer(accept))
		_buttons.append(button)
	_lay_out_texts()


func _on_unrolled() -> void:
	_unrolled = true
	_layer.visible = true
	_terms_scroll.visible = kind != GRADE_UPDATE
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
	_stamp = UiAnimation.new()
	_stamp.animation = _layout.get_animation(ROOT + "stamp")
	_stamp.looping = false
	_stamp.keep_last = true
	var key: String = "stampPos/vector:4" if kind == GRADE_UPDATE else "stampPos/vector:0"
	_stamp.position = Vector2(_layout.get_vector(ROOT + key))
	add_child(_stamp)
	_stamp.play_once()
	get_tree().create_timer(CLOSE_AFTER_MS / 1000.0).timeout.connect(queue_free)


func _town_name(which: int) -> String:
	return Citizenship.TOWN_NAMES.get(which, "")


func _lay_out_texts() -> void:
	var colors: Array = DialogText.COLORS.duplicate()
	colors[0] = TEXT_COLOR
	var headline: String = HEADLINES[kind]
	if kind == GRADE_UPDATE:
		headline = headline % [clerk_name, _town_name(town)]
	else:
		headline = headline % _town_name(town)
	var body_lt := Vector2(_layout.get_vector(ROOT + "vector:body_lt"))
	var body_rb := Vector2(_layout.get_vector(ROOT + "vector:body_rb"))
	_headline = DialogText.layout(headline, int(body_rb.x - body_lt.x), 0, DialogText.DEFAULT_COLOR,
			{"colors": colors})["pieces"]
	if TERMS.has(kind):
		var terms: String = TERMS[kind]
		match kind:
			TRANSFER:
				terms = terms % [_town_name(town), _town_name(old_town), _town_name(old_town)]
			REACTIVATION:
				terms = terms % UiFormat.group_digits(fee)
			RENUNCIATION:
				terms = terms % _town_name(town)
		var terms_lt := Vector2(_layout.get_vector(ROOT + "vector:body2_lt"))
		var terms_rb := Vector2(_layout.get_vector(ROOT + "vector:body2_rb"))
		_terms = DialogText.layout(terms, int(terms_rb.x - terms_lt.x), 0, DialogText.DEFAULT_COLOR,
				{"colors": colors, "font_size": 13, "line_height": LINE_HEIGHT + 1})["pieces"]
		_terms_scroll.set_range(_count_lines(_terms), int(_layout.get_value(ROOT + "body2_Row", 5)), 0)


static func _count_lines(pieces: Array) -> int:
	var tops: Array[int] = []
	for piece: DialogText.Piece in pieces:
		if not piece.rect.position.y in tops:
			tops.append(piece.rect.position.y)
	return tops.size()


func _draw_contents() -> void:
	var title: SpriteAnimationData = _layout.get_animation(ROOT + "title")
	var index: int = clampi(kind - OATH, 0, 4)
	if title != null and index < title.frames.size():
		_layer.draw_texture(title.frames[index].texture, -Vector2(title.frames[index].origin))
	var line: SpriteData = _layout.get_canvas(ROOT + "villageLine")
	if line != null:
		_layer.draw_texture(line.texture, -Vector2(line.origin))
	var town_font: Font = Assets.ui_font(20, true)
	var town_at := Vector2(_layout.get_vector(ROOT + "vector:town_pt"))
	if town_font != null:
		var text: String = _town_name(town)
		var width: float = town_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		_layer.draw_string(town_font, Vector2(floorf(town_at.x - width / 2.0), town_at.y + town_font.get_ascent(20)), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TOWN_COLOR)
	_draw_centered(_headline, Vector2(_layout.get_vector(ROOT + "vector:body_pt")),
			Vector2(_layout.get_vector(ROOT + "vector:body_lt")), Vector2(_layout.get_vector(ROOT + "vector:body_rb")))
	if kind == GRADE_UPDATE:
		_draw_grade()
	else:
		_draw_terms()


## The headline: each line centered on x [param center].x, the block centered on y [param center].y.
func _draw_centered(pieces: Array, center: Vector2, top_left: Vector2, bottom_right: Vector2) -> void:
	if pieces.is_empty():
		return
	var lines: Dictionary[int, Array] = {}
	for piece: DialogText.Piece in pieces:
		lines.get_or_add(piece.rect.position.y, []).append(piece)
	var tops: Array = lines.keys()
	tops.sort()
	var height: float = float(tops[-1]) + LINE_HEIGHT - float(tops[0])
	# Centered on y 113, but never over the town name (the grade update's long headline runs on toward the badge).
	var lowest: float = maxf(top_left.y, Vector2(_layout.get_vector(ROOT + "vector:town_pt")).y + TOWN_HEIGHT)
	var top: float = maxf(minf(center.y - height / 2.0, bottom_right.y - height), lowest)
	var font: Font = Assets.ui_font(12)
	var bold: Font = Assets.ui_font(12, true)
	for line_top: int in tops:
		var line: Array = lines[line_top]
		var right: float = 0.0
		for piece: DialogText.Piece in line:
			right = maxf(right, piece.rect.end.x)
		var x0: float = floorf(center.x - right / 2.0)
		for piece: DialogText.Piece in line:
			if piece.kind != DialogText.Kind.TEXT:
				continue
			var piece_font: Font = bold if piece.bold else font
			_layer.draw_string(piece_font, Vector2(x0 + piece.rect.position.x, top + line_top - tops[0]
					+ piece_font.get_ascent(12)), piece.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, piece.color)


func _draw_terms() -> void:
	var top_left := Vector2(_layout.get_vector(ROOT + "vector:body2_lt"))
	var rows: int = int(_layout.get_value(ROOT + "body2_Row", 5))
	var tops: Array[int] = []
	for piece: DialogText.Piece in _terms:
		if not piece.rect.position.y in tops:
			tops.append(piece.rect.position.y)
	var font: Font = Assets.ui_font(13)
	var bold: Font = Assets.ui_font(13, true)
	for piece: DialogText.Piece in _terms:
		var line: int = tops.find(piece.rect.position.y)
		if line < _terms_first or line >= _terms_first + rows or piece.kind != DialogText.Kind.TEXT:
			continue
		var piece_font: Font = bold if piece.bold else font
		_layer.draw_string(piece_font, top_left + Vector2(piece.rect.position.x, (line - _terms_first) * (LINE_HEIGHT + 1)
				+ piece_font.get_ascent(13)), piece.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, piece.color)


func _draw_grade() -> void:
	var badge: SpriteData = _layout.get_canvas("badge/%d" % clampi(grade - 1, 0, 9))
	if badge != null:
		var drawn: Vector2 = badge.texture.get_size() * BADGE_SCALE
		var center := Vector2(_layout.get_vector(ROOT + "vector:badge"))
		_layer.draw_texture_rect(badge.texture, Rect2(center - drawn / 2.0, drawn), false)
	var font: Font = Assets.ui_font(13)
	if font == null:
		return
	var lines: Array[String] = ["%s: %s" % [CITIZEN, Citizenship.get_grade_name(grade)],
		"%s %s" % [APPOINTED_BY, clerk_name], NEW_RANK]
	for index: int in lines.size():
		_layer.draw_string(font, Vector2(GRADE_TEXT_X, GRADE_TEXT_TOPS[index] + font.get_ascent(13)), lines[index],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT_COLOR)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_answer(false)
		get_viewport().set_input_as_handled()
