## One 32 × 32 key slot of the key binding window or the quick slot (decomp/spec/ui-drawing.md "Key bindings",
## "Quick slot"; KeySlotRenderer): a menu / action / face binding draws KeyBindings.img's "icon/<id>" (the key face
## with its caption) at the slot; a skill its icon and an item its icon, each at the slot + (0, 32) − its origin,
## an item with its total count in Basic's ItemNo digits at (0, 20), capped at 9999. [member quick_slot] draws an
## unusable skill with its disabled icon and an item the inventory has none of grayed, and a skill on its server
## cooldown (an item on its own, a live capture 2026-10-30) with SkillIcon's "CoolTime" sweep (frame
## (int)((total − left) / total × 15)) and what is left: whole minutes in ItemNo digits from 60 s (right-aligned to
## x 31 at y 1), else whole seconds in QuickSlot's "skillCooldownNumber" style [constant COOLDOWN_STYLE] (centered
## at (1 + (32 − w) / 2, (32 − h) / 2 + 1), two digits overlapping 2 px; ui-drawing.md "Quick slot").
## A Final Attack skill (in the quick slot and Key Bindings alike) shows QuickSlot's looping "triggerEffect" outline
## while the Final Attack proc (CTS 101's n) is that skill, else SkillIcon's "Disable/1" red tint; re-checked every
## frame, and a re-shown outline continues its loop (ui.md "Controller" 6). [member gray_copy] draws a grayed copy
## (a layer slot repeating Jump, ui.md "Controller" 7e).
## The look is nodes made once on an internal canvas, filled after a change: a running cooldown fills them again only
## when its sweep frame or shown number changes. Only quick-slot skills and Final Attack skills process per frame.
class_name KeySlot
extends NodeCanvasControl

const GRAY_SHADER: Shader = preload("res://ui/key_slot_gray.gdshader")
const SIZE := Vector2(32, 32)
const ICONS: String = "icon"
const COUNT_AT := Vector2(0, 20)
const MAX_COUNT: int = 9999
const DIGITS_UI: String = "Basic"
const DIGITS: String = "ItemNo"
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
const EFFECT_UI: String = "QuickSlot"
const EFFECT: String = "triggerEffect"
const UNARMED: String = "Disable/1"
## [method _get_cooldown_look] without a cooldown running.
const NO_COOLDOWN := Vector2i(-1, 0)
const KEY_LABEL_AT := Vector2(2, 2)

## [type, id] ([enum KeyMapData.Type]).
var binding: Array = [KeyMapData.Type.NONE, 0]:
	set(value):
		binding = value
		_update_processing()
		queue_repaint()
## The key binding image (for the function icons).
var layout: UiLayoutData
## The character's items (tab → slot → [item id, count]) and stats, for counts and usability.
var inventory: Dictionary[int, Dictionary] = { }
var stats: CharacterStats
var quick_slot: bool = false:
	set(value):
		quick_slot = value
		_update_processing()
## Skills on their server cooldown: skill id → [end (Time.get_ticks_msec), length ms].
var cooldowns: Dictionary[int, Array] = { }
## Items on their cooldown: item or shared group id → [end (Time.get_ticks_msec), length ms]
## ([member ItemWindow.cooldowns]).
var item_cooldowns: Dictionary[int, Array] = { }
## The quick slot's key label ("key/<code>"), at [constant KEY_LABEL_AT]: over the icon and the count, under the
## cooldown's sweep and digits (ui-drawing.md "Quick Slot", draw order). It shows on an empty slot too.
var key_label: Texture2D:
	set(value):
		key_label = value
		queue_repaint()
## Draws the icon grayed (a duplicate Jump on a trigger layer).
var gray_copy: bool = false:
	set(value):
		gray_copy = value
		queue_repaint()

var _effect := UiAnimation.new()
var _unarmed := TextureRect.new()
## Whether the binding is a Final Attack skill (its outline or tint is re-checked every frame).
var _final_attack: bool = false
## The cooldown look last filled: (sweep frame, number) from [method _get_cooldown_look].
var _cooldown_look := NO_COOLDOWN


## Filled by [method _build_canvas].
var _count_digits: Array[TextureRect] = []
var _number_digits: Array[TextureRect] = []

var _icon: TextureRect
var _cash: TextureRect
var _label: TextureRect
var _sweep: TextureRect


