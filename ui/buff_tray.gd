## The buff icons in the top-right corner (decomp/spec/ui.md 51-54, ui-drawing.md "Buff icon tray"; measured on live
## CW): one icon per buff (reason), the newest leftmost (a recast moves it there; Dark Sight keeps its place), icon n at
## (W − 35 − 32 × (n % per row), 3 + 32 × (n / per row)), touching. Each draws the skill's icon at alpha 210, with
## SkillIcon's "CoolTime/k" shade rising as it runs out (k = min(15, left / (length / 16))); the time left in whole
## minutes from 60 s (Basic's ItemNo digits from (0, 20)), whole seconds from 5 s (QuickSlot's yellow
## "skillCooldownNumber/2" digits centered, overlapping 2 px), nothing under 5 s; once it drops to 3 s the icon fades
## 210 → 64 every 500 ms. Hovering shows the skill tooltip at the cursor (kept on screen); right-clicking asks to cancel
## the buff (at most every 200 ms). Redrawn every 90 ms. An item buff (reason −item id) draws BuffIcon.img IconBase/0
## with the item's iconRaw centered on it (ignoring origins) and shows the item tooltip.
## Each icon is a [BuffTray.IconView] of nodes made once (more when more buffs show) and filled in place.
class_name BuffTray
extends Control


## One buff icon's nodes on the internal canvas, in drawing order: the icon, the CoolTime shade and the time's digits
## (up to four minutes digits or two seconds digits).
class IconView:
	var icon: TextureRect
	var gauge: TextureRect
	var digits: Array[TextureRect] = []


	func _init(holder: Control) -> void:
		icon = UiNodeCanvas.pooled_texture(holder)
		gauge = UiNodeCanvas.pooled_texture(holder)
		for index: int in str(MAX_MINUTES).length():
			digits.append(UiNodeCanvas.pooled_texture(holder))


	## Hides every node (an unused icon).
	func clear() -> void:
		icon.visible = false
		gauge.visible = false
		for digit: TextureRect in digits:
			digit.visible = false


## Right-clicked: cancel the buff [param skill_id].
signal cancel_requested(skill_id: int)

const ICON_SIZE: float = 32.0
const FROM_RIGHT: float = 35.0
const TOP: float = 3.0
const HIT_FROM_RIGHT: float = 3.0
## Icons per row by screen width: [below this width, per row], else [constant WIDE_PER_ROW].
const PER_ROW_BY_WIDTH: Array[Vector2i] = [
	Vector2i(1024, 24),
	Vector2i(1280, 31),
	Vector2i(1366, 39),
	Vector2i(1920, 42),
]
const WIDE_PER_ROW: int = 59
const ICON_ALPHA: float = 210.0 / 255.0
const BLINK_ALPHA: float = 64.0 / 255.0
const BLINK_FROM_MS: int = 3000
const BLINK_PERIOD_MS: int = 500
const TEXT_FROM_MS: int = 5000
const UPDATE_MS: float = 90.0
const GAUGE_UI: String = "SkillIcon"
const GAUGE: String = "CoolTime"
const GAUGE_STEPS: int = 16
const GAUGE_LAST: int = 15
const MINUTES_UI: String = "Basic"
const MINUTES: String = "ItemNo"
const MINUTES_AT := Vector2(0, 20)
const SECONDS_UI: String = "QuickSlot"
const SECONDS: String = "skillCooldownNumber/2"
const SECONDS_OVERLAP: int = 2
const MAX_MINUTES: int = 9998
const CANCEL_GAP_MS: int = 200
const ITEM_BASE_UI: String = "BuffIcon"
const ITEM_BASE: String = "IconBase/0"

## The character's temporary stats and skill levels (the tooltip's level).
var temporary: TemporaryStats
var stats: CharacterStats
## The field's time (ms), which the stats' ends are in.
var get_now: Callable = func() -> int:
	return 0
## Where the tooltip goes.
var tool_tip_layer: Control

