## The User List window (ui-windows.md 51-56; UI/UserList.img): 314 × 390, window id 7, tabs Buddy / Party /
## Blacklist (mainTab frames 0 / 1 / 2 at x 7 / 66 / 125: a normal tab 59 × 20 at y 24, the selected one 59 × 21 at
## y 23), Basic's BtClose at (293, 8), dragged by its top 24 px; Tab / Shift+Tab cycle the tabs. The Buddy and
## Blacklist tabs are [BuddyTab] and [BlacklistTab]; the Blacklist tab also shows "backgrnd2".
## The Party tab (every position in window coordinates):
## - the list from (8, 57): "title" at (0, 0), "list_head" at (0, 30), one 18 px row per member from y 51 over
##   "list_body", then "list_tail"; "[n/6]" in the UserList number font right-aligned at (272, 10);
## - rows: online members first, then offline, each by character id; a gray "none" row without a party. Each row:
##   the selected highlight (Buddy/Member/selected at (2, 0)), the leader's PartyHP bossOff (bossOn when selected)
##   at (3, 3), the name at (19, 3) cut to 95 px, the job at (122, 2) cut to 89 px, the level at (223, 2); Arial 12,
##   online black, offline #A5A5A5, selected white;
## - "Pick-Up Rights: Party Leader / All" right-aligned at x 286, top 294 (in a party); "Display HP" right-aligned at
##   (287, 310) with its check box in (208, 310)-(296, 326), enabled in a party;
## - the buttons create / invite / expel / leave / pickup / leader (whisper and talk always disabled), enabled as in
##   ui-windows.md 53. A click selects a row, a click on empty list space clears the selection.
## The list's VScr4 scroll bar sits at (292, 57), 270 long, disabled (a party fits). Assumed: the check box art is
## Basic's CheckBox at the box's left. A cut-off name or job shows in full as a tooltip on hover. Its scene
## (res://ui/<client>/UserListWindow.tscn, made by [method build_extras]) holds the art, tabs, buttons and labels;
## the rows are nodes on its "Party/Rows" holder.
class_name UserListWindow
extends Control

signal close_requested
## The Display HP box was toggled.
signal show_hp_toggled(shown: bool)

enum Tab {
	BUDDY = 0,
	PARTY = 1,
	BLACKLIST = 2,
}

const UI_NAME: String = "UserList"
const SCENE_NAME: String = "UserListWindow"
const TAB_X: Array[int] = [7, 66, 125]
const TAB_TOP: int = 24
const SELECTED_TAB_TOP: int = 23
const TAB_SIZE := Vector2(59, 21)
const CLOSE_AT := Vector2(293, 8)
const DRAG_HEIGHT: float = 24.0
const LIST_AT := Vector2(8, 57)
const LIST_SIZE := Vector2(281, 240)
const HEAD_AT := Vector2(0, 30)
const ROWS_TOP: float = 51.0
const ROW_HEIGHT: float = 18.0
const COUNT_RIGHT := Vector2(272, 10)
const HIGHLIGHT_AT := Vector2(2, 0)
const LEADER_AT := Vector2(3, 3)
const NAME_AT := Vector2(19, 3)
const JOB_AT := Vector2(122, 2)
const LEVEL_AT := Vector2(223, 2)
const NAME_WIDTH: float = 95.0
const JOB_WIDTH: float = 89.0
const ELLIPSIS: String = "..."
const FONT_SIZE: int = 12
const OFFLINE_COLOR := Color8(0xA5, 0xA5, 0xA5)
const PICKUP_RIGHT: float = 286.0
const PICKUP_TOP: float = 294.0
const SHOW_HP_RIGHT: float = 287.0
const SHOW_HP_TOP: float = 310.0
## Matched to live 11-59-23 (audit NET-16).
const SHOW_HP_BOX_AT := Vector2(210, 312)
## SP 284 + 282 / 283, SP 2969, SP 1003.
const PICKUP_TEXT: String = "Pick-Up Rights: "
const SHOW_HP_TEXT: String = "Display HP"
const NONE_TEXT: String = "none"
const MAX_MEMBERS: int = 6
const SCROLL_PIECES: String = "VScr4"
const SCROLL_WIDTH: float = 15.0
const SCROLL_LENGTH: int = 270
const PARTY: NodePath = ^"Party"
const BUDDY: NodePath = ^"Buddy"
const BLACKLIST: NodePath = ^"Blacklist"
const ROWS: NodePath = ^"Party/Rows"
const PICKUP_LABEL: NodePath = ^"Party/PickUpRights"
const SHOW_HP_LABEL: NodePath = ^"Party/DisplayHp"
const SHOW_HP_BOX: NodePath = ^"Party/DisplayHpBox"
const BACKGROUND2: NodePath = ^"Background2"
const CLOSE: NodePath = ^"BtClose"
const BUTTONS: Array[String] = ["create", "invite", "expel", "leave", "pickup", "leader", "whisper", "talk"]