## The look's nodes, made once, in drawing order: the icon, the count's digits, the cash badge, the key label, the
## cooldown sweep, then the cooldown number's digits (more made when a longer number shows).
func _build_canvas() -> void:
	_icon = UiNodeCanvas.pooled_texture(_canvas)
	for index: int in str(MAX_COUNT).length():
		_count_digits.append(UiNodeCanvas.pooled_texture(_canvas))
	_cash = UiNodeCanvas.pooled_texture(_canvas)
	_label = UiNodeCanvas.pooled_texture(_canvas)
	_sweep = UiNodeCanvas.pooled_texture(_canvas)
	for index: int in 2:
		_number_digits.append(UiNodeCanvas.pooled_texture(_canvas))


func _init() -> void:
	super(false)
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effect.name = "FinalAttackEffect"
	_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effect.visible = false
	add_child(_effect)
	_unarmed.name = "FinalAttackUnarmed"
	_unarmed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unarmed.visible = false
	add_child(_unarmed)


func _ready() -> void:
	var effect_layout: UiLayoutData = Assets.ui_layout(EFFECT_UI)
	_effect.animation = effect_layout.get_animation(EFFECT) if effect_layout != null else null
	var icons: UiLayoutData = Assets.ui_layout(SWEEP_UI)
	var tint: SpriteData = icons.get_canvas(UNARMED) if icons != null else null
	if tint != null:
		_unarmed.texture = tint.texture
		_unarmed.position = -Vector2(tint.origin)
	# Entering the tree turned processing on (the script has _process).
	_update_processing()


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


## Fills the nodes on the internal canvas (the ones the look doesn't use hidden).
func _repaint() -> void:
	UiNodeCanvas.hide_from(_canvas, 0)
	_cooldown_look = NO_COOLDOWN
	if key_label != null:
		UiNodeCanvas.show_texture(_label, key_label, KEY_LABEL_AT)
	var type: int = int(binding[0])
	if type == KeyMapData.Type.NONE:
		return
	var count: int = _count_items() if type == KeyMapData.Type.ITEM else -1
	var unusable: bool = quick_slot and type == KeyMapData.Type.SKILL and not _can_use_skill()
	var sprite: SpriteData = get_icon(binding, layout, unusable)
	if sprite == null or sprite.texture == null:
		return
	# At 0 only chairs and emotion items gray out, without a count; the rest show "0" (ui.md 43).
	var grayed: bool = gray_copy or count == 0 and _grays_when_empty(int(binding[1]))
	UiNodeCanvas.show_texture(_icon, sprite.texture, Vector2(0, SIZE.y) - Vector2(sprite.origin))
	# The client's gray copy: the icon's luma, opaque, cut to 4 bits a channel (a live screenshot of the gray
	# Jump, 2026-10-25).
	_icon.material = _get_gray() if grayed else null
	if count >= 0 and not grayed and not gray_copy:
		_add_count(mini(count, MAX_COUNT))
	# Cash items carry the "C" badge here too (KeySlotRenderer draws through the shared icon drawer).
	if type == KeyMapData.Type.ITEM and ItemSlot.is_cash(int(binding[1])):
		var item_layout: UiLayoutData = Assets.ui_layout(ItemSlot.ITEM_UI)
		var cash: SpriteData = item_layout.get_canvas(ItemSlot.CASH_BADGE) if item_layout != null else null
		if cash != null:
			UiNodeCanvas.show_texture(_cash, cash.texture, SIZE - Vector2(cash.origin))
	if quick_slot and (type == KeyMapData.Type.SKILL or type == KeyMapData.Type.ITEM):
		_add_cooldown()


## Chairs (301xxxx) and emotion items (516xxxx) gray out at 0 (KeySlotRenderer__DrawIcon_q).
static func _grays_when_empty(item_id: int) -> bool:
	@warning_ignore("integer_division")
	var group: int = item_id / 10000
	return group == 301 or group == 516


## Processes only a binding that can change by itself: a quick-slot skill or item (its cooldown) or a Final Attack
## skill.
func _update_processing() -> void:
	var skill_bound: bool = int(binding[0]) == KeyMapData.Type.SKILL
	var skill: SkillData = Assets.skill(int(binding[1])) if skill_bound else null
	_final_attack = skill != null and skill.is_final_attack()
	var item_bound: bool = int(binding[0]) == KeyMapData.Type.ITEM
	set_process((skill_bound or item_bound) and quick_slot or _final_attack)
	_show_final_attack()


