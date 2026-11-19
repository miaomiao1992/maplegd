## The user list's Buddy tab (ui-windows.md 52; v2.0.0 layout in ui-drawing.md "User List"; UI/UserList.img/Buddy),
## in window coordinates:
## - its bottom panel "layer:back_buddy" (308 × 57) at (2, 330) under the buttons: add (24, 355) always; delete
##   (88, 355) and whisper (236, 345) with a buddy selected; mystatus (152, 345) always (appear offline); creategroup
##   (152, 364) when some group has an entry and the group panel is closed; talk (236, 364) never (add, delete,
##   whisper and talk 54 × 16, mystatus and creategroup 74 × 16);
## - the list (8, 57)–(289, 315) (its VScr4 bar at (292, 57), 250 long): "title_buddy", "[n/max]" in the number font
##   right-aligned at (272, 5) (n leaves out requests still waiting); from y 30 each group: its header "title_group"
##   with Basic BtMin (−, expanded) / BtMax (+) at (3, y + 3) and "%s (%d/%d)" in white over a #4A82BC shadow at
##   (19, y + 2); expanded, "list_head", rows of 18 over "list_body" (the highlight "Member/selected" at (2, y),
##   "Member/sameChannel" at (4, y + 2), the name at (23, y + 2) cut to 94 px, the job at (122, y + 2) cut to 86, the
##   level at (224, y + 2); online black, offline #A5A5A5, selected white; an empty group one gray "none"), then
##   "list_tail". "Default Group" first, then the saved order; in a group same channel, other channel, offline, then
##   by name;
## - the footer, Arial 12 #24476B over the strip "mystatus_back" (298 × 20) at (7, 310): "My Status: Online /
##   Offline" right-aligned at (288, 313) ("my_status_offset" from the tab page's origin (7, 50)); in the box
##   (10, 313)–(188, 329) ("location_lt" / "location_rb") "My Location - <map>", or for a selected online buddy
##   "<name> - Checking location" until its location arrives, cut to the box;
## - a click selects (an online buddy's location is asked), on a header toggles it, elsewhere clears; a double-click
##   whispers an online buddy or opens an offline one's memo; a right-click opens the buddy or group menu.
## - the tooltips ([TextToolTip]): a row "(Same Channel) Double-click to send a whisper." / "Double-click to send
##   whispers." / "Double-click to send notes." (offline), then "Right-click to open Buddy Options." and its memo; a
##   header "Right-click to edit the group." (live 2026-10-25_09-37-15 / 09-37-38). The account friend's
##   "Online:<character>" line doesn't show: the clone has character buddies only.
## Assumed: rows scroll by the bar 18 px a step; INFO and PARTY wait for their windows; the footer strip draws over
## the list's last 5 px.
## The list's nodes are made once on its "Rows" layer: the title, the count's glyphs and a pool of
## [BuddyTab.ItemView]s that only the items in sight fill (more made when more show).
class_name BuddyTab
extends Control

## Whisper [param name_text] (an online buddy's double-click, the menu's Whisper, the whisper button).
signal whisper_wanted(name_text: String)
## Invite [param name_text] to the party (the buddy menu's Party).
signal party_invite_wanted(name_text: String)
## Character Info of [param character_id] (the buddy menu's INFO).
signal info_wanted(character_id: int)
## A right-click menu of [param items] ([art name, Callable] each) at the window point [param at].
signal context_menu_wanted(items: Array[Array], at: Vector2)
## A notice, a yes / no question ([param on_yes] runs on Yes) and a modal dialog (the memo) for the window's host.
signal notice_wanted(text: String)
signal question_wanted(text: String, on_yes: Callable)
signal dialog_wanted(dialog: Control)
## The add button: the buddy add dialog.
signal add_wanted

enum Kind {
	HEADER,
	ROW,
	NONE,
}


