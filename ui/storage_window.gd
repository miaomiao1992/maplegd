## The storage window (decomp/spec/ui-drawing.md "Storage", npcs.md "Storage"; UI/Storage.img/Trunk), on its scene
## (res://ui/<client>/Storage.tscn): the image's background and buttons (Get, Put, Sort, Exit, the meso out / in
## buttons), plus the NPC at "npc_cb", the character at "avatar_cb" and the two scroll bars ([method build_extras]).
## The script draws the rest: the stored items on the left (one list, every type in tab order) and the chosen
## inventory tab on the right (Equip, Use, Set-up, Etc), each a 5 × 6 grid of 32 px slots every (36, 34) from
## "gridGet_lt" / "gridPut_lt", the icon at (x, y + 32), the count in ItemNo digits at (x, y + 20), a selected slot
## filled #BBCCDD, storage slots past the storage's size covered by "disabled"; the stored and carried mesos in
## Tahoma 11 black ending at "trunkMeso" / "myMeso". Get asks for a count (SP 1222) for stacks, then SP 1216 (or
## SP 1217 with a get fee); Put asks for a count (SP 1221), then SP 1220 with the fee (SP 1218 without); the meso
## buttons ask for an amount. One request at a time, until the server's result.
## Double-clicking the selected slot gets / puts it; the wheel scrolls the grid under the cursor; the window drags
## by y < 85 (ui-drawing.md "Storage behavior"). Missing: the trade-block marks.
class_name StorageWindow
extends MapleWindow

signal get_requested(tab: int, index: int, quantity: int)
signal put_requested(tab: int, slot: int, item_id: int, quantity: int)
signal sort_requested
signal mesos_requested(amount: int)
signal close_requested
signal notice_wanted(text: String)
signal confirm_wanted(text: String, on_yes: Callable)
signal number_wanted(prompt: String, default: int, low: int, high: int, on_value: Callable, digits: int)

const UI_NAME: String = "Storage"
const ROOT: String = "Trunk"
const COLUMNS: int = 5
const ROWS: int = 6
const SLOT_PITCH := Vector2(36, 34)
const SLOT_SIZE := Vector2(32, 32)
const SELECTED_FILL := Color8(0xBB, 0xCC, 0xDD)
const SCROLL_LENGTH: int = 203
const SCROLL_PIECES: String = "VScr4"
const PUT_TABS: Array[ItemData.Tab] = [ItemData.Tab.EQUIP, ItemData.Tab.USE, ItemData.Tab.SETUP, ItemData.Tab.ETC]
## The stored types, in the order the get grid lists them.
const STORED_TABS: Array[int] = [
	ItemData.Tab.EQUIP,
	ItemData.Tab.USE,
	ItemData.Tab.SETUP,
	ItemData.Tab.ETC,
	ItemData.Tab.CASH,
]
const TAB_SIZE := Vector2(33, 19)
const MESO_FONT_SIZE: int = 11
const GET_COUNT: String = "How many do you want to take out?"
const GET_CONFIRM: String = "Are you sure you want to \r\nrecover the item(s) from storage?"
const GET_FEE_CONFIRM: String = "Recovering the items will cost %d mesos.\r\nAre you sure you want to recover this?"
const PUT_COUNT: String = "How many will you store?"
const PUT_CONFIRM: String = "Are you sure you want to store the item(s)?"
const PUT_FEE_CONFIRM: String = "It costs %d mesos to store the item(s). Are you sure you want to store the items(s)?"
## A citizen of the keeper's town (SP 1219).
const PUT_DISCOUNT_CONFIRM: String = (
	"It costs %d mesos (%d%% Citizen Rank Discount applied) to store the item(s). Are you sure you want to "
	+ "store the item(s)?"
)
const UNSTORABLE: String = "You cannot store this item."
const MESOS_OUT: String = "How many do you want to take out?"
const MESOS_IN: String = "How many do you want to store?"
## Result messages by code (npcs.md "Storage" 10).
const RESULT_TEXTS: Dictionary[int, String] = {
	10: "Inventory is full, so you can't take out more items.",
	11: "You don't have enough Mesos.",
	12: "Item could not be retrieved\r\nbecause there was an item that\r\ncould only be acquired once.",
	16: "Not enough mesos (%d) to store the item.",
	17: "Storage is full, so you can't store more items.",
	21: "You have exceeded the Meso limit.",
	22: "You cannot store any more Mesos.",
}
const UNKNOWN_ERROR: String = "An unknown error prevented\r\nthe trade from completing."
const CONTENT_CODES: Array[int] = [9, 13, 15, 19, 24]
## The most mesos a character or a storage holds.
const MESO_CAP: int = 499_999_999_999
const DRAG_HEIGHT: float = 85.0

