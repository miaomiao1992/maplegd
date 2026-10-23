## The skill window (decomp/spec/ui-windows.md "Skills", ui-drawing.md "Skills"; UI/Skill.img), on its scene
## (res://ui/<client>/Skill.tscn): the image's pieces plus the nodes [method build_extras] adds (a tab per book
## grade, the book's icon and name, five entry rows, the SP count and the scroll bar). One tab per book the job has
## (beginner, 1st job, 2nd job; tab i raw at (5 + 33i, 23) selected, a row lower otherwise), opening on the job's
## own book every time. The book's name is Arial 12 white centered in its 135 px box at "bookName" (cut with "..."
## beyond it), its icon raw at "bookIcon", its SP (the beginner's computed from the level) in Arial 12 black ending
## at "sp". Rows of 35 px every 40 from "entryList_lt" show the book's listed skills in the image's order (six rows
## drawn, the scroll bar paging five): the background, "skill1" unless a requirement is unmet ("skill0"), the icon
## raw at "posIcon" ("iconDisabled" then, "iconMouseOver" while the row is hovered), the name (cut with "..." to
## 116 px) and level in Arial 12 black, SP+ and SP-all, and "line" under every skill but the book's last. Both
## buttons are enabled while the book has SP and the skill can be raised ([method CharacterGrowth.get_raisable]);
## SP+ spends one, SP-all asks "How many SP would you like to use on the skill %s?" (1 .. what it can take, that
## offered), through the 500 ms exclusive gate. The window opens centered the first time and drags by its top 25
## rows. Matches a live screenshot (2026-10-20, a beginner) pixel for pixel. Hovering an entry shows its
## [SkillToolTip] at once at the cursor + (0, 20), following the mouse and kept on screen. Missing: the cut book
## name's tooltip, dragging skills to keys.
class_name SkillWindow
extends Control

signal close_requested
## Spend [param count] SP on [param skill_id].
signal sp_requested(skill_id: int, count: int)
## A learned, non-passive skill's icon was double-clicked: use it, as its key would (CDraggableSkill::OnDoubleClick;
## the first click's drag is dropped without a drop).
signal use_requested(skill_id: int)
signal number_wanted(prompt: String, default: int, low: int, high: int, on_value: Callable)

const UI_NAME: String = "Skill"
const TABS: NodePath = ^"Tabs"
const ENTRIES: NodePath = ^"Entries"
const BOOK_ICON: NodePath = ^"BookIcon"
const BOOK_NAME: NodePath = ^"BookName"
const SP: NodePath = ^"Sp"
const SCROLL_BAR: NodePath = ^"ScrollBar"
## The image's pieces drawn by the script (or not at all: the tutorial bubbles and the cooldown shade).
const HIDDEN: Array[String] = ["line", "entry", "tab_grade", "cooltime", "tip0", "tip1", "tip2", "scroll_entryScroll"]
const TAB_NORMAL: String = "tab:grade/normal"
const TAB_SELECTED: String = "tab:grade/selected"
const TAB_AT: String = "tab:grade/lt"
const TAB_WIDTH: float = 33.0
const TAB_COUNT: int = 5
## The unselected tabs sit this much lower (their art is 1 px shorter; assumed, as the inventory's).
const TAB_DROP: float = 1.0
const ENTRY_BACKGROUND: String = "entry/skill1"
const ENTRY_BACKGROUND_UNMET: String = "entry/skill0"
const ENTRY_LINE: String = "line"
const ENTRY_AT: String = "vector:entryList_lt"
const ENTRY_HEIGHT: int = 35
const ENTRY_PITCH: int = 40
const ENTRY_MARGIN: int = 3
## The rows the scroll bar pages by, and the rows drawn (first .. first + 5, inclusive).
const ROWS: int = 5
const DRAWN_ROWS: int = 6
const NAME_AT: String = "entry/posName"
const LEVEL_AT: String = "entry/posLevel"
const ICON_AT: String = "entry/posIcon"
const SP_UP: String = "entry/BtSpUp"
const SP_UP_AT: String = "entry/posBtSpUp"
const SP_UP_ALL: String = "entry/BtSpUpAll"
const SP_UP_ALL_AT: String = "entry/posBtMultiSpUp"
const NAME_WIDTH: int = 116
const NAME_CUT: String = "..."
const BOOK_NAME_AT: String = "vector:bookName"
const BOOK_NAME_SIZE := Vector2(135, 12)
const BOOK_ICON_AT: String = "vector:bookIcon"
const SP_AT: String = "vector:sp"
const SCROLL_AT: String = "scroll:entryScroll/lt"
const SCROLL_LENGTH: int = 236
const SCROLL_PIECES: String = "VScr4"
const FONT_SIZE: int = 12
const DRAG_HEIGHT: float = 25.0
const TOOL_TIP_FROM_MOUSE := Vector2(0, 20)
const SNAP_DISTANCE: float = 10.0
const REQUEST_GAP_MS: int = 500
## StringPool 6055.
const SP_PROMPT: String = "How many SP would you like to use on the skill %s?"

