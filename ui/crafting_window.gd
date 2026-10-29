## The Crafting Journal (ui-windows.md 84 and its 2026-10-24 deep dive; UI/Crafting.img, 545 × 409; positions are
## window coordinates). Six profession tabs at (9, 23), 88 px each. The header: the profession's icon at (19, 58),
## "LEVEL %d" at (47, 60) (Arial 12 #24476B), the EXP gauge (107, 60)-(529, 74) with "%.2f%%" centered (Arial 12
## black) and its tooltip for levels 1-7 ("To level up %s further, your character must be level %d or higher.",
## 5 × (level + 1)), and the message at (15, 88) (#24476B): SP 6035 with the tool and towns, or SP 6034 with the
## master while the profession isn't learned. Not learned, Notice/0 covers the header, list and panel, and the
## master's standing NPC and the message (Arial 12 black, lines centered, 15 px apart) are centered on the cover:
## the NPC's feet at its middle, the first line's top there too, each line at the cover's left + (width − line) / 2
## rounded down (measured on the live screenshot).
## The list (9, 124)-(168, 397): every recipe of the profession in data order, 160 × 35 entries 39 px apart
## (enabled / selected, disabled with the lock at (3, 3) above the profession's level, empty ones padding the page),
## the icon at (2, 2), the name at (42, 3) and "LEVEL %d" at (42, 19) (Arial 12 black), a VScr4 bar at (173, 124);
## the first recipe is selected on opening. Locked recipes' icons and those of items held short of the need (the
## additive too) are drawn disabled ([CraftingEntry]); the meso entry and the result's icon never are. The panel: the
## result's icon at (218, 132), its name (Arial 14 bold white) at (268, 131) and "Craft %d %s" at (268, 150), the
## result's count in the inventory's digits under its icon; the tool's name at (207, 210) (#24476B); the additive's
## check box and entry at (371, 197) (its name cut with "...", "have/need"); the required items in 2 × 3 entries
## from (205, 260), 161 px across and 38 down, gray (disabled art) while short, "have/need × count" in black, and the
## meso entry ("mesos", "%d/%d"). The count box (358, 380) with − / +, CRAFT (CANCEL while crafting) and CRAFT ALL.
## Basic's BtClose at (526, 6) (measured from the live screenshot) and Esc close it; it drags by its top 20 px
## (assumed). Its scene (res://ui/<client>/CraftingWindow.tscn, made by [method build_extras]) holds every piece:
## the art, tabs, header, the not-learned page, the list and panel entries, the buttons, the count box and the
## tooltip; [method refresh] fills and shows them.
class_name CraftingWindow
extends MapleWindow

signal craft_requested(profession: int, key: int, additive: bool, count: int)
signal cancel_requested
signal close_requested

