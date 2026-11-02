## The NPC script dialog (CUtilDlgEx style 0, popup flag 0; decomp/spec/ui-drawing.md "The NPC dialog", npcs.md
## "Script dialogs"): the NPC's portrait and name tag on the left, its rich text ([DialogText], 340 px wide, margin 8;
## margin 2 for the input kinds) at (158, 23), and the type's buttons. Its scene (res://ui/<client>/NpcDialog.tscn,
## made by [method build_extras]) holds UI/UtilDlgEx.img "UtilDlgEx": "t" at the top, "c" tiled from y 28, "s" at
## the bottom, the portrait, the "bar" name tag, the input box and every button (shown per type).
## Height: the text's height, at least 110, + 106 (Say, YesNo, Accept, Menu: text at y 23); the input kinds take the
## text's height, at least 110, + 96 and center the text in it. Text taller than 240 px (by more than 8 px steps)
## shows 240 px with Basic's VScr4 scroll bar at (495, 23) (ui-drawing.md "NPC dialog scrolling, icon names,
## codes"), the text 4 px further left: max((textH − 240) / 8, 1) + 1 positions, 8 px each; the arrows step one and
## the track max(positions / 16, 2), repeating every 50 ms while held; the wheel over the text area (x 155–509) one a
## notch; the keyboard selection scrolls into view. Hovering an item or skill icon (or "#z" text) shows its name box
## (or, with a ':' in the code or "#z", the full item tooltip) at the cursor + (20, 20). A menu has a Next button too
## (unless param 0x400), which picks the selected item (M). Buttons: Prev (w − 128, h − 77), Next (w − 78,
## h − 77), OK instead of Next (w − 54, h − 26), End Chat (9, h − 26), Yes / No (w − 108 / w − 54, h − 26), Accept
## / Decline (w − 130 / w − 65, h − 26), the input kinds' OK (w − 54, h − 26). The portrait is centered on x 80.
## The input box: the edit at (textX + 2, textY + textH + 5), 211 × 14, in Arial 12 black, starting all selected,
## inside a black 1-px border with a white fill.
## Placement (CUtilDlgEx__CreateAndPlace_q 0x142ABF7B0): Say / YesNo / Accept / Menu open where the last of them
## closed (UI position 1620, kept on screen), else centered; the input kinds always centered (the host does it).
## It is modal: the mouse and keys go only to it. A press inside it off the buttons reveals the whole text; the top
## strip (y 0–22) drags it. Keys (they never finish the reveal): Enter presses the focused button, else Say → Next,
## YesNo / Accept → End Chat, Menu → the selected item, the input kinds → OK; Esc → End Chat; Y / N → Yes / No; the
## move-left / right keys move the button focus in creation order (wrapping), move-up / down the menu selection
## (stopping at the ends); the NPC Chat key → the focused button or Next in a Say, the selected item in a Menu. Buttons and menu items work
## while the text is still revealing (1 character per 30-ms update).
## Answers go out through [signal answered]: Say NEXT / PREV (OK = Next), YesNo and Accept YES / NO, Menu the item,
## AskNumber / AskText the value, and null when End Chat or Esc closed it.
class_name NpcDialog
extends MapleWindow

## The player answered (null: the dialog was closed); the dialog then frees itself.
signal answered(type: int, answer: Variant)
## The input was refused: the host shows [param text] in a notice and the dialog stays open.
signal notice_wanted(text: String)