## Composed item-buff icons by item id (null: no art).
var _item_icons: Dictionary[int, Texture2D] = { }
## Reasons, oldest first (icon n counts from the right), and each one's full length (ms;
## [constant TemporaryStats.NO_END] for toggles).
var _order: Array[int] = []
var _lengths: Dictionary[int, int] = { }
var _since_update_ms: float = 0.0
var _tool_tip: Control
var _tool_tip_reason: int = 0
var _last_cancel_ms: int = -CANCEL_GAP_MS
## Each reason's time left at the last update, and when its blink started.
var _last_left: Dictionary[int, int] = { }
var _blink_start: Dictionary[int, int] = { }
## The icons' nodes, newest first (grown when more buffs show, never freed).
var _views: Array[IconView] = []


## The internal holder of the icons' nodes ([UiNodeCanvas]); the first look is made at the end of the frame.
var _canvas: Control = _make_canvas()
var _repaint_queued: bool = false


func _make_canvas() -> Control:
	var canvas: Control = UiNodeCanvas.make_canvas(self)
	_queue_repaint()
	# The look follows the size (a drawn control redrew on a resize).
	resized.connect(_queue_repaint)
	return canvas


## Fills the nodes at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_repaint.call_deferred()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The server set buffs: reason → length (ms). Each becomes the newest (leftmost), but Dark Sight keeps its place.
func note_set(lengths: Dictionary[int, int]) -> void:
	for reason: int in lengths:
		_lengths[reason] = lengths[reason]
		if reason == TemporaryStats.DARK_SIGHT_SKILL and reason in _order:
			continue
		_order.erase(reason)
		_order.append(reason)
	_queue_repaint()


func _process(delta: float) -> void:
	_since_update_ms += delta * 1000.0
	if _since_update_ms >= UPDATE_MS:
		_since_update_ms = 0.0
		_queue_repaint()
	_update_tool_tip()


## The reasons shown, oldest first (the ones the stats still hold).
func _get_shown() -> Array[int]:
	var held: Dictionary[int, int] = temporary.get_reasons() if temporary != null else { }
	for reason: int in _order.duplicate():
		if not held.has(reason):
			_order.erase(reason)
			_lengths.erase(reason)
			_last_left.erase(reason)
			_blink_start.erase(reason)
	return _order


func _get_per_row() -> int:
	for entry: Vector2i in PER_ROW_BY_WIDTH:
		if size.x < entry.x:
			return entry.y
	return WIDE_PER_ROW


func _get_icon_position(index: int) -> Vector2:
	var per_row: int = _get_per_row()
	@warning_ignore("integer_division")
	return Vector2(size.x - FROM_RIGHT - ICON_SIZE * (index % per_row), TOP + ICON_SIZE * (index / per_row))


## Fills the icons' nodes (the unused ones hidden).
func _repaint() -> void:
	_repaint_queued = false
	var ends: Dictionary[int, int] = temporary.get_reasons() if temporary != null else { }
	var now: int = get_now.call()
	var shown: Array[int] = _get_shown()
	while _views.size() < shown.size():
		_views.append(IconView.new(_canvas))
	for index: int in _views.size():
		var view: IconView = _views[index]
		view.clear()
		if index >= shown.size():
			continue
		var reason: int = shown[index]
		var end: int = ends.get(reason, TemporaryStats.NO_END)
		var left: int = -1 if end == TemporaryStats.NO_END else maxi(end - now, 0)
		_update_blink(reason, left)
		_show_icon(view, _get_icon_position(index), reason, left, int(_lengths.get(reason, TemporaryStats.NO_END)))


## Starts the blink when [param left] crosses 3000 ms (an icon set with less never blinks) and stops it when a
## refresh brings it back above.
func _update_blink(reason: int, left: int) -> void:
	var before: int = int(_last_left.get(reason, -1))
	_last_left[reason] = left
	if left < 0 or left > BLINK_FROM_MS:
		_blink_start.erase(reason)
	elif before > BLINK_FROM_MS and not _blink_start.has(reason):
		_blink_start[reason] = Time.get_ticks_msec()


