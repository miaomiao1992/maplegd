## The quest detail panel (decomp/spec/ui-drawing.md "Quest window" detail panel and "Quest window behavior";
## UI/Quest.img/Quest/quest_info): 305 × 397, a child of the [QuestWindow] at (242, 0) so it moves with the list,
## opened by a click on a row. The quest name (Arial 12 white bold, cut to 145 px) is at (34, 40), the level
## ("Level %d+", "No limit") or "Completed on %s" at (24, 68). The sections run from y 111 inside the clip
## (15, 111, 266, 253), 14 px apart, their text at x 19:
## - Available, not selfStart: "! Talk to NPC %s" (bold blue), with the start NPC's portrait at (241, 99); never a
##   "Spawn Location" line (it reads Etc/NpcLocation.img, which CW doesn't have);
## - In Progress: a summary box (summary_pattern t / c / b) of "#Wsummary#", the summary, demandSummary and
##   placeSummary, then "#Wreward#" and the rewardSummary, each line only when present;
## - the description, QuestInfo "0" / "1" / "2" by tab;
## - Completed: a box of only the rewardSummary.
## In Progress shows Close (Basic's BtHide at (285, 7), as live), Forfeit and the helper button; Completed only
## Close; Available none.
## The text wraps 258 px wide in Arial 12 on 18 px lines (like the NPC dialog; matched to live), a lone LF doesn't
## break and a literal "\r\n" is two breaks (live). A VScr4 scroll bar at (281, 111), 253 tall, scrolls it a line a
## step. The portrait loops the NPC's stand animation at (241, 99). Hovering a chain quest's text shows
## "Chain Quest ( %d / %d )" (SP 3048; the chain's quests done / all) in a one-line tooltip.
## Assumed: #333333 text 5 px below a box's top (matched to live); "Completed on" as YYYY/MM/DD; the portrait anchored at its origin
## (the completing NPC once started). Not drawn yet: "Can be done %d time(s) today" (no live daily quests).
class_name QuestInfoWindow
extends Control

## The player wants to forfeit [param quest_id] (after a confirmation).
signal forfeit_requested(quest_id: int)
## The player wants [param quest_id] on the quest helper.
signal helper_requested(quest_id: int)

const ROOT: String = "Quest/quest_info"
const CLOSE_BUTTON: String = "BtHide"
const CLOSE_AT := Vector2(285, 7)
const PANEL_SIZE := Vector2(305, 397)
const NAME_AT := Vector2(34, 40)
const NAME_WIDTH: float = 145.0
const LEVEL_AT := Vector2(24, 68)
const CLIP := Rect2(15, 111, 266, 253)
## The text's x inside the clip (19 − 15) and its wrap width.
const TEXT_X: int = 4
const TEXT_WIDTH: int = 258
const SECTION_GAP: int = 15
const BOX_TOP: int = 5
const EMPTY_LINE_HEIGHT: int = 13
## Glyphs sit 1 px below their cell's top (live, as in the NPC dialog).
const GLYPH_DROP: int = 1
const BOX_BOTTOM: int = 8
const PORTRAIT_AT := Vector2(241, 99)
const DEFAULT_PORTRAIT_NPC: int = 9010000
const FONT_SIZE: int = 12
## A text line's pitch (DialogText's 16 px cells + 2), the scroll step.
const SCROLL_STEP: int = 18
const SCROLL_AT := Vector2(281, 111)
const SCROLL_LENGTH: int = 253
const SCROLL_PIECES: String = "VScr4"
## StringPool 3048 and the chain position.
const CHAIN_TIP: String = "Chain Quest ( %d / %d )"
const TEXT_COLOR := Color8(0x33, 0x33, 0x33)
## StringPool 4064, 2225, 2224, 2227, 2229 (Forfeit's confirmation).
const TALK_TO_NPC: String = "#e#b! Talk to NPC %s#k#n"
const FORFEIT_QUESTION: String = "Are you sure you want to quit?"
## The helper button's tooltip (String/ToolTipHelp.img Game/Button/QuestAlarm/Desc); its box width is estimated from a
## live screenshot.
const HELPER_TIP: String = "Click the Quest Helper button to track the currently selected quest. Up to 5 quests can be tracked at once."
const HELPER_TIP_WIDTH: int = 265
const TOOL_TIP_DELAY_MS: int = 500
const TOOL_TIP_FROM_MOUSE := Vector2(20, 10)
const LEVEL_TEXT: String = "Level %d+"
const NO_LIMIT: String = "No limit"
const COMPLETED_ON: String = "Completed on %s"
const SUMMARY_HEAD: String = "#Wsummary#"
const REWARD_HEAD: String = "#Wreward#"