## Mesos for the button check, which doesn't look at them.
const MESOS_IGNORED: int = 9223372036854775807
const UI_NAME: String = "Crafting"
const SCENE_NAME: String = "CraftingWindow"
const FONT_SIZE: int = 12
## The result's name (Arial 14 bold; the header level is Arial 12 bold antialiased: measured on the live screenshot).
const TITLE_SIZE: int = 14
const TAB_WIDTH: float = 88.0
const TAB_BOTTOM: float = 21.0
const ENTRY_SIZE := Vector2(160, 35)
const ENTRY_PITCH: float = 39.0
const LIST_ROWS: int = 7
## The master's feet against the cover's middle on the not-learned page (measured).
const MASTER_FEET := Vector2.ZERO
const APPRENTICE_LINE_PITCH: float = 15.0
const APPRENTICE_LINES: int = 2
## The additive box's art against check:additive's lt (measured on the live screenshot).
const CHECK_OFFSET := Vector2(2, 1)
## The result's count sits 2 px left of and 4 px lower than the inventory's, under the icon (measured).
const RESULT_COUNT_OFFSET := Vector2(-2, 4)
const RESULT_DIGITS: int = 4
const ITEM_PITCH := Vector2(161, 38)
const ITEM_COLUMNS: int = 2
const ITEM_ROWS: int = 3
const CLOSE_AT := Vector2(526, 6)
const COUNT_LIMIT: int = 4
const DRAG_HEIGHT: float = 20.0
const LEVEL_TEXT: String = "LEVEL %d"
const CRAFT_TEXT: String = "Craft %d %s"
const MESOS_TEXT: String = "mesos"
const COUNT_TEXT: String = "%d/%d"
const LEVEL_UP_TIP: String = "To level up %s further, your character must be level %d or higher."
const LOCKED_TIP: String = "%s Level %d or higher is required to craft."
## SP 6035 / 6034 and the per-profession table behind them (ui-windows.md 84: the towns, the master and the
## master's map).
const NEAR_TOOL_TEXT: String = "You can craft them near the %s in %s."
const APPRENTICE_TEXT: String = (
	"%s in %s is looking for an apprentice to teach %s.\r\n"
	+ "It seems you'll need to be at least level 10 to become his apprentice."
)
const TOWNS: Array[String] = [
	"Perion",
	"Kerning City and Perion",
	"Ellinia",
	"Henesys and Ellinia",
	"Henesys and Kerning City",
	"Ellinia and Sleepywood",
]
const MASTERS: Array[int] = [504, 503, 303, 208, 401, 602]
const MASTER_TOWNS: Array[String] = ["Perion", "Perion", "Ellinia", "Henesys", "Kerning City", "Sleepywood"]
const MESO_ICON_ITEM: int = 9000001
const BUTTON_NAMES: Array[String] = ["craft", "cancel", "craftAll", "plus", "minus"]
const SCROLL: NodePath = ^"Scroll"
const ADDITIVE_CHECK: NodePath = ^"Additive"
const COUNT_EDIT: NodePath = ^"Count"
const COVERS: Array[NodePath] = [^"Notice0", ^"Notice1"]
const TABS: NodePath = ^"Content/Tabs"
const HEADER: NodePath = ^"Content/Header"
const HEADER_ICON: NodePath = ^"Content/Header/Icon"
const HEADER_LEVEL: NodePath = ^"Content/Header/Level"
const GAUGE: NodePath = ^"Content/Header/Gauge"
const PERCENT: NodePath = ^"Content/Header/Percent"
const MESSAGE: NodePath = ^"Content/Header/Message"
const APPRENTICE: NodePath = ^"Content/Apprentice"
const MASTER: NodePath = ^"Content/Apprentice/Master"
const LIST: NodePath = ^"Content/List"
const PANEL: NodePath = ^"Content/Panel"
const RESULT_COUNT: NodePath = ^"Content/Panel/Count"
const RESULT_SHADOW: NodePath = ^"Content/Panel/Shadow"
const RESULT_ICON: NodePath = ^"Content/Panel/Icon"
const RESULT_TITLE: NodePath = ^"Content/Panel/Title"
const RESULT_EXPLAIN: NodePath = ^"Content/Panel/Explain"
const TOOL_NAME: NodePath = ^"Content/Panel/Tool"
const ADDITIVE_ENTRY: NodePath = ^"Content/Panel/Additive"
const ITEMS: NodePath = ^"Content/Panel/Items"
const CLOSE: NodePath = ^"BtClose"
const TOOL_TIP: NodePath = ^"ToolTip"

## The profession shown, the character's profession levels and EXP (skill id → value), the held count of an item
## id, the character's mesos and whether a craft is running (set by [CraftingClient]).
var profession: int = 0
var levels: Dictionary = { }
var exps: Dictionary = { }
var count_of: Callable = func(_item_id: int) -> int:
	return 0
var mesos: int = 0
var crafting: bool = false
## Where item tooltips go (the HUD's popups) and whose requirements they check.
var tool_tip_layer: Control
var stats: CharacterStats
var _layout: UiLayoutData
var _recipes: Array[Dictionary] = []
var _selected: int = 0
var _first: int = 0
var _scroll: UiScrollBar
var _additive: TextureButton
var _count_edit: LineEdit
var _buttons: Dictionary[String, TextureButton] = { }
var _tool_tip: MinimapToolTip
var _item_tips: Array[ItemToolTip] = []
var _item_tip_key: String = ""
var _gray: Material


func _init() -> void:
	drag_height = DRAG_HEIGHT


static func create(start_profession: int) -> CraftingWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as CraftingWindow
	if window == null:
		window = CraftingWindow.new()
		window.build_extras()
	window.profession = start_profession
	return window


