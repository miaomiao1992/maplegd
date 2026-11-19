## The equipment window (window 1; decomp/spec/ui-drawing.md "Equipment", ui-windows.md 9-13; UI/Equipment.img), on
## its scene (res://ui/<client>/Equipment.tscn): "backgrnd" (174 × 308 since CW v2.0.0, the frame, title and outline
## baked in), the Equip / Deco / Beauty tabs at x 5 / 38 / 71 (selected at y 23, the others at y 24), and the child
## area from childwnd_lt (3, 45) to childwnd_rb (171, 272), clipped, showing the tab's background with its labeled
## slot boxes baked in. The bottom strip has "button:effects" (EFFECTS, at (6, 286)) on the Deco tab only: it opens
## the Effects Settings window ([EffectSettingsWindow]; ui-windows.md 13a). Equip and Deco
## place a 33 × 33 slot at each "slots" vector: the worn item's shadow and icon, no count, and "canvas:wearDisabled"
## over it while it can't be worn (an empty shield slot under a two-handed weapon, the pants slot under an overall).
## Beauty shows its three fixed sample pictures and the Beauty Album button (the album isn't built). There is no
## avatar preview. Opens centered, dragged by its top 25 rows, closed by Basic's BtClose at (w − 19, 6).
##
## A double-click on a worn item takes it off into the lowest empty slot of its inventory tab (nothing when it's
## full). A click picks it up; a click on an inventory slot then takes it off there ([method take_held]). An
## inventory item held over a slot is put on that slot's part ([member inventory_held]).
class_name EquipmentWindow
extends MapleWindow

signal close_requested
## The Beauty tab's Beauty Album button, and leaving the Beauty tab (it closes the album).
signal beauty_album_wanted
signal beauty_tab_left
## The Deco tab's EFFECTS button.
signal effects_wanted
## Move a worn item (an Equip / Deco position) into inventory slot [param destination].
signal move_requested(tab: int, source: int, destination: int)
## An inventory item was put on a slot: equip inventory [param tab] slot [param slot] at [param destination].
signal equip_requested(tab: int, slot: int, destination: int)
## The pet's HP (kind 0) or MP (1) potion was set (a Use item dropped on its slot) or cleared ([param item_id] 0:
## its icon dragged out onto empty space).
signal pet_potion_set(kind: int, item_id: int)
## A notice to show (SP 2019 / 2020).
signal notice_wanted(text: String)