var layout: UiLayoutData
## Where the helper button's tooltip shows (set by the HUD).
var tool_tip_layer: Control
## Whether a quest may go on the quest helper now (its "add to helper" button is disabled otherwise).
var can_add_to_helper: Callable = func(_quest_id: int) -> bool: return false
## The quest shown and the list tab it was opened from ([enum QuestWindow.Tab]).
var quest: QuestData
var tab: int = 0

var _hover_ms: int = 0
var _tool_tip: UiToolTip
var _header: String = ""
var _portrait: SpriteAnimationData
var _portrait_player := SpriteAnimationPlayer.new()
var _scroll_bar: UiScrollBar
var _chain_tip: String = ""
var _chain_tool_tip: LineToolTip
## The laid-out sections: {"box": bool, "pieces": Array[DialogText.Piece], "height": int}.
var _sections: Array[Dictionary] = []
var _content_height: int = 0
var _scroll: int = 0
var _body: Control
var _buttons: Dictionary[String, TextureButton] = {}


static func create(quest_layout: UiLayoutData) -> QuestInfoWindow:
	var window := QuestInfoWindow.new()
	window.layout = quest_layout
	window.size = PANEL_SIZE
	return window


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_body = Control.new()
	_body.position = CLIP.position
	_body.size = CLIP.size
	_body.clip_contents = true
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.draw.connect(_draw_body)
	add_child(_body)
	_portrait_player.position = PORTRAIT_AT
	add_child(_portrait_player)
	_scroll_bar = UiScrollBar.new()
	_scroll_bar.pieces = SCROLL_PIECES
	_scroll_bar.position = SCROLL_AT
	_scroll_bar.size = Vector2(15, SCROLL_LENGTH)
	_scroll_bar.scrolled.connect(func(first: int) -> void:
		_scroll = first * SCROLL_STEP
		_body.queue_redraw())
	add_child(_scroll_bar)
	for button_name: String in ["BtGiveup", "BtArlim"]:
		var path: String = ROOT + "/" + button_name
		var button: TextureButton = UiSceneBuilder.make_state_button(layout, path)
		button.position = -Vector2(layout.get_animation(path + "/normal").frames[0].origin)
		add_child(button)
		_buttons[button_name] = button
	# Live CW draws Basic's BtHide (the yellow arrow) where quest_info/BtClose sits.
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), CLOSE_BUTTON)
	close.position = CLOSE_AT
	add_child(close)
	_buttons["BtClose"] = close
	close.pressed.connect(hide)
	_buttons["BtGiveup"].pressed.connect(func() -> void: forfeit_requested.emit(quest.id))
	_buttons["BtArlim"].pressed.connect(func() -> void: helper_requested.emit(quest.id))
	# The helper button's tooltip (String/ToolTipHelp.img Game/Button/QuestAlarm/Desc) after a short hover.
	_buttons["BtArlim"].mouse_entered.connect(func() -> void: _hover_ms = Time.get_ticks_msec())
	_buttons["BtArlim"].mouse_exited.connect(_hide_tool_tip)


