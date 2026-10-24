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
## additive too) are drawn disabled: grayscale at a low alpha (the client copies the icon at alpha 100 / 255 through
## Gr2D; out ≈ 0.68 × box + 0.32 × luma, L); the meso entry and the result's icon never are. The panel: the result's icon at (218, 132), its name (Arial 12 bold
## white) at (268, 131) and "Craft %d %s" at (268, 150), the result's count in the inventory's digits over its icon; the tool's name at (207, 210) (#24476B); the additive's
## check box and entry at (371, 197) (its name cut with "...", "have/need"); the required items in 2 × 3 entries
## from (205, 260), 161 px across and 38 down, gray (disabled art) while short, "have/need × count" in black, and the
## meso entry ("mesos", "%d/%d"). The count box (358, 380) with − / +, CRAFT (CANCEL while crafting) and CRAFT ALL.
## Basic's BtClose at (526, 6) (measured from the live screenshot) and Esc close it; it drags by its top 20 px
## (assumed).
class_name CraftingWindow
extends Control

signal craft_requested(profession: int, key: int, additive: bool, count: int)
signal cancel_requested
signal close_requested

const UI_NAME: String = "Crafting"
const FONT_SIZE: int = 12
## The result's name (Arial 14 bold; the header level is Arial 12 bold antialiased: measured on the live screenshot).
const TITLE_SIZE: int = 14
const TEXT_COLOR := Color8(0x24, 0x47, 0x6B)
const TAB_WIDTH: float = 88.0
const ENTRY_SIZE := Vector2(160, 35)
const ENTRY_PITCH: float = 39.0
const LIST_ROWS: int = 7
const LOCK_AT := Vector2(3, 3)
## The master's feet against the cover's middle on the not-learned page (measured).
const MASTER_FEET := Vector2.ZERO
const APPRENTICE_LINE_PITCH: float = 15.0
## The additive box's art against check:additive's lt (measured on the live screenshot).
const CHECK_OFFSET := Vector2(2, 1)
## The result's count sits 2 px left of and 4 px lower than the inventory's, under the icon (measured).
const RESULT_COUNT_OFFSET := Vector2(-2, 4)
const DISABLED_SHADER: String = "shader_type canvas_item;
void fragment() {
	vec4 color = texture(TEXTURE, UV);
	float luma = dot(color.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(luma), color.a * 0.32);
}
"
const ITEM_PITCH := Vector2(161, 38)
const ITEM_COLUMNS: int = 2
const ITEM_ROWS: int = 3
const CLOSE_AT := Vector2(526, 6)
## The count box's text against edit:count's lt (measured: the digit's top 3 px below lt, its left 1 px in).
const COUNT_TEXT_OFFSET := Vector2(0, -8)
## The icon shadow is lighter here than in the inventory (fitted to the live screenshot: about 0.57 of its alpha, L).
const SHADOW_TINT := Color(1, 1, 1, 0.57)
const DRAG_HEIGHT: float = 20.0
const LEVEL_TEXT: String = "LEVEL %d"
const CRAFT_TEXT: String = "Craft %d %s"
const MESOS_TEXT: String = "mesos"
const COUNT_TEXT: String = "%d/%d"
const ELLIPSIS: String = "..."
const LEVEL_UP_TIP: String = "To level up %s further, your character must be level %d or higher."
const LOCKED_TIP: String = "%s Level %d or higher is required to craft."
## SP 6035 / 6034 and the per-profession table behind them (ui-windows.md 84: the towns, the master and the
## master's map).
const NEAR_TOOL_TEXT: String = "You can craft them near the %s in %s."
const APPRENTICE_TEXT: String = "%s in %s is looking for an apprentice to teach %s.\r\nIt seems you'll need to be at least level 10 to become his apprentice."
const TOWNS: Array[String] = ["Perion", "Kerning City and Perion", "Ellinia", "Henesys and Ellinia",
	"Henesys and Kerning City", "Ellinia and Sleepywood"]
const MASTERS: Array[int] = [504, 503, 303, 208, 401, 602]
const MASTER_TOWNS: Array[String] = ["Perion", "Perion", "Ellinia", "Henesys", "Kerning City", "Sleepywood"]
const MESO_ICON_ITEM: int = 9000001