@export var layout: UiLayoutData
var stats: CharacterStats
var gate := ExclusiveGate.new()
## The book shown (a job id), -1 before the first open.
var book: int = -1

var _skills: Array[SkillData] = []
## Where tooltips draw (the HUD's top layer; set by the host), and the one shown.
var tool_tip_layer: Control
var _tool_tip: SkillToolTip
## The row under the mouse, -1 for none.
var _hovered_row: int = -1
var _placed: bool = false
var _dragging: bool = false
var _drag_offset := Vector2.ZERO


static func create() -> SkillWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as SkillWindow
	var window := SkillWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the nodes the image doesn't have, so the scene holds them: the tabs (each its normal and selected look),
## the book's icon and name, the entry rows, the SP count and the scroll bar; the pieces the script draws are
## hidden.
func build_extras() -> void:
	for child: Node in get_children():
		if String(child.name) in HIDDEN:
			(child as CanvasItem).visible = false
	var background: SpriteData = layout.get_canvas("backgrnd")
	if background != null:
		size = background.texture.get_size()
	var tabs := _add_group(TABS)
	var tab_at := Vector2(layout.get_vector(TAB_AT))
	for index: int in TAB_COUNT:
		var tab := Control.new()
		tab.name = "Tab%d" % (index + 1)
		tab.position = tab_at + Vector2(TAB_WIDTH * index, 0.0)
		tab.size = Vector2(TAB_WIDTH, 19)
		tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for look: Array in [["Normal", TAB_NORMAL, TAB_DROP], ["Selected", TAB_SELECTED, 0.0]]:
			var rect: TextureRect = UiSceneBuilder.make_canvas(layout, "%s/%d" % [look[1], index])
			rect.name = look[0]
			rect.position = Vector2(0.0, look[2])
			tab.add_child(rect)
		tabs.add_child(tab)
	var icon := TextureRect.new()
	icon.name = String(BOOK_ICON)
	icon.position = Vector2(layout.get_vector(BOOK_ICON_AT))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	var book_name := _make_text(BOOK_NAME, Color.WHITE)
	book_name.position = Vector2(layout.get_vector(BOOK_NAME_AT))
	book_name.size = BOOK_NAME_SIZE
	add_child(book_name)
	var sp := _make_text(SP, Color.BLACK)
	sp.align_right = true
	sp.position = Vector2(0, layout.get_vector(SP_AT).y)
	sp.size = Vector2(layout.get_vector(SP_AT).x, FONT_SIZE + 2)
	add_child(sp)
	var entries := _add_group(ENTRIES)
	var entry_at := Vector2(layout.get_vector(ENTRY_AT))
	for index: int in DRAWN_ROWS:
		entries.add_child(_make_entry(index, entry_at + Vector2(0, ENTRY_PITCH * index)))
	var scroll_bar := UiScrollBar.new()
	scroll_bar.name = String(SCROLL_BAR)
	scroll_bar.pieces = SCROLL_PIECES
	scroll_bar.position = Vector2(layout.get_vector(SCROLL_AT))
	scroll_bar.size = Vector2(15, SCROLL_LENGTH)
	add_child(scroll_bar)