## One item of the list's layout: a group header, a buddy row or an empty group's "none" row.
class ListItem:
	var kind: Kind
	## The top in the list (before scrolling).
	var top: float
	var group: String
	## The buddy (rows only).
	var entry: Dictionary
	## The last item of its group (a row or "none": the group's tail goes under it).
	var last_of_group: bool = false
	## The group's online and total buddies (headers only).
	var online: int = 0
	var total: int = 0


	func _init(item_kind: Kind, item_top: float, item_group: String, item_entry: Dictionary = { }) -> void:
		kind = item_kind
		top = item_top
		group = item_group
		entry = item_entry


## One item's nodes, made once and filled per refresh, in drawing order: a header's title_group, BtMin / BtMax art,
## title shadow, title and list_head; a row's list_body, highlight, same-channel mark, name (or "none"), job and
## level; the group's list_tail.
class ItemView:
	var title_group: TextureRect
	var toggle: TextureRect
	var shadow: UiText
	var title: UiText
	var head: TextureRect
	var body: TextureRect
	var highlight: TextureRect
	var same_channel: TextureRect
	var name_text: UiText
	var job: UiText
	var level: UiText
	var tail: TextureRect


	func _init(holder: Control) -> void:
		title_group = UiNodeCanvas.pooled_texture(holder)
		toggle = UiNodeCanvas.pooled_texture(holder)
		shadow = UiNodeCanvas.pooled_text(holder)
		title = UiNodeCanvas.pooled_text(holder)
		head = UiNodeCanvas.pooled_texture(holder)
		body = UiNodeCanvas.pooled_texture(holder)
		highlight = UiNodeCanvas.pooled_texture(holder)
		same_channel = UiNodeCanvas.pooled_texture(holder)
		name_text = UiNodeCanvas.pooled_text(holder)
		job = UiNodeCanvas.pooled_text(holder)
		level = UiNodeCanvas.pooled_text(holder)
		tail = UiNodeCanvas.pooled_texture(holder)


	## Hides every node (an unused item).
	func clear() -> void:
		for node: CanvasItem in [
			title_group,
			toggle,
			shadow,
			title,
			head,
			body,
			highlight,
			same_channel,
			name_text,
			job,
			level,
			tail,
		]:
			node.visible = false


const ROOT: String = "Buddy/"
const LIST_RECT := Rect2(8, 57, 281, 258)
const COUNT_RIGHT := Vector2(272, 5)
const GROUPS_TOP: float = 30.0
const HEADER_HEIGHT: float = 21.0
const ROW_HEIGHT: float = 18.0
const TAIL_STEP: float = 9.0
const TOGGLE_AT := Vector2(3, 3)
const HEADER_TEXT_AT := Vector2(19, 2)
const HEADER_SHADOW := Color(0x4A82BCCC)
const HIGHLIGHT_AT := Vector2(2, 0)
const SAME_CHANNEL_AT := Vector2(4, 2)
const NAME_AT := Vector2(23, 2)
const JOB_AT := Vector2(122, 2)
const LEVEL_AT := Vector2(224, 2)
const NONE_AT := Vector2(26, 3)
const NAME_WIDTH: float = 94.0
const JOB_WIDTH: float = 86.0
const FONT_SIZE: int = 12
const OFFLINE_COLOR := UiColors.TEXT_DISABLED
## The tab page's origin in the window ("vector:childwnd_lt"): the footer's vectors are relative to it.
const PAGE_AT := Vector2(7, 50)
const PANEL: String = "layer:back_buddy"
const FOOTER_STRIP: String = "mystatus_back"
const FOOTER_COLOR := UiColors.TEXT_DARK
const SCROLL_LENGTH: int = 250
## The group panel's place from the window's top-right corner when the layout has no "Group/wndOffset".
const GROUP_OFFSET := Vector2i(-3, 41)
const BUTTONS: Array[String] = ["add", "delete", "mystatus", "creategroup", "whisper", "talk"]
const HEADER_FORMAT: String = "%s (%d/%d)"
const NONE_TEXT: String = "none"
const MY_STATUS: String = "My Status: %s"
const ONLINE: String = "Online"
const OFFLINE: String = "Offline"
const MY_LOCATION: String = "My Location - %s"
const LOCATION: String = "%s - %s"
const CHECKING: String = "Checking location"
const DELETE_QUESTION: String = "Would you really like to delete '%s' from your buddy list?"
const DEFAULT_LOCKED: String = "%s cannot be modified or deleted."
const DELETE_GROUP_QUESTION: String = (
	"The '%s' group will be deleted.\r\nBuddies in that group\r\nwill be moved to the %s group."
)
## SP 3553 / 3554 / 3555, 4687 and 3551.
const TIP_SAME_CHANNEL: String = "(Same Channel) Double-click to send a whisper."
const TIP_OTHER_CHANNEL: String = "Double-click to send whispers."
const TIP_OFFLINE: String = "Double-click to send notes."
const TIP_OPTIONS: String = "\\nRight-click to open Buddy Options."
const TIP_GROUP: String = "Right-click to edit the group."
const ROWS: NodePath = ^"Rows"
const COLLAPSE_PATH: String = "user://user_list.cfg"
const COLLAPSE_SECTION: String = "collapsed"
const SCROLL: NodePath = ^"ScrollBar"
const STATUS_LABEL: NodePath = ^"Status"
const LOCATION_LABEL: NodePath = ^"Location"
## How far an item's art reaches below its top, with room to spare (a header with its list_head 42 px, a row with the
## group's tail 24): items further above the list's top show nothing.
const DRAW_EXTENT: float = 64.0
## The count's glyphs made up front: "[", the count, "slash", the capacity and "]" (more made if a longer one shows).
const COUNT_GLYPHS: int = 9