## The profession shown, the character's profession levels and EXP (skill id → value), the held count of an item
## id, the character's mesos and whether a craft is running (set by [CraftingClient]).
var profession: int = 0
var levels: Dictionary = {}
var exps: Dictionary = {}
var count_of: Callable = func(_item_id: int) -> int: return 0
var mesos: int = 0
var crafting: bool = false
var _layout: UiLayoutData
var _layer: Control
var _recipes: Array[Dictionary] = []
var _selected: int = 0
var _first: int = 0
var _scroll: UiScrollBar
var _additive: TextureButton
var _count_edit: LineEdit
var _buttons: Dictionary[String, TextureButton] = {}
var _covers: Array[TextureRect] = []
var _tool_tip: MinimapToolTip
## The disabled icons ([item id, position]) and locks of the last draw, drawn by their own layers above.
var _gray_layer: Control
var _top_layer: Control
var _gray_icons: Array = []
var _locks: Array[Vector2] = []
var _grab: Variant = null


static func create(start_profession: int) -> CraftingWindow:
	var window := CraftingWindow.new()
	window.profession = start_profession
	return window


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, "backgrnd")
	add_child(background)
	size = background.size
	_layer = Control.new()
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.draw.connect(_draw_window)
	_scroll = UiScrollBar.new()
	_scroll.pieces = str(_layout.get_value("scroll:recipeScroll/path", "UI/Basic.img/VScr4")).get_file()
	_scroll.position = Vector2(_layout.get_vector("scroll:recipeScroll/lt"))
	_scroll.size = Vector2(15, int(_layout.get_value("scroll:recipeScroll/length", 269)))
	_scroll.scrolled.connect(func(first: int) -> void:
		_first = first
		_layer.queue_redraw())
	add_child(_scroll)
	_additive = TextureButton.new()
	_additive.toggle_mode = true
	_additive.position = Vector2(_layout.get_vector("check:additive/lt")) + CHECK_OFFSET
	for state: Array in [["unchecked", &"texture_normal"], ["checked", &"texture_pressed"],
			["unchecked_disabled", &"texture_disabled"]]:
		var canvas: SpriteData = _layout.get_canvas("check:additive/" + str(state[0]))
		if canvas != null:
			_additive.set(state[1], canvas.texture)
	_additive.toggled.connect(func(_on: bool) -> void: refresh())
	add_child(_additive)
	for button_name: String in ["craft", "cancel", "craftAll", "plus", "minus"]:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, "button:" + button_name)
		button.name = button_name
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
		add_child(button)
		_buttons[button_name] = button
	_count_edit = RoomChatLog.make_input(4)
	_count_edit.name = "Count"
	var lt := Vector2(_layout.get_vector("edit:count/lt"))
	_count_edit.position = lt + COUNT_TEXT_OFFSET
	_count_edit.size = Vector2(_layout.get_vector("edit:count/rb")) - lt
	_count_edit.text = "1"
	_count_edit.text_changed.connect(_on_count_typed)
	add_child(_count_edit)
	for notice: String in ["Notice/0/0", "Notice/1/0"]:
		var cover: TextureRect = UiSceneBuilder.make_canvas(_layout, notice)
		var canvas: SpriteData = _layout.get_canvas(notice)
		cover.position = -Vector2(canvas.origin) if canvas != null else Vector2.ZERO
		cover.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(cover)
		_covers.append(cover)
	# The texts and entries draw over the covers (the not-learned message shows over them).
	add_child(_layer)
	_gray_layer = Control.new()
	_gray_layer.size = size
	_gray_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = DISABLED_SHADER
	var gray_material := ShaderMaterial.new()
	gray_material.shader = shader
	_gray_layer.material = gray_material
	_gray_layer.draw.connect(func() -> void:
		var item_layout: UiLayoutData = Assets.ui_layout("Item")
		var shadow: SpriteData = item_layout.get_canvas("canvas:shadow") if item_layout != null else null
		for entry: Array in _gray_icons:
			var icon: SpriteData = ItemSlot.get_icon(int(entry[0]))
			if shadow != null and bool(entry[2]):
				_gray_layer.draw_texture(shadow.texture, entry[1] + ItemSlot.SHADOW_OFFSET)
			if icon != null:
				_gray_layer.draw_texture(icon.texture, entry[1] + ItemSlot.ICON_BASE - Vector2(icon.origin)))
	add_child(_gray_layer)
	_top_layer = Control.new()
	_top_layer.size = size
	_top_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_layer.draw.connect(func() -> void:
		var lock: SpriteData = _layout.get_canvas("Icon/unlock")
		if lock != null:
			for at: Vector2 in _locks:
				_top_layer.draw_texture(lock.texture, at))
	add_child(_top_layer)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, "BtClose")
		close.name = "BtClose"
		close.position = CLOSE_AT
		Hud.add_button_sounds(close)
		close.pressed.connect(func() -> void: close_requested.emit())
		add_child(close)
	_tool_tip = MinimapToolTip.new()
	_tool_tip.visible = false
	add_child(_tool_tip)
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
	return _recipes[_selected] if _selected < _recipes.size() else {}


