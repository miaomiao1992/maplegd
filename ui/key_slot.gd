## One 32 × 32 key slot of the key binding window or the quick slot (decomp/spec/ui-drawing.md "Key bindings",
## "Quick slot"; KeySlotRenderer): a menu / action / face binding draws KeyBindings.img's "icon/<id>" (the key face
## with its caption) at the slot; a skill its icon and an item its icon, each at the slot + (0, 32) − its origin,
## an item with its total count in Basic's ItemNo digits at (0, 20), capped at 9999. [member quick_slot] draws an
## unusable skill with its disabled icon and an item the inventory has none of grayed.
class_name KeySlot
extends Control

const SIZE := Vector2(32, 32)
const ICONS: String = "icon"
const COUNT_AT := Vector2(0, 20)
const MAX_COUNT: int = 9999
const DIGITS_UI: String = "Basic"
const DIGITS: String = "ItemNo"
const GRAYED := Color(0.5, 0.5, 0.5)

## [type, id] ([enum KeyMapData.Type]).
var binding: Array = [KeyMapData.Type.NONE, 0]:
	set(value):
		binding = value
		queue_redraw()
## The key binding image (for the function icons).
var layout: UiLayoutData
## The character's items (tab → slot → [item id, count]) and stats, for counts and usability.
var inventory: Dictionary[int, Dictionary] = {}
var stats: CharacterStats
var quick_slot: bool = false


func _init() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The texture a binding draws (the function icon, or the skill's or item's icon), and its origin.
static func get_icon(key_binding: Array, key_layout: UiLayoutData, use_disabled: bool) -> SpriteData:
	match int(key_binding[0]):
		KeyMapData.Type.SKILL:
			var skill: SkillData = Assets.skill(int(key_binding[1]))
			if skill == null:
				return null
			return skill.icon_disabled if use_disabled and skill.icon_disabled != null else skill.icon
		KeyMapData.Type.ITEM:
			var item: ItemData = Assets.item(int(key_binding[1]))
			if item == null or item.icon == null or item.icon.frames.is_empty():
				return null
			return item.icon.frames[0]
		KeyMapData.Type.MENU, KeyMapData.Type.ACTION, KeyMapData.Type.FACE:
			if key_layout == null:
				return null
			var frame: SpriteData = key_layout.get_named_frame(ICONS, str(key_binding[1]))
			if frame == null:
				return null
			# The function faces are drawn with their origin (0, 32) at the slot's bottom-left, i.e. at the slot.
			return frame
	return null


func _draw() -> void:
	var type: int = int(binding[0])
	if type == KeyMapData.Type.NONE:
		return
	var count: int = _count_items() if type == KeyMapData.Type.ITEM else -1
	var unusable: bool = quick_slot and type == KeyMapData.Type.SKILL and not _can_use_skill()
	var sprite: SpriteData = get_icon(binding, layout, unusable)
	if sprite == null or sprite.texture == null:
		return
	var tint: Color = GRAYED if quick_slot and count == 0 else Color.WHITE
	draw_texture(sprite.texture, Vector2(0, SIZE.y) - Vector2(sprite.origin), tint)
	if count > 0:
		_draw_count(mini(count, MAX_COUNT))


## The item's total across the inventory.
func _count_items() -> int:
	var total: int = 0
	for tab: Dictionary in inventory.values():
		for entry: Array in tab.values():
			if int(entry[0]) == int(binding[1]):
				total += int(entry[1])
	return total


## Whether the character has the skill learned (a quick-slot skill it can't use draws its disabled icon).
func _can_use_skill() -> bool:
	return stats != null and int(stats.skills.get(int(binding[1]), 0)) > 0


func _draw_count(count: int) -> void:
	var digits: UiLayoutData = Assets.ui_layout(DIGITS_UI)
	if digits == null:
		return
	var x: float = COUNT_AT.x
	for digit: String in str(count):
		var glyph: SpriteData = digits.get_canvas("%s/%s" % [DIGITS, digit])
		if glyph == null or glyph.texture == null:
			continue
		draw_texture(glyph.texture, Vector2(x, COUNT_AT.y) - Vector2(glyph.origin))
		x += glyph.texture.get_width()
