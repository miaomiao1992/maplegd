## The quest detail panel (decomp/spec/ui-drawing.md "Quest window" detail panel and "Quest window behavior";
## UI/Quest.img/Quest/quest_info): 305 × 397, a child of the [QuestWindow] at (242, 0) so it moves with the list,
## opened by a click on a row. The quest name (Arial 12 white bold, cut to 145 px) is at (34, 40), the level
## ("Level %d+", "No limit") or "Completed on %s" at (24, 68). The sections run from y 111 inside the clip
## (15, 111, 266, 253), 14 px apart, their text at x 19:
## - Available, not selfStart: "! Talk to NPC %s" (bold blue), with the start NPC's portrait at (241, 99); never a
##   "Spawn Location" line (it reads Etc/NpcLocation.img, which CW doesn't have);
## - In Progress: a summary box (summary_pattern t / c / b) of "#Wsummary#", the summary and demandSummary, " ",
##   "#Wmap#" and the placeSummary, " ", "#Wreward#" and the rewardSummary, each only when present;
## - the description, QuestInfo "0" / "1" / "2" by tab (#333333 on In Progress, #666666 elsewhere);
## - Completed: a box of only the rewardSummary.
## Each string is its own entry with a 1-px margin (none for the start guide); a box's text starts 4 px below its
## top and its bottom piece follows the last entry. In Progress shows Close (Basic's BtHide at (285, 7), as live),
## Forfeit and the helper button; Completed only Close; Available none.
## The text wraps 258 px wide in Arial 12 on 18 px lines; a lone LF doesn't break and a literal "\r\n" is two
## breaks. A VScr4 scroll bar at (281, 111) (live; the code says 284), 253 tall, scrolls 8 px a position. The
## portrait loops the NPC dialog's portrait animation at (241, 99); hovering it shows the NPC's name. Hovering an In
## Progress chain quest's text shows "Chain Quest ( %d / %d )" (SP 3048; the chain's quests done / all). Both
## tooltips are one-line ones at the cursor + (20, 20).
## Assumed: the chain tooltip's hover area (not found in the code); "Completed on" as YYYY/MM/DD; the portrait
## anchored at its origin (the completing NPC once started). Not drawn yet: "Can be done %d time(s) today" (no live
## daily quests). Its scene (res://ui/<client>/QuestInfoWindow.tscn, made by [method build_extras]) holds the
## background, the name and level lines, the body layer, the portrait, the scroll bar and the buttons.
class_name QuestInfoWindow
extends Control

## The player wants to forfeit [param quest_id] (after a confirmation).
signal forfeit_requested(quest_id: int)
## The player wants [param quest_id] on the quest helper.
signal helper_requested(quest_id: int)

const ROOT: String = "Quest/quest_info"
const QUEST_UI: String = "Quest"
const SCENE_NAME: String = "QuestInfoWindow"
const QUEST_NAME: NodePath = ^"QuestName"
const LEVEL: NodePath = ^"Level"
const BODY: NodePath = ^"Body"
const PORTRAIT: NodePath = ^"Portrait"
const SCROLL: NodePath = ^"ScrollBar"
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
const SECTION_GAP: int = 14
## Each string is its own entry, padded by this margin on every side (the start guide has none).
const ENTRY_MARGIN: int = 1
## The summary box: its text starts below the 4-px top piece; the bottom piece follows the last entry.
const BOX_TEXT_TOP: int = 4
const EMPTY_LINE_HEIGHT: int = 12
## Glyphs sit 1 px below their cell's top (live, as in the NPC dialog).
const GLYPH_DROP: int = 1
const PORTRAIT_AT := Vector2(241, 99)
const DEFAULT_PORTRAIT_NPC: int = 9010000
const FONT_SIZE: int = 12
## A text line's pitch (DialogText's 16 px cells + 2), the scroll step.
const SCROLL_STEP: int = 8
const SCROLL_AT := Vector2(281, 111)
const SCROLL_LENGTH: int = 253
const SCROLL_PIECES: String = "VScr4"
## StringPool 3048 and the chain position.
const CHAIN_TIP: String = "Chain Quest ( %d / %d )"
## The In Progress description and every box are #333333; the other tabs' descriptions #666666.
const TEXT_COLOR := Color8(0x33, 0x33, 0x33)
const FADED_TEXT_COLOR := Color8(0x66, 0x66, 0x66)
## The hover tooltips sit at the cursor + (20, 20).
const TOOL_TIP_OFFSET := Vector2(20, 20)
## The portrait's hover area is centered on x 231 and ends at y 110.
const PORTRAIT_HOVER_BOTTOM := Vector2(231, 110)
## StringPool 4064, 2225, 2224, 2227, 2229 (Forfeit's confirmation).
const TALK_TO_NPC: String = "#e#b! Talk to NPC %s#k#n"
const FORFEIT_QUESTION: String = "Are you sure you want to quit?"
## The helper button's tooltip (String/ToolTipHelp.img Game/Button/QuestAlarm/Desc).
const HELPER_TIP: String = (
	"Click the Quest Helper button to track the currently selected quest. Up to 5 quests can be tracked at " + "once."
)
const LEVEL_TEXT: String = "Level %d+"
const NO_LIMIT: String = "No limit"
const COMPLETED_ON: String = "Completed on %s"
const SUMMARY_HEAD: String = "#Wsummary#"
const MAP_HEAD: String = "#Wmap#"
const REWARD_HEAD: String = "#Wreward#"

