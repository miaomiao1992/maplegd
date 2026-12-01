## The Cash Shop's beauty preview (login-and-channels.md 7 "Beauty preview"; UI/CashShopUI.img/BeautyPreview): under
## the 2-row grid on Beauty Hairstyles / Faces, the selected coupon's styles from the server's pool for your gender.
## - The coupon's name in Arial 12 bold black at (471, 398); reset (665, 397) goes back to the opening coloring.
## - Slots 5 × 2 visible, 136 × 118 apart from (464, 427) on canvas:slot, the VScr4 bar at (1145, 427), 232 long. A
##   slot shows the preview character's look stripped of its equips, in Coat 1047088 and Pants 1067077, with the
##   style in the palette's color: a hair on the whole character (feet at (69, 99), facing left), a face as the
##   region (−32, −74)–(25, −23) around the feet doubled into a 114 × 102 layer at (10, 7). Your gender's mark
##   (saleEntry/male | female) at (110, 98) for a gendered style. A hover shows the style's name at the cursor +
##   (0, 40); a double-click tries it on the preview (again: off).
## - Normal: the hair's 8 / the lenses' 9 swatches (15 × 14, 17 apart from x 746 / 730 at y 398), the pick with its
##   check (selected/i, kept in Blend). Color Blend: the base and add drop boxes (953 / 1107, 396), their lists of 8
##   (the pick checked, the other list's pick disabled), the chosen chips, the amounts "%d%%" (Arial 11 white at 963 /
##   1117, 398: add = the slider + 1, base = 100 − add) and the HScr4 slider (1007, 398), 98 long. A click in
##   selectedPalette (Normal) or selectedPaletteMix (Blend) switches; the cyan frame marks the mode. A blended style
##   is the mixed id ([ColorMix]). It opens in Blend for a mixed hair / face on the preview, else in Normal with its
##   color. Nothing is sent.
## The scene's BeautyPreview group (the image's art and buttons) gets this script; [method build_extras] adds the
## slots, the swatches, the texts, the bars and the tooltip.
class_name CashShopBeautyPreview
extends Control

signal style_tried(category: String, style_id: int)

const ROOT: String = "BeautyPreview/"
const UI_NAME: String = "CashShopUI"
const SLOT_ORIGIN := Vector2(464, 427)
const SLOT_PITCH := Vector2(136, 118)
const COLUMNS: int = 5
const ROWS: int = 2
const HAIR_FEET := Vector2(69, 99)
const FACE_AT := Vector2(10, 7)
const FACE_REGION := Rect2(-32, -74, 57, 51)
const FACE_SCALE: float = 2.0
const GENDER_AT := Vector2(110, 98)
const SCROLL_AT := Vector2(1145, 427)
const SCROLL_LENGTH: float = 232.0
const COAT: int = 1047088
const PANTS: int = 1067077
const NAME_AT := Vector2(471, 398)
const SWATCH_Y: float = 398.0
const SWATCH_STEP: float = 17.0
const HAIR_SWATCH_X: float = 746.0
const FACE_SWATCH_X: float = 730.0
const HAIR_COLORS: int = 8
const FACE_COLORS: int = 9
const BLEND_COLORS: int = 8
const BASE_AMOUNT_AT := Vector2(963, 398)
const ADD_AMOUNT_AT := Vector2(1117, 398)
const SLIDER_AT := Vector2(1007, 398)
const SLIDER_LENGTH: float = 98.0
const SLIDER_STEPS: int = 99
const NORMAL_RECT := Rect2(686, 391, 200, 28)
const BLEND_RECT := Rect2(887, 391, 277, 28)
const AMOUNT_FORMAT: String = "%d%%"
## SP 6130 / 6131.
const NORMAL_LABEL: String = "Normal"
const BLEND_LABEL: String = "Color Blend"
## The add color a Normal opening starts its blend with (live: brown for hair, hazel for lenses; M).
const DEFAULT_ADD_COLORS: Dictionary[String, int] = { "Hair": 7, "Face": 4 }
const TIP_OFFSET := Vector2(-20, 20)
const HAIR: String = "Hair"
const FACE: String = "Face"
const LISTS: Array[String] = ["baseColor", "addColor"]