## Collapsed groups by name, saved in [constant COLLAPSE_PATH] (ui-windows.md 52: saved per group name).
static var _collapsed: Dictionary[String, bool] = { }
static var _collapsed_loaded: bool = false

var buddy_client: BuddyClient
## The local character's map's name (set by the window's host).
var get_map_name: Callable = func() -> String:
	return ""
var selected_id: int = 0
## The list's items in order (laid out by each refresh).
var _layout_items: Array[ListItem] = []
## The buddies the count shows (requests still waiting left out), counted by each refresh.
var _listed: int = 0
## The Rows layer's nodes: the title, the count's glyphs, then the item views.
var _title: TextureRect
var _count_glyphs: Array[TextureRect] = []
var _views: Array[ItemView] = []
var _location: String = ""
var _panel: BuddyGroupPanel
var _tool_tip: TextToolTip
## Double-clicks (CW's 500 ms, same buddy).
var _clicks := DoubleClick.new()


## Adds the tab's nodes (saved with the window's scene).
func build_extras(layout: UiLayoutData) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = get_parent_control().size
	# The page's own bottom panel, under its buttons.
	var panel: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + PANEL)
	panel.name = "Panel"
	panel.position = -Vector2(layout.get_canvas(ROOT + PANEL).origin)
	add_child(panel)
	var rows := Control.new()
	rows.name = String(ROWS)
	rows.position = LIST_RECT.position
	rows.size = LIST_RECT.size
	rows.clip_contents = true
	add_child(rows)
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = "VScr4"
	scroll.position = Vector2(layout.get_vector(ROOT + "scroll:list_scroll/lt"))
	scroll.size = Vector2(15, int(layout.get_value(ROOT + "scroll:list_scroll/length", SCROLL_LENGTH)))
	add_child(scroll)
	# The footer strip, under the footer's texts.
	var strip: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + FOOTER_STRIP)
	strip.name = "FooterStrip"
	strip.position = -Vector2(layout.get_canvas(ROOT + FOOTER_STRIP).origin)
	add_child(strip)
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name.capitalize()
		add_child(button)
	# "My Status" ends at "my_status_offset"; the location is cut to its box "location_lt"–"location_rb".
	var status_right: Vector2 = PAGE_AT + Vector2(layout.get_vector(ROOT + "my_status_offset"))
	var location_box := Rect2(
		PAGE_AT + Vector2(layout.get_vector(ROOT + "location_lt")),
		Vector2(layout.get_vector(ROOT + "location_rb") - layout.get_vector(ROOT + "location_lt")),
	)
	for entry: Array in [[String(STATUS_LABEL), true], [String(LOCATION_LABEL), false]]:
		var label := UiText.new()
		label.name = entry[0]
		label.font = Assets.ui_font(FONT_SIZE)
		label.font_size = FONT_SIZE
		label.color = FOOTER_COLOR
		label.align_right = entry[1]
		if entry[1]:
			label.position = Vector2(0, status_right.y)
			label.size = Vector2(status_right.x, FONT_SIZE)
		else:
			label.position = location_box.position
			label.size = Vector2(location_box.size.x, FONT_SIZE)
			label.max_width = int(location_box.size.x)
		add_child(label)