var layout: UiLayoutData
## Where the helper button's tooltip shows (set by the HUD).
var tool_tip_layer: Control
## Whether a quest may go on the quest helper now (its "add to helper" button is disabled otherwise).
var can_add_to_helper: Callable = func(_quest_id: int) -> bool:
	return false
## Whether the quest helper is full (set by the HUD): the add button isn't made then.
var helper_full: Callable = func() -> bool:
	return false
## The quest shown and the list tab it was opened from ([enum QuestWindow.Tab]).
var quest: QuestData
var tab: int = 0

var _header: String = ""
var _portrait: SpriteAnimationData
var _portrait_player: SpriteAnimationPlayer
var _scroll_bar: UiScrollBar
var _chain_tip: String = ""
var _tool_tip: LineToolTip
var _portrait_npc: NpcData
## The laid-out sections: {"box": bool, "pieces": Array[DialogText.Piece], "height": int}.
var _sections: Array[Dictionary] = []
var _content_height: int = 0
var _scroll: int = 0
var _body: Control
var _buttons: Dictionary[String, TextureButton] = { }

var _repaint_queued: bool = false


## Makes the layer's nodes again at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_add_body.call_deferred()


static func create(quest_layout: UiLayoutData) -> QuestInfoWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as QuestInfoWindow
	if window == null:
		window = QuestInfoWindow.new()
		window.build_extras()
	window.layout = quest_layout
	return window


## Adds the panel's nodes (saved with its scene): the background, the quest's name and level lines, the clipped body
## (drawn), the NPC portrait, the scroll bar and BtGiveup / BtArlim / BtClose.
func build_extras() -> void:
	var art: UiLayoutData = Assets.ui_layout(QUEST_UI)
	size = PANEL_SIZE
	var background: SpriteData = art.get_canvas(ROOT + "/backgrnd")
	var rect: TextureRect = UiSceneBuilder.make_canvas(art, ROOT + "/backgrnd")
	if background != null:
		rect.position = -Vector2(background.origin)
	_add(rect, "Background")
	for entry: Array in [[QUEST_NAME, true, NAME_AT], [LEVEL, false, LEVEL_AT]]:
		var label := UiText.new()
		# Bold is the real Arial Bold, antialiased; the regular face isn't (ui-drawing.md quest window "Fonts").
		label.font = Assets.ui_font(FONT_SIZE, entry[1], "arial", entry[1])
		label.font_size = FONT_SIZE
		label.color = Color.WHITE
		label.position = entry[2]
		_add(label, String(entry[0]))
	var body := Control.new()
	body.position = CLIP.position
	body.size = CLIP.size
	body.clip_contents = true
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(body, String(BODY))
	var portrait := SpriteAnimationPlayer.new()
	portrait.position = PORTRAIT_AT
	_add(portrait, String(PORTRAIT))
	var scroll := UiScrollBar.new()
	scroll.pieces = SCROLL_PIECES
	scroll.position = SCROLL_AT
	scroll.size = Vector2(15, SCROLL_LENGTH)
	_add(scroll, String(SCROLL))
	for button_name: String in ["BtGiveup", "BtArlim"]:
		var path: String = ROOT + "/" + button_name
		var button: TextureButton = UiSceneBuilder.make_state_button(art, path)
		button.position = -Vector2(art.get_animation(path + "/normal").frames[0].origin)
		_add(button, button_name)
	# Live CW draws Basic's BtHide (the yellow arrow) where quest_info/BtClose sits.
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), CLOSE_BUTTON)
	close.position = CLOSE_AT
	_add(close, "BtClose")