var coupon_id: int = 0
var kind: String = HAIR
var pool: Array[int] = []
## The preview character's look the slots start from, and its gender (0 male).
var base_look: Array = []
var gender: int = 0
var blend: bool = false
var color: int = 0
var base_color: int = 0
var add_color: int = 1
## The add color's share, 1..99 %.
var ratio: int = 50
var first_row: int = 0
## The open drop list ("" for none, "baseColor" or "addColor").
var open_list: String = ""
## The opening coloring (reset), as [blend, color, base, add, ratio].
var _opening: Array = [false, 0, 0, 1, 50]
var _tip: TextToolTip
var _hovered: int = -1


func build_extras(layout: UiLayoutData) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coupon_name := UiText.new()
	coupon_name.name = "CouponName"
	coupon_name.font = Assets.ui_font(12, true)
	coupon_name.font_size = 12
	coupon_name.color = Color.BLACK
	coupon_name.position = NAME_AT
	coupon_name.size = Vector2(180, 16)
	add_child(coupon_name)
	var slots := Control.new()
	slots.name = "Slots"
	slots.mouse_filter = Control.MOUSE_FILTER_STOP
	slots.position = SLOT_ORIGIN
	var back: SpriteData = layout.get_canvas(ROOT + "list/canvas:slot")
	# The scene's own slot art is only the template the slots below copy: it would show at the origin.
	var template: CanvasItem = get_node_or_null(^"list/canvas_slot")
	if template != null:
		template.visible = false
	var slot_size: Vector2 = back.texture.get_size() if back != null else Vector2(132, 116)
	slots.size = Vector2(SLOT_PITCH.x * (COLUMNS - 1), SLOT_PITCH.y * (ROWS - 1)) + slot_size
	add_child(slots)
	for index: int in COLUMNS * ROWS:
		var slot := Control.new()
		slot.name = "Slot%d" % index
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		@warning_ignore("integer_division")
		slot.position = Vector2(SLOT_PITCH.x * (index % COLUMNS), SLOT_PITCH.y * (index / COLUMNS))
		slot.size = slot_size
		slots.add_child(slot)
		var art := TextureRect.new()
		art.name = "Back"
		art.texture = back.texture if back != null else null
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(art)
		var body := Avatar.new()
		body.name = "Body"
		body.position = HAIR_FEET
		slot.add_child(body)
		var face_layer := Control.new()
		face_layer.name = "FaceLayer"
		face_layer.clip_contents = true
		face_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face_layer.position = FACE_AT
		face_layer.size = FACE_REGION.size * FACE_SCALE
		slot.add_child(face_layer)
		# Doubled by a parent: the avatar's own scale is its facing.
		var zoom := Node2D.new()
		zoom.name = "Zoom"
		zoom.scale = Vector2(FACE_SCALE, FACE_SCALE)
		zoom.position = -FACE_REGION.position * FACE_SCALE
		zoom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		face_layer.add_child(zoom)
		var face := Avatar.new()
		face.name = "Face"
		zoom.add_child(face)
		var mark := TextureRect.new()
		mark.name = "Gender"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.position = GENDER_AT
		slot.add_child(mark)
	var bar := UiScrollBar.new()
	bar.name = "Scroll"
	bar.pieces = "VScr4"
	bar.size = Vector2(15, SCROLL_LENGTH)
	bar.position = SCROLL_AT
	add_child(bar)
	for palette: String in [HAIR, FACE]:
		var holder := Control.new()
		holder.name = palette + "Swatches"
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(holder)
		var key: String = palette.to_lower()
		var count: int = HAIR_COLORS if palette == HAIR else FACE_COLORS
		var left: float = HAIR_SWATCH_X if palette == HAIR else FACE_SWATCH_X
		for index: int in count:
			var swatch: TextureRect = UiSceneBuilder.make_canvas(
				layout,
				"%scolorPalette/%s/tab:normalColor/normal/%d" % [ROOT, key, index],
			)
			swatch.name = "Swatch%d" % index
			swatch.position = Vector2(left + SWATCH_STEP * index, SWATCH_Y)
			holder.add_child(swatch)
		var check: TextureRect = UiSceneBuilder.make_canvas(
			layout,
			"%scolorPalette/%s/tab:normalColor/selected/0" % [ROOT, key],
		)
		check.name = "Check"
		holder.add_child(check)
	for amount: Array in [["BaseAmount", BASE_AMOUNT_AT], ["AddAmount", ADD_AMOUNT_AT]]:
		var text := UiText.new()
		text.name = amount[0]
		text.font = Assets.ui_font(11)
		text.font_size = 11
		text.color = Color.WHITE
		text.position = amount[1]
		text.size = Vector2(40, 14)
		add_child(text)
	var slider := UiScrollBar.new()
	slider.name = "Slider"
	slider.pieces = "HScr4"
	slider.horizontal = true
	slider.size = Vector2(SLIDER_LENGTH, 13)
	slider.position = SLIDER_AT
	add_child(slider)
	# The palette row's clicks (under the drop boxes and lists).
	var hit := Control.new()
	hit.name = "PaletteHit"
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	hit.position = NORMAL_RECT.position
	hit.size = Vector2(BLEND_RECT.end.x - NORMAL_RECT.position.x, NORMAL_RECT.size.y)
	add_child(hit)
	# The open lists draw over everything else; the amounts over the chosen chips.
	var palettes: Node = get_node_or_null(^"colorPalette")
	if palettes != null:
		move_child(palettes, -1)
		# The chosen chip shows inside its drop box: the box's art goes under it.
		for palette: Node in palettes.get_children():
			for list: String in LISTS:
				var group: Node = palette.get_node_or_null(list)
				if group != null and group.has_node(^"button_dropBox"):
					group.move_child(group.get_node(^"button_dropBox"), 0)
	for label: Array in [
		["NormalLabel", NORMAL_LABEL, Vector2(layout.get_vector(ROOT + "vector:normalColor"))],
		["BlendLabel", BLEND_LABEL, Vector2(layout.get_vector(ROOT + "vector:colorBlend"))],
	]:
		var text := UiText.new()
		text.name = label[0]
		text.font = Assets.ui_font(11)
		text.font_size = 11
		text.color = Color.BLACK
		text.text = label[1]
		text.position = label[2]
		text.size = Vector2(80, 14)
		add_child(text)
	move_child(get_node(^"BaseAmount"), -1)
	move_child(get_node(^"AddAmount"), -1)