## Shows [param shown] as listed in [param list_tab] ([enum QuestWindow.Tab]), its text substituted with
## [param text_context] ([method DialogText.layout]).
func show_quest(shown: QuestData, list_tab: int, records: QuestRecords, text_context: Dictionary) -> void:
	quest = shown
	tab = list_tab
	# 0 Available, 1 In Progress, 2 Completed.
	var state: int = tab
	var lvmin: int = int(quest.start_check.get("lvmin", 0))
	_header = LEVEL_TEXT % lvmin if lvmin > 0 else NO_LIMIT
	if state == 2:
		var date: Dictionary = Time.get_datetime_dict_from_unix_time(records.completed.get(quest.id, 0))
		_header = COMPLETED_ON % ("%04d/%02d/%02d" % [date["year"], date["month"], date["day"]])
	var context: Dictionary = text_context.duplicate()
	var colors: Array = DialogText.COLORS.duplicate()
	colors[0] = TEXT_COLOR
	context["colors"] = colors
	context["lone_lf_breaks"] = false
	context["split_literal_crlf"] = true
	# An empty line is 13 px + the 2-px gap here (live), not the dialog's 16.
	context["empty_line_height"] = EMPTY_LINE_HEIGHT
	context["w_image"] = func(image_name: String) -> Texture2D:
		var icon: SpriteData = layout.get_canvas(ROOT + "/summary_icon/" + image_name)
		return icon.texture if icon != null else null
	_sections.clear()
	_portrait = null
	var info: Dictionary = quest.info
	if state == 0 and int(info.get("selfStart", 0)) == 0:
		var npc: NpcData = Assets.npc(quest.get_start_npc())
		_add_section(TALK_TO_NPC % (npc.npc_name if npc != null else ""), false, context)
	_portrait = _get_portrait(state)
	_chain_tip = _get_chain_tip(records)
	if state == 1:
		var lines: PackedStringArray = []
		for key: String in ["summary", "demandSummary", "placeSummary"]:
			if not str(info.get(key, "")).is_empty():
				lines.append(str(info[key]))
		if not lines.is_empty():
			lines.insert(0, SUMMARY_HEAD)
		if not str(info.get("rewardSummary", "")).is_empty():
			lines.append_array([REWARD_HEAD, str(info["rewardSummary"])])
		if not lines.is_empty():
			_add_section("\r".join(lines), true, context)
	var description: String = str(info.get(str(state), ""))
	if not description.is_empty():
		_add_section(description, false, context)
	if state == 2 and not str(info.get("rewardSummary", "")).is_empty():
		_add_section(str(info["rewardSummary"]), true, context)
	_content_height = 0
	for section: Dictionary in _sections:
		_content_height += int(section["height"]) + SECTION_GAP
	_scroll = 0
	@warning_ignore("integer_division")
	_scroll_bar.set_range(ceili(_content_height / float(SCROLL_STEP)), int(CLIP.size.y) / SCROLL_STEP, 0)
	_show_portrait()
	_buttons["BtClose"].visible = state != 0
	_buttons["BtGiveup"].visible = state == 1
	_buttons["BtArlim"].visible = state == 1
	refresh_buttons()
	visible = true
	queue_redraw()
	_body.queue_redraw()


## The NPC portrait's animation: the start NPC's while startable, else the completing NPC's (then the start NPC's);
## 9010000's when neither is set. Its stand animation, looping.
func _get_portrait(state: int) -> SpriteAnimationData:
	var npc_id: int = quest.get_start_npc()
	if state != 0 and quest.get_complete_npc() != 0:
		npc_id = quest.get_complete_npc()
	var npc: NpcData = Assets.npc(npc_id if npc_id != 0 else DEFAULT_PORTRAIT_NPC)
	return npc.get_animation(&"stand") if npc != null else null


func _show_portrait() -> void:
	_portrait_player.animation = _portrait
	_portrait_player.visible = _portrait != null


## "Chain Quest ( i / n )" for a quest sharing a QuestInfo parent, else "": i = the chain's quests completed (a live
## Hungry Ronnie in progress after its first step showed 1 / 9), n = its quests.
func _get_chain_tip(records: QuestRecords) -> String:
	var parent: String = str(quest.info.get("parent", ""))
	var index: QuestIndexData = Assets.quest_index()
	if parent.is_empty() or index == null:
		return ""
	var members: Array[int] = []
	for quest_id: int in index.quest_ids:
		var member: QuestData = Assets.quest(quest_id)
		if member != null and str(member.info.get("parent", "")) == parent:
			members.append(quest_id)
	var done: int = members.filter(func(quest_id: int) -> bool:
			return records.get_state(quest_id) == QuestRecords.State.COMPLETED).size()
	return CHAIN_TIP % [done, members.size()]


## Re-checks the helper button against the helper's list (it changes while the panel shows).
func refresh_buttons() -> void:
	if quest != null and _buttons.has("BtArlim"):
		_buttons["BtArlim"].disabled = not can_add_to_helper.call(quest.id)


func _add_section(text: String, boxed: bool, context: Dictionary) -> void:
	var laid: Dictionary = DialogText.layout(text, TEXT_WIDTH, 0, DialogText.DEFAULT_COLOR, context)
	var height: int = int(laid["height"]) + (BOX_TOP + BOX_BOTTOM if boxed else 0)
	_sections.append({"box": boxed, "pieces": laid["pieces"], "height": height})