const UI_NAME: String = "Equipment"
const SHOWN: Array[String] = ["backgrnd", "button_effects"]
const CHILD: NodePath = ^"Child"
const TABS: NodePath = ^"Tabs"
const CLOSE: NodePath = ^"Close"
const HELD: NodePath = ^"Held"
const CHILD_AT := Vector2(3, 45)
const CHILD_SIZE := Vector2(168, 227)
const TAB_X: Array[float] = [5.0, 38.0, 71.0]
const TAB_BOTTOM: float = 42.0
const TAB_PIECES: String = "tab:mainTab"
const TAB_NAMES: Array[String] = ["Equip", "Deco", "Beauty"]
const PAGES: Array[String] = ["equip", "cash", "beauty"]
const BEAUTY_LAYERS: Array[String] = ["beauty/slots/layer:hair", "beauty/slots/layer:face", "beauty/slots/layer:skin"]
const BEAUTY_ALBUM_BUTTON: String = "beauty/button:beautyAlbum"
const BEAUTY_TAB: int = 2
const DECO_TAB: int = 1
## The EFFECTS button ("button:effects", placed by the image at (6, 286)).
const EFFECTS_BUTTON: NodePath = ^"button_effects"
## Off the Deco tab the EFFECTS button is hidden (true) rather than shown disabled (false). The client calls the
## button's show-or-enable slot with "tab == Deco"; hidden is the build note's reading (ui-windows.md 13a, M).
const EFFECTS_BUTTON_HIDDEN_OFF_DECO: bool = true
const WEAR_DISABLED: String = "%s/canvas:wearDisabled"
const SLOT_SIZE := Vector2(33, 33)
## The Beauty slots' hover areas ("beauty/slots/vector:<name>", 33 × 33) and the look part each names.
const BEAUTY_SLOTS: Array[String] = ["hair", "face", "skin"]
## StringPool 4528, over the empty pants slot while an overall is worn.
const OVERALL_PANTS: String = "Not usable while equipped with an Overall item."
const PET_POTION_SLOTS: Array[String] = ["pethp", "petmp"]
## A potion slot's icon sits at the slot + (0, 33) − origin and its count at + (0, 21) (ui-drawing.md "Equipment"):
## an [ItemSlot] one pixel lower.
const PET_POTION_OFFSET := Vector2(0, 1)
## The pet skill flags that make each potion slot usable (pets.md "The pet skill flags": 0x20 HP, 0x40 MP).
const PET_POTION_FLAGS: Array[int] = [0x20, 0x40]
## SP 2019 / 2020: an item that doesn't restore the slot's stat.
const PET_POTION_REFUSED: Array[String] = [
	"Only items that restore HP can be used.",
	"Only items that restore MP can be used.",
]
const BASIC_UI: String = "Basic"
const CLOSE_BUTTON: String = "BtClose"
## The close button's place: (w − 19, 6) (ui-drawing.md "Equipment").
const CLOSE_FROM_RIGHT: float = 19.0
const CLOSE_TOP: float = 6.0
const DRAG_HEIGHT: float = 25.0
const ITEM_UI: String = "Item"
const SHADOW: String = "canvas:shadow"
const HELD_OFFSET := Vector2(-16, 16)
## The dragged copy's alpha (put_color 0x80FFFFFF; ui.md "Dragging"), the inventory's too.
const HELD_ALPHA: float = 0.5
## Slot names → body part (the position is −part, −(100 + part) on the Deco tab).
const PARTS: Dictionary[String, int] = {
	"cap": 1,
	"faceacc": 2,
	"eyeacc": 3,
	"earacc": 4,
	"clothes": 5,
	"pants": 6,
	"shoes": 7,
	"gloves": 8,
	"cape": 9,
	"shield": 10,
	"weapon": 11,
	"ring1": 12,
	"ring2": 13,
	"petwear": 14,
	"ring3": 15,
	"ring4": 16,
}

@export var layout: UiLayoutData
## Tab → slot → entry, shared with the field (worn items at negative positions).
var inventory: Dictionary[int, Dictionary] = { }
## The inventory's held item as [tab, slot], empty for none (set by the HUD), and how to let it go.
var inventory_held: Callable = func() -> Array:
	return []
var release_inventory_held: Callable = func() -> void:
	pass
var current_tab: int = 0
## The character (the tooltips' requirements), where the tooltips go (set by the HUD), and the ones shown.
var stats: CharacterStats
var tool_tip_layer: Control
var _tool_tips: Array[ItemToolTip] = []
var _tool_tip_key: String = ""
## The character's look ([member Player.look]; the Beauty slots name its hair, face and skin; set by the HUD).
var get_look: Callable = func() -> Array:
	return []
## The pet's HP and MP potions (item ids; the key settings' pet_potions).
var pet_potions: Array[int] = [0, 0]
## The summoned pet's skill flags, −1 with no pet out.
var get_pet_skill: Callable = func() -> int:
	return -1
## The pet potion slot whose icon is being dragged (0 HP, 1 MP), −1 for none.
var _held_pet_potion: int = -1
## The one-line tooltip shown (Beauty slots, the pants slot under an overall) and its text.
var _line_tip: LineToolTip
var _line_text: String = ""

## The worn item picked up: its position (0 for none).
var _held_position: int = 0
## Double-clicks (CW's 500 ms, same spot).
var _clicks := DoubleClick.new()


func _init() -> void:
	drag_height = DRAG_HEIGHT


static func create() -> EquipmentWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as EquipmentWindow
	if window != null:
		return window
	window = EquipmentWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the nodes the image doesn't place, so the scene holds them: the tabs, the clipped child area with each
