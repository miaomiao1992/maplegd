## The beauty result (UI/UtilDlgEx.img/UtilDlgEx_AvatarResult, 417 × 296) and the direct coupon's preview
## (UtilDlgEx_Beauty, the same vectors; items.md "Beauty, crates and stamps" 3-4, 10): the speaker NPC with its feet
## at (54, 108) (NPC 9010000 when none), the rich text in (112, 37)-(389, 107) wrapped to 277 px, the look before at
## (108, 227) and after at (314, 227) (feet). The result has one confirm button; the preview BtConfirm and BtCancel.
## The name bars stay empty (the client doesn't read nameBefore / nameAfter).
class_name BeautyResultDialog
extends Control

signal answered(confirmed: bool)

const UI_NAME: String = "UtilDlgEx"
const RESULT: String = "UtilDlgEx_AvatarResult/"
const PREVIEW: String = "UtilDlgEx_Beauty/"
const DEFAULT_NPC: int = 9010000

var npc_id: int = DEFAULT_NPC
var text: String = ""
var before: Array = []
var after: Array = []
## True for the direct coupon's preview (Confirm / Cancel), false for the result.
var preview: bool = false
var _root: String = RESULT
var _layout: UiLayoutData
var _layer: Control


static func create(speaker: int, shown_text: String, look_before: Array, look_after: Array,
		is_preview: bool = false) -> BeautyResultDialog:
	var dialog := BeautyResultDialog.new()
	dialog.npc_id = speaker if speaker > 0 else DEFAULT_NPC
	dialog.text = shown_text
	dialog.before = look_before
	dialog.after = look_after
	dialog.preview = is_preview
	return dialog


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_root = PREVIEW if preview else RESULT
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, _root + "backgrnd")
	add_child(background)
	size = background.size
	_layer = Control.new()
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.draw.connect(_draw_npc)
	add_child(_layer)
	var view := DialogTextView.new()
	var lt := Vector2(_layout.get_vector(_root + "vector:notice_lt"))
	var rb := Vector2(_layout.get_vector(_root + "vector:notice_rb"))
	view.position = lt
	view.size = rb - lt
	view.pieces = DialogText.layout(text, int(rb.x - lt.x), 0, DialogText.DEFAULT_COLOR)["pieces"]
	view.reveal_all()
	add_child(view)
	for side: Array in [["vector:avatarBefore", before], ["vector:avatarAfter", after]]:
		var avatar := Avatar.new()
		avatar.position = Vector2(_layout.get_vector(_root + str(side[0])))
		add_child(avatar)
		avatar.wear(side[1])
		avatar.show_action(avatar.stand_action, false)
	var buttons: Array = [["BtConfirm", true], ["BtCancel", false]] if preview else [["confirm", true]]
	for entry: Array in buttons:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, _root + "button:" + str(entry[0]))
		Hud.add_button_sounds(button)
		button.pressed.connect(_answer.bind(bool(entry[1])))
		add_child(button)


func _draw_npc() -> void:
	var npc: NpcData = Assets.npc(npc_id)
	var stand: SpriteAnimationData = npc.get_animation(Npc.STAND_ANIMATION) if npc != null else null
	if stand != null and not stand.frames.is_empty():
		_layer.draw_texture(stand.frames[0].texture, Vector2(_layout.get_vector(_root + "vector:npc"))
				- Vector2(stand.frames[0].origin))


func _answer(confirmed: bool) -> void:
	answered.emit(confirmed)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_answer(not preview)
		get_viewport().set_input_as_handled()