## One buff's icon at [param at]: [param left] ms of [param length] (−1 / [constant TemporaryStats.NO_END] for a
## toggle: no shade, no time).
func _show_icon(view: IconView, at: Vector2, reason: int, left: int, length: int) -> void:
	var alpha: float = ICON_ALPHA
	if _blink_start.has(reason):
		var phase: float = (
			float((Time.get_ticks_msec() - int(_blink_start[reason])) % BLINK_PERIOD_MS) / BLINK_PERIOD_MS
		)
		alpha = lerpf(ICON_ALPHA, BLINK_ALPHA, phase)
	if reason < 0:
		if not _show_item_icon(view.icon, at, -reason, alpha):
			return
	else:
		var skill: SkillData = Assets.skill(reason)
		if skill == null or skill.icon == null or skill.icon.texture == null:
			return
		UiNodeCanvas.show_texture(view.icon, skill.icon.texture, at, Color(1, 1, 1, alpha))
	if left < 0 or length <= 0:
		return
	@warning_ignore("integer_division")
	var step: int = maxi(length / GAUGE_STEPS, 1)
	@warning_ignore("integer_division")
	var gauge_frame: int = mini(GAUGE_LAST, left / step)
	var gauges: UiLayoutData = Assets.ui_layout(GAUGE_UI)
	var gauge: SpriteData = gauges.get_named_frame(GAUGE, str(gauge_frame)) if gauges != null else null
	if gauge != null and gauge.texture != null:
		UiNodeCanvas.show_texture(view.gauge, gauge.texture, at)
	if left >= 60000:
		@warning_ignore("integer_division")
		_show_minutes(view, str(mini(left / 60000, MAX_MINUTES)), at + MINUTES_AT)
	elif left >= TEXT_FROM_MS:
		@warning_ignore("integer_division")
		_show_seconds(view, str(left / 1000), at)


## An item buff's icon (ui-drawing.md "Buff icon tray"): a 32 × 32 canvas of IconBase/0 with the item's iconRaw
## drawn over it centered (Canvas.dll's copy at alpha 255 is source-over: the base shows through the icon's transparent
## pixels; RE 2026-10-23, VER-04), the whole canvas at [param alpha]. False when there is no art.
func _show_item_icon(shown_rect: TextureRect, at: Vector2, item_id: int, alpha: float) -> bool:
	if not _item_icons.has(item_id):
		_item_icons[item_id] = _compose_item_icon(item_id)
	var icon: Texture2D = _item_icons[item_id]
	if icon == null:
		return false
	UiNodeCanvas.show_texture(shown_rect, icon, at, Color(1, 1, 1, alpha))
	return true


## Builds [method _show_item_icon]'s canvas once per item; null without art.
static func _compose_item_icon(item_id: int) -> Texture2D:
	var item: ItemData = Assets.item(item_id)
	var layout: UiLayoutData = Assets.ui_layout(ITEM_BASE_UI)
	var base: SpriteData = layout.get_canvas(ITEM_BASE) if layout != null else null
	if item == null or item.icon_raw == null or item.icon_raw.frames.is_empty() or base == null:
		return null
	var canvas: Image = base.texture.get_image()
	canvas.convert(Image.FORMAT_RGBA8)
	var icon: Image = item.icon_raw.frames[0].texture.get_image()
	icon.convert(Image.FORMAT_RGBA8)
	var icon_size: int = int(ICON_SIZE)
	@warning_ignore("integer_division")
	var offset := Vector2i(maxi(0, (icon_size - icon.get_width()) / 2), maxi(0, (icon_size - icon.get_height()) / 2))
	canvas.blend_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), offset)
	return ImageTexture.create_from_image(canvas)


## Minutes in ItemNo digits from [param at], touching.
func _show_minutes(view: IconView, text: String, at: Vector2) -> void:
	var digits: UiLayoutData = Assets.ui_layout(MINUTES_UI)
	var x: float = at.x
	for index: int in text.length():
		var glyph: SpriteData = digits.get_named_frame(MINUTES, text[index]) if digits != null else null
		if glyph == null or glyph.texture == null:
			return
		UiNodeCanvas.show_texture(view.digits[index], glyph.texture, Vector2(x, at.y))
		x += glyph.texture.get_width()