## tab's page (background, slots, overlays, beauty pictures and button), the close button and the held-item layer.
func build_extras() -> void:
	for child: Node in get_children():
		var piece := child as CanvasItem
		if piece != null:
			piece.visible = SHOWN.has(String(child.name))
	var background: SpriteData = layout.get_canvas("backgrnd")
	if background != null:
		size = background.texture.get_size()
	var tabs := Control.new()
	tabs.name = String(TABS)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tabs)
	for index: int in TAB_NAMES.size():
		var tab := UiTab.new()
		tab.name = TAB_NAMES[index]
		tab.index = index
		tabs.add_child(tab)
		for look: String in ["normal", "selected"]:
			var rect: TextureRect = UiSceneBuilder.make_canvas(layout, "%s/%s/%d" % [TAB_PIECES, look, index])
			rect.name = look.capitalize()
			tab.add_child(rect)
		# Bottom-aligned to y 42 (selected 19 tall at y 23, normal 18 at y 24); the click area is the selected one's.
		var selected: TextureRect = tab.get_node(^"Selected")
		tab.position = Vector2(TAB_X[index], TAB_BOTTOM - selected.size.y)
		tab.size = selected.size
		for rect: TextureRect in tab.get_children():
			rect.position = Vector2(0.0, selected.size.y - rect.size.y)
	UiTab.group(tabs.get_children())
	var child := Control.new()
	child.name = String(CHILD)
	child.position = CHILD_AT
	child.size = CHILD_SIZE
	child.clip_contents = true
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(child)
	var item_layout: UiLayoutData = Assets.ui_layout(ITEM_UI)
	var shadow: SpriteData = item_layout.get_canvas(SHADOW) if item_layout != null else null
	for page_name: String in PAGES:
		var page := Control.new()
		page.name = page_name.capitalize()
		page.size = CHILD_SIZE
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		child.add_child(page)
		var page_background: TextureRect = UiSceneBuilder.make_canvas(layout, "%s/backgrnd" % page_name)
		page_background.name = "Background"
		page.add_child(page_background)
		if page_name == "beauty":
			for path: String in BEAUTY_LAYERS:
				var picture: TextureRect = UiSceneBuilder.make_canvas(layout, path)
				picture.name = path.get_slice(":", 1).capitalize()
				var canvas: SpriteData = layout.get_canvas(path)
				picture.position = -Vector2(canvas.origin) if canvas != null else Vector2.ZERO
				page.add_child(picture)
			var album: TextureButton = UiSceneBuilder.make_button(layout, BEAUTY_ALBUM_BUTTON)
			album.name = "BeautyAlbum"
			page.add_child(album)
			continue
		for slot_name: String in PARTS:
			var vector_path: String = "%s/slots/%s" % [page_name, slot_name]
			if not layout.vectors.has(vector_path):
				continue
			var slot := ItemSlot.new()
			slot.name = slot_name
			slot.size = SLOT_SIZE
			slot.position = Vector2(layout.get_vector(vector_path))
			slot.shadow = shadow.texture if shadow != null else null
			page.add_child(slot)
			var overlay: TextureRect = UiSceneBuilder.make_canvas(layout, WEAR_DISABLED % page_name)
			overlay.name = "WearDisabled"
			# A raw blit at the slot's top-left, over the icon.
			overlay.position = Vector2.ZERO
			overlay.visible = false
			slot.add_child(overlay)
		# The pet potion slots: the set potion with its Use-tab total, red while the pet can't use it.
		for slot_name: String in PET_POTION_SLOTS:
			var vector_path: String = "%s/slots/%s" % [page_name, slot_name]
			if layout.vectors.has(vector_path):
				var potion := ItemSlot.new()
				potion.name = slot_name
				potion.size = SLOT_SIZE
				potion.position = Vector2(layout.get_vector(vector_path)) + PET_POTION_OFFSET
				page.add_child(potion)
				var overlay: TextureRect = UiSceneBuilder.make_canvas(layout, WEAR_DISABLED % page_name)
				overlay.name = "WearDisabled"
				overlay.position = -PET_POTION_OFFSET
				potion.add_child(overlay)
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, CLOSE_BUTTON)
		close.name = String(CLOSE)
		close.position = Vector2(size.x - CLOSE_FROM_RIGHT, CLOSE_TOP)
		add_child(close)
	var held := Control.new()
	held.name = String(HELD)
	held.top_level = true
	held.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(held)