## Adds the window's nodes (saved with its scene): the background, scroll bar, additive check box, buttons, count
## box and covers, then the shown pieces (tabs, header, the not-learned page, list, panel), the close button and
## the tooltip.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = str(layout.get_value("scroll:recipeScroll/path", "UI/Basic.img/VScr4")).get_file()
	scroll.position = Vector2(layout.get_vector("scroll:recipeScroll/lt"))
	scroll.size = Vector2(15, int(layout.get_value("scroll:recipeScroll/length", 269)))
	add_child(scroll)
	var additive := TextureButton.new()
	additive.name = String(ADDITIVE_CHECK)
	additive.toggle_mode = true
	additive.focus_mode = Control.FOCUS_NONE
	additive.position = Vector2(layout.get_vector("check:additive/lt")) + CHECK_OFFSET
	for state: Array in [
		["unchecked", &"texture_normal"],
		["checked", &"texture_pressed"],
		["unchecked_disabled", &"texture_disabled"],
	]:
		var canvas: SpriteData = layout.get_canvas("check:additive/" + str(state[0]))
		if canvas != null:
			additive.set(state[1], canvas.texture)
	add_child(additive)
	for button_name: String in BUTTON_NAMES:
		var button: TextureButton = UiSceneBuilder.make_button(layout, "button:" + button_name)
		button.name = button_name
		add_child(button)
	add_child(_make_count_edit(layout))
	for index: int in COVERS.size():
		var notice: String = "Notice/%d/0" % index
		var cover: TextureRect = UiSceneBuilder.make_canvas(layout, notice)
		var canvas: SpriteData = layout.get_canvas(notice)
		cover.name = String(COVERS[index])
		cover.position = -Vector2(canvas.origin) if canvas != null else Vector2.ZERO
		cover.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(cover)
	# The texts and entries draw over the covers (the not-learned message shows over them).
	var content: Control = _add_group(self, "Content")
	content.size = size
	_build_tabs(layout, content)
	_build_header(layout, content)
	_build_apprentice_page(content)
	var list: Control = _add_group(content, "List")
	list.position = Vector2(layout.get_vector("vector:recipeList_lt"))
	for row: int in LIST_ROWS:
		var entry: CraftingEntry = CraftingEntry.make(layout)
		entry.name = "Entry%d" % row
		entry.position = Vector2(0, ENTRY_PITCH * row)
		list.add_child(entry)
	_build_panel(layout, content)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, "BtClose")
		close.name = String(CLOSE)
		close.position = CLOSE_AT
		add_child(close)
	var tool_tip := MinimapToolTip.new()
	tool_tip.name = String(TOOL_TIP)
	tool_tip.visible = false
	add_child(tool_tip)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	_gray = CraftingEntry.make_gray_material()
	_scroll = get_node(SCROLL)
	_scroll.scrolled.connect(
		func(first: int) -> void:
			_first = first
			_update_content(),
	)
	_additive = get_node(ADDITIVE_CHECK)
	_additive.toggled.connect(
		func(_on: bool) -> void:
			refresh(),
	)
	for button_name: String in BUTTON_NAMES:
		var button: TextureButton = get_node(button_name)
		button.pressed.connect(_on_button.bind(button_name))
		_buttons[button_name] = button
	_count_edit = get_node(COUNT_EDIT)
	# CW's edit:count rect reaches 8 px under the + button: the buttons go above it, so they take those clicks.
	move_child(_count_edit, (get_node(NodePath(BUTTON_NAMES[0])) as Node).get_index())
	_count_edit.text = "1"
	TextFilter.guard(_count_edit, true)
	_count_edit.text_changed.connect(_on_count_typed)
	var close: TextureButton = get_node_or_null(CLOSE)
	if close != null:
		close.pressed.connect(
			func() -> void:
				close_requested.emit(),
		)
	_tool_tip = get_node(TOOL_TIP)
	for tab: UiTab in get_node(TABS).get_children():
		tab.chosen.connect(_on_tab_chosen)
	UiTab.pass_other_input(self)
	show_profession(profession)


## Switches to [param shown]'s tab, selecting its first recipe.
func show_profession(shown: int) -> void:
	profession = clampi(shown, 0, Crafting.PROFESSION_NAMES.size() - 1)
	_recipes = Crafting.get_recipes(profession)
	_selected = 0
	_first = 0
	_count_edit.text = "1"
	_additive.button_pressed = false
	refresh()


## The selected recipe, {} when there is none.
func get_selected() -> Dictionary:
	return _recipes[_selected] if _selected < _recipes.size() else { }


func get_count() -> int:
	return int(_count_edit.text) if _count_edit.text.is_valid_int() else 0


## Shows [param left] in the count box while crafting (the items still to make).
func set_count(left: int) -> void:
	_count_edit.text = str(left)