## Seconds in the style-2 cooldown digits: one centered at (16 − w / 2, 16 − h / 2); two with the tens at
## ((32 − (wt + wu)) / 2 + 1, (32 − h) / 2 + 1) and the units 2 px into it (ui-drawing.md "Buff icon tray").
func _show_seconds(view: IconView, text: String, at: Vector2) -> void:
	var digits: UiLayoutData = Assets.ui_layout(SECONDS_UI)
	var glyphs: Array[Texture2D] = []
	for digit: String in text:
		var glyph: SpriteData = digits.get_named_frame(SECONDS, digit) if digits != null else null
		if glyph == null or glyph.texture == null:
			return
		glyphs.append(glyph.texture)
	if glyphs.size() == 1:
		@warning_ignore("integer_division")
		UiNodeCanvas.show_texture(
			view.digits[0],
			glyphs[0],
			at + Vector2(16 - glyphs[0].get_width() / 2, 16 - glyphs[0].get_height() / 2),
		)
		return
	@warning_ignore("integer_division")
	var x: int = (32 - (glyphs[0].get_width() + glyphs[1].get_width())) / 2 + 1
	@warning_ignore("integer_division")
	var y: int = (32 - glyphs[0].get_height()) / 2 + 1
	UiNodeCanvas.show_texture(view.digits[0], glyphs[0], at + Vector2(x, y))
	UiNodeCanvas.show_texture(view.digits[1], glyphs[1], at + Vector2(x + glyphs[0].get_width() - SECONDS_OVERLAP, y))


## The reason whose icon is under [param at] (local), 0 for none: index (W − 3 − x) / 32 + per row × ((y − 3) / 32),
## so the area sits 1 px right of the art.
func _get_reason_at(at: Vector2) -> int:
	var column: int = floori((size.x - HIT_FROM_RIGHT - at.x) / ICON_SIZE)
	var row: int = floori((at.y - TOP) / ICON_SIZE)
	var per_row: int = _get_per_row()
	if at.x > size.x - HIT_FROM_RIGHT or at.y < TOP or column >= per_row:
		return 0
	var index: int = column + per_row * row
	var shown: Array[int] = _get_shown()
	return shown[index] if index < shown.size() else 0


## Whether nothing of the UI is over the tray at the mouse (windows above take the mouse).
func _is_mouse_free() -> bool:
	var hovered: Control = get_viewport().gui_get_hovered_control()
	return hovered == null or hovered.is_ancestor_of(self)


func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_RIGHT or not _is_mouse_free():
		return
	var reason: int = _get_reason_at(get_local_mouse_position())
	if reason == 0:
		return
	get_viewport().set_input_as_handled()
	var now: int = Time.get_ticks_msec()
	if now - _last_cancel_ms >= CANCEL_GAP_MS:
		_last_cancel_ms = now
		cancel_requested.emit(reason)


## Shows the hovered buff's skill tooltip at the cursor, kept on the screen.
func _update_tool_tip() -> void:
	var reason: int = _get_reason_at(get_local_mouse_position()) if visible and _is_mouse_free() else 0
	if reason != _tool_tip_reason:
		_tool_tip_reason = reason
		if is_instance_valid(_tool_tip):
			_tool_tip.queue_free()
		_tool_tip = null
		var skill: SkillData = Assets.skill(reason) if reason > 0 else null
		var item: ItemData = Assets.item(-reason) if reason < 0 else null
		if skill != null and tool_tip_layer != null:
			_tool_tip = SkillToolTip.show_skill(skill, stats.get_skill_level(reason) if stats != null else 1)
			tool_tip_layer.add_child(_tool_tip)
		elif item != null and tool_tip_layer != null:
			_tool_tip = ItemToolTip.show_item(item)
			tool_tip_layer.add_child(_tool_tip)
	if not is_instance_valid(_tool_tip):
		return
	# The tray covers the HUD (the tooltip layer has no size of its own) at the same origin.
	var screen: Vector2 = size
	var at: Vector2 = get_local_mouse_position()
	at = Vector2(
		clampf(at.x, 0.0, maxf(screen.x - _tool_tip.size.x - 1.0, 0.0)),
		clampf(at.y, 0.0, maxf(screen.y - _tool_tip.size.y - 1.0, 0.0)),
	)
	_tool_tip.position = at.floor()