func _process(_delta: float) -> void:
	if quick_slot and _get_cooldown_look() != _cooldown_look:
		queue_repaint()
	if _final_attack:
		_show_final_attack()


## The Final Attack outline (armed) or red tint (not armed) on a Final Attack skill's slot.
func _show_final_attack() -> void:
	var armed: bool = _final_attack and stats != null and stats.temporary.get_n(TemporaryStats.FINAL_ATTACK) == int(
			binding[1]
		)
	_effect.visible = armed
	_unarmed.visible = _final_attack and not armed


## The quick-slot skill's or item's cooldown as it shows: (the sweep frame, the number: whole minutes as −m, whole seconds as
## s, 0 for none); [constant NO_COOLDOWN] without one running.
func _get_cooldown_look() -> Vector2i:
	var cooldown: Array = _get_cooldown()
	if cooldown.is_empty():
		return NO_COOLDOWN
	var total: int = int(cooldown[1])
	var left: int = int(cooldown[0]) - Time.get_ticks_msec()
	if left <= 0 or total <= 0:
		return NO_COOLDOWN
	var frame: int = clampi(int(float(total - left) / total * SWEEP_LAST_FRAME), 0, SWEEP_LAST_FRAME)
	@warning_ignore("integer_division")
	var number: int = -(left / 60000) if left >= 60000 else left / 1000
	return Vector2i(frame, number)


## The skill's or item's running cooldown entry, empty for none (an item's under its shared group).
func _get_cooldown() -> Array:
	if int(binding[0]) == KeyMapData.Type.ITEM:
		var item: ItemData = Assets.item(int(binding[1]))
		return item_cooldowns.get(ItemWindow.get_cooldown_group(item), []) if item != null else []
	return cooldowns.get(int(binding[1]), [])


## The sweep and the time left of the skill's or item's cooldown, if it has one running (remembered as the shown look).
func _add_cooldown() -> void:
	_cooldown_look = _get_cooldown_look()
	if _cooldown_look == NO_COOLDOWN:
		return
	var sweep_layout: UiLayoutData = Assets.ui_layout(SWEEP_UI)
	var frame: int = _cooldown_look.x
	var sweep: SpriteData = sweep_layout.get_named_frame(SWEEP, str(frame)) if sweep_layout != null else null
	if sweep != null and sweep.texture != null:
		UiNodeCanvas.show_texture(_sweep, sweep.texture, -Vector2(sweep.origin))
	if _cooldown_look.y < 0:
		_add_number(str(-_cooldown_look.y), Assets.ui_layout(DIGITS_UI), DIGITS, 0.0, false)
	elif _cooldown_look.y > 0:
		_add_number(
			str(_cooldown_look.y),
			Assets.ui_layout(COOLDOWN_UI),
			COOLDOWN_DIGITS % COOLDOWN_STYLE,
			COOLDOWN_OVERLAP,
			true,
		)


## [param text]'s digits from [param digits_path] of [param digits], [param overlap] px into each other: centered in
## the slot ([param centered]: at (1 + (32 − w) / 2, (32 − h) / 2 + 1)), else right-aligned to
## [constant MINUTES_RIGHT] at [constant MINUTES_TOP].
func _add_number(text: String, digits: UiLayoutData, digits_path: String, overlap: float, centered: bool) -> void:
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
	while _number_digits.size() < glyphs.size():
		_number_digits.append(UiNodeCanvas.pooled_texture(_canvas))
	for index: int in glyphs.size():
		UiNodeCanvas.show_texture(_number_digits[index], glyphs[index], at)
		at.x += glyphs[index].get_width() - overlap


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


func _add_count(count: int) -> void:
	var digits: UiLayoutData = Assets.ui_layout(DIGITS_UI)
	if digits == null:
		return
	var x: float = COUNT_AT.x
	var shown: int = 0
	for digit: String in str(count):
		var glyph: SpriteData = digits.get_canvas("%s/%s" % [DIGITS, digit])
		if glyph == null or glyph.texture == null:
			continue
		UiNodeCanvas.show_texture(_count_digits[shown], glyph.texture, Vector2(x, COUNT_AT.y) - Vector2(glyph.origin))
		shown += 1
		x += glyph.texture.get_width()


static var _gray: ShaderMaterial


static func _get_gray() -> ShaderMaterial:
	if _gray == null:
		_gray = ShaderMaterial.new()
		_gray.shader = GRAY_SHADER
	return _gray