func _ready() -> void:
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	for page: Node in get_node(CHILD).get_children():
		for node: Node in page.get_children():
			var slot := node as ItemSlot
			if slot != null:
				# Not kept in the scene (plain properties); the pet potions show their totals.
				slot.show_count = String(slot.name) in PET_POTION_SLOTS
				slot.shadow_alpha_twice = true
				slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var album: TextureButton = find_child("BeautyAlbum", true, false) as TextureButton
	if album != null:
		album.pressed.connect(
			func() -> void:
				beauty_album_wanted.emit(),
		)
	var effects: TextureButton = get_node_or_null(EFFECTS_BUTTON) as TextureButton
	if effects != null:
		effects.pressed.connect(effects_wanted.emit)
	var close: TextureButton = get_node_or_null(CLOSE) as TextureButton
	if close != null:
		close.pressed.connect(close_requested.emit)
	visibility_changed.connect(
		func() -> void:
			var parent := get_parent() as Control
			if visible and not placed and parent != null:
				placed = true
				position = ((parent.size - size) / 2.0).floor()
			if not visible:
				_let_go(),
	)
	for tab: UiTab in get_node(TABS).get_children():
		tab.chosen.connect(_show_tab)
	UiTab.pass_other_input(self)
	refresh()


## The position slot [param slot_name] stands for on tab [param tab] (0 Equip, 1 Deco).
static func get_position_of(slot_name: String, tab: int) -> int:
	return -(int(PARTS[slot_name]) + (EquipSlots.CASH_OFFSET if tab == 1 else 0))


## Shows the tab, the worn items and the overlays.
func refresh() -> void:
	if not is_node_ready():
		return
	for tab: UiTab in get_node(TABS).get_children():
		tab.show_selected(tab.index == current_tab)
	var effects: TextureButton = get_node_or_null(EFFECTS_BUTTON) as TextureButton
	if effects != null:
		effects.visible = current_tab == DECO_TAB or not EFFECTS_BUTTON_HIDDEN_OFF_DECO
		effects.disabled = current_tab != DECO_TAB
	var equip_tab: Dictionary = inventory.get(ItemData.Tab.EQUIP, { })
	for page: Node in get_node(CHILD).get_children():
		var page_tab: int = page.get_index()
		(page as CanvasItem).visible = page_tab == current_tab
		var slots: Dictionary = inventory.get(ItemData.Tab.DECO if page_tab == 1 else ItemData.Tab.EQUIP, { })
		for node: Node in page.get_children():
			var slot := node as ItemSlot
			if slot == null:
				continue
			if String(slot.name) in PET_POTION_SLOTS:
				_show_pet_potion(slot)
				continue
			var position_of: int = get_position_of(String(slot.name), page_tab)
			var entry: Array = slots.get(position_of, [0, 0])
			# A dragged item stays drawn in its slot (live).
			slot.item_id = int(entry[0])
			slot.data = entry[2] if entry.size() > 2 else { }
			var failing: bool = stats != null and int(entry[0]) != 0 and int(entry[0]) in stats.unusable_ids
			(slot.get_node(^"WearDisabled") as CanvasItem).visible = (
				failing or not _is_wearable(String(slot.name), page_tab, slots, equip_tab)
			)
	_show_held()


## A pet potion slot (ui-drawing.md "Equipment"): its potion and the Use tab's total of it (drawn even at 0, M),
## red with no pet out or a pet without that pouch.
func _show_pet_potion(slot: ItemSlot) -> void:
	var kind: int = PET_POTION_SLOTS.find(String(slot.name))
	slot.item_id = pet_potions[kind] if kind < pet_potions.size() else 0
	var total: int = 0
	var use_tab: Dictionary = inventory.get(ItemData.Tab.USE, { })
	for entry: Array in use_tab.values():
		if int(entry[0]) == slot.item_id:
			total += int(entry[1])
	slot.count = total
	var skill: int = get_pet_skill.call()
	(slot.get_node(^"WearDisabled") as CanvasItem).visible = skill < 0 or not skill & PET_POTION_FLAGS[kind]