@export var layout: UiLayoutData
## The keeper (its "trunkPut" / "trunkGet" fees) and the storage: slot count, mesos, tab → stored entries.
var npc_id: int = 0
## The character's citizenship record (quest-ex 510000), for the keeper's citizen discount.
var citizenship: String = ""
var slots: int = 0
var stored_mesos: int = 0
var stored: Dictionary = { }
## The character's inventory (tab → slot → entry), stats (mesos) and look, read live.
var inventory: Dictionary[int, Dictionary]
var stats: CharacterStats
var avatar_parts: Array[AvatarPartData] = []
var tool_tip_layer: Control

var _put_tab: int = 0
var _get_selected: int = -1
var _put_selected: int = -1
var _pending: bool = false
## The overlay the script draws on: above the image's pieces, below the buttons and scroll bars.
var _canvas := Control.new()
var _tool_tips: Array[ItemToolTip] = []
var _tool_tip_key: String = ""
## Double-clicks (CW's 500 ms, same row).
var _clicks := DoubleClick.new()

var _repaint_queued: bool = false


func _init() -> void:
	drag_height = DRAG_HEIGHT


## Makes the layer's nodes again at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_add_content.call_deferred()


static func create() -> StorageWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as StorageWindow
	if window != null:
		return window
	window = StorageWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the scroll bars, the Get pane's tab ("GetTab", always selected) and the Put pane's tab strip ("PutTabs/Tab0"
## .."Tab3"); the image's tabs and marks are hidden, drawn by the script.
func build_extras() -> void:
	var group: Node = get_node_or_null(ROOT)
	for child: Node in group.get_children() if group != null else []:
		var piece: String = String(child.name)
		if piece.begins_with("tab_") or piece in ["disabled", "tradeBlock"]:
			(child as CanvasItem).visible = false
	var background: SpriteData = layout.get_canvas(ROOT + "/backgrnd")
	if background != null:
		size = background.texture.get_size()
	for bar: Array in [["GetScroll", "vector:scrollBarGet_lt"], ["PutScroll", "vector:scrollBarPut_lt"]]:
		var scroll_bar := UiScrollBar.new()
		scroll_bar.name = bar[0]
		scroll_bar.pieces = SCROLL_PIECES
		scroll_bar.position = Vector2(layout.get_vector("%s/%s" % [ROOT, bar[1]]))
		scroll_bar.size = Vector2(15, SCROLL_LENGTH)
		add_child(scroll_bar)
	var get_tab: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "/tab:get/selected/0")
	get_tab.name = "GetTab"
	get_tab.position = _get_tab_at("get", 0, true)
	add_child(get_tab)
	var strip := Control.new()
	strip.name = "PutTabs"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	for index: int in PUT_TABS.size():
		# The click area is the selected look's.
		var tab := UiTab.new()
		tab.name = "Tab%d" % index
		tab.index = index
		tab.position = _get_tab_at("put", index, true)
		tab.size = TAB_SIZE
		for selected: bool in [false, true]:
			var look: TextureRect = UiSceneBuilder.make_canvas(
				layout,
				"%s/tab:put/%s/%d" % [ROOT, "selected" if selected else "normal", index],
			)
			look.name = "Selected" if selected else "Normal"
			look.position = _get_tab_at("put", index, selected) - tab.position
			tab.add_child(look)
		strip.add_child(tab)
	UiTab.group(strip.get_children())