func _ready() -> void:
	if not has_node(^"Slots"):
		return
	_tip = TextToolTip.new()
	_tip.name = "ToolTip"
	add_child(_tip)
	var slots: Control = get_node(^"Slots")
	slots.gui_input.connect(_on_slots_input)
	(get_node(^"PaletteHit") as Control).gui_input.connect(_on_palette_input)
	slots.mouse_exited.connect(
		func() -> void:
			_hovered = -1
			_tip.visible = false,
	)
	(get_node(^"Scroll") as UiScrollBar).scrolled.connect(
		func(first: int) -> void:
			first_row = first
			refresh(),
	)
	(get_node(^"Slider") as UiScrollBar).scrolled.connect(
		func(first: int) -> void:
			ratio = first + 1
			refresh(),
	)
	var reset: TextureButton = get_node(^"button_reset")
	reset.pressed.connect(
		func() -> void:
			blend = bool(_opening[0])
			color = int(_opening[1])
			base_color = int(_opening[2])
			add_color = int(_opening[3])
			ratio = int(_opening[4])
			open_list = ""
			refresh(),
	)
	for palette: String in ["hair", "face"]:
		for list: String in LISTS:
			var group: Control = get_node_or_null("colorPalette/%s/%s" % [palette, list])
			if group == null:
				continue
			var drop: TextureButton = group.get_node(^"button_dropBox")
			drop.pressed.connect(
				func() -> void:
					open_list = "" if open_list == list else list
					refresh(),
			)
			for index: int in BLEND_COLORS:
				var item: TextureButton = group.get_node("button_%s%d" % [list, index])
				item.pressed.connect(
					func() -> void:
						if list == "baseColor":
							base_color = index
						else:
							add_color = index
						open_list = ""
						refresh(),
				)