## The wearDisabled rule (ui-drawing.md "Equipment"): an empty shield slot under a two-handed weapon (Equip tab),
## the pants slot under an overall in its tab's top slot; worn items are always wearable (no durability in CW).
static func _is_wearable(slot_name: String, page_tab: int, slots: Dictionary, equip_tab: Dictionary) -> bool:
	var cash: int = EquipSlots.CASH_OFFSET if page_tab == 1 else 0
	if slot_name == "shield" and page_tab == 0 and not slots.has(-EquipSlots.SHIELD):
		var weapon: Array = equip_tab.get(-EquipSlots.WEAPON, [])
		return weapon.is_empty() or not EquipSlots.is_two_handed(int(weapon[0]))
	if slot_name == "pants":
		var top: Array = slots.get(-(EquipSlots.TOP + cash), [])
		return top.is_empty() or not EquipSlots.is_overall(int(top[0]))
	return true


## The controller's LB / RB (ui.md "Controller" 5): the next or previous tab, wrapping.
func cycle_tab(step: int) -> void:
	select_tab(posmod(current_tab + step, TAB_NAMES.size()))


func select_tab(tab: int) -> void:
	if tab != current_tab:
		UiTab.play_sound(self)
		_show_tab(tab)


## Shows tab [param tab] (a click on a tab; the tab sound is the tab's).
func _show_tab(tab: int) -> void:
	if tab != current_tab:
		_let_go()
		if current_tab == BEAUTY_TAB:
			beauty_tab_left.emit()
		current_tab = tab
		refresh()


## The cursor over this window (decomp/spec/ui.md 29): the item-slot hand over a filled slot.
func get_cursor_state(at: Vector2) -> int:
	var slot: ItemSlot = _get_slot_at(at)
	return GameCursor.ITEM_SLOT if slot != null and slot.item_id != 0 else GameCursor.NORMAL


## The slot under [param at] (window coordinates) on the shown page, null for none.
func _get_slot_at(at: Vector2) -> ItemSlot:
	if current_tab > 1:
		return null
	var page: Control = get_node(CHILD).get_child(current_tab)
	for node: Node in page.get_children():
		var slot := node as ItemSlot
		if slot != null and Rect2(CHILD_AT + slot.position, SLOT_SIZE).has_point(at):
			return slot
	return null


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_on_press(button.position)
		else:
			end_drag()
		accept_event()
	drag_to(event as InputEventMouseMotion)


func _on_press(at: Vector2) -> void:
	var double: bool = _clicks.press_at(at, Time.get_ticks_msec())
	var slot: ItemSlot = _get_slot_at(at)
	if slot != null and String(slot.name) in PET_POTION_SLOTS:
		_on_pet_potion_press(slot)
		return
	# A held pet potion icon goes back on any other press in the window.
	if _held_pet_potion >= 0:
		_let_go()
		return
	var position_of: int = get_position_of(String(slot.name), current_tab) if slot != null else 0
	# A double-click on the held item takes it off; any other click in the window puts it back.
	if _held_position != 0:
		var taken_off: bool = double and position_of == _held_position
		_let_go()
		if taken_off:
			_take_off(position_of)
		return
	if slot == null:
		try_start_drag(at)
		return
	var held: Array = inventory_held.call()
	if not held.is_empty():
		# An inventory item put on this slot's part (the server refuses a part that doesn't fit).
		release_inventory_held.call()
		equip_requested.emit(int(held[0]), int(held[1]), position_of)
		return
	if double and slot.item_id != 0:
		_let_go()
		_take_off(position_of)
		return
	if slot.item_id != 0:
		_held_position = position_of
		GameCursor.dragging = true
		Sfx.play(self, ItemWindow.DRAG_START_SOUND)
		refresh()