func _ready() -> void:
	_load_collapsed()
	var rows: Control = get_node(ROWS)
	_title = UiNodeCanvas.pooled_texture(rows)
	for index: int in COUNT_GLYPHS:
		_count_glyphs.append(UiNodeCanvas.pooled_texture(rows))
	rows.gui_input.connect(_on_rows_input)
	rows.mouse_exited.connect(
		func() -> void:
			if _tool_tip != null:
				_tool_tip.visible = false,
	)
	(get_node(SCROLL) as UiScrollBar).scrolled.connect(
		func(_first: int) -> void:
			_show_rows(),
	)
	for button_name: String in BUTTONS:
		var button: TextureButton = get_node(button_name.capitalize())
		button.pressed.connect(_on_button.bind(button_name))
	if buddy_client != null:
		buddy_client.location_found.connect(
			func(character_id: int, where: String) -> void:
				if character_id == selected_id:
					_location = where
					refresh(),
		)


## Refreshes the list, the footer and the buttons' states.
func refresh() -> void:
	if not is_inside_tree() or buddy_client == null:
		return
	_lay_out()
	var selected: Dictionary = _get_selected()
	var entries: Array = buddy_client.entries
	var enabled: Dictionary = {
		"add": true,
		"delete": not selected.is_empty(),
		"mystatus": true,
		"creategroup": not entries.is_empty() and not is_instance_valid(_panel),
		"whisper": not selected.is_empty(),
		"talk": false,
	}
	for button_name: String in BUTTONS:
		(get_node(button_name.capitalize()) as TextureButton).disabled = not enabled[button_name]
	(get_node(STATUS_LABEL) as UiText).text = MY_STATUS % (OFFLINE if buddy_client.invisible else ONLINE)
	var location: UiText = get_node(LOCATION_LABEL)
	if selected.is_empty() or not buddy_client.is_online(selected):
		location.text = MY_LOCATION % get_map_name.call()
	else:
		location.text = LOCATION % [selected["name"], _location if not _location.is_empty() else CHECKING]
	var bottom: float = 0.0
	if not _layout_items.is_empty():
		bottom = _layout_items[-1].top + ROW_HEIGHT + TAIL_STEP
	var scroll: UiScrollBar = get_node(SCROLL)
	scroll.set_range(int(ceilf(bottom / ROW_HEIGHT)), int(LIST_RECT.size.y / ROW_HEIGHT), scroll.first)
	_show_rows()


## The groups in display order: "Default Group", then the saved order, then any other a buddy names.
func _get_groups() -> Array[String]:
	return buddy_client.get_group_names()


## A group's buddies: same channel, other channel, offline, then by name.
func _get_members(group: String) -> Array:
	var own_channel: int = buddy_client.get_own_channel()
	var members: Array = buddy_client.entries.filter(
		func(entry: Dictionary) -> bool:
			return entry["group"] == group,
	)
	members.sort_custom(
		func(first: Dictionary, second: Dictionary) -> bool:
			var first_rank: int = _rank(first, own_channel)
			var second_rank: int = _rank(second, own_channel)
			if first_rank != second_rank:
				return first_rank < second_rank
			return str(first["name"]).nocasecmp_to(str(second["name"])) < 0,
	)
	return members


