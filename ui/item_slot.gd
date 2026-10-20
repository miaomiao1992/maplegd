@tool
## One 32 × 32 inventory slot (decomp/spec/ui-windows.md 2; ui-drawing.md "Inventory"): the item's shadow, its icon
## and its count. "canvas:shadow" at (3, 26), for equipment only (other items' icons carry their own shadow; the code
## and the live screenshots agree); the icon at (0, 32) − its origin; the count in Basic's "ItemNo" digits at
## (0, 20), touching, for every item but pets and the cash items that don't stack (CUIItem__Draw_q's gate: Use /
## Set-up / Etc always; elsewhere 0x140467690, true for all equipment, stackable cash types, 568xxxx and 5180000; a
## live Equip-tab screenshot shows the "1"). A cash item stacks when its slotMax is over 1 (the cash type list
## itself isn't converted).
class_name ItemSlot
extends Control

const SLOT_SIZE := Vector2(32, 32)
const ICON_BASE := Vector2(0, 32)
const SHADOW_OFFSET := Vector2(3, 26)
const COUNT_OFFSET := Vector2(0, 20)
const COUNT_DIGITS: String = "ItemNo"
const BASIC_UI: String = "Basic"
## Pets (500xxxx) show no count; these cash items always do.
const PET_PREFIX: int = 500
const COUNTED_CASH_RANGE := Vector2i(5680000, 5690000)
const COUNTED_CASH_ITEM: int = 5180000

## The shadow under every item (Item.img "canvas:shadow").
@export var shadow: Texture2D
## The item shown (0 for none) and how many.
var item_id: int = 0:
	set(value):
		item_id = value
		queue_redraw()
var count: int = 0:
	set(value):
		count = value
		queue_redraw()
## The running cooldown's "cooltime" frame drawn over the slot (at −its origin), or null.
var cooldown: SpriteData:
	set(value):
		if value != cooldown:
			cooldown = value
			queue_redraw()
## False in the equipment window, which draws no counts.
var show_count: bool = true
## A picked-up item leaves only its shadow and count behind (assumed).
var held: bool = false:
	set(value):
		held = value
		queue_redraw()


func _init() -> void:
	size = SLOT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The inventory icon of item [param id], or null.
static func get_icon(id: int) -> SpriteData:
	var item: ItemData = Assets.item(id)
	if item == null or item.icon == null or item.icon.frames.is_empty():
		return null
	return item.icon.frames[0]


func _draw() -> void:
	if item_id == 0:
		return
	if shadow != null and ItemData.get_tab(item_id) == ItemData.Tab.EQUIP:
		draw_texture(shadow, SHADOW_OFFSET)
	var icon: SpriteData = get_icon(item_id)
	if icon != null and not held:
		draw_texture(icon.texture, ICON_BASE - Vector2(icon.origin))
	if show_count and _has_count(item_id):
		_draw_count()
	if cooldown != null:
		draw_texture(cooldown.texture, -Vector2(cooldown.origin))


## Whether [param id]'s count is drawn.
static func _has_count(id: int) -> bool:
	@warning_ignore("integer_division")
	if id / 10000 == PET_PREFIX:
		return false
	if ItemData.get_tab(id) != ItemData.Tab.CASH:
		return true
	if id == COUNTED_CASH_ITEM or (id >= COUNTED_CASH_RANGE.x and id < COUNTED_CASH_RANGE.y):
		return true
	var item: ItemData = Assets.item(id)
	return item != null and item.get_slot_max() > 1


func _draw_count() -> void:
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic == null:
		return
	var x: float = COUNT_OFFSET.x
	for digit: String in str(count):
		var sprite: SpriteData = basic.get_canvas("%s/%s" % [COUNT_DIGITS, digit])
		if sprite == null:
			continue
		draw_texture(sprite.texture, Vector2(x, COUNT_OFFSET.y) - Vector2(sprite.origin))
		x += sprite.texture.get_width()