const UI_NAME: String = "NpcDialog"
const DIALOG_UI: String = "UtilDlgEx"
const FRAME: String = "UtilDlgEx"
const TOP: NodePath = ^"Top"
const CENTER: NodePath = ^"Center"
const BOTTOM: NodePath = ^"Bottom"
const PORTRAIT: NodePath = ^"Portrait"
## The keyboard-focused button's frame ([method _set_focused]).
const FOCUS_FRAME: NodePath = ^"FocusFrame"
## The player's avatar, when the player speaks.
const PLAYER_AVATAR: NodePath = ^"PlayerAvatar"
const NAME_TAG: NodePath = ^"NameTag"
const NAME: NodePath = ^"NameTag/Name"
const TEXT: NodePath = ^"Text"
const INPUT: NodePath = ^"Input"
const INPUT_BOX: NodePath = ^"InputBox"
## Buttons: node name, UtilDlgEx piece.
## The keyboard focus order: the order the client creates the buttons in (npcs.md Script dialogs 8): Say [Prev,
## Next or OK, End chat], Yes / No and Accept [Yes / Accept / Start, No / Decline / Later, End chat]; menus [End chat,
## Next].
const FOCUS_ORDER: Array[String] = ["Prev", "Next", "OK", "Yes", "Accept", "Start", "No", "Decline", "Later", "Close"]
const MENU_FOCUS_ORDER: Array[String] = ["Close", "Next"]
const BUTTONS: Dictionary[String, String] = {
	"Prev": "BtPrev",
	"Next": "BtNext",
	"OK": "BtOK",
	"Close": "BtClose",
	"Yes": "BtYes",
	"No": "BtNo",
	"Accept": "BtQYes",
	"Decline": "BtQNo",
	# The Accept dialog's pair when the player speaks (param 0x10; ui-drawing.md Accept).
	"Start": "BtQStart",
	"Later": "BtQAfter",
}
const WIDTH: int = 529
const TOP_HEIGHT: int = 28
const BOTTOM_HEIGHT: int = 58
const TEXT_AT := Vector2i(158, 23)
const LAYOUT_WIDTH: int = 340
const CLIP_INSET: int = 1
const CLIP_WIDTH: int = 338
const MARGIN: int = 8
const INPUT_MARGIN: int = 2
const MIN_TEXT_HEIGHT: int = 110
## Taller text gets a scroll bar when it is at least two 8-px steps over; less than that grows the dialog.
const MAX_TEXT_HEIGHT: int = 240
const SCROLL_STEP: int = 8
const SCROLL_REPEAT_MS: int = 50
const TRACK_STEP_DIVISOR: int = 16
const TRACK_STEP_MIN: int = 2
## The wheel scrolls over this part of the dialog (x).
const WHEEL_AREA := Vector2(155, 510)
## AskMenu's param that hides its Next button.
const PARAM_NO_MENU_NEXT: int = 0x400
## Param 0x01 leaves End Chat out (ui-drawing.md "The NPC dialog").
const PARAM_NO_END_CHAT: int = 0x01
const SCROLL_BAR: NodePath = ^"ScrollBar"
const SCROLL_SKIN: String = "VScr4"
const SCROLL_BAR_GAP: int = 1
## The text moves this much left when the scroll bar shows.
const SCROLLED_TEXT_SHIFT: int = 4
const HEIGHT_EXTRA: int = 106
const INPUT_HEIGHT_EXTRA: int = 96
const MENU_EXTRA: int = 5
## The drag strip's height.
const DRAG_HEIGHT: int = 23
## The portrait's first frame is centered on x 80 with its bottom at y 23 + (visible − (h + 9)) / 2 + h, the name
## tag's top 4 px above that bottom (live, Heena and Roger; the RE confirmed it as 23 + (visible − (h + 23)) / 2 + 7).
const PORTRAIT_X: int = 80
const PORTRAIT_TAG_ALLOWANCE: int = 9
const NAME_TAG_OVERLAP: int = 4
## The tall case (h + 23 > visible): the portrait's bottom at H − 71, the bar's top 1 px above it (RE 2026-10-22).
const TALL_PORTRAIT_BOTTOM_FROM_BOTTOM: int = 71
const TALL_NAME_TAG_OVERLAP: int = 1
## The portrait plays the first special action only when the NPC has more than this many.
const PORTRAIT_SPECIALS: int = 2
## Dialog param bit 0x08: the portrait is drawn mirrored (npcs.md "Script dialogs" 6; RE 2026-10-29,
## CUtilDlgEx__CreateSpeaker_q's put_flip(param & 8)).
const PARAM_MIRRORED: int = 0x08
## [constant NpcDialogs.PARAM_PLAYER_LEFT] keeps the normal layout. With [constant NpcDialogs.PARAM_SPEAKER_RIGHT]
## (0x02 the player, 0x04 the NPC) the layout flips (ui-drawing.md "The NPC dialog"): the it / ic / is frame (ic tiled
## every 13 px), the text at x 23, the speaker and its name bar on x 450 (the player facing left), Prev and Next
## 130 px further left.
const RIGHT_TEXT_X: int = 23
const RIGHT_PORTRAIT_X: int = 450
const RIGHT_BUTTON_SHIFT: int = 130
const RIGHT_FRAME_PIECES: Array[String] = ["it", "ic", "is"]
const FRAME_PIECES: Array[String] = ["t", "c", "s"]
## The player's avatar: its stand frame 0, still, feet on x 80 and 3 px below the portrait's bottom (tall case H − 72),
## the name bar's top on the feet line (ui-drawing.md "Player speaker", RE 2026-10-28; the height is M).
const PLAYER_FEET_DROP: int = 3
const TALL_PLAYER_FEET_FROM_BOTTOM: int = 72
const NAME_TAG_SIZE := Vector2i(121, 23)
const NAME_FONT_SIZE: int = 11
## The name's top inside the tag (live).
const NAME_TEXT_Y: int = 4
## Button corners from the window's bottom-right (Close from its bottom-left).
const PREV_FROM_CORNER := Vector2i(128, 77)
const NEXT_FROM_CORNER := Vector2i(78, 77)
const OK_FROM_CORNER := Vector2i(54, 26)
## End Chat's x: 10 in the live menu capture (the code's 9; M for Say).
const CLOSE_AT_FROM_BOTTOM := Vector2i(10, 26)
const YES_FROM_CORNER := Vector2i(108, 26)
const NO_FROM_CORNER := Vector2i(54, 26)
const ACCEPT_FROM_CORNER := Vector2i(130, 26)
const DECLINE_FROM_CORNER := Vector2i(65, 26)
## The input box: below the text, 211 × 14 inside its border.
const INPUT_GAP: int = 5
const INPUT_SIZE := Vector2i(211, 14)
const INPUT_TEXT_COLOR := Color.BLACK
const SELECTION_COLOR := Color8(0, 0, 127)
const SELECTED_TEXT_COLOR := Color.WHITE
const CARET_BLINK_MS: int = 300
## AskNumber holds a 64-bit number: at most 19 digits.
const MAX_DIGITS: int = 19
## The characters a number answer takes.
const DIGIT_ZERO: int = 48
const DIGIT_NINE: int = 57
## Refusals (StringPool 1161, 1164, 1165 for the 64-bit AskNumber, 1167 for AskText's minimum).
const ONLY_NUMBERS: String = "Only numbers are allowed."
const TOO_LOW: String = "You must enter a value of\r\n%d higher."
const TOO_HIGH: String = "You cannot enter a value\r\nhigher than %d."
const TOO_SHORT: String = "Please enter at least %d characters."
## Typewriter: one character per update.
const REVEAL_INTERVAL_MS: float = 30.0