## Shows coupon [param new_coupon] ("Hair" or "Face" [param new_kind]) with [param new_pool] (raw style ids) on
## [param look] (the preview character's) for [param new_gender]; it opens in the look's own coloring.
func show_coupon(new_coupon: int, new_kind: String, new_pool: Array[int], look: Array, new_gender: int) -> void:
	coupon_id = new_coupon
	kind = new_kind
	pool = new_pool
	base_look = look
	gender = new_gender
	first_row = 0
	open_list = ""
	var current: int = 0
	for entry: Array in look:
		if str(entry[0]) == kind:
			current = int(entry[1])
	if ColorMix.is_mixed(current):
		blend = true
		base_color = _color_of(ColorMix.get_base(current))
		add_color = floori(current / 100.0) % 10
		ratio = ColorMix.get_ratio(current)
	else:
		blend = false
		color = _color_of(current)
		base_color = mini(color, BLEND_COLORS - 1)
		var default_add: int = DEFAULT_ADD_COLORS.get(kind, 0)
		add_color = default_add if base_color != default_add else 0
	_opening = [blend, color, base_color, add_color, ratio]
	var item: ItemData = Assets.item(coupon_id)
	(get_node(^"CouponName") as UiText).text = item.item_name if item != null else ""
	refresh()


func _color_of(style: int) -> int:
	return floori(style / 100.0) % 10 if kind == FACE else style % 10


## [param style] (a raw pool id) in [param shown_color].
func _colored(style: int, shown_color: int) -> int:
	if kind == FACE:
		return style - (floori(style / 100.0) % 10) * 100 + shown_color * 100
	return style - style % 10 + shown_color


## The id a slot shows for [param style]: its Normal color, or the blend's mixed id.
func get_style_id(style: int) -> int:
	if not blend:
		return _colored(style, color)
	return ColorMix.make(_colored(style, base_color), add_color, ratio)


## The slots' look for [param style_id]: the base look without equips, in the coat and pants, with the style.
func get_slot_look(style_id: int) -> Array:
	var look: Array = base_look.filter(
		func(entry: Array) -> bool:
			return EquipSlots.get_slot(int(entry[1])) == 0 and str(entry[0]) != kind,
	)
	look.append(["Coat", COAT])
	look.append(["Pants", PANTS])
	look.append([kind, style_id])
	return look


func refresh() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	@warning_ignore("integer_division")
	var total_rows: int = (pool.size() + COLUMNS - 1) / COLUMNS
	first_row = clampi(first_row, 0, maxi(total_rows - ROWS, 0))
	(get_node(^"Scroll") as UiScrollBar).set_range(total_rows, ROWS, first_row)
	var slots: Control = get_node(^"Slots")
	for index: int in COLUMNS * ROWS:
		var slot: Control = slots.get_node("Slot%d" % index)
		var at: int = first_row * COLUMNS + index
		slot.visible = at < pool.size()
		if not slot.visible:
			continue
		var look: Array = get_slot_look(get_style_id(pool[at]))
		var body: Avatar = slot.get_node(^"Body")
		var face: Avatar = slot.get_node(^"FaceLayer/Zoom/Face")
		body.visible = kind == HAIR
		(slot.get_node(^"FaceLayer") as CanvasItem).visible = kind == FACE
		var shown: Avatar = body if kind == HAIR else face
		shown.wear(look)
		shown.show_action(shown.stand_action, true)
		var mark: TextureRect = slot.get_node(^"Gender")
		var mark_art: SpriteData = (
			layout.get_canvas("saleEntry/%s" % ("female" if gender == 1 else "male"))
			if is_gendered(pool[at])
			else null
		)
		mark.texture = mark_art.texture if mark_art != null else null
		mark.size = mark_art.texture.get_size() if mark_art != null else Vector2.ZERO
	_show_palettes(layout)


## Whether [param style] is for one gender (the thousands digit: hair 3 / 5 / 6 male, 4 / 7 / 8 female; face 0 / 3 /
## 5 / 7 male, 1 / 4 / 6 / 8 female).
func is_gendered(style: int) -> bool:
	var digit: int = floori(style / 1000.0) % 10
	return digit in ([3, 4, 5, 6, 7, 8] if kind == HAIR else [0, 1, 3, 4, 5, 6, 7, 8])