func _add(node: CanvasItem, node_name: String) -> void:
	node.name = node_name
	add_child(node)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_body = get_node(BODY)
	_portrait_player = get_node(PORTRAIT)
	_scroll_bar = get_node(SCROLL)
	_scroll_bar.scrolled.connect(
		func(first: int) -> void:
			_scroll = first * SCROLL_STEP
			_queue_repaint(),
	)
	for button_name: String in ["BtGiveup", "BtArlim", "BtClose"]:
		_buttons[button_name] = get_node(button_name)
	_buttons["BtClose"].pressed.connect(hide)
	_buttons["BtGiveup"].pressed.connect(
		func() -> void:
			forfeit_requested.emit(quest.id),
	)
	_buttons["BtArlim"].pressed.connect(
		func() -> void:
			helper_requested.emit(quest.id),
	)
	# The helper button's tooltip (String/ToolTipHelp.img Game/Button/QuestAlarm/Desc; ui.md 24a).
	ButtonToolTip.attach(
		_buttons["BtArlim"],
		HELPER_TIP,
		func() -> Control:
			return tool_tip_layer,
	)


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
	# An empty line is 12 px + the 2-px gap here (live 2026-10-23_09-24-04; the spec says 13), not the dialog's 16.
	context["empty_line_height"] = EMPTY_LINE_HEIGHT
	context["w_image"] = func(image_name: String) -> Texture2D:
		var icon: SpriteData = layout.get_canvas(ROOT + "/summary_icon/" + image_name)
		return icon.texture if icon != null else null
	var description_context: Dictionary = context.duplicate()
	if state != 1:
		var faded: Array = colors.duplicate()
		faded[0] = FADED_TEXT_COLOR
		description_context["colors"] = faded
	_sections.clear()
	_portrait = null
	var info: Dictionary = quest.info
	if state == 0 and int(info.get("selfStart", 0)) == 0:
		var npc: NpcData = Assets.npc(quest.get_start_npc())
		_add_section([TALK_TO_NPC % (npc.npc_name if npc != null else "")], false, context, 0)
	_portrait = _get_portrait(state)
	_chain_tip = _get_chain_tip(records)
	if state == 1:
		# "#Wsummary#", summary, demandSummary, " ", "#Wmap#", placeSummary, " ", "#Wreward#", rewardSummary; each
		# only when present.
		var lines: Array[String] = []
		for key: String in ["summary", "demandSummary"]:
			if not str(info.get(key, "")).is_empty():
				lines.append(str(info[key]))
		if not lines.is_empty():
			lines.insert(0, SUMMARY_HEAD)
		if not str(info.get("placeSummary", "")).is_empty():
			lines.append_array([" ", MAP_HEAD, str(info["placeSummary"])])
		if not str(info.get("rewardSummary", "")).is_empty():
			lines.append_array([" ", REWARD_HEAD, str(info["rewardSummary"])])
		if not lines.is_empty():
			_add_section(lines, true, context, ENTRY_MARGIN)
	var description: String = str(info.get(str(state), ""))
	if not description.is_empty():
		_add_section([description], false, description_context, ENTRY_MARGIN)
	if state == 2 and not str(info.get("rewardSummary", "")).is_empty():
		_add_section([str(info["rewardSummary"])], true, context, ENTRY_MARGIN)
	_content_height = 0
	for section: Dictionary in _sections:
		_content_height += int(section["height"]) + (SECTION_GAP if _content_height > 0 else 0)
	_scroll = 0
	# Positions: 0 when it fits, else ceil((H - 253) / 8) + 1; a track click moves max(positions / 16, 2).
	var overflow: int = _content_height - int(CLIP.size.y)
	var positions: int = ceili(overflow / float(SCROLL_STEP)) + 1 if overflow > 0 else 0
	@warning_ignore("integer_division")
	var track_step: int = maxi(positions / 16, 2)
	_scroll_bar.set_range(maxi(positions - 1, 0) + track_step, track_step, 0)
	_show_portrait()
	_buttons["BtClose"].visible = state != 0
	_buttons["BtGiveup"].visible = state == 1
	# The "add to helper" button exists only while the helper holds fewer than 5 quests (ui-drawing.md, 2003).
	_buttons["BtArlim"].visible = state == 1 and not helper_full.call()
	refresh_buttons()
	(get_node(QUEST_NAME) as UiText).text = TextFormat.cut_to_width(
		quest.quest_name,
		(get_node(QUEST_NAME) as UiText).font,
		FONT_SIZE,
		NAME_WIDTH,
	)
	(get_node(LEVEL) as UiText).text = _header
	visible = true
	_queue_repaint()