func _make_entry(index: int, at: Vector2) -> Control:
	var entry := Control.new()
	entry.name = "Entry%d" % (index + 1)
	entry.position = at
	entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ENTRY_BACKGROUND)
	background.name = "Background"
	entry.add_child(background)
	var unmet: TextureRect = UiSceneBuilder.make_canvas(layout, ENTRY_BACKGROUND_UNMET)
	unmet.name = "BackgroundUnmet"
	unmet.visible = false
	entry.add_child(unmet)
	entry.size = background.size
	var line: TextureRect = UiSceneBuilder.make_canvas(layout, ENTRY_LINE)
	line.name = "Line"
	line.position = Vector2(0, ENTRY_HEIGHT + ENTRY_MARGIN - 1)
	entry.add_child(line)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.position = Vector2(layout.get_vector(ICON_AT))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.add_child(icon)
	for field: Array in [["Name", NAME_AT], ["Level", LEVEL_AT]]:
		var text := _make_text(NodePath(field[0]), Color.BLACK)
		text.position = Vector2(layout.get_vector(field[1]))
		text.size = Vector2(NAME_WIDTH + 4, FONT_SIZE + 2)
		entry.add_child(text)
	for button: Array in [["SpUp", SP_UP, SP_UP_AT], ["SpUpAll", SP_UP_ALL, SP_UP_ALL_AT]]:
		var node: TextureButton = UiSceneBuilder.make_state_button(layout, button[1])
		node.name = button[0]
		node.position = Vector2(layout.get_vector(button[2]))
		entry.add_child(node)
	return entry


func _make_text(node_name: NodePath, color: Color) -> UiText:
	var text := UiText.new()
	text.name = String(node_name)
	text.font = Assets.ui_font(FONT_SIZE)
	text.font_size = FONT_SIZE
	text.color = color
	return text


func _add_group(path: NodePath) -> Control:
	var group := Control.new()
	group.name = String(path)
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(group)
	return group


func _ready() -> void:
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	visibility_changed.connect(_place_first_time)
	visibility_changed.connect(func() -> void:
		# It is recreated on every open, so it starts on the job's own book.
		if visible:
			book = -1
		else:
			_set_hovered_row(-1))
	var close := get_node_or_null(^"button_close") as TextureButton
	if close != null:
		close.pressed.connect(close_requested.emit)
	for entry: Node in get_node(ENTRIES).get_children():
		var row: int = entry.get_index()
		(entry.get_node(^"SpUp") as TextureButton).pressed.connect(func() -> void: _spend(row, 1))
		(entry.get_node(^"SpUpAll") as TextureButton).pressed.connect(func() -> void: _ask_count(row))
	(get_node(SCROLL_BAR) as UiScrollBar).scrolled.connect(func(_first: int) -> void: _show_entries())
	refresh()


## Centers the window the first time it shows (assumed, as the stat window).
func _place_first_time() -> void:
	var parent := get_parent() as Control
	if _placed or not visible or parent == null:
		return
	_placed = true
	position = ((parent.size - size) / 2.0).floor()


## Shows [member stats] again: the tabs, the book and its entries.
func refresh() -> void:
	if not is_node_ready() or stats == null:
		return
	var books: Array[int] = CharacterGrowth.get_books(stats.job)
	if book not in books:
		book = books[-1]
	for tab: Node in get_node(TABS).get_children():
		var index: int = tab.get_index()
		(tab as CanvasItem).visible = index < books.size()
		var selected: bool = index < books.size() and books[index] == book
		(tab.get_node(^"Selected") as CanvasItem).visible = selected
		(tab.get_node(^"Normal") as CanvasItem).visible = not selected
	var data: SkillBookData = Assets.skill_book(book)
	(get_node(BOOK_ICON) as TextureRect).texture = data.icon.texture if data != null and data.icon != null else null
	var book_name: UiText = get_node(BOOK_NAME)
	book_name.text = _cut(data.book_name if data != null else "", int(BOOK_NAME_SIZE.x))
	var font: Font = book_name.font
	var name_width: float = font.get_string_size(book_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			FONT_SIZE).x if font != null else 0.0
	book_name.position.x = layout.get_vector(BOOK_NAME_AT).x + floorf((BOOK_NAME_SIZE.x - name_width) / 2.0)
	(get_node(SP) as UiText).text = str(CharacterGrowth.get_book_sp(stats, book))
	_skills.clear()
	if data != null:
		for skill_id: int in data.skill_ids:
			var skill: SkillData = Assets.skill(skill_id)
			if skill != null and CharacterGrowth.is_listed(stats, skill):
				_skills.append(skill)
	var scroll_bar: UiScrollBar = get_node(SCROLL_BAR)
	scroll_bar.set_range(_skills.size(), ROWS, scroll_bar.first)
	_show_entries()