func refresh() -> void:
	if _layout == null:
		return
	var learned: bool = get_level() > 0
	# Only Notice/0 shows on the not-learned page (live); Notice/1's use isn't known.
	(get_node(COVERS[0]) as CanvasItem).visible = not learned
	(get_node(COVERS[1]) as CanvasItem).visible = false
	_scroll.set_range(maxi(_recipes.size(), LIST_ROWS), LIST_ROWS, _first)
	var recipe: Dictionary = get_selected()
	var has_additive: bool = not recipe.is_empty() and int(recipe["additive"]) != 0
	_additive.disabled = not has_additive or crafting
	if not has_additive:
		_additive.button_pressed = false
	# CRAFT turns gray only for materials or the skill level (CheckCanCraft 3 / 6); short mesos leave it live and the
	# click shows SP 6026 (audit CIV-6).
	var most: int = (
		Crafting.get_max_count(recipe, count_of, MESOS_IGNORED, _additive.button_pressed)
		if not recipe.is_empty()
		else 0
	)
	var can_craft: bool = learned and not recipe.is_empty() and get_level() >= int(recipe["skill_level"]) and most >= 1
	_buttons["craft"].visible = not crafting
	_buttons["cancel"].visible = crafting
	_buttons["craft"].disabled = not can_craft
	_buttons["craftAll"].disabled = not can_craft or crafting
	_buttons["plus"].disabled = crafting
	_buttons["minus"].disabled = crafting
	_lock_count(crafting)
	_update_content()


## While crafting the count box takes no clicks or keys but keeps its look: an uneditable LineEdit grays its text,
## live's box stays black (the user, live 2026-10-28).
func _lock_count(locked: bool) -> void:
	if locked and _count_edit.has_focus():
		_count_edit.release_focus()
	_count_edit.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	_count_edit.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP


## The shown profession's level (0 while not learned).
func get_level() -> int:
	return int(levels.get(Crafting.get_skill(profession), 0))


func _build_tabs(layout: UiLayoutData, content: Control) -> void:
	var tabs: Control = _add_group(content, "Tabs")
	tabs.position = Vector2(layout.get_vector("tab:category/lt"))
	# Each tab clicks over its 88 px of the strip (tab:category/lt to rb), its looks bottom-aligned to TAB_BOTTOM;
	# switching plays the tab sound (live, the user 2026-10-28).
	var strip_height: float = layout.get_vector("tab:category/rb").y - tabs.position.y
	for index: int in Crafting.PROFESSION_NAMES.size():
		var tab := UiTab.new()
		tab.name = "Tab%d" % index
		tab.index = index
		tab.position = Vector2(TAB_WIDTH * index, 0.0)
		tab.size = Vector2(TAB_WIDTH, strip_height)
		tabs.add_child(tab)
		for state: String in ["normal", "selected"]:
			var look := TextureRect.new()
			look.name = state.capitalize()
			look.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var canvas: SpriteData = layout.get_canvas("tab:category/%s/%d" % [state, index])
			var height: float = float(canvas.texture.get_height()) if canvas != null else 0.0
			CraftingEntry.place(look, canvas, Vector2(0.0, TAB_BOTTOM - height))
			tab.add_child(look)
	UiTab.group(tabs.get_children())


func _build_header(layout: UiLayoutData, content: Control) -> void:
	var header: Control = _add_group(content, "Header")
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(layout.get_vector("vector:categoryIcon"))
	header.add_child(icon)
	header.add_child(
		_make_text(
			"Level",
			Vector2(layout.get_vector("vector:skillLevel")),
			UiColors.TEXT_DARK,
			Assets.ui_font(FONT_SIZE, true, "arial", true),
		)
	)
	var lt := Vector2(layout.get_vector("gaugeBar:skill/lt"))
	var gauge: Control = _add_group(header, "Gauge")
	gauge.position = lt
	for index: int in 3:
		var piece: TextureRect = UiSceneBuilder.make_canvas(layout, "gaugeBar:skill/%d" % index)
		piece.name = ["Left", "Middle", "Right"][index]
		gauge.add_child(piece)
	header.add_child(_make_text("Percent", lt, Color.BLACK))
	header.add_child(_make_text("Message", Vector2(layout.get_vector("vector:categoryMsg")), UiColors.TEXT_DARK))


func _build_apprentice_page(content: Control) -> void:
	var page: Control = _add_group(content, "Apprentice")
	var master_icon := TextureRect.new()
	master_icon.name = "Master"
	master_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(master_icon)
	for index: int in APPRENTICE_LINES:
		page.add_child(_make_text("Line%d" % index, Vector2.ZERO, Color.BLACK))