func get_count() -> int:
	return int(_count_edit.text) if _count_edit.text.is_valid_int() else 0


## Shows [param left] in the count box while crafting (the items still to make).
func set_count(left: int) -> void:
	_count_edit.text = str(left)


func refresh() -> void:
	if _layer == null:
		return
	var learned: bool = get_level() > 0
	# Only Notice/0 shows on the not-learned page (live); Notice/1's use isn't known.
	_covers[0].visible = not learned
	_covers[1].visible = false
	_scroll.set_range(maxi(_recipes.size(), LIST_ROWS), LIST_ROWS, _first)
	var recipe: Dictionary = get_selected()
	var has_additive: bool = not recipe.is_empty() and int(recipe["additive"]) != 0
	_additive.disabled = not has_additive or crafting
	if not has_additive:
		_additive.button_pressed = false
	var most: int = Crafting.get_max_count(recipe, count_of, mesos, _additive.button_pressed) \
			if not recipe.is_empty() else 0
	var can_craft: bool = learned and not recipe.is_empty() and get_level() >= int(recipe["skill_level"]) and most >= 1
	_buttons["craft"].visible = not crafting
	_buttons["cancel"].visible = crafting
	_buttons["craft"].disabled = not can_craft
	_buttons["craftAll"].disabled = not can_craft or crafting
	_buttons["plus"].disabled = crafting
	_buttons["minus"].disabled = crafting
	_count_edit.editable = not crafting
	_layer.queue_redraw()


## The shown profession's level (0 while not learned).
func get_level() -> int:
	return int(levels.get(Crafting.get_skill(profession), 0))


func _on_button(button_name: String) -> void:
	var recipe: Dictionary = get_selected()
	match button_name:
		"plus", "minus":
			var most: int = maxi(Crafting.get_max_count(recipe, count_of, mesos, _additive.button_pressed), 1) \
					if not recipe.is_empty() else 1
			var step: int = 1 if button_name == "plus" else -1
			_count_edit.text = str(clampi(get_count() + step, 1, mini(most, Crafting.MAX_COUNT)))
		"craft":
			if not recipe.is_empty():
				craft_requested.emit(profession, int(recipe["key"]), _additive.button_pressed, maxi(get_count(), 1))
		"craftAll":
			if not recipe.is_empty():
				craft_requested.emit(profession, int(recipe["key"]), _additive.button_pressed, -1)
		"cancel":
			cancel_requested.emit()


## Keeps the count box to digits within 1 … the most craftable (an empty box stays empty while typing).
func _on_count_typed(typed: String) -> void:
	var digits: String = ""
	for character: String in typed:
		if character >= "0" and character <= "9":
			digits += character
	if digits.is_empty():
		if typed != digits:
			_count_edit.text = ""
		return
	var recipe: Dictionary = get_selected()
	var most: int = maxi(Crafting.get_max_count(recipe, count_of, mesos, _additive.button_pressed), 1) \
			if not recipe.is_empty() else 1
	var clamped: String = str(clampi(int(digits), 1, mini(most, Crafting.MAX_COUNT)))
	if clamped != typed:
		_count_edit.text = clamped
		_count_edit.caret_column = clamped.length()


func _draw_window() -> void:
	_gray_icons = []
	_locks = []
	_gray_layer.queue_redraw.call_deferred()
	_top_layer.queue_redraw.call_deferred()
	var font: Font = Assets.ui_font(FONT_SIZE)
	var title: Font = Assets.ui_font(TITLE_SIZE, true)
	if font == null:
		return
	_draw_tabs()
	_draw_header(font)
	if get_level() <= 0:
		return
	_draw_list(font)
	var recipe: Dictionary = get_selected()
	if not recipe.is_empty():
		_draw_panel(font, title if title != null else font, recipe)