## Where the last Say / YesNo / Accept / Menu dialog closed (UI position 1620), null before any.
static var saved_position: Variant = null

## The dialog type (an [NpcScript] constant).
var type: int = NpcDialogs.SAY
## Tells whether a key event is bound to the NPC Chat action (set by the host).
var is_npc_chat_key: Callable = func(_event: InputEventKey) -> bool:
	return false
var _minimum: int = 0
var _maximum: int = 0
var _input_text: String = ""
var _input_selected: bool = true
var _blink_ms: float = 0.0
var _reveal_ms: float = 0.0
var _answered: bool = false
## The keyboard-focused button, or null.
var _focused: TextureButton
## The shown buttons in the order the client creates them ([constant FOCUS_ORDER]).
var _focus_order: Array[TextureButton] = []
## The portrait's looping animation, the point its frames' origins sit on, the frame shown and the time into it.
var _portrait_animation: SpriteAnimationData
var _portrait_anchor := Vector2.ZERO
var _portrait_frame: int = -1
var _portrait_ms: float = 0.0
## The portrait is the NPC's sprite as it is, mirrored only when the dialog's param has bit 0x08 (RE 2026-10-29: the
## spec had it the other way; live, the Sleepywood cab's sign reads "TAXI").
var _portrait_mirrored: bool = false
## The speaker is on the right ([constant NpcDialogs.PARAM_SPEAKER_RIGHT]): the flipped layout.
var _speaker_right: bool = false


func _init() -> void:
	drag_height = DRAG_HEIGHT


## A dialog of [param dialog_type] from NPC [param npc_id] showing [param text]; [param extra] holds the type's
## fields (Say "prev" / "next", the input kinds "default" / "min" / "max"), [param context] the text's
## substitutions ([method DialogText.layout]).
static func create(
	npc_id: int,
	dialog_type: int,
	text: String,
	extra: Dictionary,
	context: Dictionary = { },
) -> NpcDialog:
	var dialog := UiSceneBuilder.instantiate(UI_NAME) as NpcDialog
	if dialog == null:
		dialog = NpcDialog.new()
		dialog.build_extras()
	dialog.set_up(npc_id, dialog_type, text, extra, context)
	return dialog


## Whether this type opens at the saved position (CreateAndPlace_q: kinds 0, 1 and 6).
static func is_placed_by_save(dialog_type: int) -> bool:
	return dialog_type in [NpcDialogs.SAY, NpcDialogs.YES_NO, NpcDialogs.ACCEPT, NpcDialogs.ASK_MENU]


## Adds the dialog's nodes, so its scene holds them.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(DIALOG_UI)
	if layout == null:
		return
	for entry: Array in [[TOP, "t"], [CENTER, "c"], [BOTTOM, "s"]]:
		var rect: TiledTextureRect = UiSceneBuilder.make_tiled_canvas(layout, "%s/%s" % [FRAME, entry[1]])
		rect.name = String(entry[0])
		add_child(rect)
	(get_node(CENTER) as Control).position.y = TOP_HEIGHT
	var portrait := TextureRect.new()
	portrait.name = String(PORTRAIT)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)
	var focus_frame := TextureRect.new()
	focus_frame.name = String(FOCUS_FRAME)
	focus_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_frame.visible = false
	add_child(focus_frame)
	var avatar := Avatar.new()
	avatar.name = String(PLAYER_AVATAR)
	avatar.visible = false
	add_child(avatar)
	var tag: TextureRect = UiSceneBuilder.make_canvas(layout, "%s/bar" % FRAME)
	tag.name = String(NAME_TAG)
	add_child(tag)
	var label := UiText.new()
	label.name = String(NAME).get_file()
	label.font = Assets.ui_font(NAME_FONT_SIZE)
	label.font_size = NAME_FONT_SIZE
	label.size = Vector2(NAME_TAG_SIZE)
	tag.add_child(label)
	var view := DialogTextView.new()
	view.name = String(TEXT)
	view.position = Vector2(TEXT_AT)
	view.bullet = layout.get_canvas("%s/dot0" % FRAME).texture
	view.hovered_bullet = layout.get_canvas("%s/dot1" % FRAME).texture
	add_child(view)
	var bar := UiScrollBar.new()
	bar.name = String(SCROLL_BAR)
	bar.pieces_ui = "Basic"
	bar.pieces = SCROLL_SKIN
	bar.visible = false
	add_child(bar)
	# The input box: a black 1-px border around a white fill, under the edit.
	var input_box := Control.new()
	input_box.name = String(INPUT_BOX)
	input_box.visible = false
	input_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(input_box)
	for entry: Array in [["Border", Color.BLACK], ["Fill", Color.WHITE]]:
		var rect := ColorRect.new()
		rect.name = entry[0]
		rect.color = entry[1]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		input_box.add_child(rect)
	var input := Control.new()
	input.name = String(INPUT)
	input.visible = false
	input.mouse_filter = Control.MOUSE_FILTER_IGNORE
	input.clip_contents = true
	input.size = Vector2(INPUT_SIZE)
	add_child(input)
	# The typed text, its selection highlight and the caret.
	var selection := ColorRect.new()
	selection.name = "Selection"
	selection.color = SELECTION_COLOR
	selection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	input.add_child(selection)
	var typed := UiText.new()
	typed.name = "Text"
	typed.font = Assets.ui_font(DialogText.FONT_SIZE)
	typed.font_size = DialogText.FONT_SIZE
	input.add_child(typed)
	var caret := ColorRect.new()
	caret.name = "Caret"
	caret.color = INPUT_TEXT_COLOR
	caret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	input.add_child(caret)
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_state_button(layout, "%s/%s" % [FRAME, BUTTONS[button_name]])
		button.name = button_name
		button.visible = false
		add_child(button)
	size = Vector2(WIDTH, TOP_HEIGHT + BOTTOM_HEIGHT)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_button("Prev").pressed.connect(_reply.bind(NpcDialogs.PREV))
	_button("Next").pressed.connect(
		func() -> void:
			# A menu's Next picks the selected item (M).
			if type == NpcDialogs.ASK_MENU:
				if _text_view().selected >= 0:
					_reply(_text_view().selected)
			else:
				_reply(NpcDialogs.NEXT),
	)
	_button("OK").pressed.connect(_on_ok)
	_button("Close").pressed.connect(_reply.bind(null))
	_button("Yes").pressed.connect(_reply.bind(NpcDialogs.YES))
	_button("No").pressed.connect(_reply.bind(NpcDialogs.NO))
	_button("Accept").pressed.connect(_reply.bind(NpcDialogs.YES))
	_button("Decline").pressed.connect(_reply.bind(NpcDialogs.NO))
	_button("Start").pressed.connect(_reply.bind(NpcDialogs.YES))
	_button("Later").pressed.connect(_reply.bind(NpcDialogs.NO))
	(get_node(TEXT) as DialogTextView).menu_chosen.connect(_reply)
	(get_node(SCROLL_BAR) as UiScrollBar).scrolled.connect(
		func(first: int) -> void:
			_text_view().scroll = first * SCROLL_STEP,
	)
	_text_view().tip_piece_changed.connect(_show_tip)