func _show_entries() -> void:
	var first: int = (get_node(SCROLL_BAR) as UiScrollBar).first
	for entry: Node in get_node(ENTRIES).get_children():
		var index: int = first + entry.get_index()
		var skill: SkillData = _skills[index] if index < _skills.size() else null
		(entry as CanvasItem).visible = skill != null
		if skill == null:
			continue
		var unmet: bool = CharacterGrowth.get_raise_state(stats, skill) == 0
		(entry.get_node(^"Background") as CanvasItem).visible = not unmet
		(entry.get_node(^"BackgroundUnmet") as CanvasItem).visible = unmet
		(entry.get_node(^"Line") as CanvasItem).visible = index < _skills.size() - 1
		var icon: SpriteData = skill.icon_disabled if unmet else \
				(skill.icon_mouse_over if entry.get_index() == _hovered_row else skill.icon)
		(entry.get_node(^"Icon") as TextureRect).texture = icon.texture if icon != null else null
		(entry.get_node(^"Name") as UiText).text = _cut(skill.skill_name, NAME_WIDTH)
		(entry.get_node(^"Level") as UiText).text = str(int(stats.skills.get(skill.id, 0)))
		var raisable: bool = CharacterGrowth.get_raisable(stats, skill) > 0
		(entry.get_node(^"SpUp") as TextureButton).disabled = not raisable
		(entry.get_node(^"SpUpAll") as TextureButton).disabled = not raisable


## [param text] cut with "..." to [param width] px.
func _cut(text: String, width: int) -> String:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x <= width:
		return text
	var shown: String = text
	while shown.length() > 1 and font.get_string_size(shown + NAME_CUT, HORIZONTAL_ALIGNMENT_LEFT, -1,
			FONT_SIZE).x > width:
		shown = shown.left(-1)
	return shown + NAME_CUT


func _get_row_skill(row: int) -> SkillData:
	var index: int = (get_node(SCROLL_BAR) as UiScrollBar).first + row
	return _skills[index] if index < _skills.size() else null


func _spend(row: int, count: int) -> void:
	var skill: SkillData = _get_row_skill(row)
	if skill == null or count < 1 or count > CharacterGrowth.get_raisable(stats, skill):
		return
	if gate.begin(stats.hp > 0, REQUEST_GAP_MS):
		sp_requested.emit(skill.id, count)


func _ask_count(row: int) -> void:
	var skill: SkillData = _get_row_skill(row)
	var most: int = CharacterGrowth.get_raisable(stats, skill)
	if skill == null or most < 1:
		return
	number_wanted.emit(SP_PROMPT % skill.skill_name, most, 1, most, func(count: int) -> void: _spend(row, count))


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and button.double_click:
		var skill: SkillData = _get_icon_skill(button.position)
		if skill != null and KeyDrag.is_bindable_skill(skill.id):
			# The first click picked the icon up; the double-click uses the skill instead.
			if KeyDrag.is_carrying():
				KeyDrag.end()
			use_requested.emit(skill.id)
			accept_event()
			return
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_start_skill_drag(button.position)
		var tab: int = _get_tab_at(button.position)
		if tab >= 0:
			if CharacterGrowth.get_books(stats.job)[tab] != book:
				Sfx.play(self, "UI/Tab")
			book = CharacterGrowth.get_books(stats.job)[tab]
			(get_node(SCROLL_BAR) as UiScrollBar).set_range(0, ROWS, 0)
			refresh()
		accept_event()
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed and button.position.y < DRAG_HEIGHT
		_drag_offset = button.position
	elif button != null and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var scroll_bar: UiScrollBar = get_node(SCROLL_BAR)
		var step: int = -1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		scroll_bar.set_range(scroll_bar.total, ROWS, scroll_bar.first + step)
		_show_entries()
	var motion := event as InputEventMouseMotion
	if motion != null:
		_set_hovered_row(_get_row_at(motion.position))
		_place_tool_tip()
		if _dragging:
			_move_to(position + motion.position - _drag_offset)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_set_hovered_row(-1)