func _draw() -> void:
	if layout == null:
		return
	var background: SpriteData = layout.get_canvas(ROOT + "/backgrnd")
	if background != null:
		draw_texture(background.texture, -Vector2(background.origin))
	if quest == null:
		return
	var bold: Font = Assets.ui_font(FONT_SIZE, true)
	var font: Font = Assets.ui_font(FONT_SIZE)
	if bold != null:
		draw_string(bold, NAME_AT + Vector2(0, bold.get_ascent(FONT_SIZE)),
				QuestWindow.cut_text(bold, FONT_SIZE, quest.quest_name, NAME_WIDTH), HORIZONTAL_ALIGNMENT_LEFT, -1,
				FONT_SIZE, Color.WHITE)
	if font != null:
		draw_string(font, LEVEL_AT + Vector2(0, font.get_ascent(FONT_SIZE)), _header,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)


func _draw_body() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	var bold: Font = Assets.ui_font(FONT_SIZE, true)
	var top: SpriteData = layout.get_canvas(ROOT + "/summary_pattern/t")
	var middle: SpriteData = layout.get_canvas(ROOT + "/summary_pattern/c")
	var bottom: SpriteData = layout.get_canvas(ROOT + "/summary_pattern/b")
	var y: int = -_scroll
	for section: Dictionary in _sections:
		var height: int = section["height"]
		var text_top: int = y
		if section["box"] and top != null and middle != null and bottom != null:
			_body.draw_texture(top.texture, Vector2(0, y))
			_body.draw_texture_rect(middle.texture, Rect2(0, y + BOX_TOP, middle.texture.get_width(),
					height - BOX_TOP - BOX_BOTTOM), false)
			_body.draw_texture(bottom.texture, Vector2(0, y + height - BOX_BOTTOM))
			text_top += BOX_TOP
		for piece: DialogText.Piece in section["pieces"]:
			var at := Vector2(piece.rect.position) + Vector2(TEXT_X, text_top)
			if piece.kind == DialogText.Kind.IMAGE:
				_body.draw_texture(piece.texture, at)
			elif piece.kind == DialogText.Kind.TEXT:
				var piece_font: Font = bold if piece.bold else font
				if piece_font != null:
					_body.draw_string(piece_font, at + Vector2(0, GLYPH_DROP + piece_font.get_ascent(FONT_SIZE)), piece.text,
							HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, piece.color)
		y += height + SECTION_GAP


func _process(_delta: float) -> void:
	_update_chain_tool_tip()
	var button: TextureButton = _buttons.get("BtArlim")
	var hovering: bool = button != null and button.visible and button.is_hovered()
	if not hovering:
		_hide_tool_tip()
		return
	if tool_tip_layer == null or Time.get_ticks_msec() - _hover_ms < TOOL_TIP_DELAY_MS:
		return
	if _tool_tip == null:
		_tool_tip = UiToolTip.show_text(HELPER_TIP, HELPER_TIP_WIDTH)
		tool_tip_layer.add_child(_tool_tip)
	_tool_tip.global_position = (get_global_mouse_position() + TOOL_TIP_FROM_MOUSE).floor()


## The chain tooltip while the mouse is over a chain quest's text.
func _update_chain_tool_tip() -> void:
	var over: bool = visible and not _chain_tip.is_empty() and tool_tip_layer != null \
			and Rect2(CLIP.position, CLIP.size - Vector2(15, 0)).has_point(get_local_mouse_position()) \
			and get_viewport().gui_get_hovered_control() == self
	if not over:
		if _chain_tool_tip != null:
			_chain_tool_tip.queue_free()
			_chain_tool_tip = null
		return
	if _chain_tool_tip == null:
		_chain_tool_tip = LineToolTip.show_text(_chain_tip)
		tool_tip_layer.add_child(_chain_tool_tip)
	LineToolTip.place(_chain_tool_tip, tool_tip_layer)


func _hide_tool_tip() -> void:
	if _tool_tip != null:
		_tool_tip.queue_free()
		_tool_tip = null


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	accept_event()
	if click.button_index != MOUSE_BUTTON_WHEEL_UP and click.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	var step: int = -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
	_scroll_bar.set_range(_scroll_bar.total, _scroll_bar.page, clampi(_scroll_bar.first + step, 0,
			_scroll_bar.get_last_first()))
	_scroll = _scroll_bar.first * SCROLL_STEP
	_body.queue_redraw()