func _button(button_name: String) -> TextureButton:
	return get_node(button_name) as TextureButton


func _text_view() -> DialogTextView:
	return get_node(TEXT) as DialogTextView


func _is_input() -> bool:
	return type == NpcDialogs.ASK_TEXT or type == NpcDialogs.ASK_NUMBER


func _is_yes_no() -> bool:
	return type == NpcDialogs.YES_NO or type == NpcDialogs.ACCEPT


func set_up(npc_id: int, dialog_type: int, text: String, extra: Dictionary, context: Dictionary) -> void:
	type = dialog_type
	var input_kind: bool = _is_input()
	var npc_context: Dictionary = context.duplicate()
	npc_context["npc_layout"] = true
	var laid: Dictionary = DialogText.layout(
		text,
		LAYOUT_WIDTH,
		INPUT_MARGIN if input_kind else MARGIN,
		DialogText.DEFAULT_COLOR,
		npc_context,
	)
	var text_height: int = int(laid["height"]) + (MENU_EXTRA if type == NpcDialogs.ASK_MENU else 0)
	var visible_height: int = maxi(text_height, MIN_TEXT_HEIGHT)
	@warning_ignore("integer_division")
	var scrolled: bool = (
		not input_kind and text_height > MAX_TEXT_HEIGHT and (text_height - MAX_TEXT_HEIGHT) / SCROLL_STEP > 1
	)
	# Only a scrolled text is cut to 240: one just past it (less than two 8-px steps over) grows the dialog instead
	# (ui-drawing.md "Text area height"; the user, Rina's menu at 255 px).
	if scrolled:
		visible_height = MAX_TEXT_HEIGHT
	var height: int = visible_height + (INPUT_HEIGHT_EXTRA if input_kind else HEIGHT_EXTRA)
	size = Vector2(WIDTH, height)
	(get_node(CENTER) as Control).size = Vector2(WIDTH, height - BOTTOM_HEIGHT - TOP_HEIGHT)
	(get_node(BOTTOM) as Control).position.y = height - BOTTOM_HEIGHT
	var view: DialogTextView = _text_view()
	@warning_ignore("integer_division")
	var text_y: int = TEXT_AT.y + ((visible_height - text_height) / 2 if input_kind else 0)
	_speaker_right = int(extra.get("param", 0)) & NpcDialogs.PARAM_SPEAKER_RIGHT != 0
	_show_frame_pieces()
	var text_x: int = (RIGHT_TEXT_X if _speaker_right else TEXT_AT.x) - (SCROLLED_TEXT_SHIFT if scrolled else 0)
	# The clip rect starts 1 px in: (textX + 1, textY + 1), 338 by visible − 2 (ui-drawing.md "Rich-text layout").
	view.position = Vector2(text_x, text_y) + Vector2(CLIP_INSET, CLIP_INSET)
	view.size = Vector2(CLIP_WIDTH, visible_height - 2 * CLIP_INSET)
	view.origin = -Vector2(CLIP_INSET, CLIP_INSET)
	view.cull_height = visible_height
	view.clip_contents = true
	view.pieces = laid["pieces"]
	view.revealed = 0
	view.scroll = 0
	# The 15-px cells hold the glyphs' drop already.
	view.glyph_drop = 0
	view.bold_font = Assets.ui_font(DialogText.FONT_SIZE, true, "arial", true)
	var bar: UiScrollBar = get_node(SCROLL_BAR)
	bar.visible = scrolled
	if scrolled:
		bar.position = Vector2(text_x + LAYOUT_WIDTH + SCROLL_BAR_GAP, text_y)
		bar.size.y = visible_height
		@warning_ignore("integer_division")
		var last: int = maxi((text_height - MAX_TEXT_HEIGHT) / SCROLL_STEP, 1)
		@warning_ignore("integer_division")
		var page: int = visible_height / SCROLL_STEP
		bar.set_range(last + page, page, 0)
		@warning_ignore("integer_division")
		bar.page_step = maxi((last + 1) / TRACK_STEP_DIVISOR, TRACK_STEP_MIN)
		bar.repeat_ms = SCROLL_REPEAT_MS
	_portrait_mirrored = int(extra.get("param", 0)) & PARAM_MIRRORED != 0
	var player_speaks: int = NpcDialogs.PARAM_PLAYER_LEFT | NpcDialogs.PARAM_PLAYER_RIGHT
	if int(extra.get("param", 0)) & player_speaks != 0 and context.get("look") is Array:
		_set_player_speaker(context, visible_height, height)
	else:
		_set_speaker(npc_id, visible_height, height)
	_set_buttons(extra, height)
	var input: Control = get_node(INPUT)
	input.visible = input_kind
	if input_kind:
		input.position = Vector2(TEXT_AT.x + 2, text_y + text_height + INPUT_GAP)
		_minimum = int(extra.get("min", 0))
		_maximum = int(extra.get("max", 0))
		_input_text = str(extra.get("default", ""))
	_show_input_box()
	_show_input()