func _show_palettes(layout: UiLayoutData) -> void:
	var key: String = kind.to_lower()
	(get_node(^"layer_selectedPalette") as CanvasItem).visible = not blend
	(get_node(^"layer_selectedPaletteMix") as CanvasItem).visible = blend
	for palette: String in [HAIR, FACE]:
		var holder: Control = get_node(palette + "Swatches")
		holder.visible = palette == kind
		var check: TextureRect = holder.get_node(^"Check")
		var art: SpriteData = layout.get_canvas("%scolorPalette/%s/tab:normalColor/selected/%d" % [ROOT, key, color])
		check.texture = art.texture if art != null else null
		var swatch: Control = holder.get_node_or_null("Swatch%d" % color)
		if swatch != null:
			check.position = swatch.position
	for palette: String in ["hair", "face"]:
		var group: Control = get_node_or_null("colorPalette/" + palette)
		if group != null:
			group.visible = palette == key
	var pieces: Control = get_node_or_null("colorPalette/" + key)
	if pieces == null:
		return
	for list: String in LISTS:
		var group: Control = pieces.get_node(list)
		var pick: int = base_color if list == "baseColor" else add_color
		var other: int = add_color if list == "baseColor" else base_color
		var opened: bool = open_list == list
		(group.get_node("layer_" + list) as CanvasItem).visible = opened
		for index: int in BLEND_COLORS:
			(group.get_node("layer_%s%d" % [list, index]) as CanvasItem).visible = index == pick
			var item: TextureButton = group.get_node("button_%s%d" % [list, index])
			item.visible = opened
			item.disabled = index == other
			var states: Dictionary = layout.get_button(
				"%scolorPalette/%s/%s/button:%s%d" % [ROOT, key, list, list, index]
			)
			var checked: SpriteData = UiSceneBuilder.first_frame(states.get("checked")) if index == pick else null
			var normal: SpriteData = UiSceneBuilder.first_frame(states.get("normal"))
			item.texture_normal = checked.texture if checked != null else (normal.texture if normal != null else null)
	(get_node(^"BaseAmount") as UiText).text = AMOUNT_FORMAT % (100 - ratio)
	(get_node(^"AddAmount") as UiText).text = AMOUNT_FORMAT % ratio
	(get_node(^"Slider") as UiScrollBar).set_range(SLIDER_STEPS, 1, ratio - 1)


func _on_slots_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var hovered: int = _index_at(motion.position)
		if hovered < 0:
			_tip.visible = false
		elif hovered != _hovered or not _tip.visible:
			var style: ItemData = Assets.item(pool[hovered])
			var style_name: String = (
				Beauty.get_style_name(kind.to_lower(), pool[hovered]) if style == null else style.item_name
			)
			_tip.show_text(style_name, TextToolTip.get_cursor(self, motion.global_position) + TIP_OFFSET)
		_hovered = hovered
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		first_row += -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		refresh()
	elif click.button_index == MOUSE_BUTTON_LEFT and click.double_click:
		var index: int = _index_at(click.position)
		if index >= 0:
			style_tried.emit(kind, get_style_id(pool[index]))


func _index_at(at: Vector2) -> int:
	var column: int = int(at.x / SLOT_PITCH.x)
	var row: int = int(at.y / SLOT_PITCH.y)
	if at.x < 0 or at.y < 0 or column >= COLUMNS or row >= ROWS:
		return -1
	var index: int = (first_row + row) * COLUMNS + column
	return index if index < pool.size() else -1


## A click on the palette row: a swatch picks the Normal color, a click in a mode's frame switches to it.
func _on_palette_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var hit: Control = get_node(^"PaletteHit")
	var at: Vector2 = click.position + hit.position
	var count: int = HAIR_COLORS if kind == HAIR else FACE_COLORS
	var left: float = HAIR_SWATCH_X if kind == HAIR else FACE_SWATCH_X
	for index: int in count:
		if Rect2(left + SWATCH_STEP * index, SWATCH_Y, 15, 14).has_point(at):
			color = index
			blend = false
			refresh()
			hit.accept_event()
			return
	if NORMAL_RECT.has_point(at):
		blend = false
	elif BLEND_RECT.has_point(at):
		blend = true
	else:
		return
	refresh()
	hit.accept_event()