func _rank(entry: Dictionary, own_channel: int) -> int:
	if not buddy_client.is_online(entry):
		return 2
	return 0 if int(entry["channel"]) == own_channel else 1


## Lays the list out: each group's header (with its online and total counts), then, expanded, its rows (or "none"),
## the last one marked for the tail. Counts the listed buddies.
func _lay_out() -> void:
	_layout_items.clear()
	var y: float = GROUPS_TOP
	for group: String in _get_groups():
		var members: Array = _get_members(group)
		var header := ListItem.new(Kind.HEADER, y, group)
		header.total = members.size()
		for entry: Dictionary in members:
			if buddy_client.is_online(entry):
				header.online += 1
		_layout_items.append(header)
		y += HEADER_HEIGHT
		if _collapsed.get(group, false):
			continue
		y += HEADER_HEIGHT
		if members.is_empty():
			_layout_items.append(ListItem.new(Kind.NONE, y, group))
			y += ROW_HEIGHT
		for entry: Dictionary in members:
			_layout_items.append(ListItem.new(Kind.ROW, y, group, entry))
			y += ROW_HEIGHT
		_layout_items[-1].last_of_group = true
		y += TAIL_STEP
	_listed = 0
	for entry: Dictionary in buddy_client.entries:
		if not entry.get("requested", false):
			_listed += 1


## Fills the list's nodes (after each refresh and scroll step): the title, the count, then the items in sight, each
## group's header, rows and tail.
func _show_rows() -> void:
	var rows: Control = get_node(ROWS)
	UiNodeCanvas.hide_from(rows, 0)
	var layout: UiLayoutData = Assets.ui_layout("UserList")
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	var font: Font = Assets.ui_font(FONT_SIZE)
	if layout == null or font == null:
		return
	var offset := Vector2(0, -(get_node(SCROLL) as UiScrollBar).first * ROW_HEIGHT)
	_show_canvas(_title, layout, ROOT + "title_buddy", Vector2.ZERO)
	_show_count(layout, _listed, buddy_client.capacity)
	var ascent: float = font.get_ascent(FONT_SIZE)
	var own_channel: int = buddy_client.get_own_channel()
	var used: int = 0
	for item: ListItem in _layout_items:
		var at := Vector2(0, item.top) + offset
		if at.y >= LIST_RECT.size.y or at.y + DRAW_EXTENT <= 0.0:
			continue
		if used == _views.size():
			_views.append(ItemView.new(rows))
		var view: ItemView = _views[used]
		used += 1
		match item.kind:
			Kind.HEADER:
				_show_canvas(view.title_group, layout, ROOT + "title_group", at)
				var collapsed: bool = _collapsed.get(item.group, false)
				if basic != null:
					_show_canvas(view.toggle, basic, ("BtMax" if collapsed else "BtMin") + "/normal/0", at + TOGGLE_AT)
				var text: String = HEADER_FORMAT % [item.group, item.online, item.total]
				var title_at: Vector2 = at + HEADER_TEXT_AT
				UiNodeCanvas.show_text(
					view.shadow,
					font,
					title_at + Vector2(1, 1 + ascent),
					text,
					FONT_SIZE,
					HEADER_SHADOW,
				)
				UiNodeCanvas.show_text(view.title, font, title_at + Vector2(0, ascent), text, FONT_SIZE, Color.WHITE)
				if not collapsed:
					_show_canvas(view.head, layout, ROOT + "list_head", at + Vector2(0, HEADER_HEIGHT))
			Kind.NONE:
				_show_canvas(view.body, layout, ROOT + "list_body", at)
				UiNodeCanvas.show_text(
					view.name_text,
					font,
					at + NONE_AT + Vector2(0, ascent),
					NONE_TEXT,
					FONT_SIZE,
					OFFLINE_COLOR,
				)
			Kind.ROW:
				var entry: Dictionary = item.entry
				_show_canvas(view.body, layout, ROOT + "list_body", at)
				var selected: bool = int(entry["id"]) == selected_id
				if selected:
					_show_canvas(view.highlight, layout, ROOT + "Member/selected", at + HIGHLIGHT_AT)
				var online: bool = buddy_client.is_online(entry)
				if online and int(entry["channel"]) == own_channel:
					_show_canvas(view.same_channel, layout, ROOT + "Member/sameChannel", at + SAME_CHANNEL_AT)
				var color: Color = Color.WHITE if selected else (Color.BLACK if online else OFFLINE_COLOR)
				_show_text(view.name_text, font, str(entry["name"]), at + NAME_AT, NAME_WIDTH, color)
				var job: String = str(CharacterStats.JOB_NAMES.get(int(entry["job"]), ""))
				_show_text(view.job, font, job, at + JOB_AT, JOB_WIDTH, color)
				_show_text(view.level, font, str(int(entry["level"])), at + LEVEL_AT, 0.0, color)
		if item.last_of_group:
			_show_canvas(view.tail, layout, ROOT + "list_tail", at + Vector2(0, ROW_HEIGHT))