## The player as the speaker: their avatar's still stand frame facing the text, their name on the bar.
func _set_player_speaker(context: Dictionary, visible_height: int, height: int) -> void:
	_portrait_animation = null
	(get_node(PORTRAIT) as CanvasItem).visible = false
	var avatar: Avatar = get_node(PLAYER_AVATAR)
	avatar.visible = true
	avatar.wear(context["look"])
	# Facing the text: right on the left side, left on the right side.
	avatar.show_action(avatar.stand_action, _speaker_right)
	var tall: int = avatar.get_height()
	@warning_ignore("integer_division")
	var feet: int = TEXT_AT.y + (visible_height - (tall + NAME_TAG_SIZE.y)) / 2 + tall + PLAYER_FEET_DROP
	if tall + NAME_TAG_SIZE.y > visible_height:
		feet = height - TALL_PLAYER_FEET_FROM_BOTTOM
	avatar.position = Vector2(_get_speaker_x(), feet)
	(get_node(NAME_TAG) as Control).position = Vector2(_get_speaker_x() - 60, feet)
	_show_name(str(context.get("name", "")))


## The NPC's standing frame and its name tag.
func _set_speaker(npc_id: int, visible_height: int, height: int) -> void:
	(get_node(PORTRAIT) as CanvasItem).visible = true
	(get_node(PLAYER_AVATAR) as CanvasItem).visible = false
	var npc: NpcData = Assets.npc(npc_id)
	_portrait_animation = get_portrait_animation(npc)
	var frame: SpriteData = _portrait_animation.frames[0] if _portrait_animation != null else null
	var portrait_size: Vector2i = Vector2i(frame.texture.get_size()) if frame != null else Vector2i.ZERO
	@warning_ignore("integer_division")
	var bottom: int = TEXT_AT.y + (visible_height - (portrait_size.y + PORTRAIT_TAG_ALLOWANCE)) / 2 + portrait_size.y
	var tag_top: int = bottom - NAME_TAG_OVERLAP
	# Taller than the text area with its tag: the portrait sits on H − 71 and the bar 1 px above that.
	if portrait_size.y + NAME_TAG_SIZE.y > visible_height:
		bottom = height - TALL_PORTRAIT_BOTTOM_FROM_BOTTOM
		tag_top = bottom - TALL_NAME_TAG_OVERLAP
	if frame != null:
		@warning_ignore("integer_division")
		_portrait_anchor = Vector2(_get_speaker_x() - portrait_size.x / 2, bottom - portrait_size.y) + _get_origin(
			frame
		)
		_portrait_frame = -1
		_portrait_ms = 0.0
		_show_portrait_frame(0)
	var tag: Control = get_node(NAME_TAG)
	tag.position = Vector2(_get_speaker_x() - 60, tag_top)
	_show_name(npc.npc_name if npc != null else "")


## The speaker's x: 80, or 450 on the right ([member _speaker_right]).
func _get_speaker_x() -> int:
	return RIGHT_PORTRAIT_X if _speaker_right else PORTRAIT_X


## The frame's pieces for the layout: t / c / s, or it / ic / is with the speaker on the right.
func _show_frame_pieces() -> void:
	var layout: UiLayoutData = Assets.ui_layout(DIALOG_UI)
	if layout == null:
		return
	var names: Array[String] = RIGHT_FRAME_PIECES if _speaker_right else FRAME_PIECES
	for index: int in names.size():
		var piece: SpriteData = layout.get_canvas("%s/%s" % [FRAME, names[index]])
		var rect: TiledTextureRect = get_node([TOP, CENTER, BOTTOM][index])
		if piece != null and rect.texture != piece.texture:
			rect.texture = piece.texture