func _build_panel(layout: UiLayoutData, content: Control) -> void:
	var panel: Control = _add_group(content, "Panel")
	var result_at := Vector2(layout.get_vector("vector:resultIcon"))
	var shadow := TextureRect.new()
	shadow.name = "Shadow"
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.self_modulate = CraftingEntry.SHADOW_TINT
	var item_layout: UiLayoutData = Assets.ui_layout("Item")
	if item_layout != null:
		CraftingEntry.place(shadow, item_layout.get_canvas("canvas:shadow"), result_at + ItemSlot.SHADOW_OFFSET)
	panel.add_child(shadow)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(icon)
	# The count draws over the icon, as in the inventory.
	var count: Control = _add_group(panel, "Count")
	count.position = result_at + RESULT_COUNT_OFFSET + ItemSlot.COUNT_OFFSET
	for index: int in RESULT_DIGITS:
		var digit := TextureRect.new()
		digit.name = "Digit%d" % index
		digit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count.add_child(digit)
	var title: UiText = _make_text(
		"Title",
		Vector2(layout.get_vector("vector:resultTitle")),
		Color.WHITE,
		Assets.ui_font(TITLE_SIZE, true),
	)
	title.font_size = TITLE_SIZE
	panel.add_child(title)
	panel.add_child(_make_text("Explain", Vector2(layout.get_vector("vector:resultExplain")), Color.WHITE))
	panel.add_child(_make_text("Tool", Vector2(layout.get_vector("vector:npcName")), UiColors.TEXT_DARK))
	var additive: CraftingEntry = CraftingEntry.make(layout)
	additive.name = "Additive"
	additive.position = Vector2(layout.get_vector("vector:additiveIcon"))
	panel.add_child(additive)
	var items: Control = _add_group(panel, "Items")
	items.position = Vector2(layout.get_vector("vector:requireItemList_lt"))
	for index: int in ITEM_COLUMNS * ITEM_ROWS:
		var entry: CraftingEntry = CraftingEntry.make(layout)
		entry.name = "Entry%d" % index
		@warning_ignore("integer_division")
		entry.position = Vector2(ITEM_PITCH.x * (index % ITEM_COLUMNS), ITEM_PITCH.y * (index / ITEM_COLUMNS))
		items.add_child(entry)


## The count box at edit:count (Arial 12 black on the art, at most four digits).
func _make_count_edit(layout: UiLayoutData) -> LineEdit:
	var edit := LineEdit.new()
	edit.name = String(COUNT_EDIT)
	edit.max_length = COUNT_LIMIT
	edit.keep_editing_on_text_submit = true
	edit.context_menu_enabled = false
	UiTheme.apply(edit, UiTheme.BLACK_EDIT)
	var lt := Vector2(layout.get_vector("edit:count/lt"))
	# At edit:count's lt itself: the digit's top lands 3 px below it and its left 1 px in (measured; an older -8 px
	# shift put the digit on the box's top edge, the user 2026-10-28).
	edit.position = lt
	edit.size = Vector2(layout.get_vector("edit:count/rb")) - lt
	return edit


static func _add_group(parent: Control, group_name: String) -> Control:
	var group := Control.new()
	group.name = group_name
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(group)
	return group


static func _make_text(text_name: String, at: Vector2, color: Color, font: Font = null) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = font if font != null else Assets.ui_font(FONT_SIZE)
	line.font_size = FONT_SIZE
	line.color = color
	line.position = at
	return line


func _on_button(button_name: String) -> void:
	var recipe: Dictionary = get_selected()
	match button_name:
		"plus", "minus":
			var most: int = (
				maxi(Crafting.get_max_count(recipe, count_of, mesos, _additive.button_pressed), 1)
				if not recipe.is_empty()
				else 1
			)
			var step: int = 1 if button_name == "plus" else -1
			_count_edit.text = str(clampi(get_count() + step, 1, mini(most, Crafting.MAX_COUNT)))
		"craft":
			if not recipe.is_empty():
				craft_requested.emit(profession, int(recipe["key"]), _additive.button_pressed, maxi(get_count(), 1))
		"craftAll":
			if not recipe.is_empty():
				# The box shows the count at once, before the craft starts (the user, live 2026-10-28).
				var most: int = maxi(Crafting.get_max_count(recipe, count_of, mesos, _additive.button_pressed), 1)
				_count_edit.text = str(mini(most, Crafting.MAX_COUNT))
				craft_requested.emit(profession, int(recipe["key"]), _additive.button_pressed, -1)
		"cancel":
			cancel_requested.emit()


## Keeps the count box within 1 … the most craftable (an empty box stays empty while typing). [TextFilter] keeps it
## to digits, so the box's own text is read (the signal's may still hold a pasted non-digit it then removes).
func _on_count_typed(_typed: String) -> void:
	var digits: String = _count_edit.text
	if digits.is_empty():
		return
	var recipe: Dictionary = get_selected()
	var most: int = (
		maxi(Crafting.get_max_count(recipe, count_of, mesos, _additive.button_pressed), 1)
		if not recipe.is_empty()
		else 1
	)
	var clamped: String = str(clampi(int(digits), 1, mini(most, Crafting.MAX_COUNT)))
	if clamped != digits:
		_count_edit.text = clamped
		_count_edit.caret_column = clamped.length()