## A press on a pet potion slot (pets.md "HP / MP pouch" 6): a held Use item restoring the slot's stat becomes the
## pet's potion (sound DragEnd; another item refused with SP 2019 / 2020; silently ignored while the pet lacks the
## pouch); with nothing held, the set potion's icon is picked up (DragStart), to be cleared on empty space.
func _on_pet_potion_press(slot: ItemSlot) -> void:
	var kind: int = PET_POTION_SLOTS.find(String(slot.name))
	var held: Array = inventory_held.call()
	if held.is_empty():
		if _held_pet_potion >= 0:
			_let_go()
		elif pet_potions[kind] != 0:
			_held_pet_potion = kind
			GameCursor.dragging = true
			Sfx.play(self, ItemWindow.DRAG_START_SOUND)
		return
	var skill: int = get_pet_skill.call()
	if skill < 0 or not skill & PET_POTION_FLAGS[kind]:
		return
	var entry: Array = inventory.get(int(held[0]), { }).get(int(held[1]), [])
	var item: ItemData = Assets.item(int(entry[0])) if not entry.is_empty() else null
	release_inventory_held.call()
	if item == null or not item.fits_pet_potion(kind == 1):
		notice_wanted.emit(PET_POTION_REFUSED[kind])
		return
	Sfx.play(self, ItemWindow.DRAG_END_SOUND)
	if pet_potions[kind] != item.id:
		pet_potions[kind] = item.id
		pet_potion_set.emit(kind, item.id)
	refresh()


## Takes the worn item at [param position_of] off into the lowest empty slot of its tab; nothing when it's full.
func _take_off(position_of: int) -> void:
	var tab: int = ItemData.Tab.DECO if position_of <= -EquipSlots.CASH_OFFSET else ItemData.Tab.EQUIP
	var slots: Dictionary = inventory.get(tab, { })
	for slot: int in range(1, ItemWindow.get_slot_count(tab) + 1):
		if not slots.has(slot):
			move_requested.emit(tab, position_of, slot)
			return


## The worn item held, as [tab, position], empty for none (the inventory takes it off onto a slot).
func get_held() -> Array:
	if _held_position == 0:
		return []
	return [ItemData.Tab.DECO if _held_position <= -EquipSlots.CASH_OFFSET else ItemData.Tab.EQUIP, _held_position]


## Puts the held worn item down (it stays worn).
func _let_go() -> void:
	if _held_position != 0 or _held_pet_potion >= 0:
		_held_position = 0
		_held_pet_potion = -1
		GameCursor.dragging = false
		refresh()


## Lets go of the held item without moving it (another window took it).
func release_held() -> void:
	_let_go()


func _input(event: InputEvent) -> void:
	# A click outside the window while holding puts the item back (worn items can't be dropped on the field).
	var button := event as InputEventMouseButton
	var holding: bool = _held_position != 0 or _held_pet_potion >= 0
	if not holding or button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if UiRects.has_mouse(self):
		return
	# A pet potion's icon let go on empty space (no window under it) clears the slot.
	if _held_pet_potion >= 0 and get_viewport().gui_get_hovered_control() == null:
		var kind: int = _held_pet_potion
		pet_potions[kind] = 0
		pet_potion_set.emit(kind, 0)
	_let_go.call_deferred()


func _process(_delta: float) -> void:
	_update_tool_tip()
	if _held_position != 0 or _held_pet_potion >= 0:
		_show_held()