var tab: Tab = Tab.PARTY
var party_client: PartyClient
var buddy_client: BuddyClient
## The local character's id.
var _tool_tip: TextToolTip
var own_id: Callable = func() -> int:
	return 0
var show_hp: bool = true
## The selected member's character id (0 for none).
var selected_id: int = 0
var _layout: UiLayoutData
var _font: Font
var _grab: Variant = null


static func create() -> UserListWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var window: UserListWindow
	if ResourceLoader.exists(path):
		window = load(path).instantiate() as UserListWindow
	else:
		window = UserListWindow.new()
		window.build_extras()
	return window


## Adds the window's nodes (saved with its scene).
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	var hp_art: UiLayoutData = Assets.ui_layout("PartyHP")
	if layout == null or basic == null:
		return
	size = Vector2(314, 390)
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, "backgrnd")
	background.name = "Background"
	add_child(background)
	var second: TextureRect = UiSceneBuilder.make_canvas(layout, "layer:backgrnd2")
	second.name = String(BACKGROUND2)
	second.position = -Vector2(layout.get_canvas("layer:backgrnd2").origin)
	add_child(second)
	for slot: int in TAB_X.size():
		for state: String in ["normal", "selected"]:
			var rect: TextureRect = UiSceneBuilder.make_canvas(layout, "tab:mainTab/%s/%d" % [state, slot])
			rect.name = "Tab%d%s" % [slot, state.capitalize()]
			rect.position = Vector2(TAB_X[slot], SELECTED_TAB_TOP if state == "selected" else TAB_TOP)
			add_child(rect)
	var close: TextureButton = UiSceneBuilder.make_state_button(basic, "BtClose")
	close.name = String(CLOSE)
	close.position = CLOSE_AT
	add_child(close)
	var buddy := BuddyTab.new()
	buddy.name = String(BUDDY)
	add_child(buddy)
	buddy.build_extras(layout)
	var blacklist := BlacklistTab.new()
	blacklist.name = String(BLACKLIST)
	add_child(blacklist)
	blacklist.build_extras(layout)
	var party := Control.new()
	party.name = String(PARTY)
	party.size = size
	party.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(party)
	for entry: Array in [["Title", "Party/title", Vector2.ZERO], ["ListHead", "Party/list_head", HEAD_AT]]:
		var piece: TextureRect = UiSceneBuilder.make_canvas(layout, entry[1])
		piece.name = entry[0]
		piece.position = LIST_AT + entry[2]
		party.add_child(piece)
	var rows := Control.new()
	rows.name = "Rows"
	rows.position = LIST_AT
	rows.size = LIST_SIZE
	party.add_child(rows)
	# The list's VScr4 bar (Party/scroll:list_scroll: at (292, 57), 270 long); a party never scrolls.
	var scroll := UiScrollBar.new()
	scroll.name = "ScrollBar"
	scroll.pieces = SCROLL_PIECES
	scroll.position = Vector2(layout.get_vector("Party/scroll:list_scroll/lt"))
	scroll.size = Vector2(SCROLL_WIDTH, int(layout.get_value("Party/scroll:list_scroll/length", SCROLL_LENGTH)))
	party.add_child(scroll)
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_button(layout, "Party/button:" + button_name)
		button.name = button_name.capitalize()
		party.add_child(button)
	for entry: Array in [
		[String(PICKUP_LABEL).get_file(), PICKUP_RIGHT, PICKUP_TOP],
		[String(SHOW_HP_LABEL).get_file(), SHOW_HP_RIGHT, SHOW_HP_TOP],
	]:
		var label := UiText.new()
		label.name = entry[0]
		label.font = Assets.ui_font(FONT_SIZE)
		label.font_size = FONT_SIZE
		label.color = Color.BLACK
		label.align_right = true
		label.position = Vector2(0, entry[2])
		label.size = Vector2(entry[1], FONT_SIZE)
		party.add_child(label)
	var box := UiCheckBox.new()
	box.name = String(SHOW_HP_BOX).get_file()
	box.position = SHOW_HP_BOX_AT
	party.add_child(box)
	if hp_art == null:
		push_warning("PartyHP art missing: the leader marks won't draw.")


