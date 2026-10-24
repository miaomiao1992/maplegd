## The Mystery Fashion Crate use dialog (decomp/spec/items.md 6, 10 "Crate use dialog"; UI/UIGachapon.img/UseDlg):
## modal, centered. "t" (17), "c" (20) tiled once per 20 px of text, "s" (49); the question (Arial 11 white, "use"
## in #E4FF00) wrapped at lineWidth 200, 16 + lineSpace 2 apart, 2 px under msg (72, 15) (live). Draw 1, Draw All and Close sit at their
## origins below "s"'s top (the InGame_USE_N art: (123, 24), (191, 24), (259, 24)); Draw All, and the use_n badge
## with min(owned, 5) centered on use_n_text (244, 14) (GyeokdongRg bold 10: Arial bold, L), only from 2 owned.
## No crate icon. Esc closes it. Its scene (res://ui/<client>/CrateUseDialog.tscn, made by [method build_extras])
## holds two text lines and every piece; [method show_crate] fills them.
class_name CrateUseDialog
extends Control

signal draw_requested(count: int)

const UI_NAME: String = "UIGachapon"
const SCENE_NAME: String = "CrateUseDialog"
const ROOT: String = "UseDlg/InGame/"
const USE_N_ROOT: String = "UseDlg/InGame_USE_N/"
const FONT_SIZE: int = 11
const BADGE_SIZE: int = 10
const ROW_HEIGHT: float = 20.0
const LINES: int = 3
## A line's height before lineSpace, and the first line's drop below msg (live 2026-10-23_08-57-53: lines 18 apart,
## the first 2 px under msg).
const LINE_HEIGHT: float = 16.0
const TEXT_DROP: float = 2.0
## StringTable SID_USE_CASH_ITEM_DLG_ASK ("use" in #E4FF00).
const QUESTION: String = "Do you want to #cuse# %s?"
## SID_USE_CASH_ITEM_DLG_ASK_PURCHASE (right after buying one in the shop).
const PURCHASED_QUESTION: String = "Successfully purchased %s.\\nWould you like to #cuse it# now?"
const USE_COLOR := Color8(0xE4, 0xFF, 0x00)
const MAX_DRAW: int = 5
var _owned: int = 0


static func create() -> CrateUseDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as CrateUseDialog
	var dialog := CrateUseDialog.new()
	dialog.build_extras()
	return dialog


func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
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
	var font: Font = Assets.ui_font(FONT_SIZE)
	for index: int in LINES:
		var line := UiRichText.new()
		line.name = "Line%d" % index
		line.font = font
		line.font_size = FONT_SIZE
		line.pen_overhang = true
		add_child(line)
	# The buttons and the badge sit relative to "s"'s top (a holder moved with it).
	var foot := Control.new()
	foot.name = "Foot"
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	for button_name: String in ["Draw1", "DrawAll", "Close"]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, USE_N_ROOT + "button:" + button_name)
		button.name = button_name
		foot.add_child(button)
	var badge: TextureRect = UiSceneBuilder.make_canvas(layout, USE_N_ROOT + "canvas:use_n")
	badge.name = "Badge"
	badge.position = -Vector2(layout.get_canvas(USE_N_ROOT + "canvas:use_n").origin)
	foot.add_child(badge)
	var count := UiText.new()
	count.name = "Count"
	count.font = Assets.ui_font(BADGE_SIZE, true)
	count.font_size = BADGE_SIZE
	count.color = Color.WHITE
	count.size = Vector2(30, BADGE_SIZE + 4)
	foot.add_child(count)


func _ready() -> void:
	var foot: Control = get_node_or_null(^"Foot")
	if foot == null:
		return
	for button_name: String in ["Draw1", "DrawAll", "Close"]:
		Hud.add_button_sounds(foot.get_node(button_name) as TextureButton)
	(foot.get_node(^"Draw1") as TextureButton).pressed.connect(func() -> void: _request_draw(1))
	(foot.get_node(^"DrawAll") as TextureButton).pressed.connect(func() -> void: _request_draw(mini(_owned, MAX_DRAW)))
	(foot.get_node(^"Close") as TextureButton).pressed.connect(queue_free)


## Asks about crate [param crate_id] with [param owned] of it; [param purchased]: right after buying it.
func show_crate(crate_id: int, owned: int, purchased: bool = false) -> void:
	_owned = owned
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var item: ItemData = Assets.item(crate_id)
	var text: String = (PURCHASED_QUESTION if purchased else QUESTION) % (item.item_name if item != null else "")
	var font: Font = Assets.ui_font(FONT_SIZE)
	var width: float = float(layout.get_value(ROOT + "lineWidth", 200))
	var pitch: float = LINE_HEIGHT + float(layout.get_value(ROOT + "lineSpace", 2))
	var lines: Array[Array] = UiRichText.wrap(text, Color.WHITE, font, FONT_SIZE, width, true)
	var at := Vector2(layout.get_vector(ROOT + "vector:msg")) + Vector2(0, TEXT_DROP)
	for index: int in LINES:
		var line: UiRichText = get_node("Line%d" % index)
		line.visible = index < lines.size()
		if not line.visible:
			continue
		var runs: Array[Array] = []
		for run: Array in lines[index]:
			runs.append([run[0], USE_COLOR if run[1] == UiRichText.HIGHLIGHT else run[1]])
		line.runs = runs
		line.position = at + Vector2(0, pitch * index)
		line.size = Vector2(width, pitch)
	var rows: int = maxi(ceili(pitch * mini(lines.size(), LINES) / ROW_HEIGHT), 1)
	var top: TextureRect = get_node(^"Top")
	var middle: TiledTextureRect = get_node(^"Middle")
	var bottom: TextureRect = get_node(^"Bottom")
	middle.position = Vector2(0, top.size.y)
	middle.size = Vector2(top.size.x, ROW_HEIGHT * rows)
	bottom.position = Vector2(0, middle.position.y + middle.size.y)
	size = Vector2(top.size.x, bottom.position.y + bottom.size.y)
	var foot: Control = get_node(^"Foot")
	foot.position = bottom.position
	(foot.get_node(^"Draw1") as TextureButton).disabled = owned < 1
	var all: bool = owned >= 2 and int(layout.get_value(USE_N_ROOT + "use_n_enable", 1)) != 0
	(foot.get_node(^"DrawAll") as TextureButton).disabled = not all
	(foot.get_node(^"Badge") as CanvasItem).visible = all
	var count: UiText = foot.get_node(^"Count")
	count.visible = all
	count.text = str(mini(owned, MAX_DRAW))
	var center := Vector2(layout.get_vector(USE_N_ROOT + "vector:use_n_text"))
	count.position = Vector2(center.x - floorf(count.font.get_string_size(count.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			BADGE_SIZE).x / 2.0), center.y)


func _request_draw(count: int) -> void:
	if count < 1:
		return
	draw_requested.emit(count)
	queue_free()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()

