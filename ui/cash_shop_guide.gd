## The Cash Shop guide (the help button; login-and-channels.md "The Cash Shop window" 7; UI/CashShopUI.img/
## CashShopGuide, 473 wide; live 2026-10-24_18-56-24): a modal dialog centered on screen, "t" (43), "c" tiled for the
## text, "s" (49) with Confirm at posConfirm (397, 22) of it. The text is the data's msg/0..10 (Arial 12 black, "#r…#k"
## in #FF6600), each paragraph wrapped at 450 with its bulletPoint at bulletOffset (17, 44) and its text at textOffset
## (25, 40) plus the paragraph's top, the lines 16 apart (live) and the paragraphs marginText 10 apart. Its scene
## (res://ui/<client>/CashShopGuide.tscn, made by [method build_extras]) holds every line.
class_name CashShopGuide
extends Control

const UI_NAME: String = "CashShopUI"
const SCENE_NAME: String = "CashShopGuide"
const ROOT: String = "CashShopGuide/"
const FONT_SIZE: int = 12
const WRAP: float = 450.0
const LINE_PITCH: float = 16.0
const RED := Color8(0xFF, 0x66, 0x00)
const MESSAGES: int = 11
const DRAG_HEIGHT: float = 20.0

var _grab: Variant = null


static func create() -> CashShopGuide:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as CashShopGuide
	var guide := CashShopGuide.new()
	guide.build_extras()
	return guide


func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var font: Font = Assets.ui_font(FONT_SIZE)
	if layout == null or font == null:
		return
	var top: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "t")
	top.name = "Top"
	add_child(top)
	var middle: TiledTextureRect = UiSceneBuilder.make_tiled_canvas(layout, ROOT + "c")
	middle.name = "Middle"
	add_child(middle)
	var bottom: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "s")
	bottom.name = "Bottom"
	add_child(bottom)
	var text_at := Vector2(layout.get_vector(ROOT + "textOffset"))
	var bullet_at := Vector2(layout.get_vector(ROOT + "bulletOffset"))
	var margin: float = float(layout.get_value(ROOT + "marginText", 10))
	var bullet: SpriteData = layout.get_canvas(ROOT + "bulletPoint")
	var y: float = 0.0
	for index: int in MESSAGES:
		var message: String = str(layout.get_value(ROOT + "msg/%d" % index, ""))
		if message.is_empty():
			continue
		var marked: String = message.replace("#r", "#c").replace("#k", "#")
		var lines: Array[Array] = UiRichText.wrap(marked, Color.BLACK, font, FONT_SIZE, WRAP, true)
		var dot := TextureRect.new()
		dot.name = "Bullet%d" % index
		dot.texture = bullet.texture if bullet != null else null
		dot.position = bullet_at + Vector2(0, y)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dot)
		for line_index: int in lines.size():
			var line := UiRichText.new()
			line.name = "Line%d_%d" % [index, line_index]
			line.font = font
			line.font_size = FONT_SIZE
			var runs: Array[Array] = []
			for run: Array in lines[line_index]:
				runs.append([run[0], RED if run[1] == UiRichText.HIGHLIGHT else run[1]])
			line.runs = runs
			line.position = text_at + Vector2(0, y + LINE_PITCH * line_index)
			line.size = Vector2(WRAP, LINE_PITCH)
			add_child(line)
		y += LINE_PITCH * lines.size() + margin
	middle.position = Vector2(0, top.size.y)
	middle.size = Vector2(top.size.x, maxf(text_at.y + y - margin - top.size.y, 0.0))
	bottom.position = Vector2(0, middle.position.y + middle.size.y)
	var confirm: TextureButton = CashShopEntry._make_state_button(layout, ROOT + "btConfirm")
	confirm.name = "Confirm"
	confirm.position = bottom.position + Vector2(layout.get_vector(ROOT + "posConfirm"))
	add_child(confirm)
	size = Vector2(top.size.x, bottom.position.y + bottom.size.y)


func _ready() -> void:
	var confirm: TextureButton = get_node_or_null(^"Confirm")
	if confirm == null:
		return
	Hud.add_button_sounds(confirm)
	confirm.pressed.connect(queue_free)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if click.pressed and click.position.y < DRAG_HEIGHT:
			_grab = click.position
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _grab != null:
		position = WindowPlacement.drag(self, motion, _grab)
		accept_event()