func _ready() -> void:
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.name = "Content"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.size = size
	add_child(_canvas)
	var image: Node = get_node_or_null(ROOT)
	move_child(_canvas, image.get_index() + 1 if image != null else 0)
	var buttons: Dictionary = {
		"button_get": _get_item,
		"button_put": _put_item,
		"button_sort": _sort,
		"button_exit": close_requested.emit,
		"button_outCoin": _withdraw_mesos,
		"button_InCoin": _deposit_mesos,
	}
	for button: String in buttons:
		var node := get_node_or_null("%s/%s" % [ROOT, button]) as TextureButton
		if node != null:
			node.pressed.connect(buttons[button])
	for bar: StringName in [&"GetScroll", &"PutScroll"]:
		(get_node(NodePath(bar)) as UiScrollBar).scrolled.connect(
			func(_first: int) -> void:
				_queue_repaint(),
		)
	for tab: UiTab in get_node(^"PutTabs").get_children():
		tab.chosen.connect(_on_put_tab_chosen)
	UiTab.pass_other_input(self)
	# The NPC faces right at "npc_cb", the character left at "avatar_cb" (ui-drawing.md "Storage behavior").
	ShopWindow.add_figures(
		self,
		npc_id,
		&"stand",
		Vector2(layout.get_vector(ROOT + "/vector:npc_cb")),
		avatar_parts,
		Vector2(layout.get_vector(ROOT + "/vector:avatar_cb")),
	)
	refresh()


## Takes the storage contents of a result.
func set_contents(message: Dictionary) -> void:
	npc_id = int(message.get("npc_id", npc_id))
	slots = int(message.get("slots", slots))
	stored_mesos = int(message.get("mesos", stored_mesos))
	stored = message.get("items", stored)
	refresh()


## Shows the storage, the chosen tab and the mesos again.
func refresh() -> void:
	if not is_node_ready():
		return
	var get_scroll: UiScrollBar = get_node(^"GetScroll")
	@warning_ignore("integer_division")
	var get_rows: int = (maxi(slots, _get_stored_list().size()) + COLUMNS - 1) / COLUMNS
	get_scroll.set_range(get_rows, ROWS, mini(get_scroll.first, maxi(get_rows - ROWS, 0)))
	var put_scroll: UiScrollBar = get_node(^"PutScroll")
	@warning_ignore("integer_division")
	var put_rows: int = (ItemWindow.get_slot_count(PUT_TABS[_put_tab]) + COLUMNS - 1) / COLUMNS
	put_scroll.set_range(put_rows, ROWS, put_scroll.first)
	_queue_repaint()


## A storage result arrived: contents replace the shown ones; failures say why.
func show_result(message: Dictionary) -> void:
	_pending = false
	var code: int = int(message["code"])
	if code in CONTENT_CODES:
		_get_selected = -1
		set_contents(message)
		return
	var text: String = RESULT_TEXTS.get(code, UNKNOWN_ERROR)
	notice_wanted.emit(text % int(message.get("fee", 0)) if text.contains("%d") else text)


## Every stored item as [tab, index within the tab, entry], in the get grid's order.
func _get_stored_list() -> Array:
	var list: Array = []
	for tab: int in STORED_TABS:
		var entries: Array = stored.get(tab, [])
		for index: int in entries.size():
			list.append([tab, index, entries[index]])
	return list


