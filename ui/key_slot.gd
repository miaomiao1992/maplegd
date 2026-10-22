## One 32 × 32 key slot of the key binding window or the quick slot (decomp/spec/ui-drawing.md "Key bindings",
## "Quick slot"; KeySlotRenderer): a menu / action / face binding draws KeyBindings.img's "icon/<id>" (the key face
## with its caption) at the slot; a skill its icon and an item its icon, each at the slot + (0, 32) − its origin,
## an item with its total count in Basic's ItemNo digits at (0, 20), capped at 9999. [member quick_slot] draws an
## unusable skill with its disabled icon and an item the inventory has none of grayed, and a skill on its server
## cooldown with SkillIcon's "CoolTime" sweep (frame (int)((total − left) / total × 15)) and what is left: whole
## minutes in ItemNo digits from 60 s (right-aligned to x 31 at y 1), else whole seconds in QuickSlot's
## "skillCooldownNumber" style [constant COOLDOWN_STYLE] (centered at (1 + (32 − w) / 2, (32 − h) / 2 + 1), two
## digits overlapping 2 px; ui-drawing.md "Quick slot").
class_name KeySlot
extends Control

const SIZE := Vector2(32, 32)
const ICONS: String = "icon"
const COUNT_AT := Vector2(0, 20)
const MAX_COUNT: int = 9999
const DIGITS_UI: String = "Basic"
const DIGITS: String = "ItemNo"
const GRAYED := Color(0.5, 0.5, 0.5)
const SWEEP_UI: String = "SkillIcon"
const SWEEP: String = "CoolTime"
const SWEEP_LAST_FRAME: int = 15
const COOLDOWN_UI: String = "QuickSlot"
const COOLDOWN_DIGITS: String = "skillCooldownNumber/%d"
## The cooldown number style (the client option soQuickSlotNum, default 2: the yellow 10 × 13 digits; the CW
## Options window has no control for it).
const COOLDOWN_STYLE: int = 2
const COOLDOWN_OVERLAP: float = 2.0
const MINUTES_RIGHT: float = 31.0
const MINUTES_TOP: float = 1.0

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
## Skills on their server cooldown: skill id → [end (Time.get_ticks_msec), length ms].
var cooldowns: Dictionary[int, Array] = {}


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
	# At 0 only chairs and emotion items gray out, without a count; the rest show "0" (ui.md 43).
	var grayed: bool = count == 0 and _grays_when_empty(int(binding[1]))
	draw_texture(sprite.texture, Vector2(0, SIZE.y) - Vector2(sprite.origin), GRAYED if grayed else Color.WHITE)
	if count >= 0 and not grayed:
		_draw_count(mini(count, MAX_COUNT))
	if quick_slot and type == KeyMapData.Type.SKILL:
		_draw_cooldown()


## Chairs (301xxxx) and emotion items (516xxxx) gray out at 0 (KeySlotRenderer__DrawIcon_q).
static func _grays_when_empty(item_id: int) -> bool:
	@warning_ignore("integer_division")
	var group: int = item_id / 10000
	return group == 301 or group == 516


func _process(_delta: float) -> void:
	if quick_slot and int(binding[0]) == KeyMapData.Type.SKILL and cooldowns.has(int(binding[1])):
		queue_redraw()


## The sweep and the time left of the skill's cooldown, if it has one running.
func _draw_cooldown() -> void:
	var cooldown: Array = cooldowns.get(int(binding[1]), [])
	if cooldown.is_empty():
		return
	var total: int = int(cooldown[1])
	var left: int = int(cooldown[0]) - Time.get_ticks_msec()
	if left <= 0 or total <= 0:
		return
	var sweep_layout: UiLayoutData = Assets.ui_layout(SWEEP_UI)
	var frame: int = clampi(int(float(total - left) / total * SWEEP_LAST_FRAME), 0, SWEEP_LAST_FRAME)
	var sweep: SpriteData = sweep_layout.get_named_frame(SWEEP, str(frame)) if sweep_layout != null else null
	if sweep != null and sweep.texture != null:
		draw_texture(sweep.texture, -Vector2(sweep.origin))
	if left >= 60000:
		@warning_ignore("integer_division")
		_draw_number(str(left / 60000), Assets.ui_layout(DIGITS_UI), DIGITS, 0.0, false)
	elif left >= 1000:
		@warning_ignore("integer_division")
		_draw_number(str(left / 1000), Assets.ui_layout(COOLDOWN_UI), COOLDOWN_DIGITS % COOLDOWN_STYLE,
				COOLDOWN_OVERLAP, true)


## [param text]'s digits from [param digits_path] of [param digits], [param overlap] px into each other: centered in
## the slot ([param centered]: at (1 + (32 − w) / 2, (32 − h) / 2 + 1)), else right-aligned to
## [constant MINUTES_RIGHT] at [constant MINUTES_TOP].
func _draw_number(text: String, digits: UiLayoutData, digits_path: String, overlap: float, centered: bool) -> void:
	if digits == null:
		return
	var glyphs: Array[Texture2D] = []
	var width: float = 0.0
	var height: float = 0.0
	for digit: String in text:
		var glyph: SpriteData = digits.get_named_frame(digits_path, digit)
		if glyph == null or glyph.texture == null:
			return
		glyphs.append(glyph.texture)
		width += glyph.texture.get_width()
		height = maxf(height, glyph.texture.get_height())
	width -= overlap * (glyphs.size() - 1)
	var at := Vector2(MINUTES_RIGHT - width, MINUTES_TOP)
	if centered:
		at = Vector2(1.0 + floorf((SIZE.x - width) / 2.0), floorf((SIZE.y - height) / 2.0) + 1.0)
	for glyph: Texture2D in glyphs:
		draw_texture(glyph, at)
		at.x += glyph.get_width() - overlap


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
