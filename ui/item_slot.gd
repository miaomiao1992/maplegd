@tool
## One 32 × 32 inventory slot (decomp/spec/ui-windows.md 2): the item's shadow, its icon and its count. Measured on
## live CW screenshots: "canvas:shadow" at (3, 26), the icon at (0, 32) − its origin, the count in Basic's "ItemNo"
## digits at (0, 20), touching, for every item but pets (equipment shows "1").
class_name ItemSlot
extends Control

const SLOT_SIZE := Vector2(32, 32)
const ICON_BASE := Vector2(0, 32)
const SHADOW_OFFSET := Vector2(3, 26)
const COUNT_OFFSET := Vector2(0, 20)
const COUNT_DIGITS: String = "ItemNo"
const BASIC_UI: String = "Basic"
## Pets (500xxxx) show no count.
const PET_PREFIX: int = 500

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
	if shadow != null:
		draw_texture(shadow, SHADOW_OFFSET)
	var icon: SpriteData = get_icon(item_id)
	if icon != null and not held:
		draw_texture(icon.texture, ICON_BASE - Vector2(icon.origin))
	@warning_ignore("integer_division")
	if item_id / 10000 != PET_PREFIX:
		_draw_count()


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