## The NPC portrait's animation: the start NPC's while startable, else the completing NPC's (then the start NPC's);
## 9010000's when neither is set. It loops the same animation as the NPC dialog's portrait.
func _get_portrait(state: int) -> SpriteAnimationData:
	var npc_id: int = quest.get_start_npc()
	if state != 0 and quest.get_complete_npc() != 0:
		npc_id = quest.get_complete_npc()
	_portrait_npc = Assets.npc(npc_id if npc_id != 0 else DEFAULT_PORTRAIT_NPC)
	return NpcDialog.get_portrait_animation(_portrait_npc)


func _show_portrait() -> void:
	_portrait_player.animation = _portrait
	_portrait_player.visible = _portrait != null


## "Chain Quest ( i / n )" for a quest sharing a QuestInfo parent, else "": i = the chain's quests completed (a live
## Hungry Ronnie in progress after its first step showed 1 / 9), n = its quests.
func _get_chain_tip(records: QuestRecords) -> String:
	var parent: String = str(quest.info.get("parent", ""))
	var index: QuestIndexData = Assets.quest_index()
	# Only In Progress rows have a chain position.
	if parent.is_empty() or index == null or tab != 1:
		return ""
	var members: Array[int] = []
	for quest_id: int in index.quest_ids:
		var member: QuestData = Assets.quest(quest_id)
		if member != null and str(member.info.get("parent", "")) == parent:
			members.append(quest_id)
	var done: int = members \
			.filter(
		func(quest_id: int) -> bool:
			return records.get_state(quest_id) == QuestRecords.State.COMPLETED,
	) \
			.size()
	return CHAIN_TIP % [done, members.size()]


## Re-checks the helper button against the helper's list (it changes while the panel shows).
func refresh_buttons() -> void:
	if quest != null and _buttons.has("BtArlim"):
		_buttons["BtArlim"].disabled = not can_add_to_helper.call(quest.id)


## Adds a section of [param texts], each its own entry padded by [param margin].
func _add_section(texts: Array, boxed: bool, context: Dictionary, margin: int) -> void:
	var entries: Array[Dictionary] = []
	var height: int = 0
	for text: String in texts:
		var laid: Dictionary = DialogText.layout(text, TEXT_WIDTH, 0, DialogText.DEFAULT_COLOR, context)
		var entry_height: int = int(laid["height"]) + 2 * margin
		entries.append({ "pieces": laid["pieces"], "top": height, "margin": margin })
		height += entry_height
	if boxed:
		var bottom: SpriteData = layout.get_canvas(ROOT + "/summary_pattern/b")
		height += BOX_TEXT_TOP + (bottom.texture.get_height() if bottom != null else 0)
	_sections.append({ "box": boxed, "entries": entries, "height": height })