func _show_canvas(shown_rect: TextureRect, layout: UiLayoutData, path: String, at: Vector2) -> void:
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		UiNodeCanvas.show_texture(shown_rect, canvas.texture, at)


func _show_text(label: UiText, font: Font, text: String, at: Vector2, width: float, color: Color) -> void:
	var shown: String = TextFormat.cut_to_width(text, font, FONT_SIZE, width) if width > 0.0 else text
	UiNodeCanvas.show_text(label, font, at + Vector2(0, font.get_ascent(FONT_SIZE)), shown, FONT_SIZE, color)


## "[n/max]" in the number font, right-aligned at [constant COUNT_RIGHT].
func _show_count(layout: UiLayoutData, count: int, capacity: int) -> void:
	var glyphs: Array[String] = ["["]
	for digit: String in str(count):
		glyphs.append(digit)
	glyphs.append("slash")
	for digit: String in str(capacity):
		glyphs.append(digit)
	glyphs.append("]")
	var textures: Array[Texture2D] = []
	var width: float = 0.0
	for glyph: String in glyphs:
		var canvas: SpriteData = layout.get_canvas("number/" + glyph)
		if canvas != null:
			textures.append(canvas.texture)
			width += canvas.texture.get_width()
	while _count_glyphs.size() < textures.size():
		var glyph_rect := TextureRect.new()
		glyph_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_count_glyphs[-1].add_sibling(glyph_rect)
		_count_glyphs.append(glyph_rect)
	var x: float = COUNT_RIGHT.x - width
	for index: int in textures.size():
		UiNodeCanvas.show_texture(_count_glyphs[index], textures[index], Vector2(x, COUNT_RIGHT.y))
		x += textures[index].get_width()


func _get_selected() -> Dictionary:
	for entry: Dictionary in buddy_client.entries:
		if int(entry["id"]) == selected_id:
			return entry
	return { }


func _item_at(local: Vector2) -> ListItem:
	var y: float = local.y + (get_node(SCROLL) as UiScrollBar).first * ROW_HEIGHT
	for item: ListItem in _layout_items:
		var height: float = HEADER_HEIGHT if item.kind == Kind.HEADER else ROW_HEIGHT
		if y >= item.top and y < item.top + height:
			return item
	return null


## The tooltip of the row or header under [param local] (hidden over nothing).
func _update_tool_tip(local: Vector2, global: Vector2) -> void:
	if _tool_tip == null:
		_tool_tip = TextToolTip.new()
		_tool_tip.name = "ToolTip"
		add_child(_tool_tip)
	var item: ListItem = _item_at(local)
	if item == null or item.kind == Kind.NONE:
		_tool_tip.visible = false
		return
	if item.kind == Kind.HEADER:
		_tool_tip.show_text(TIP_GROUP, global)
		return
	_tool_tip.show_text(get_row_tip(item.entry), global)