## The hovered worn item's tooltip (no comparison here; none while holding one).
func _update_tool_tip() -> void:
	var entry: Array = []
	var slot: ItemSlot = null
	if visible and _held_position == 0 and get_viewport().gui_get_hovered_control() == self:
		slot = _get_slot_at(get_local_mouse_position())
	if slot != null and slot.item_id != 0 and String(slot.name) in PET_POTION_SLOTS:
		# A pet potion slot holds a Use-tab potion, not a worn item.
		entry = [slot.item_id, 1]
	elif slot != null and slot.item_id != 0:
		var tab: int = ItemData.Tab.DECO if current_tab == 1 else ItemData.Tab.EQUIP
		entry = inventory.get(tab, { }).get(get_position_of(String(slot.name), current_tab), [])
	var key: String = "%s:%s" % [String(slot.name) if slot != null else "", str(entry)]
	_tool_tip_key = ItemToolTip.update_hover(
		tool_tip_layer,
		_tool_tips,
		_tool_tip_key,
		key,
		entry,
		inventory,
		stats,
		false,
	)
	var line: String = ""
	if visible and _held_position == 0 and get_viewport().gui_get_hovered_control() == self:
		line = _get_line_text(slot)
	_show_line(line)


## The one-line tooltip for the mouse: a Beauty slot's name, or the overall message over the blocked pants slot.
func _get_line_text(slot: ItemSlot) -> String:
	if (
		slot != null and slot.item_id == 0 and String(slot.name) == "pants"
		and (slot.get_node(^"WearDisabled") as CanvasItem).visible
	):
		return OVERALL_PANTS
	if current_tab != 2:
		return ""
	var at: Vector2 = get_local_mouse_position() - CHILD_AT
	for slot_name: String in BEAUTY_SLOTS:
		var vector_path: String = "beauty/slots/vector:%s" % slot_name
		if layout.vectors.has(vector_path) and Rect2(Vector2(layout.get_vector(vector_path)), SLOT_SIZE).has_point(at):
			return _get_look_name(slot_name)
	return ""


## The name of the look's hair, face or skin (the head 12000 + skin carries the skin's name).
func _get_look_name(slot_name: String) -> String:
	for entry: Array in get_look.call():
		var category: String = entry[0]
		var part_id: int = int(entry[1])
		var wanted: bool = (
			(slot_name == "hair" and category == "Hair") or (slot_name == "face" and category == "Face")
			or (slot_name == "skin" and category == "" and part_id >= 12000 and part_id < 13000)
		)
		if wanted:
			var part: AvatarPartData = Assets.avatar_part(category, part_id)
			return part.item_name if part != null else ""
	return ""


## Shows [param text] in the one-line tooltip at the cursor ("" hides it).
func _show_line(text: String) -> void:
	if text != _line_text:
		_line_text = text
		if is_instance_valid(_line_tip):
			_line_tip.queue_free()
		_line_tip = null
		if not text.is_empty() and tool_tip_layer != null:
			_line_tip = LineToolTip.show_text(text)
			tool_tip_layer.add_child(_line_tip)
	if is_instance_valid(_line_tip):
		LineToolTip.place(_line_tip, tool_tip_layer)


## The dragged copy at 50 % alpha under the cursor.
func _show_held() -> void:
	var held: Control = get_node(HELD)
	if _held_position == 0 and _held_pet_potion < 0:
		show_held_icon(held, null, Vector2.ZERO, HELD_ALPHA)
		return
	var item_id: int = pet_potions[_held_pet_potion] if _held_pet_potion >= 0 else 0
	if _held_position != 0:
		var entry: Array = inventory.get(int(get_held()[0]), { }).get(_held_position, [])
		item_id = int(entry[0]) if not entry.is_empty() else 0
	var icon: SpriteData = ItemSlot.get_icon(item_id) if item_id != 0 else null
	show_held_icon(held, icon, held.get_global_mouse_position() + HELD_OFFSET, HELD_ALPHA)


## The held item's icon on the Held layer, a [TextureRect] made on first use; hidden when nothing is held.
static func show_held_icon(held: Control, icon: SpriteData, at: Vector2, alpha: float) -> void:
	var shown: TextureRect = held.get_node_or_null(^"Icon")
	if shown == null:
		shown = TextureRect.new()
		shown.name = "Icon"
		shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		held.add_child(shown)
	shown.visible = icon != null
	if icon == null:
		return
	shown.texture = icon.texture
	shown.size = icon.texture.get_size()
	shown.position = at - Vector2(icon.origin)
	shown.modulate.a = alpha
