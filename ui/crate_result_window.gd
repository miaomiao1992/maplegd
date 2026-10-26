## The Mystery Fashion Crate result (decomp/spec/items.md 6, 10 "Mystery Fashion Crate"; UI/UIGachapon.img/MFC,
## 410 × 287): modal and centered. The opened crate's raw icon doubled at box (173, 120) under the reveal:
## EffectNormal (28 × 120 ms), or EffectJackpot (36 × 120 ms) when any item is advanced, its frames anchored at layer
## (72, 63) + the first frame's origin (the frames' centers; M); MFC_advanced plays if any item is advanced, else
## MFC_common. After rewardDelay (2400 ms) the won items show in a centered row: each on "common" (52 × 52) or
## "advanced" (56 × 56, origin (2, 2)) at y = height / 2 − 18, slotSpaceX 10 apart, the icon's base at icon (10, 42)
## of its frame, a hover showing its tooltip. Until then Draw 1 / Draw All are disabled; Close and Esc always close.
## The crates left: Draw All and the use_n badge (min(left, 5) centered on use_n_text (322, 244)) from 2. Its scene
## (res://ui/<client>/CrateResultWindow.tscn, made by [method build_extras]) holds [constant MAX_ITEMS] item slots.
class_name CrateResultWindow
extends Control

signal draw_requested(count: int)

const UI_NAME: String = "UIGachapon"
const SCENE_NAME: String = "CrateResultWindow"
const ROOT: String = "MFC/"
const MAX_ITEMS: int = 5
const BADGE_SIZE: int = 10
const ICON_SCALE: float = 2.0
const COMMON_SOUND: String = "UI/MFC_common"
const ADVANCED_SOUND: String = "UI/MFC_advanced"

## The window's clock (ms; the tests set it).
var now_ms: Callable = func() -> int:
	return Time.get_ticks_msec()
var _left: int = 0
var _items: Array = []
var _reward_at_ms: int = -1
var _tips: Array[ItemToolTip] = []
var _tip_key: String = ""


static func create() -> CrateResultWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as CrateResultWindow
	var window := CrateResultWindow.new()
	window.build_extras()
	return window


func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var back: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	back.name = "Back"
	add_child(back)
	size = back.size
	var box := TextureRect.new()
	box.name = "Box"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(box)
	var effect := SpriteAnimationPlayer.new()
	effect.name = "Effect"
	effect.looping = false
	effect.visible = false
	var first: SpriteAnimationData = layout.get_animation(ROOT + "EffectNormal")
	var origin: Vector2 = (
		Vector2(first.frames[0].origin) if first != null and not first.frames.is_empty() else Vector2.ZERO
	)
	effect.position = Vector2(layout.get_vector(ROOT + "vector:layer")) + origin
	add_child(effect)
	var row := Control.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for index: int in MAX_ITEMS:
		var slot := Control.new()
		slot.name = "Slot%d" % index
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for frame_name: String in ["common", "advanced"]:
			var frame: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "canvas:" + frame_name)
			frame.name = frame_name.capitalize()
			frame.position = -Vector2(layout.get_canvas(ROOT + "canvas:" + frame_name).origin)
			slot.add_child(frame)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		row.add_child(slot)
	for button_name: String in ["Draw1", "DrawAll", "Close"]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name
		add_child(button)
	var badge: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "canvas:use_n")
	badge.name = "Badge"
	badge.position = -Vector2(layout.get_canvas(ROOT + "canvas:use_n").origin)
	add_child(badge)
	var count := UiText.new()
	count.name = "Count"
	count.font = Assets.ui_font(BADGE_SIZE, true)
	count.font_size = BADGE_SIZE
	count.color = Color.WHITE
	count.size = Vector2(30, BADGE_SIZE + 4)
	add_child(count)


func _ready() -> void:
	var close: TextureButton = get_node_or_null(^"Close")
	if close == null:
		return
	for button_name: String in ["Draw1", "DrawAll", "Close"]:
		Hud.add_button_sounds(get_node(button_name) as TextureButton)
	close.pressed.connect(queue_free)
	(get_node(^"Draw1") as TextureButton).pressed.connect(
		func() -> void:
			draw_requested.emit(1),
	)
	(get_node(^"DrawAll") as TextureButton).pressed.connect(
		func() -> void:
			draw_requested.emit(mini(_left, CrateUseDialog.MAX_DRAW)),
	)
	mouse_exited.connect(
		func() -> void:
			_update_tip(-1),
	)