func _draw_tabs() -> void:
	var lt := Vector2(_layout.get_vector("tab:category/lt"))
	for index: int in Crafting.PROFESSION_NAMES.size():
		var state: String = "selected" if index == profession else "normal"
		var canvas: SpriteData = _layout.get_canvas("tab:category/%s/%d" % [state, index])
		if canvas != null:
			var height: float = canvas.texture.get_height()
			_layer.draw_texture(canvas.texture, lt + Vector2(TAB_WIDTH * index, 21.0 - height))


func _draw_header(font: Font) -> void:
	var level: int = get_level()
	if level <= 0:
		_draw_apprentice_page(font)
		return
	var icon: SpriteData = _layout.get_canvas("Icon/" + Crafting.ICON_NAMES[profession])
	if icon != null:
		_layer.draw_texture(icon.texture, Vector2(_layout.get_vector("vector:categoryIcon")))
	var bold: Font = Assets.ui_font(FONT_SIZE, true, "arial", true)
	_text(bold if bold != null else font, LEVEL_TEXT % level, Vector2(_layout.get_vector("vector:skillLevel")),
			TEXT_COLOR)
	var progress: float = Crafting.get_progress(level, int(exps.get(Crafting.get_skill(profession), 0))) \
			if level > 0 else 0.0
	var lt := Vector2(_layout.get_vector("gaugeBar:skill/lt"))
	var rb := Vector2(_layout.get_vector("gaugeBar:skill/rb"))
	_draw_gauge(lt, rb, progress)
	var percent: String = "%.2f%%" % progress
	_text(font, percent, Vector2(floorf((lt.x + rb.x) / 2.0 - _width(font, percent) / 2.0), lt.y), Color.BLACK)
	_draw_message(font, NEAR_TOOL_TEXT % [_npc_name(Crafting.get_station(profession)), TOWNS[profession]])