## Fills and shows the tabs, header or not-learned page, list and panel.
func _update_content() -> void:
	_update_tabs()
	var learned: bool = get_level() > 0
	(get_node(HEADER) as CanvasItem).visible = learned
	(get_node(APPRENTICE) as CanvasItem).visible = not learned
	(get_node(LIST) as CanvasItem).visible = learned
	var recipe: Dictionary = get_selected()
	(get_node(PANEL) as CanvasItem).visible = learned and not recipe.is_empty()
	if not learned:
		_update_apprentice_page()
		return
	_update_header()
	_update_list()
	if not recipe.is_empty():
		_update_panel(recipe)


func _update_tabs() -> void:
	var tabs: Control = get_node(TABS)
	for tab: UiTab in tabs.get_children():
		tab.show_selected(tab.index == profession)


func _update_header() -> void:
	var level: int = get_level()
	var icon: TextureRect = get_node(HEADER_ICON)
	CraftingEntry.place(icon, _layout.get_canvas("Icon/" + Crafting.ICON_NAMES[profession]), icon.position)
	(get_node(HEADER_LEVEL) as UiText).text = LEVEL_TEXT % level
	var progress: float = Crafting.get_progress(level, int(exps.get(Crafting.get_skill(profession), 0)))
	var lt := Vector2(_layout.get_vector("gaugeBar:skill/lt"))
	var rb := Vector2(_layout.get_vector("gaugeBar:skill/rb"))
	_update_gauge(rb.x - lt.x, progress)
	var percent: UiText = get_node(PERCENT)
	percent.text = "%.2f%%" % progress
	percent.position.x = floorf((lt.x + rb.x) / 2.0 - _width(percent.font, percent.text) / 2.0)
	(get_node(MESSAGE) as UiText).text = NEAR_TOOL_TEXT % [
		_npc_name(Crafting.get_station(profession)),
		TOWNS[profession],
	]


## The gauge's fill: 2 px caps around the stretched 1 px middle, [param progress] % of [param width].
func _update_gauge(width: float, progress: float) -> void:
	var gauge: Control = get_node(GAUGE)
	var left: TextureRect = gauge.get_node(^"Left")
	var middle: TextureRect = gauge.get_node(^"Middle")
	var right: TextureRect = gauge.get_node(^"Right")
	var fill: float = ceilf(width * progress / 100.0)
	var caps: float = left.size.x + right.size.x
	gauge.visible = left.texture != null and middle.texture != null and right.texture != null and fill >= caps
	middle.position.x = left.size.x
	middle.size.x = fill - caps
	right.position.x = fill - right.size.x


## The not-learned page over Notice/0: the master standing and SP 6034 under it, centered on the cover.
func _update_apprentice_page() -> void:
	var cover: SpriteData = _layout.get_canvas("Notice/0/0")
	var page: Control = get_node(APPRENTICE)
	if cover == null:
		page.visible = false
		return
	var center: Vector2 = (-Vector2(cover.origin) + cover.texture.get_size() / 2.0).floor()
	var master_npc: NpcData = Assets.npc(MASTERS[profession])
	var stand: SpriteAnimationData = master_npc.get_animation(Npc.STAND_ANIMATION) if master_npc != null else null
	var frame: SpriteData = stand.frames[0] if stand != null and not stand.frames.is_empty() else null
	var feet: Vector2 = Vector2(frame.origin) if frame != null else Vector2.ZERO
	CraftingEntry.place(get_node(MASTER), frame, center + MASTER_FEET - feet)
	var lines: PackedStringArray = (
		APPRENTICE_TEXT
		% [_npc_name(MASTERS[profession]), MASTER_TOWNS[profession], Crafting.PROFESSION_NAMES[profession]]
	).split("\r\n")
	for index: int in APPRENTICE_LINES:
		var line: UiText = page.get_node("Line%d" % index)
		line.text = lines[index] if index < lines.size() else ""
		var left: float = -cover.origin.x + floorf((cover.texture.get_width() - _width(line.font, line.text)) / 2.0)
		line.position = Vector2(left, center.y + APPRENTICE_LINE_PITCH * index)