## Shows crate [param crate_id]'s [param items] ([item id, tier]) with [param left] crates left: the reveal, then
## the row.
func show_result(crate_id: int, items: Array, left: int) -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	_items = items
	_left = left
	var jackpot: bool = items.any(
		func(won: Variant) -> bool:
			return int((won as Array)[1]) == 1,
	)
	var effect: SpriteAnimationPlayer = get_node(^"Effect")
	effect.animation = layout.get_animation(ROOT + ("EffectJackpot" if jackpot else "EffectNormal"))
	effect.visible = true
	effect.restart()
	if not effect.finished.is_connected(effect.hide):
		effect.finished.connect(effect.hide)
	Sfx.play(self, ADVANCED_SOUND if jackpot else COMMON_SOUND)
	var box: TextureRect = get_node(^"Box")
	var crate: ItemData = Assets.item(crate_id)
	var raw: SpriteAnimationData = null
	if crate != null:
		raw = crate.icon_raw if crate.icon_raw != null else crate.icon
	var art: SpriteData = raw.frames[0] if raw != null and not raw.frames.is_empty() else null
	box.texture = art.texture if art != null else null
	if art != null:
		box.size = art.texture.get_size() * ICON_SCALE
	box.position = Vector2(layout.get_vector(ROOT + "vector:box"))
	box.visible = true
	(get_node(^"Row") as CanvasItem).visible = false
	_reward_at_ms = int(now_ms.call()) + int(str(layout.get_value(ROOT + "rewardDelay", "2400")))
	_set_busy(true)


func _process(_delta: float) -> void:
	if _reward_at_ms >= 0 and int(now_ms.call()) >= _reward_at_ms:
		_reward_at_ms = -1
		_show_row()
		_set_busy(false)


## The won items in a centered row.
func _show_row() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	(get_node(^"Box") as CanvasItem).visible = false
	var row: Control = get_node(^"Row")
	row.visible = true
	var common: SpriteData = layout.get_canvas(ROOT + "canvas:common")
	var frame_width: float = common.texture.get_size().x if common != null else 52.0
	var pitch: float = frame_width + float(str(layout.get_value(ROOT + "slotSpaceX", "10")))
	var shown: int = mini(_items.size(), MAX_ITEMS)
	var left: float = floorf((size.x - (pitch * shown - float(str(layout.get_value(ROOT + "slotSpaceX", "10"))))) / 2.0)
	var top: float = floorf(size.y / 2.0) + float(str(layout.get_value(ROOT + "slotY", "-18")))
	var icon_at := Vector2(layout.get_vector(ROOT + "vector:icon"))
	for index: int in MAX_ITEMS:
		var slot: Control = row.get_node("Slot%d" % index)
		slot.visible = index < shown
		if not slot.visible:
			continue
		var won: Array = _items[index]
		var advanced: bool = int(won[1]) == 1
		slot.position = Vector2(left + pitch * index, top)
		slot.size = Vector2(frame_width, frame_width)
		(slot.get_node(^"Common") as CanvasItem).visible = not advanced
		(slot.get_node(^"Advanced") as CanvasItem).visible = advanced
		var icon: TextureRect = slot.get_node(^"Icon")
		var art: SpriteData = ItemSlot.get_icon(int(won[0]))
		icon.texture = art.texture if art != null else null
		if art != null:
			icon.size = art.texture.get_size()
			icon.position = icon_at - Vector2(art.origin)


func _set_busy(busy: bool) -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var all: bool = _left >= 2 and int(layout.get_value(ROOT + "use_n_enable", 1)) != 0
	(get_node(^"Draw1") as TextureButton).disabled = busy or _left < 1
	(get_node(^"DrawAll") as TextureButton).disabled = busy or not all
	(get_node(^"Badge") as CanvasItem).visible = all
	var count: UiText = get_node(^"Count")
	count.visible = all
	count.text = str(mini(_left, CrateUseDialog.MAX_DRAW))
	var center := Vector2(layout.get_vector(ROOT + "vector:use_n_text"))
	count.position = Vector2(
		center.x - floorf(count.font.get_string_size(count.text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_SIZE).x / 2.0),
		center.y,
	)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion == null:
		return
	var row: Control = get_node(^"Row")
	var hovered: int = -1
	if row.visible:
		for index: int in MAX_ITEMS:
			var slot: Control = row.get_node("Slot%d" % index)
			if slot.visible and Rect2(slot.position, slot.size).has_point(motion.position):
				hovered = index
	_update_tip(hovered)


func _update_tip(hovered: int) -> void:
	var entry: Array = [int((_items[hovered] as Array)[0]), 1] if hovered >= 0 and hovered < _items.size() else []
	_tip_key = ItemToolTip.update_hover(self, _tips, _tip_key, "%d:%s" % [hovered, str(entry)], entry, { }, null, false)