## The not-learned page over Notice/0: the master standing and SP 6034 under it, centered on the cover.
func _draw_apprentice_page(font: Font) -> void:
	var cover: SpriteData = _layout.get_canvas("Notice/0/0")
	if cover == null:
		return
	var center: Vector2 = (-Vector2(cover.origin) + cover.texture.get_size() / 2.0).floor()
	var master: NpcData = Assets.npc(MASTERS[profession])
	var stand: SpriteAnimationData = master.get_animation(Npc.STAND_ANIMATION) if master != null else null
	if stand != null and not stand.frames.is_empty():
		var frame: SpriteData = stand.frames[0]
		_layer.draw_texture(frame.texture, center + MASTER_FEET - Vector2(frame.origin))
	var at: Vector2 = center
	for line: String in (APPRENTICE_TEXT % [_npc_name(MASTERS[profession]), MASTER_TOWNS[profession],
			Crafting.PROFESSION_NAMES[profession]]).split("
"):
		var left: float = -cover.origin.x + floorf((cover.texture.get_width() - _width(font, line)) / 2.0)
		_text(font, line, Vector2(left, at.y), Color.BLACK)
		at.y += APPRENTICE_LINE_PITCH


func _draw_message(font: Font, message: String) -> void:
	var at := Vector2(_layout.get_vector("vector:categoryMsg"))
	for line: String in message.split("\r\n"):
		_text(font, line, at, TEXT_COLOR)
		at.y += 16.0


## The gauge's fill: 2 px caps around the stretched 1 px middle, [param progress] % of the width.
func _draw_gauge(lt: Vector2, rb: Vector2, progress: float) -> void:
	var fill: float = ceilf((rb.x - lt.x) * progress / 100.0)
	var left: SpriteData = _layout.get_canvas("gaugeBar:skill/0")
	var middle: SpriteData = _layout.get_canvas("gaugeBar:skill/1")
	var right: SpriteData = _layout.get_canvas("gaugeBar:skill/2")
	if left == null or middle == null or right == null:
		return
	var caps: float = left.texture.get_width() + right.texture.get_width()
	if fill < caps:
		return
	_layer.draw_texture(left.texture, lt)
	_layer.draw_texture_rect(middle.texture, Rect2(lt + Vector2(left.texture.get_width(), 0),
			Vector2(fill - caps, middle.texture.get_height())), false)
	_layer.draw_texture(right.texture, lt + Vector2(fill - right.texture.get_width(), 0))


func _draw_list(font: Font) -> void:
	var lt := Vector2(_layout.get_vector("vector:recipeList_lt"))
	var level: int = get_level()
	for row: int in LIST_ROWS:
		var index: int = _first + row
		var at: Vector2 = lt + Vector2(0, ENTRY_PITCH * row)
		if index >= _recipes.size():
			_draw_entry_art("empty", at)
			continue
		var recipe: Dictionary = _recipes[index]
		var locked: bool = int(recipe["skill_level"]) > level
		_draw_entry_art("selected" if index == _selected else ("disabled" if locked else "enabled"), at)
		_draw_item_icon(int(recipe["result"]), at + Vector2(_layout.get_vector("ItemEntry/posIcon")), locked, false)
		if locked:
			_locks.append(at + LOCK_AT)
		_text(font, _item_name(int(recipe["result"])), at + Vector2(_layout.get_vector("ItemEntry/posName")),
				Color.BLACK)
		_text(font, LEVEL_TEXT % int(recipe["skill_level"]), at + Vector2(_layout.get_vector("ItemEntry/posValue")),
				Color.BLACK)


func _draw_panel(font: Font, title: Font, recipe: Dictionary) -> void:
	var result_id: int = int(recipe["result"])
	var result_at := Vector2(_layout.get_vector("vector:resultIcon"))
	_draw_count(result_at + RESULT_COUNT_OFFSET, int(recipe["result_count"]))
	_draw_item_icon(result_id, result_at)
	_text(title, _item_name(result_id), Vector2(_layout.get_vector("vector:resultTitle")), Color.WHITE, TITLE_SIZE)
	_text(font, CRAFT_TEXT % [int(recipe["result_count"]), _item_name(result_id)],
			Vector2(_layout.get_vector("vector:resultExplain")), Color.WHITE)
	_text(font, _npc_name(Crafting.get_station(profession)), Vector2(_layout.get_vector("vector:npcName")), TEXT_COLOR)
	var count: int = maxi(get_count(), 1)
	if int(recipe["additive"]) != 0:
		var additive_at := Vector2(_layout.get_vector("vector:additiveIcon"))
		_draw_item_entry(font, additive_at, int(recipe["additive"]), int(recipe["additive_count"]))
	var lt := Vector2(_layout.get_vector("vector:requireItemList_lt"))
	var rows: Array = []
	for ingredient: Array in recipe["ingredients"]:
		rows.append([int(ingredient[0]), int(ingredient[1]) * count])
	if int(recipe["meso"]) > 0:
		rows.append([MESO_ICON_ITEM, int(recipe["meso"]) * count])
	for index: int in ITEM_COLUMNS * ITEM_ROWS:
		@warning_ignore("integer_division")
		var at: Vector2 = lt + Vector2(ITEM_PITCH.x * (index % ITEM_COLUMNS), ITEM_PITCH.y * (index / ITEM_COLUMNS))
		if index >= rows.size():
			_draw_entry_art("empty", at)
		elif int(rows[index][0]) == MESO_ICON_ITEM:
			_draw_meso_entry(font, at, int(rows[index][1]))
		else:
			_draw_item_entry(font, at, int(rows[index][0]), int(rows[index][1]))


## An item entry: gray while short of [param need], the icon, the name (cut with "...") and "have/need".
func _draw_item_entry(font: Font, at: Vector2, item_id: int, need: int) -> void:
	var have: int = int(count_of.call(item_id))
	_draw_entry_art("enabled" if have >= need else "disabled", at)
	_draw_item_icon(item_id, at + Vector2(_layout.get_vector("ItemEntry/posIcon")), have < need)
	var name_at: Vector2 = at + Vector2(_layout.get_vector("ItemEntry/posName"))
	_text(font, _cut(font, _item_name(item_id), ENTRY_SIZE.x - name_at.x + at.x - 4), name_at, Color.BLACK)
	_text(font, COUNT_TEXT % [have, need], at + Vector2(_layout.get_vector("ItemEntry/posValue")), Color.BLACK)


func _draw_meso_entry(font: Font, at: Vector2, need: int) -> void:
	_draw_entry_art("enabled" if mesos >= need else "disabled", at)
	var icon: SpriteData = _layout.get_canvas("Icon/meso")
	if icon != null:
		_draw_shadow(at + Vector2(_layout.get_vector("ItemEntry/posIcon")))
		_layer.draw_texture(icon.texture, at + Vector2(_layout.get_vector("ItemEntry/posIcon")) + ItemSlot.ICON_BASE
				- Vector2(icon.origin))
	_text(font, MESOS_TEXT, at + Vector2(_layout.get_vector("ItemEntry/posName")), Color.BLACK)
	_text(font, COUNT_TEXT % [mesos, need], at + Vector2(_layout.get_vector("ItemEntry/posValue")), Color.BLACK)


func _draw_entry_art(state: String, at: Vector2) -> void:
	var art: SpriteData = _layout.get_canvas("ItemEntry/" + state)
	if art != null:
		_layer.draw_texture(art.texture, at)


## An item's icon in a 32 × 32 box at [param at] over the item shadow (every item here, the meso coin too: live).
## [param disabled] draws it grayed; [param faded_shadow] fades its shadow with it (the required items do; a locked
## recipe's shadow stays: live).
func _draw_item_icon(item_id: int, at: Vector2, disabled: bool = false, faded_shadow: bool = true) -> void:
	var icon: SpriteData = ItemSlot.get_icon(item_id)
	if icon == null:
		return
	if disabled:
		if not faded_shadow:
			_draw_shadow(at)
		_gray_icons.append([item_id, at, faded_shadow])
		return
	_draw_shadow(at)
	_layer.draw_texture(icon.texture, at + ItemSlot.ICON_BASE - Vector2(icon.origin))


## The result's count in Basic's ItemNo digits at the icon box's (0, 20), as in the inventory (live: "1" for one).
func _draw_count(at: Vector2, count: int) -> void:
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if basic == null:
		return
	var x: float = at.x + ItemSlot.COUNT_OFFSET.x
	for digit: String in str(count):
		var sprite: SpriteData = basic.get_canvas("ItemNo/" + digit)
		if sprite == null:
			continue
		_layer.draw_texture(sprite.texture, Vector2(x, at.y + ItemSlot.COUNT_OFFSET.y) - Vector2(sprite.origin))
		x += sprite.texture.get_width()


func _draw_shadow(at: Vector2) -> void:
	var item_layout: UiLayoutData = Assets.ui_layout("Item")
	var shadow: SpriteData = item_layout.get_canvas("canvas:shadow") if item_layout != null else null
	if shadow != null:
		_layer.draw_texture(shadow.texture, at + ItemSlot.SHADOW_OFFSET, SHADOW_TINT)


func _text(font: Font, text: String, at: Vector2, color: Color, font_size: int = FONT_SIZE) -> void:
	_layer.draw_string(font, at + Vector2(0, font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, color)


func _width(font: Font, text: String) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


## [param text] cut to [param width] with "..." when longer.
func _cut(font: Font, text: String, width: float) -> String:
	if _width(font, text) <= width:
		return text
	var shown: String = text
	while shown.length() > 1 and _width(font, shown + ELLIPSIS) > width:
		shown = shown.left(-1)
	return shown + ELLIPSIS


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
			_scroll.set_range(maxi(_recipes.size(), LIST_ROWS), LIST_ROWS,
					_first + (1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
			_first = _scroll.first
			_layer.queue_redraw()
		accept_event()
		return
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if click.pressed:
			if click.position.y < DRAG_HEIGHT:
				_grab = click.position
			elif not _pick_tab(click.position) and not crafting:
				_pick_recipe(click.position)
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _grab != null:
			position = WindowPlacement.drag(self, motion, _grab)
		else:
			_update_tool_tip(motion.position)
		accept_event()


func _get_list_rect() -> Rect2:
	var lt := Vector2(_layout.get_vector("vector:recipeList_lt"))
	return Rect2(lt, Vector2(_layout.get_vector("vector:recipeList_rb")) - lt)


func _pick_tab(at: Vector2) -> bool:
	var lt := Vector2(_layout.get_vector("tab:category/lt"))
	var rb := Vector2(_layout.get_vector("tab:category/rb"))
	if not Rect2(lt, rb - lt).has_point(at):
		return false
	var index: int = int((at.x - lt.x) / TAB_WIDTH)
	if index != profession and not crafting and index < Crafting.PROFESSION_NAMES.size():
		show_profession(index)
	return true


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