## A row's tooltip text: by its status, the options line and its memo.
func get_row_tip(entry: Dictionary) -> String:
	var text: String = TIP_OFFLINE
	if buddy_client.is_online(entry):
		var same: bool = int(entry["channel"]) == buddy_client.get_own_channel()
		text = TIP_SAME_CHANNEL if same else TIP_OTHER_CHANNEL
	text += TIP_OPTIONS
	var memo: String = str(entry.get("memo", ""))
	if not memo.is_empty():
		text += "\\n\\n" + memo
	return text


func _on_rows_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_update_tool_tip(motion.position, TextToolTip.get_cursor(self, motion.global_position))
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	var item: ListItem = _item_at(click.position)
	if click.button_index == MOUSE_BUTTON_RIGHT:
		if item != null and item.kind == Kind.HEADER:
			_open_group_menu(item.group, click.global_position)
		elif item != null and item.kind == Kind.ROW:
			selected_id = int(item.entry["id"])
			refresh()
			_open_buddy_menu(item.entry, click.global_position)
		return
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	if item == null or item.kind == Kind.NONE:
		selected_id = 0
	elif item.kind == Kind.HEADER:
		var group: String = item.group
		_collapsed[group] = not _collapsed.get(group, false)
		_save_collapsed()
	else:
		var entry: Dictionary = item.entry
		var now: int = Time.get_ticks_msec()
		var double: bool = _clicks.is_double(int(entry["id"]), now)
		_clicks.record(int(entry["id"]), now)
		if double:
			_activate(entry)
		elif int(entry["id"]) != selected_id:
			selected_id = int(entry["id"])
			_location = ""
			if buddy_client.is_online(entry):
				buddy_client.request(BuddyPackets.FIND, { "character_id": selected_id })
	refresh()


## A double-click: an online buddy is whispered, an offline one's memo opens.
func _activate(entry: Dictionary) -> void:
	if buddy_client.is_online(entry):
		whisper_wanted.emit(str(entry["name"]))
	else:
		_open_memo(entry)


func _open_buddy_menu(entry: Dictionary, at: Vector2) -> void:
	var items: Array[Array] = []
	if buddy_client.is_online(entry):
		# INFO asks for the buddy's Character Info (social.md; answered only in the same map, M).
		items.append(
			[
				"BtInfo",
				func() -> void:
					info_wanted.emit(int(entry["id"])),
			]
		)
		items.append(
			[
				"BtMemo",
				func() -> void:
					_open_memo(entry),
			]
		)
		items.append(
			[
				"BtParty",
				func() -> void:
					party_invite_wanted.emit(str(entry["name"])),
			]
		)
		items.append(
			[
				"BtMapleChat",
				func() -> void:
					pass,
			]
		)
		items.append(
			[
				"BtWhisper",
				func() -> void:
					whisper_wanted.emit(str(entry["name"])),
			]
		)
	else:
		items.append(
			[
				"BtMemo",
				func() -> void:
					_open_memo(entry),
			]
		)
	context_menu_wanted.emit(items, at)


func _open_group_menu(group: String, at: Vector2) -> void:
	var groups: Array[String] = _get_groups()
	var index: int = groups.find(group)
	var items: Array[Array] = [
		[
			"BtEditGroup",
			func() -> void:
				_edit_group(group),
		],
		[
			"BtDeleteGroup",
			func() -> void:
				_delete_group(group),
		],
	]
	# The order buttons move a saved group among the others ("Default Group" stays first).
	if index > 1:
		items.append(
			[
				"BtGroupUp",
				func() -> void:
					_move_group(group, -1),
			]
		)
	if index > 0 and index < groups.size() - 1:
		items.append(
			[
				"BtGroupDown",
				func() -> void:
					_move_group(group, 1),
			]
		)
	context_menu_wanted.emit(items, at)