func _update_list() -> void:
	var list: Control = get_node(LIST)
	var level: int = get_level()
	for row: int in LIST_ROWS:
		var entry: CraftingEntry = list.get_child(row)
		var index: int = _first + row
		if index >= _recipes.size():
			entry.clear(_layout, "empty")
			continue
		var recipe: Dictionary = _recipes[index]
		var locked: bool = int(recipe["skill_level"]) > level
		entry.clear(_layout, "selected" if index == _selected else ("disabled" if locked else "enabled"))
		entry.show_icon(_layout, ItemSlot.get_icon(int(recipe["result"])), _gray, locked, false)
		entry.set_locked(locked)
		entry.item_id = int(recipe["result"])
		# Cut with "..." like the item entries ("Steel Fingerless Gl...", "Arrows for Crossb..." live 2026-10-28).
		var name_line: UiText = entry.get_node(CraftingEntry.NAME)
		var name_x: float = _layout.get_vector("ItemEntry/posName").x
		entry.set_lines(
			_cut(name_line.font, _item_name(int(recipe["result"])), ENTRY_SIZE.x - name_x - 4),
			LEVEL_TEXT % int(recipe["skill_level"]),
		)


func _update_panel(recipe: Dictionary) -> void:
	var result_id: int = int(recipe["result"])
	_update_result_count(int(recipe["result_count"]))
	var icon: SpriteData = ItemSlot.get_icon(result_id)
	var shadow: TextureRect = get_node(RESULT_SHADOW)
	shadow.visible = icon != null and shadow.texture != null
	var icon_rect: TextureRect = get_node(RESULT_ICON)
	icon_rect.visible = icon != null
	if icon != null:
		CraftingEntry.place(
			icon_rect,
			icon,
			Vector2(_layout.get_vector("vector:resultIcon")) + ItemSlot.ICON_BASE - Vector2(icon.origin),
		)
	(get_node(RESULT_TITLE) as UiText).text = _item_name(result_id)
	(get_node(RESULT_EXPLAIN) as UiText).text = CRAFT_TEXT % [int(recipe["result_count"]), _item_name(result_id)]
	(get_node(TOOL_NAME) as UiText).text = _npc_name(Crafting.get_station(profession))
	var count: int = maxi(get_count(), 1)
	var additive: CraftingEntry = get_node(ADDITIVE_ENTRY)
	additive.visible = int(recipe["additive"]) != 0
	if additive.visible:
		_update_item_entry(additive, int(recipe["additive"]), int(recipe["additive_count"]))
	var rows: Array = []
	for ingredient: Array in recipe["ingredients"]:
		rows.append([int(ingredient[0]), int(ingredient[1]) * count])
	if int(recipe["meso"]) > 0:
		rows.append([MESO_ICON_ITEM, int(recipe["meso"]) * count])
	var items: Control = get_node(ITEMS)
	for index: int in ITEM_COLUMNS * ITEM_ROWS:
		var entry: CraftingEntry = items.get_child(index)
		if index >= rows.size():
			entry.clear(_layout, "empty")
		elif int(rows[index][0]) == MESO_ICON_ITEM:
			_update_meso_entry(entry, int(rows[index][1]))
		else:
			_update_item_entry(entry, int(rows[index][0]), int(rows[index][1]))


## The result's count in Basic's ItemNo digits at the icon box's (0, 20), as in the inventory (live: "1" for one).
func _update_result_count(count: int) -> void:
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	var digits: Control = get_node(RESULT_COUNT)
	var text: String = str(count)
	var x: float = 0.0
	for index: int in digits.get_child_count():
		var rect: TextureRect = digits.get_child(index)
		var sprite: SpriteData = (
			basic.get_canvas("ItemNo/" + text[index]) if basic != null and index < text.length() else null
		)
		rect.visible = sprite != null
		if sprite == null:
			continue
		CraftingEntry.place(rect, sprite, Vector2(x, 0) - Vector2(sprite.origin))
		x += sprite.texture.get_width()


## An item entry: gray while short of [param need], the icon, the name (cut with "...") and "have/need".
func _update_item_entry(entry: CraftingEntry, item_id: int, need: int) -> void:
	var have: int = int(count_of.call(item_id))
	entry.clear(_layout, "enabled" if have >= need else "disabled")
	entry.item_id = item_id
	entry.show_icon(_layout, ItemSlot.get_icon(item_id), _gray, have < need)
	var name_x: float = _layout.get_vector("ItemEntry/posName").x
	var name_line: UiText = entry.get_node(CraftingEntry.NAME)
	entry.set_lines(_cut(name_line.font, _item_name(item_id), ENTRY_SIZE.x - name_x - 4), COUNT_TEXT % [have, need])