func _add_body() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_body)
	var font: Font = Assets.ui_font(FONT_SIZE)
	var bold: Font = Assets.ui_font(FONT_SIZE, true, "arial", true)
	var top: SpriteData = layout.get_canvas(ROOT + "/summary_pattern/t")
	var middle: SpriteData = layout.get_canvas(ROOT + "/summary_pattern/c")
	var bottom: SpriteData = layout.get_canvas(ROOT + "/summary_pattern/b")
	var y: int = -_scroll
	for section: Dictionary in _sections:
		var height: int = section["height"]
		var text_top: int = y
		if section["box"] and top != null and middle != null and bottom != null:
			var bottom_y: int = y + height - bottom.texture.get_height()
			UiNodeCanvas.texture(_body, top.texture, Vector2(0, y))
			UiNodeCanvas.tiled(
				_body,
				middle.texture,
				Rect2(0, y + BOX_TEXT_TOP, middle.texture.get_width(), bottom_y - y - BOX_TEXT_TOP),
			)
			UiNodeCanvas.texture(_body, bottom.texture, Vector2(0, bottom_y))
			text_top += BOX_TEXT_TOP
		for entry: Dictionary in section["entries"]:
			var margin: int = entry["margin"]
			var origin := Vector2(TEXT_X + margin, text_top + int(entry["top"]) + margin)
			for piece: DialogText.Piece in entry["pieces"]:
				var at := Vector2(piece.rect.position) + origin
				if piece.kind == DialogText.Kind.IMAGE:
					UiNodeCanvas.texture(_body, piece.texture, at)
				elif piece.kind == DialogText.Kind.TEXT:
					var piece_font: Font = bold if piece.bold else font
					if piece_font != null:
						UiNodeCanvas.text(
							_body,
							piece_font,
							at + Vector2(0, GLYPH_DROP + piece_font.get_ascent(FONT_SIZE)),
							piece.text,
							FONT_SIZE,
							piece.color,
						)
		y += height + SECTION_GAP


func _process(_delta: float) -> void:
	_update_tool_tip()


## The one-line hover tooltip: the NPC's name over the portrait, the chain position over a chain quest's text.
func _update_tool_tip() -> void:
	var shown: String = ""
	if visible and tool_tip_layer != null and get_viewport().gui_get_hovered_control() == self:
		var mouse: Vector2 = get_local_mouse_position()
		if _get_portrait_rect().has_point(mouse):
			shown = _portrait_npc.npc_name
		elif not _chain_tip.is_empty() and Rect2(CLIP.position, CLIP.size - Vector2(15, 0)).has_point(mouse):
			shown = _chain_tip
	if _tool_tip != null and _tool_tip.text != shown:
		_tool_tip.queue_free()
		_tool_tip = null
	if shown.is_empty():
		return
	if _tool_tip == null:
		_tool_tip = LineToolTip.show_text(shown)
		tool_tip_layer.add_child(_tool_tip)
	LineToolTip.place(_tool_tip, tool_tip_layer, TOOL_TIP_OFFSET)


## The portrait's hover area: x in [231 - w / 2, 231 + w / 2), y in [110 - h, 110), w × h its first frame.
func _get_portrait_rect() -> Rect2:
	if _portrait == null or _portrait_npc == null or _portrait.frames.is_empty():
		return Rect2()
	var frame_size: Vector2 = _portrait.frames[0].texture.get_size()
	return Rect2(
		PORTRAIT_HOVER_BOTTOM.x - floorf(frame_size.x / 2.0),
		PORTRAIT_HOVER_BOTTOM.y - frame_size.y,
		frame_size.x,
		frame_size.y,
	)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	accept_event()
	if click.button_index != MOUSE_BUTTON_WHEEL_UP and click.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	var step: int = -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
	_scroll_bar.set_range(
		_scroll_bar.total,
		_scroll_bar.page,
		clampi(_scroll_bar.first + step, 0, _scroll_bar.get_last_first()),
	)
	_scroll = _scroll_bar.first * SCROLL_STEP
	_queue_repaint()