## [param shown_name] on the name bar, cut to it and centered.
func _show_name(shown_name: String) -> void:
	var label: UiText = get_node(NAME)
	label.text = _cut_name(shown_name, label.font)
	if label.font != null:
		var text_width: float = label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x
		label.position = Vector2(floorf((NAME_TAG_SIZE.x - text_width) / 2.0), NAME_TEXT_Y)


## The portrait's animation (RE 2026-10-22): the NPC's first special action (its image's first child that isn't
## info, stand, move or condition*) when it has more than [constant PORTRAIT_SPECIALS] of them, else "stand",
## looped with every frame's delay.
static func get_portrait_animation(npc: NpcData) -> SpriteAnimationData:
	if npc == null:
		return null
	var shown: SpriteAnimationData = null
	if npc.actions.size() > PORTRAIT_SPECIALS:
		shown = npc.get_animation(npc.actions[0])
	if shown == null or shown.frames.is_empty():
		shown = npc.get_animation(&"stand")
	return shown if shown != null and not shown.frames.is_empty() else null


## Shows portrait frame [param index], placed by its origin so the frames stay aligned.
func _show_portrait_frame(index: int) -> void:
	if _portrait_animation == null or index == _portrait_frame:
		return
	_portrait_frame = index
	var frame: SpriteData = _portrait_animation.frames[index]
	var portrait: TextureRect = get_node(PORTRAIT)
	portrait.texture = frame.texture
	portrait.size = frame.texture.get_size() if frame.texture != null else Vector2.ZERO
	portrait.flip_h = _portrait_mirrored
	portrait.position = _portrait_anchor - _get_origin(frame)


## [param frame]'s origin within its shown (possibly mirrored) image.
func _get_origin(frame: SpriteData) -> Vector2:
	if not _portrait_mirrored or frame.texture == null:
		return Vector2(frame.origin)
	return Vector2(frame.texture.get_width() - frame.origin.x, frame.origin.y)


## [param text] cut to the 121-px name tag with "..." (Font__TruncateWithEllipsis_q).
static func _cut_name(text: String, font: Font) -> String:
	# Trailing spaces go before the "..." is added (Font__TruncateWithEllipsis_q).
	return TextFormat.cut_to_width(text, font, NAME_FONT_SIZE, NAME_TAG_SIZE.x, TextFormat.ELLIPSIS, true)


func _set_buttons(extra: Dictionary, height: int) -> void:
	var corner := Vector2(WIDTH, height)
	var shown: Dictionary[String, Vector2] = { }
	if int(extra.get("param", 0)) & PARAM_NO_END_CHAT == 0:
		shown["Close"] = Vector2(CLOSE_AT_FROM_BOTTOM.x, height - CLOSE_AT_FROM_BOTTOM.y)
	match type:
		NpcDialogs.SAY:
			var shift := Vector2(RIGHT_BUTTON_SHIFT if _speaker_right else 0, 0)
			if bool(extra.get("prev", false)):
				shown["Prev"] = corner - Vector2(PREV_FROM_CORNER) - shift
			if bool(extra.get("next", false)):
				shown["Next"] = corner - Vector2(NEXT_FROM_CORNER) - shift
			else:
				shown["OK"] = corner - Vector2(OK_FROM_CORNER)
		NpcDialogs.YES_NO:
			shown["Yes"] = corner - Vector2(YES_FROM_CORNER)
			shown["No"] = corner - Vector2(NO_FROM_CORNER)
		NpcDialogs.ACCEPT:
			var player: bool = int(extra.get("param", 0)) & NpcDialogs.PARAM_PLAYER_LEFT != 0
			shown["Start" if player else "Accept"] = corner - Vector2(ACCEPT_FROM_CORNER)
			shown["Later" if player else "Decline"] = corner - Vector2(DECLINE_FROM_CORNER)
		NpcDialogs.ASK_TEXT, NpcDialogs.ASK_NUMBER:
			shown["OK"] = corner - Vector2(OK_FROM_CORNER)
		NpcDialogs.ASK_MENU:
			if int(extra.get("param", 0)) & PARAM_NO_MENU_NEXT == 0:
				shown["Next"] = corner - Vector2(NEXT_FROM_CORNER)
	for button_name: String in BUTTONS:
		var button: TextureButton = _button(button_name)
		button.visible = shown.has(button_name)
		if button.visible:
			button.position = shown[button_name]
	var order: Array[String] = MENU_FOCUS_ORDER if type == NpcDialogs.ASK_MENU else FOCUS_ORDER
	_focus_order.clear()
	for button_name: String in order:
		if shown.has(button_name):
			_focus_order.append(_button(button_name))


func _process(delta: float) -> void:
	_step_portrait(delta)
	_follow_tips()
	if _is_input():
		_blink_ms += delta * 1000.0
		_show_input()
	var view: DialogTextView = _text_view()
	if view.is_fully_revealed():
		return
	_reveal_ms += delta * 1000.0
	while _reveal_ms >= REVEAL_INTERVAL_MS and not view.is_fully_revealed():
		_reveal_ms -= REVEAL_INTERVAL_MS
		view.revealed += 1