func _set_hovered_row(row: int) -> void:
	if row != _hovered_row:
		_hovered_row = row
		_show_entries()
		_show_tool_tip()


## Shows the hovered entry's tooltip (none when no entry is hovered).
func _show_tool_tip() -> void:
	if is_instance_valid(_tool_tip):
		_tool_tip.queue_free()
	_tool_tip = null
	var skill: SkillData = _get_row_skill(_hovered_row) if _hovered_row >= 0 else null
	if skill == null or tool_tip_layer == null or not visible:
		return
	_tool_tip = SkillToolTip.show_skill(skill, int(stats.skills.get(skill.id, 0)))
	tool_tip_layer.add_child(_tool_tip)
	_place_tool_tip()


## Puts the tooltip at the cursor + (0, 20), kept on the screen (CUIToolTip's clamp).
func _place_tool_tip() -> void:
	if not is_instance_valid(_tool_tip):
		return
	var screen: Vector2 = tool_tip_layer.size if tool_tip_layer.size != Vector2.ZERO else \
			(get_parent() as Control).size
	var at: Vector2 = position + get_local_mouse_position() + TOOL_TIP_FROM_MOUSE
	at = Vector2(maxf(at.x, 0.0), maxf(at.y, 0.0))
	if at.x + _tool_tip.size.x > screen.x - 1.0:
		at.x = screen.x - _tool_tip.size.x - 1.0
	if at.y + _tool_tip.size.y > screen.y - 1.0:
		at.y = screen.y - _tool_tip.size.y - 1.0
	_tool_tip.position = at.floor()


## The entry row (0-based) under [param at], -1 for none.
func _get_row_at(at: Vector2) -> int:
	for entry: Node in get_node(ENTRIES).get_children():
		var control := entry as Control
		if control.visible and Rect2(control.position, control.size).has_point(at):
			return control.get_index()
	return -1


## A press on a learned, bindable skill's icon starts carrying it toward a key (ui-windows.md "Binding by drag").
func _start_skill_drag(at: Vector2) -> void:
	var skill: SkillData = _get_icon_skill(at)
	if skill != null and KeyDrag.is_bindable_skill(skill.id):
		KeyDrag.start([KeyMapData.Type.SKILL, skill.id])
		Sfx.play(self, ItemWindow.DRAG_START_SOUND)


## The learned skill whose icon is under [param at], null for none.
func _get_icon_skill(at: Vector2) -> SkillData:
	var row: int = _get_row_at(at)
	if row < 0:
		return null
	var entry: Control = get_node(ENTRIES).get_child(row)
	var icon_rect := Rect2(entry.position + Vector2(layout.get_vector(ICON_AT)), KeySlot.SIZE)
	var skill: SkillData = _get_row_skill(row)
	if skill == null or not icon_rect.has_point(at) or int(stats.skills.get(skill.id, 0)) <= 0:
		return null
	return skill


## The tab (0-based, among the job's books) under [param at], -1 for none.
func _get_tab_at(at: Vector2) -> int:
	if stats == null:
		return -1
	for tab: Node in get_node(TABS).get_children():
		var control := tab as Control
		if control.visible and Rect2(control.position, control.size).has_point(at):
			return control.get_index()
	return -1


## Moves the window to [param target], kept on screen and snapped to its edges within [constant SNAP_DISTANCE].
func _move_to(target: Vector2) -> void:
	var parent := get_parent() as Control
	var screen: Vector2 = parent.size if parent != null else get_viewport_rect().size
	var at := Vector2(clampf(target.x, -5.0, screen.x - 16.0), clampf(target.y, -5.0, screen.y - 16.0)).round()
	if absf(at.x) <= SNAP_DISTANCE:
		at.x = 0.0
	elif absf(screen.x - (at.x + size.x)) <= SNAP_DISTANCE:
		at.x = screen.x - size.x
	if absf(at.y) <= SNAP_DISTANCE:
		at.y = 0.0
	elif absf(screen.y - (at.y + size.y)) <= SNAP_DISTANCE:
		at.y = screen.y - size.y
	position = at
