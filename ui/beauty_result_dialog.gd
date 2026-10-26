## The beauty result (UI/UtilDlgEx.img/UtilDlgEx_AvatarResult, 417 × 296) and the direct coupon's preview
## (UtilDlgEx_Beauty, the same vectors; items.md "Beauty, crates and stamps" 3-4, 10): the speaker NPC with its feet
## at (54, 108) (NPC 9010000 when none), the rich text in (112, 37)-(389, 107) wrapped to 277 px, the look before at
## (108, 227) and after at (314, 227) (feet). The result has one confirm button; the preview BtConfirm and BtCancel.
## The name bars stay empty (the client doesn't read nameBefore / nameAfter). Its scenes
## (res://ui/<client>/BeautyResultDialog.tscn and BeautyPreviewDialog.tscn, made by [method build_extras]) hold the
## art, the NPC, the text, both avatars and the buttons.
class_name BeautyResultDialog
extends Control

signal answered(confirmed: bool)

const UI_NAME: String = "UtilDlgEx"
const RESULT_SCENE: String = "BeautyResultDialog"
const PREVIEW_SCENE: String = "BeautyPreviewDialog"
const RESULT: String = "UtilDlgEx_AvatarResult/"
const PREVIEW: String = "UtilDlgEx_Beauty/"
const DEFAULT_NPC: int = 9010000
const NPC: NodePath = ^"Npc"
const TEXT: NodePath = ^"Text"
const AVATARS: Array[NodePath] = [^"AvatarBefore", ^"AvatarAfter"]
const RESULT_BUTTONS: Array[String] = ["confirm"]
const PREVIEW_BUTTONS: Array[String] = ["BtConfirm", "BtCancel"]
## The one button that answers no.
const CANCEL_BUTTON: String = "BtCancel"

var npc_id: int = DEFAULT_NPC
var text: String = ""
var before: Array = []
var after: Array = []
## True for the direct coupon's preview (Confirm / Cancel), false for the result.
var preview: bool = false


static func create(
	speaker: int,
	shown_text: String,
	look_before: Array,
	look_after: Array,
	is_preview: bool = false,
) -> BeautyResultDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, PREVIEW_SCENE if is_preview else RESULT_SCENE)
	var dialog: BeautyResultDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as BeautyResultDialog
	else:
		dialog = BeautyResultDialog.new()
		dialog.preview = is_preview
		dialog.build_extras()
	dialog.npc_id = speaker if speaker > 0 else DEFAULT_NPC
	dialog.text = shown_text
	dialog.before = look_before
	dialog.after = look_after
	dialog.preview = is_preview
	return dialog


## Adds the dialog's nodes (saved with its scene; the preview's when the node is named [constant PREVIEW_SCENE], as
## the importer names it): the background, the NPC, the text view, both avatars and the buttons.
func build_extras() -> void:
	if String(name) == PREVIEW_SCENE:
		preview = true
	var root_path: String = PREVIEW if preview else RESULT
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, root_path + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var npc := TextureRect.new()
	npc.name = String(NPC)
	npc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	npc.position = Vector2(layout.get_vector(root_path + "vector:npc"))
	add_child(npc)
	var view := DialogTextView.new()
	view.name = String(TEXT)
	var lt := Vector2(layout.get_vector(root_path + "vector:notice_lt"))
	view.position = lt
	view.size = Vector2(layout.get_vector(root_path + "vector:notice_rb")) - lt
	add_child(view)
	for index: int in AVATARS.size():
		var avatar := Avatar.new()
		avatar.name = String(AVATARS[index])
		avatar.position = Vector2(layout.get_vector(root_path + ["vector:avatarBefore", "vector:avatarAfter"][index]))
		add_child(avatar)
	for button_name: String in (PREVIEW_BUTTONS if preview else RESULT_BUTTONS):
		var button: TextureButton = UiSceneBuilder.make_button(layout, root_path + "button:" + button_name)
		button.name = button_name
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var view: DialogTextView = get_node_or_null(TEXT)
	if view == null:
		return
	view.pieces = DialogText.layout(text, int(view.size.x), 0, DialogText.DEFAULT_COLOR)["pieces"]
	view.reveal_all()
	var npc: TextureRect = get_node(NPC)
	var npc_data: NpcData = Assets.npc(npc_id)
	var stand: SpriteAnimationData = npc_data.get_animation(Npc.STAND_ANIMATION) if npc_data != null else null
	npc.visible = stand != null and not stand.frames.is_empty()
	if npc.visible:
		var frame: SpriteData = stand.frames[0]
		npc.texture = frame.texture
		npc.position -= Vector2(frame.origin)
		npc.size = frame.texture.get_size()
	for index: int in AVATARS.size():
		var avatar: Avatar = get_node(AVATARS[index])
		avatar.wear(before if index == 0 else after)
		avatar.show_action(avatar.stand_action, false)
	for button_name: String in (PREVIEW_BUTTONS if preview else RESULT_BUTTONS):
		var button: TextureButton = get_node(button_name)
		Hud.add_button_sounds(button)
		button.pressed.connect(_answer.bind(button_name != CANCEL_BUTTON))


func _answer(confirmed: bool) -> void:
	answered.emit(confirmed)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_answer(not preview)
		get_viewport().set_input_as_handled()