func _edit_group(group: String) -> void:
	if group == Buddies.DEFAULT_GROUP:
		notice_wanted.emit(DEFAULT_LOCKED % group)
		return
	_open_panel(group)


func _delete_group(group: String) -> void:
	if group == Buddies.DEFAULT_GROUP:
		notice_wanted.emit(DEFAULT_LOCKED % group)
		return
	question_wanted.emit(
		DELETE_GROUP_QUESTION % [group, Buddies.DEFAULT_GROUP],
		func() -> void:
			buddy_client.request(BuddyPackets.DELETE_GROUP, { "group": group }),
	)


func _move_group(group: String, step: int) -> void:
	var order: Array[String] = _get_groups()
	order.erase(Buddies.DEFAULT_GROUP)
	var index: int = order.find(group)
	var other: int = index + step
	if index < 0 or other < 0 or other >= order.size():
		return
	order[index] = order[other]
	order[other] = group
	buddy_client.request(BuddyPackets.ORDER, { "groups": order })


func _open_memo(entry: Dictionary) -> void:
	var dialog := BuddyDialog.open(BuddyDialog.Kind.MEMO, [], str(entry["name"]))
	dialog.confirmed.connect(
		func(memo: String, _unused: String) -> void:
			buddy_client.request(BuddyPackets.MEMO, { "character_id": int(entry["id"]), "memo": memo }),
	)
	dialog_wanted.emit(dialog)


func _open_panel(group: String) -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()
	_panel = BuddyGroupPanel.open(buddy_client.entries, group)
	_panel.confirmed.connect(
		func(old_name: String, new_name: String, ids: Array) -> void:
			if not old_name.is_empty() and old_name != new_name:
				buddy_client.request(BuddyPackets.RENAME_GROUP, { "group": old_name, "new_name": new_name })
			buddy_client.request(BuddyPackets.MOVE, { "character_ids": ids, "group": new_name }),
	)
	_panel.notice_wanted.connect(notice_wanted.emit)
	_panel.closed.connect(refresh)
	_panel.tree_exited.connect(refresh)
	# Beside the window (Buddy/Group/wndOffset from its right edge).
	var layout: UiLayoutData = Assets.ui_layout("UserList")
	var offset := Vector2(GROUP_OFFSET)
	if layout != null:
		offset = Vector2(layout.get_vector(ROOT + "Group/wndOffset", GROUP_OFFSET))
	_panel.position = Vector2(size.x + offset.x, offset.y)
	add_child(_panel)
	refresh()


func _on_button(button_name: String) -> void:
	match button_name:
		"add":
			add_wanted.emit()
		"delete":
			var entry: Dictionary = _get_selected()
			if not entry.is_empty():
				question_wanted.emit(
					DELETE_QUESTION % entry["name"],
					func() -> void:
						buddy_client.request(BuddyPackets.DELETE, { "character_id": int(entry["id"]) }),
				)
		"mystatus":
			buddy_client.request(BuddyPackets.INVISIBLE, { "on": not buddy_client.invisible })
		"creategroup":
			_open_panel("")
		"whisper":
			var entry: Dictionary = _get_selected()
			if not entry.is_empty():
				whisper_wanted.emit(str(entry["name"]))


## Reads the collapsed groups once.
static func _load_collapsed() -> void:
	if _collapsed_loaded:
		return
	_collapsed_loaded = true
	var config := ConfigFile.new()
	if config.load(COLLAPSE_PATH) != OK or not config.has_section(COLLAPSE_SECTION):
		return
	for group: String in config.get_section_keys(COLLAPSE_SECTION):
		_collapsed[group] = bool(config.get_value(COLLAPSE_SECTION, group, false))


static func _save_collapsed() -> void:
	var config := ConfigFile.new()
	for group: String in _collapsed:
		if _collapsed[group]:
			config.set_value(COLLAPSE_SECTION, group, true)
	config.save(COLLAPSE_PATH)