func _get_slot_origin(grid: String, cell: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(layout.get_vector("%s/vector:%s" % [ROOT, grid])) + Vector2(
		SLOT_PITCH.x * (cell % COLUMNS),
		SLOT_PITCH.y * (cell / COLUMNS),
	)


## Draws the rows, tabs and texts on the overlay (above the image, below the buttons).
func _add_content() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	if layout == null:
		return
	for tab: UiTab in get_node(^"PutTabs").get_children():
		tab.show_selected(tab.index == _put_tab)
	var list: Array = _get_stored_list()
	var first_get: int = (get_node(^"GetScroll") as UiScrollBar).first * COLUMNS
	var disabled: SpriteData = layout.get_canvas(ROOT + "/disabled")
	for cell: int in COLUMNS * ROWS:
		var index: int = first_get + cell
		var at: Vector2 = _get_slot_origin("gridGet_lt", cell)
		if index >= slots:
			if disabled != null:
				UiNodeCanvas.texture(_canvas, disabled.texture, at)
			continue
		if index >= list.size():
			continue
		if index == _get_selected:
			UiNodeCanvas.rect(_canvas, Rect2(at, SLOT_SIZE), SELECTED_FILL)
		var entry: Array = list[index][2]
		_add_slot(int(entry[0]), int(entry[1]), at)
	var held: Dictionary = inventory.get(PUT_TABS[_put_tab], { }) if inventory != null else { }
	var first_put: int = (get_node(^"PutScroll") as UiScrollBar).first * COLUMNS
	for cell: int in COLUMNS * ROWS:
		var slot: int = first_put + cell + 1
		var at: Vector2 = _get_slot_origin("gridPut_lt", cell)
		if not held.has(slot):
			continue
		if slot == _put_selected:
			UiNodeCanvas.rect(_canvas, Rect2(at, SLOT_SIZE), SELECTED_FILL)
		_add_slot(int(held[slot][0]), int(held[slot][1]), at)
	var font: Font = Assets.ui_font(MESO_FONT_SIZE, false, "tahoma")
	if font != null:
		_add_right(font, TextFormat.group_digits(stored_mesos), Vector2(layout.get_vector(ROOT + "/vector:trunkMeso")))
		_add_right(
			font,
			TextFormat.group_digits(stats.meso if stats != null else 0),
			Vector2(layout.get_vector(ROOT + "/vector:myMeso")),
		)


## Where a tab of a "tab:" control is drawn: the control's "lt" plus the tab's offset from the first tab (the canvas
## origins are relative to each other; the selected look sits at lt.y, the normal one a pixel lower).
func _get_tab_at(control: String, index: int, selected: bool) -> Vector2:
	var look: String = "selected" if selected else "normal"
	var first: SpriteData = layout.get_canvas("%s/tab:%s/%s/0" % [ROOT, control, look])
	var piece: SpriteData = layout.get_canvas("%s/tab:%s/%s/%d" % [ROOT, control, look, index])
	var lt := Vector2(layout.get_vector("%s/tab:%s/lt" % [ROOT, control]))
	if first == null or piece == null:
		return lt
	return lt + Vector2(first.origin - piece.origin) + Vector2(0, 0 if selected else 1)


## The icon at (x, y + 32) − origin and the count at (x, y + 20), equipment's "1" too (live screenshots 2026-10-22).
func _add_slot(item_id: int, count: int, at: Vector2) -> void:
	var icon: SpriteData = ItemSlot.get_icon(item_id)
	if icon != null:
		UiNodeCanvas.texture(_canvas, icon.texture, at + Vector2(0, 32) - Vector2(icon.origin))
	var basic: UiLayoutData = Assets.ui_layout(ItemSlot.BASIC_UI)
	var x: float = at.x
	for digit: String in str(count) if basic != null else "":
		var sprite: SpriteData = basic.get_canvas("%s/%s" % [ItemSlot.COUNT_DIGITS, digit])
		if sprite != null:
			UiNodeCanvas.texture(_canvas, sprite.texture, Vector2(x, at.y + 20) - Vector2(sprite.origin))
			x += sprite.texture.get_width()


## Draws [param text] in black ending at [param right_top]'s x, its top at its y.
func _add_right(font: Font, text: String, right_top: Vector2) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, MESO_FONT_SIZE).x
	UiNodeCanvas.text(
		_canvas,
		font,
		Vector2(right_top.x - width, right_top.y + font.get_ascent(MESO_FONT_SIZE)),
		text,
		MESO_FONT_SIZE,
		Color.BLACK,
	)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if drag_to(motion):
			return
		_update_tool_tip(motion.position)
		return
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		end_drag()
		return
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_LEFT and try_start_drag(click.position):
		accept_event()
		return
	if click.button_index == MOUSE_BUTTON_WHEEL_UP or click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		var put_side: bool = click.position.x >= layout.get_vector(ROOT + "/vector:gridPut_lt").x - 4
		var bar: UiScrollBar = get_node(^"PutScroll" if put_side else ^"GetScroll")
		var step: int = -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		bar.set_range(bar.total, bar.page, clampi(bar.first + step, 0, bar.get_last_first()))
		_queue_repaint()
		accept_event()
		return
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var now: int = Time.get_ticks_msec()
	var get_cell: int = _get_cell_at("gridGet_lt", click.position)
	if get_cell >= 0:
		var index: int = (get_node(^"GetScroll") as UiScrollBar).first * COLUMNS + get_cell
		_get_selected = index if index < _get_stored_list().size() else -1
		if _get_selected >= 0 and _clicks.press("get%d" % index, now):
			_get_item()
	var put_cell: int = _get_cell_at("gridPut_lt", click.position)
	if put_cell >= 0:
		var slot: int = (get_node(^"PutScroll") as UiScrollBar).first * COLUMNS + put_cell + 1
		_put_selected = slot if inventory.get(PUT_TABS[_put_tab], { }).has(slot) else -1
		if _put_selected >= 0 and _clicks.press("put%d" % slot, now):
			_put_item()
	_queue_repaint()