func _update_meso_entry(entry: CraftingEntry, need: int) -> void:
	entry.clear(_layout, "enabled" if mesos >= need else "disabled")
	entry.show_icon(_layout, _layout.get_canvas("Icon/meso"), _gray)
	entry.set_lines(MESOS_TEXT, COUNT_TEXT % [mesos, need])


func _width(font: Font, text: String) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


## [param text] cut to [param width] with "..." when longer.
func _cut(font: Font, text: String, width: float) -> String:
	return TextFormat.cut_to_width(text, font, FONT_SIZE, width)


static func _item_name(item_id: int) -> String:
	var item: ItemData = Assets.item(item_id)
	return item.item_name if item != null else ""


static func _npc_name(npc_id: int) -> String:
	var npc: NpcData = Assets.npc(npc_id)
	return npc.npc_name if npc != null else ""


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if _get_list_rect().has_point(click.position):
			_scroll.set_range(
				maxi(_recipes.size(), LIST_ROWS),
				LIST_ROWS,
				_first + (1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1),
			)
			_first = _scroll.first
			_update_content()
		accept_event()
		return
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		end_drag()
		if click.pressed:
			if click.position.y < drag_height:
				start_drag(click.position)
			elif not crafting:
				_pick_recipe(click.position)
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null:
		if not drag_to(motion):
			_update_tool_tip(motion.position)
		accept_event()


func _get_list_rect() -> Rect2:
	var lt := Vector2(_layout.get_vector("vector:recipeList_lt"))
	return Rect2(lt, Vector2(_layout.get_vector("vector:recipeList_rb")) - lt)


## A click on tab [param index]: its profession, unless a craft is under way (the strip keeps the shown tab).
func _on_tab_chosen(index: int) -> void:
	if index != profession and not crafting:
		show_profession(index)
	else:
		_update_tabs()


func _pick_recipe(at: Vector2) -> void:
	if get_level() <= 0 or not _get_list_rect().has_point(at):
		return
	var row: int = int((at.y - _get_list_rect().position.y) / ENTRY_PITCH)
	if at.y - _get_list_rect().position.y - ENTRY_PITCH * row >= ENTRY_SIZE.y:
		return
	var index: int = _first + row
	if index < _recipes.size() and index != _selected:
		_selected = index
		_count_edit.text = "1"
		_additive.button_pressed = false
		refresh()


## The header gauge's level-up tooltip (levels 1-7) and a locked recipe's.
func _update_tool_tip(at: Vector2) -> void:
	var text: String = ""
	var level: int = get_level()
	var lt := Vector2(_layout.get_vector("gaugeBar:skill/lt"))
	var rb := Vector2(_layout.get_vector("gaugeBar:skill/rb"))
	if level >= 1 and level < Crafting.MAX_LEVEL and Rect2(lt, rb - lt).has_point(at):
		text = LEVEL_UP_TIP % [Crafting.PROFESSION_NAMES[profession], Crafting.get_required_level(level + 1)]
	elif level >= 1 and _get_list_rect().has_point(at):
		var row: int = int((at.y - _get_list_rect().position.y) / ENTRY_PITCH)
		var index: int = _first + row
		if index < _recipes.size() and int(_recipes[index]["skill_level"]) > level:
			text = LOCKED_TIP % [Crafting.PROFESSION_NAMES[profession], int(_recipes[index]["skill_level"])]
	_tool_tip.visible = not text.is_empty()
	if _tool_tip.visible:
		_tool_tip.show_lines(PackedStringArray([text]), get_global_mouse_position())
	_update_item_tip(text.is_empty(), get_global_mouse_position())


## The item tooltip of the entry under the mouse: the recipe list's, the catalyst's and the required items' (not the
## blue result bar; the user, live 2026-10-29) at [param mouse] (global). [param allowed] false: another tooltip shows.
func _update_item_tip(allowed: bool, mouse: Vector2) -> void:
	var key: String = ""
	var entry: Array = []
	if allowed:
		for shown: CraftingEntry in find_children("*", "CraftingEntry", true, false):
			if shown.item_id != 0 and shown.is_visible_in_tree() and shown.get_global_rect().has_point(mouse):
				key = "%s/%d" % [shown.get_path(), shown.item_id]
				entry = [shown.item_id, 1]
				break
	_item_tip_key = ItemToolTip.update_hover(tool_tip_layer, _item_tips, _item_tip_key, key, entry, { }, stats, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_PREDELETE:
		for tip: ItemToolTip in _item_tips:
			if is_instance_valid(tip):
				tip.queue_free()
		_item_tips.clear()
		_item_tip_key = ""