func _ready() -> void:
	_layout = Assets.ui_layout(UI_NAME)
	_font = Assets.ui_font(FONT_SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	(get_node(SHOW_HP_LABEL) as UiText).text = SHOW_HP_TEXT
	(get_node(ROWS) as Control).gui_input.connect(_on_rows_input)
	(get_node(ROWS) as Control).mouse_exited.connect(
		func() -> void:
			if _tool_tip != null:
				_tool_tip.visible = false,
	)
	var close: TextureButton = get_node(CLOSE)
	Hud.add_button_sounds(close)
	close.pressed.connect(
		func() -> void:
			close_requested.emit(),
	)
	for button_name: String in BUTTONS:
		var button: TextureButton = get_node(PARTY.get_concatenated_names() + "/" + button_name.capitalize())
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
	(get_node(SHOW_HP_BOX) as UiCheckBox).clicked.connect(
		func() -> void:
			show_hp = not show_hp
			show_hp_toggled.emit(show_hp)
			refresh(),
	)
	refresh()


## Opens or brings the window forward on [param new_tab].
## The controller's LB / RB (ui.md "Controller" 5): the next or previous tab, wrapping.
func cycle_tab(step: int) -> void:
	select_tab(posmod(tab + step, Tab.size()) as Tab)


func select_tab(new_tab: Tab) -> void:
	tab = new_tab
	refresh()


## Refreshes the tabs, the party rows, the labels and the buttons' states from [member party_client].
func refresh() -> void:
	if not is_inside_tree():
		return
	for slot: int in TAB_X.size():
		(get_node("Tab%dNormal" % slot) as CanvasItem).visible = slot != tab
		(get_node("Tab%dSelected" % slot) as CanvasItem).visible = slot == tab
	(get_node(BACKGROUND2) as CanvasItem).visible = tab == Tab.BLACKLIST
	(get_node(PARTY) as CanvasItem).visible = tab == Tab.PARTY
	var buddy: BuddyTab = get_node(BUDDY)
	var blacklist: BlacklistTab = get_node(BLACKLIST)
	buddy.visible = tab == Tab.BUDDY
	blacklist.visible = tab == Tab.BLACKLIST
	buddy.refresh()
	blacklist.refresh()
	var in_party: bool = party_client != null and party_client.is_in_party()
	var leader: bool = in_party and party_client.is_leader()
	var members: Array = _get_sorted_members()
	if not members.any(
		func(member: Dictionary) -> bool:
			return int(member["character_id"]) == selected_id,
	):
		selected_id = 0
	var selected: Dictionary = { }
	for member: Dictionary in members:
		if int(member["character_id"]) == selected_id:
			selected = member
	var other_selected: bool = not selected.is_empty() and selected_id != own_id.call()
	var enabled: Dictionary = {
		"create": not in_party,
		"invite": in_party,
		"expel": leader and other_selected,
		"leave": in_party,
		"pickup": leader,
		"leader": leader and other_selected and int(selected.get("channel", ServerParty.OFFLINE)) != ServerParty.OFFLINE,
		"whisper": false,
		"talk": false,
	}
	for button_name: String in BUTTONS:
		(get_node(PARTY.get_concatenated_names() + "/" + button_name.capitalize()) as TextureButton).disabled = not enabled[
			button_name
		]
	var pickup: UiText = get_node(PICKUP_LABEL)
	pickup.text = (
		PICKUP_TEXT
		+ (PartyClient.LOOT_LEADER
			if bool(party_client.party.get("leader_loot", false))
			else PartyClient.LOOT_ALL)
		if in_party
		else ""
	)
	var box: UiCheckBox = get_node(SHOW_HP_BOX)
	box.checked = show_hp
	# "Display HP" shows only in a party (live empty-party tab; audit P56-07).
	box.visible = in_party
	(get_node(SHOW_HP_LABEL) as CanvasItem).visible = in_party
	_show_rows()


## The members in display order: online first, then offline, each by character id.
func _get_sorted_members() -> Array:
	if party_client == null:
		return []
	var members: Array = party_client.get_members().duplicate()
	members.sort_custom(
		func(first: Dictionary, second: Dictionary) -> bool:
			var first_offline: bool = int(first["channel"]) == ServerParty.OFFLINE
			var second_offline: bool = int(second["channel"]) == ServerParty.OFFLINE
			if first_offline != second_offline:
				return second_offline
			return int(first["character_id"]) < int(second["character_id"]),
	)
	return members


## The party list as row nodes (rebuilt each refresh).
func _show_rows() -> void:
	var rows: Control = get_node(ROWS)
	UiNodeCanvas.clear(rows)
	if _layout == null or _font == null:
		return
	var members: Array = _get_sorted_members()
	var count: int = maxi(members.size(), 1)
	var body: SpriteData = _layout.get_canvas("Party/list_body")
	var tail: SpriteData = _layout.get_canvas("Party/list_tail")
	for index: int in count:
		if body != null:
			UiNodeCanvas.texture(rows, body.texture, Vector2(0, ROWS_TOP + index * ROW_HEIGHT))
	if tail != null:
		UiNodeCanvas.texture(rows, tail.texture, Vector2(0, ROWS_TOP + count * ROW_HEIGHT))
	_add_count(rows, members.size())
	if members.is_empty():
		_add_text(rows, NONE_TEXT, Vector2(0, ROWS_TOP) + NAME_AT, NAME_WIDTH, OFFLINE_COLOR)
		return
	var hp_art: UiLayoutData = Assets.ui_layout("PartyHP")
	var leader_id: int = int(party_client.party.get("leader_id", 0))
	for index: int in members.size():
		var member: Dictionary = members[index]
		var top := Vector2(0, ROWS_TOP + index * ROW_HEIGHT)
		var selected: bool = int(member["character_id"]) == selected_id
		var highlight: SpriteData = _layout.get_canvas("Buddy/Member/selected")
		if selected and highlight != null:
			UiNodeCanvas.texture(rows, highlight.texture, top + HIGHLIGHT_AT)
		if int(member["character_id"]) == leader_id and hp_art != null:
			var mark: SpriteData = hp_art.get_canvas("bossOn" if selected else "bossOff")
			if mark != null:
				UiNodeCanvas.texture(rows, mark.texture, top + LEADER_AT)
		var color: Color = (
			Color.WHITE
			if selected
			else (OFFLINE_COLOR if int(member["channel"]) == ServerParty.OFFLINE else Color.BLACK)
		)
		_add_text(rows, str(member["name"]), top + NAME_AT, NAME_WIDTH, color)
		_add_text(rows, str(StatusBar.JOB_NAMES.get(int(member["job"]), "")), top + JOB_AT, JOB_WIDTH, color)
		_add_text(rows, str(int(member["level"])), top + LEVEL_AT, 0.0, color)


## "[n/6]" in the UserList number image font, right-aligned at (272, 10).
func _add_count(rows: Control, members: int) -> void:
	var glyphs: Array[String] = ["["]
	for digit: String in str(members):
		glyphs.append(digit)
	glyphs.append("slash")
	for digit: String in str(MAX_MEMBERS):
		glyphs.append(digit)
	glyphs.append("]")
	var textures: Array[Texture2D] = []
	var width: float = 0.0
	for glyph: String in glyphs:
		var canvas: SpriteData = _layout.get_canvas("number/" + glyph)
		if canvas != null:
			textures.append(canvas.texture)
			width += canvas.texture.get_width()
	var x: float = COUNT_RIGHT.x - width
	for texture: Texture2D in textures:
		UiNodeCanvas.texture(rows, texture, Vector2(x, COUNT_RIGHT.y))
		x += texture.get_width()


## [param text] at [param at] (its top), cut with "..." to [param width] (0: whole).
func _add_text(rows: Control, text: String, at: Vector2, width: float, color: Color) -> void:
	var shown: String = text
	if width > 0.0 and _font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > width:
		while (
			shown.length() > 1
			and _font.get_string_size(shown + ELLIPSIS, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > width
		):
			shown = shown.left(-1)
		shown += ELLIPSIS
	UiNodeCanvas.text(rows, _font, at + Vector2(0, _font.get_ascent(FONT_SIZE)), shown, FONT_SIZE, color)


## A click on a row selects its member; on empty list space it clears the selection. Hovering a cut-off name or
## job shows the full text (ui-windows.md 51).
func _on_rows_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_update_tool_tip(motion.position, motion.global_position)
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var index: int = floori((click.position.y - ROWS_TOP) / ROW_HEIGHT)
	var members: Array = _get_sorted_members()
	selected_id = int(members[index]["character_id"]) if click.position.y >= ROWS_TOP and index < members.size() else 0
	refresh()


func _on_button(button_name: String) -> void:
	if party_client == null:
		return
	match button_name:
		"create":
			party_client.create()
		"invite":
			party_client.invite_with_prompt()
		"expel":
			for member: Dictionary in party_client.get_members():
				if int(member["character_id"]) == selected_id:
					party_client.expel_by_name(str(member["name"]))
		"leave":
			party_client.leave()
		"pickup":
			party_client.toggle_loot()
		"leader":
			party_client.change_leader(selected_id)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if click.pressed:
			for slot: int in TAB_X.size():
				if Rect2(Vector2(TAB_X[slot], SELECTED_TAB_TOP), TAB_SIZE).has_point(click.position):
					select_tab(slot as Tab)
					accept_event()
					return
			if click.position.y < DRAG_HEIGHT:
				_grab = click.position
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _grab != null:
		position = WindowPlacement.drag(self, motion, _grab)
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if visible and key != null and key.pressed and key.keycode == KEY_TAB:
		var step: int = -1 if key.shift_pressed else 1
		select_tab(posmod(tab + step, TAB_X.size()) as Tab)
		get_viewport().set_input_as_handled()


## The full name or job of the party row under [param local] when it is cut off, at the cursor [param at].
func _update_tool_tip(local: Vector2, at: Vector2) -> void:
	if _tool_tip == null:
		_tool_tip = TextToolTip.new()
		_tool_tip.name = "ToolTip"
		add_child(_tool_tip)
	var members: Array = _get_sorted_members()
	var index: int = floori((local.y - ROWS_TOP) / ROW_HEIGHT)
	var full: String = ""
	if _font != null and local.y >= ROWS_TOP and index < members.size():
		var member: Dictionary = members[index]
		var columns: Array[Array] = [
			[NAME_AT.x, NAME_WIDTH, str(member["name"])],
			[JOB_AT.x, JOB_WIDTH, str(StatusBar.JOB_NAMES.get(int(member["job"]), ""))],
		]
		for column: Array in columns:
			if (
				local.x >= float(column[0]) and local.x < float(column[0]) + float(column[1])
				and _font.get_string_size(column[2], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > float(column[1])
			):
				full = column[2]
	_tool_tip.visible = not full.is_empty()
	if _tool_tip.visible:
		_tool_tip.show_text(full, at)