## A click on put tab [param tab] (the tab plays the tab sound on a change): the tab from its top, nothing
## selected (the shown tab too).
func _on_put_tab_chosen(tab: int) -> void:
	_put_tab = tab
	_put_selected = -1
	(get_node(^"PutScroll") as UiScrollBar).set_range(0, ROWS, 0)
	refresh()


## The grid cell under [param at] (0..29), or −1.
func _get_cell_at(grid: String, at: Vector2) -> int:
	for cell: int in COLUMNS * ROWS:
		if Rect2(_get_slot_origin(grid, cell), SLOT_SIZE).has_point(at):
			return cell
	return -1


func _update_tool_tip(at: Vector2) -> void:
	var entry: Array = []
	var key: String = ""
	var get_cell: int = _get_cell_at("gridGet_lt", at)
	var put_cell: int = _get_cell_at("gridPut_lt", at)
	if get_cell >= 0:
		var index: int = (get_node(^"GetScroll") as UiScrollBar).first * COLUMNS + get_cell
		var list: Array = _get_stored_list()
		if index < list.size():
			entry = list[index][2]
			key = "get%d" % index
	elif put_cell >= 0:
		var slot: int = (get_node(^"PutScroll") as UiScrollBar).first * COLUMNS + put_cell + 1
		entry = inventory.get(PUT_TABS[_put_tab], { }).get(slot, [])
		key = "put%d" % slot if not entry.is_empty() else ""
	# Storage tooltips sit at the cursor (ui-drawing.md "Storage behavior").
	_tool_tip_key = ItemToolTip.update_hover(
		tool_tip_layer,
		_tool_tips,
		_tool_tip_key,
		key,
		entry,
		inventory if inventory != null else { },
		stats,
		false,
		Vector2.ZERO,
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_PREDELETE:
		for tip: ItemToolTip in _tool_tips:
			if is_instance_valid(tip):
				tip.queue_free()
		_tool_tips.clear()
		_tool_tip_key = ""


## Get: a count for stacks (SP 1222), then the confirm (SP 1216, or SP 1217 with the keeper's get fee).
func _get_item() -> void:
	var list: Array = _get_stored_list()
	if _pending or _get_selected < 0 or _get_selected >= list.size():
		return
	var tab: int = int(list[_get_selected][0])
	var index: int = int(list[_get_selected][1])
	var entry: Array = list[_get_selected][2]
	var fee: int = _get_fee("trunkGet")
	var confirm: Callable = func(quantity: int) -> void:
		confirm_wanted.emit(
			GET_FEE_CONFIRM % fee if fee > 0 else GET_CONFIRM,
			func() -> void:
				_send(
					func() -> void:
						get_requested.emit(tab, index, quantity),
				),
		)
	if int(entry[1]) > 1 and not ItemData.is_rechargeable(int(entry[0])):
		number_wanted.emit(GET_COUNT, int(entry[1]), 1, int(entry[1]), confirm)
	else:
		confirm.call(int(entry[1]))


## Put: unstorable items are refused (SP 1231); a count for stacks (SP 1221), then the fee confirm (SP 1220, or SP
## 1218 without a fee).
func _put_item() -> void:
	var tab: int = PUT_TABS[_put_tab]
	var entry: Array = inventory.get(tab, { }).get(_put_selected, [])
	if _pending or entry.is_empty():
		return
	var item: ItemData = Assets.item(int(entry[0]))
	if item == null or int(item.info.get("tradeBlock", 0)) != 0 or int(item.info.get("quest", 0)) != 0:
		notice_wanted.emit(UNSTORABLE)
		return
	var slot: int = _put_selected
	var fee: int = _get_fee("trunkPut")
	var npc: NpcData = Assets.npc(npc_id)
	var discount: int = StorageRules.get_citizen_discount(npc, citizenship) if npc != null else 0
	fee = Citizenship.apply_discount(fee, discount)
	var question: String = PUT_CONFIRM
	if fee > 0:
		question = PUT_DISCOUNT_CONFIRM % [fee, discount] if discount > 0 else PUT_FEE_CONFIRM % fee
	var confirm: Callable = func(quantity: int) -> void:
		confirm_wanted.emit(
			question,
			func() -> void:
				_send(
					func() -> void:
						put_requested.emit(tab, slot, item.id, quantity),
				),
		)
	if int(entry[1]) > 1 and not ItemData.is_rechargeable(item.id):
		number_wanted.emit(PUT_COUNT, int(entry[1]), 1, int(entry[1]), confirm)
	else:
		confirm.call(int(entry[1]))


func _sort() -> void:
	_send(sort_requested.emit)


## Withdraws mesos: the 64-bit dialog (12 digits) up to what's stored, starting at what can still be carried; the
## server checks the carrying cap.
func _withdraw_mesos() -> void:
	if _pending or stored_mesos <= 0:
		return
	var allowed: int = maxi(mini(stored_mesos, MESO_CAP - (stats.meso if stats != null else 0)), 0)
	number_wanted.emit(
		MESOS_OUT,
		allowed,
		1,
		stored_mesos,
		func(amount: int) -> void:
			_send(
				func() -> void:
					mesos_requested.emit(amount),
			),
		NumberDialog.LONG_DIGITS,
	)


## Deposits mesos: the 64-bit dialog (12 digits) up to what's carried, starting at what storage can still hold;
## the server checks the storage cap.
func _deposit_mesos() -> void:
	var carried: int = stats.meso if stats != null else 0
	if _pending or carried <= 0:
		return
	var allowed: int = maxi(mini(carried, MESO_CAP - stored_mesos), 0)
	number_wanted.emit(
		MESOS_IN,
		allowed,
		1,
		carried,
		func(amount: int) -> void:
			_send(
				func() -> void:
					mesos_requested.emit(-amount),
			),
		NumberDialog.LONG_DIGITS,
	)


func _send(request: Callable) -> void:
	if _pending:
		return
	_pending = true
	request.call()


func _get_fee(key: String) -> int:
	var npc: NpcData = Assets.npc(npc_id)
	return int(npc.info.get(key, 0)) if npc != null else 0