## Advances the portrait's loop by [param delta] seconds.
func _step_portrait(delta: float) -> void:
	if _portrait_animation == null or _portrait_animation.frames.size() < 2:
		return
	_portrait_ms += delta * 1000.0
	var index: int = maxi(_portrait_frame, 0)
	var delay: int = maxi(_portrait_animation.frames[index].delay, 1)
	while _portrait_ms >= delay:
		_portrait_ms -= delay
		index = (index + 1) % _portrait_animation.frames.size()
		delay = maxi(_portrait_animation.frames[index].delay, 1)
	_show_portrait_frame(index)


## The input box around the edit: shown for an input dialog, (−3, −3) from the edit, its width + 3 by 18.
func _show_input_box() -> void:
	var input_box: Control = get_node(INPUT_BOX)
	input_box.visible = _is_input()
	if not input_box.visible:
		return
	var input: Control = get_node(INPUT)
	var box := Rect2(input.position - Vector2(3, 3), Vector2(INPUT_SIZE.x + 3, 18))
	var border: ColorRect = input_box.get_node(^"Border")
	border.position = box.position
	border.size = box.size
	var fill: ColorRect = input_box.get_node(^"Fill")
	fill.position = box.grow(-1).position
	fill.size = box.grow(-1).size


## The typed text (white on the selection while selected) and the blinking caret after it.
func _show_input() -> void:
	var input: Control = get_node(INPUT)
	if not input.visible:
		return
	var font: Font = Assets.ui_font(DialogText.FONT_SIZE)
	if font == null:
		return
	var width: float = font.get_string_size(_input_text, HORIZONTAL_ALIGNMENT_LEFT, -1, DialogText.FONT_SIZE).x
	var ascent: float = font.get_ascent(DialogText.FONT_SIZE)
	var selection: ColorRect = input.get_node(^"Selection")
	selection.visible = _input_selected and not _input_text.is_empty()
	selection.size = Vector2(width, ascent)
	var typed: UiText = input.get_node(^"Text")
	typed.text = _input_text
	typed.color = SELECTED_TEXT_COLOR if _input_selected else INPUT_TEXT_COLOR
	var caret: ColorRect = input.get_node(^"Caret")
	caret.visible = int(_blink_ms / CARET_BLINK_MS) % 2 == 0
	caret.position = Vector2(width, 0.0)
	caret.size = Vector2(1.0, ascent)


## Whether [param y] is within the text area's height (the scroll bar's span; the wheel scrolls only there).
func _is_over_text(y: float) -> bool:
	var bar: Control = get_node(SCROLL_BAR)
	return y >= bar.position.y and y < bar.position.y + bar.size.y


## The hover box of [param piece] (null hides it): an item's or skill's name, or the full item tooltip.
func _show_tip(piece: DialogText.Piece) -> void:
	for old: Node in get_tree().get_nodes_in_group(&"npc_dialog_tip"):
		old.queue_free()
	if piece == null:
		return
	var cursor: Vector2 = get_global_mouse_position()
	if piece.item_id != 0 and piece.full_tip:
		var item: ItemData = Assets.item(piece.item_id)
		if item == null:
			return
		var full: ItemToolTip = ItemToolTip.show_item(item)
		full.top_level = true
		full.z_index = 100
		full.add_to_group(&"npc_dialog_tip")
		add_child(full)
		full.global_position = (cursor + TextToolTip.CURSOR_OFFSET).floor()
		return
	var shown: String = ""
	if piece.item_id != 0:
		var item: ItemData = Assets.item(piece.item_id)
		shown = item.item_name if item != null else ""
	elif piece.skill_id != 0:
		var skill: SkillData = Assets.skill(piece.skill_id)
		shown = skill.skill_name if skill != null else ""
	if shown.is_empty():
		return
	var tip := TextToolTip.new()
	tip.add_to_group(&"npc_dialog_tip")
	add_child(tip)
	tip.show_name(shown, cursor)


## The hover box follows the cursor at + (20, 20), kept on the screen (live 2026-10-25_09-43-44).
func _follow_tips() -> void:
	var cursor: Vector2 = get_global_mouse_position()
	for tip: Node in get_tree().get_nodes_in_group(&"npc_dialog_tip"):
		var shown := tip as Control
		if shown == null or shown.is_queued_for_deletion():
			continue
		shown.global_position = (cursor + TextToolTip.CURSOR_OFFSET * shown.scale).floor()
		LineToolTip.keep_on_screen(shown)


func _exit_tree() -> void:
	for old: Node in get_tree().get_nodes_in_group(&"npc_dialog_tip"):
		old.queue_free()


## Scrolls the text to step [param first] (clamped), moving the bar's thumb with it.
func _scroll_to_step(first: int) -> void:
	var bar: UiScrollBar = get_node(SCROLL_BAR)
	bar.set_range(bar.total, bar.page, first)
	_text_view().scroll = bar.first * SCROLL_STEP


## A drag step moves the dialog with the cursor, unsnapped.
func _get_drag_position(motion: InputEventMouseMotion, grab: Vector2) -> Vector2:
	return (position + motion.position - grab).round()


