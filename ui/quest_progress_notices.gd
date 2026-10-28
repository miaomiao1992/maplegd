## The quest progress notices over the field (decomp/spec/quests.md "Quest progress notice (over the field)"): up to
## 5 slots, each a line "%s %d / %d" in Arial 15 bold #FFC600 with a 1-px black outline (no diagonals), an item notice
## with the item's raw icon (no shadow; its origin ignored) just left of the text. Icon and text are centered
## together across the screen and vertically centered on y = 150 − 20 × slot (the shorter one's leftover space
## rounded up above it: live 2026-10-28_13-05-00), the text centered on a taller icon. A notice appears at
## full alpha and fades linearly to 0 over 3000 ms. The same (quest, item) within those 3000 ms, or the same
## (quest, mob) at any time, reuses its slot (new text, the fade restarted); else the first empty or faded slot
## takes it, and with all 5 busy it's dropped. Slots don't reflow. Bold per live 16-38-17 (the RE read it as M,
## not bold; the width and glyphs match bold). CW's other screen messages
## that share these slots (the Picture Mode lines) keep their own place in the clone.
class_name QuestProgressNotices
extends Control

const SLOTS: int = 5
const FIRST_CENTER_Y: float = 150.0
const SLOT_STEP: float = 20.0
## The text sits this much lower than centered on the icon (live 2026-10-28_13-05-00, measured at 2x).
const TEXT_DROP: float = 1.0
const FADE_MS: float = 3000.0
const FONT_SIZE: int = 15
const COLOR := Color8(0xFF, 0xC6, 0x00)
const FORMAT: String = "%s %d / %d"

## Per slot: its key ("" when free), whether it's a mob notice, and when it appeared (ms).
var _keys: Array[String] = []
var _mob: Array[bool] = []
var _shown_ms: Array[float] = []
var _now_ms: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for index: int in SLOTS:
		var slot := Control.new()
		slot.name = "Slot%d" % index
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.visible = false
		# The icon, the text and its outline fade as one picture (live: the outline fades with the text; separate
		# alphas let the black stamps show through the letters).
		var group := CanvasGroup.new()
		group.name = "Group"
		slot.add_child(group)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_child(icon)
		var text := UiText.new()
		text.name = "Text"
		text.font_size = FONT_SIZE
		text.color = COLOR
		text.outline_color = Color.BLACK
		group.add_child(text)
		add_child(slot)
		_keys.append("")
		_mob.append(false)
		_shown_ms.append(-FADE_MS)


## An item notice: quest [param quest_id], item [param item_id] at [param count] of [param needed].
func show_item(quest_id: int, item_id: int, count: int, needed: int) -> void:
	var item: ItemData = Assets.item(item_id)
	# The raw icon, without the inventory icon's shadow (live 2026-10-28_13-05-00).
	var raw: SpriteAnimationData = item.icon_raw if item != null else null
	var icon: SpriteData = raw.frames[0] if raw != null and not raw.frames.is_empty() else ItemSlot.get_icon(item_id)
	_show(
		"%d:i%d" % [quest_id, item_id],
		false,
		FORMAT % [item.item_name if item != null else "", count, needed],
		icon.texture if icon != null else null,
	)


## A mob notice: quest [param quest_id]'s mob entry [param index] ([param mob_id]) at [param count] of [param needed].
func show_mob(quest_id: int, index: int, mob_id: int, count: int, needed: int) -> void:
	var mob: MobData = Assets.mob(mob_id)
	_show("%d:m%d" % [quest_id, index], true, FORMAT % [mob.mob_name if mob != null else "", count, needed], null)


func _show(key: String, is_mob: bool, line: String, icon_texture: Texture2D) -> void:
	var chosen: int = -1
	for index: int in SLOTS:
		if _keys[index] == key and (is_mob or _now_ms - _shown_ms[index] < FADE_MS):
			chosen = index
			break
	if chosen < 0:
		for index: int in SLOTS:
			if _keys[index].is_empty() or _now_ms - _shown_ms[index] >= FADE_MS:
				chosen = index
				break
	if chosen < 0:
		return
	_keys[chosen] = key
	_mob[chosen] = is_mob
	_shown_ms[chosen] = _now_ms
	var slot: Control = get_node("Slot%d" % chosen)
	var icon: TextureRect = slot.get_node(^"Group/Icon")
	var text: UiText = slot.get_node(^"Group/Text")
	# Loaded here: the HUD is made before the field picks its asset root.
	# Antialiased: a live recording shows smoothed edges (the user, 2026-10-27).
	text.font = Assets.ui_font(FONT_SIZE, true, "arial", true)
	text.text = line
	icon.texture = icon_texture
	icon.visible = icon_texture != null
	var icon_size: Vector2 = icon_texture.get_size() if icon_texture != null else Vector2.ZERO
	var text_width: float = (
		text.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if text.font != null else 0.0
	)
	var text_height: float = text.font.get_height(FONT_SIZE) if text.font != null else float(FONT_SIZE)
	text.size = Vector2(text_width, text_height)
	var block := Vector2(icon_size.x + text_width, maxf(icon_size.y, text_height))
	var center_y: float = FIRST_CENTER_Y - SLOT_STEP * chosen
	slot.position = Vector2(floorf((size.x - block.x) / 2.0), floorf(center_y - block.y / 2.0))
	icon.size = icon_size
	icon.position = Vector2(0, ceilf((block.y - icon_size.y) / 2.0))
	text.position = Vector2(icon_size.x, ceilf((block.y - text_height) / 2.0) + TEXT_DROP)
	(slot.get_node(^"Group") as CanvasGroup).self_modulate.a = 1.0
	slot.visible = true


func _process(delta: float) -> void:
	_now_ms += delta * 1000.0
	for index: int in SLOTS:
		if _keys[index].is_empty():
			continue
		var slot: Control = get_node("Slot%d" % index)
		var left: float = 1.0 - (_now_ms - _shown_ms[index]) / FADE_MS
		if left <= 0.0:
			slot.visible = false
			_keys[index] = ""
		else:
			(slot.get_node(^"Group") as CanvasGroup).self_modulate.a = left