func _gui_input(event: InputEvent) -> void:
	# The wheel over the dialog scrolls the text a step a notch.
	var wheel := event as InputEventMouseButton
	if (
		wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		and (get_node(SCROLL_BAR) as CanvasItem).visible and wheel.position.x >= WHEEL_AREA.x
		and wheel.position.x < WHEEL_AREA.y and _is_over_text(wheel.position.y)
	):
		var bar: UiScrollBar = get_node(SCROLL_BAR)
		_scroll_to_step(bar.first + (1 if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
		accept_event()
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_text_view().reveal_all()
			end_drag()
			try_start_drag(button.position)
		else:
			end_drag()
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if drag_to(motion):
		accept_event()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	# Modal: every key press is the dialog's.
	get_viewport().set_input_as_handled()
	if _is_input():
		_type_key(key)
		return
	if key.echo:
		return
	var view: DialogTextView = _text_view()
	if key.keycode == KEY_ESCAPE:
		_reply(null)
	elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		if _focused != null:
			_focused.pressed.emit()
		elif type == NpcDialogs.SAY:
			_reply(NpcDialogs.NEXT)
		elif _is_yes_no():
			_reply(null)
		elif type == NpcDialogs.ASK_MENU and view.selected >= 0:
			_reply(view.selected)
	elif _is_yes_no() and key.keycode in [KEY_Y, KEY_N]:
		_reply(NpcDialogs.YES if key.keycode == KEY_Y else NpcDialogs.NO)
	elif is_npc_chat_key.call(key):
		if type == NpcDialogs.SAY:
			if _focused != null:
				_focused.pressed.emit()
			else:
				_reply(NpcDialogs.NEXT)
		elif type == NpcDialogs.ASK_MENU and view.selected >= 0:
			_reply(view.selected)
	elif key.is_action(&"move_left") or key.is_action(&"move_right"):
		_move_focus(1 if key.is_action(&"move_right") else -1)
	elif key.is_action(&"move_up") or key.is_action(&"move_down"):
		view.move_selection(1 if key.is_action(&"move_down") else -1)
		# The selection scrolls into view.
		if (get_node(SCROLL_BAR) as CanvasItem).visible:
			@warning_ignore("integer_division")
			_scroll_to_step(view.get_scroll_to(view.selected, view.cull_height, SCROLL_STEP) / SCROLL_STEP)


## The input kinds' typing: Enter is OK, Esc closes, Backspace deletes; typing replaces the starting selection.
## AskNumber takes digits only.
func _type_key(key: InputEventKey) -> void:
	_blink_ms = 0.0
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if not key.echo:
				_on_ok()
			return
		KEY_ESCAPE:
			if not key.echo:
				_reply(null)
			return
		KEY_BACKSPACE:
			_input_text = "" if _input_selected else _input_text.left(-1)
			_input_selected = false
			return
	if not TextFilter.is_typable(key.unicode):
		return
	if _input_selected:
		_input_text = ""
		_input_selected = false
	var character: String = char(key.unicode)
	if type == NpcDialogs.ASK_NUMBER:
		# Only the digits 0-9.
		if key.unicode >= DIGIT_ZERO and key.unicode <= DIGIT_NINE and _input_text.length() < MAX_DIGITS:
			_input_text += character
	elif _maximum <= 0 or _input_text.length() < _maximum:
		_input_text += character


## Moves the keyboard focus [param step] buttons along the order the client made them in, not their x (npcs.md
## Script dialogs 8): Right goes forward (the first press to the first), Left back (the first press to the last),
## both wrapping, End chat included; the focused one gets its "keyFocused" frame on top.
func _move_focus(step: int) -> void:
	var buttons: Array[TextureButton] = _focus_order
	if buttons.is_empty():
		return
	var index: int = buttons.find(_focused)
	if index < 0:
		index = 0 if step > 0 else buttons.size() - 1
	else:
		index = posmod(index + step, buttons.size())
	_set_focused(buttons[index])


## The "keyFocused" art is a frame drawn on top of the button, which keeps its own look (ui-drawing.md: a layer added
## over the button; UtilDlgEx's is 2 px larger each way, so centered on it). It used to replace the button's art,
## leaving only the outline (the user, 2026-10-29).
func _set_focused(button: TextureButton) -> void:
	_focused = button
	var frame: TextureRect = get_node(FOCUS_FRAME)
	frame.texture = button.texture_focused
	frame.visible = button.texture_focused != null
	if frame.visible:
		frame.size = button.texture_focused.get_size()
		frame.position = button.position + ((button.size - frame.size) / 2.0).floor()
		move_child(frame, -1)


## OK: Next in a Say; the input kinds check their value first (a refusal asks for a notice and stays open).
func _on_ok() -> void:
	match type:
		NpcDialogs.ASK_NUMBER:
			if not _input_text.is_empty() and not _input_text.is_valid_int():
				notice_wanted.emit(ONLY_NUMBERS)
				return
			var value: int = _input_text.to_int()
			if value < _minimum:
				notice_wanted.emit(TOO_LOW % _minimum)
			elif value > _maximum:
				notice_wanted.emit(TOO_HIGH % _maximum)
			else:
				_reply(value)
		NpcDialogs.ASK_TEXT:
			if _input_text.length() < _minimum:
				notice_wanted.emit(TOO_SHORT % _minimum)
			else:
				_reply(_input_text)
		_:
			_reply(NpcDialogs.NEXT)


func _reply(answer: Variant) -> void:
	if _answered:
		return
	_answered = true
	if is_placed_by_save(type):
		saved_position = position
	# Gone before the answer goes out, so a dialog the answer opens (the client-local quest chains) can show.
	queue_free()
	answered.emit(type, answer)
