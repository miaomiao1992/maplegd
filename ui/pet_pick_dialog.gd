## The pet picker (pets.md "Commands and food" 2b; UI/UtilDlgEx.img/UtilDlgEx_Pet, 419 × 297, modal): the speaker NPC
## (9010000) in the left panel, the text in textbox_lt-textbox_rb, the shown pet's stand animation with its feet at
## [constant PET_FEET], its name (Arial 11 white) centered at [constant NAME_CENTER], its level and closeness (Arial 12
## black) centered at [constant LEVEL_CENTER] / [constant CLOSENESS_CENTER], BtPrev / BtNext (only with 2+ pets;
## they wrap both ways) and BtOK / BtCancel. It starts at the first pet and is shown even with one. OK answers the
## shown pet's Cash slot; Cancel and Esc answer -1. The NPC's place is assumed (the beauty dialog's, moved by the
## npcOffset difference). Its scene (res://ui/<client>/PetPickDialog.tscn, made by [method build_extras]) holds the
## art, the NPC, the texts, the pet and the buttons.
class_name PetPickDialog
extends Control

## A pet was chosen ([param cash_slot]: its Cash slot), or -1 for none.
signal answered(cash_slot: int)

const UI_NAME: String = "UtilDlgEx"
const SCENE_NAME: String = "PetPickDialog"
const ROOT: String = "UtilDlgEx_Pet/"
## The speaker (pets.md 2b).
const SPEAKER: int = 9010000
## SP 2514 (skill items) and SP 2513 (the Pet Name Tag); %s = the item's name.
const SKILL_TEXT: String = (" Please select the pet you'd like to use the %s scroll on using the left-right buttons.")
const NAME_TAG_TEXT: String = "Use the left and right buttons to select the pet you want to apply the %s to."
const NAME_SIZE: int = 11
const NUMBER_SIZE: int = 12
const PET_FEET := Vector2(216, 214)
const NAME_CENTER := Vector2(211, 221)
const LEVEL_CENTER := Vector2(182, 241)
const CLOSENESS_CENTER := Vector2(275, 241)
## The NPC's feet in the left panel (assumed: the beauty dialog's, 10 px higher by this image's npcOffset).
const NPC_FEET := Vector2(53, 113)
## The text sits this far below textbox_lt (as in the beauty dialog; live 18-57-45).
const TEXT_SHIFT := Vector2(0, 8)
const BUTTON_NAMES: Array[String] = ["BtPrev", "BtNext", "BtOK", "BtCancel"]
const NPC: NodePath = ^"Npc"
const TEXT: NodePath = ^"Text"
const PET: NodePath = ^"Pet"
const PET_NAME: NodePath = ^"PetName"
const LEVEL: NodePath = ^"Level"
const CLOSENESS: NodePath = ^"Closeness"

var text: String = ""
## The offered pets: [Cash slot, pet item id, pet record] each, in slot order.
var pets: Array[Array] = []
var _index: int = 0
var _buttons: Dictionary[String, TextureButton] = { }


## A picker for [param item_name] (a skill item, or the Name Tag with [param name_tag]) over [param offered] pets.
static func create(item_name: String, offered: Array[Array], name_tag: bool = false) -> PetPickDialog:
	var dialog := UiSceneBuilder.instantiate(SCENE_NAME) as PetPickDialog
	if dialog == null:
		dialog = PetPickDialog.new()
		dialog.build_extras()
	dialog.text = (NAME_TAG_TEXT if name_tag else SKILL_TEXT) % item_name
	dialog.pets = offered
	return dialog


## Adds the dialog's nodes (saved with its scene): the background, the NPC, the text view, the pet, its name, level
## and closeness, and the buttons.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var npc := TextureRect.new()
	npc.name = String(NPC)
	npc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(npc)
	var view := DialogTextView.new()
	view.name = String(TEXT)
	var lt := Vector2(layout.get_vector(ROOT + "textbox_lt"))
	view.position = lt + TEXT_SHIFT
	view.size = Vector2(layout.get_vector(ROOT + "textbox_rb")) - lt - TEXT_SHIFT
	add_child(view)
	var pet := SpriteAnimationPlayer.new()
	pet.name = String(PET)
	pet.position = PET_FEET
	add_child(pet)
	add_child(_make_text(PET_NAME, NAME_SIZE, Color.WHITE))
	add_child(_make_text(LEVEL, NUMBER_SIZE, Color.BLACK))
	add_child(_make_text(CLOSENESS, NUMBER_SIZE, Color.BLACK))
	for button_name: String in BUTTON_NAMES:
		var button: TextureButton = UiSceneBuilder.make_state_button(layout, ROOT + button_name)
		var normal: SpriteData = layout.get_canvas(ROOT + button_name + "/normal/0")
		if normal != null:
			button.position = -Vector2(normal.origin)
		button.name = button_name
		add_child(button)


static func _make_text(node: NodePath, font_size: int, color: Color) -> UiText:
	var label := UiText.new()
	label.name = String(node)
	label.font = Assets.ui_font(font_size)
	label.font_size = font_size
	label.color = color
	return label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var view: DialogTextView = get_node_or_null(TEXT)
	if view == null:
		return
	view.pieces = DialogText.layout(text, int(view.size.x), 0, DialogText.DEFAULT_COLOR)["pieces"]
	view.reveal_all()
	for button_name: String in BUTTON_NAMES:
		var button: TextureButton = get_node(button_name)
		button.pressed.connect(_on_button.bind(button_name))
		_buttons[button_name] = button
	# Prev / Next only with 2+ pets.
	_buttons["BtPrev"].visible = pets.size() > 1
	_buttons["BtNext"].visible = pets.size() > 1
	var npc_data: NpcData = Assets.npc(SPEAKER)
	var stand: SpriteAnimationData = npc_data.get_animation(Npc.STAND_ANIMATION) if npc_data != null else null
	var npc: TextureRect = get_node(NPC)
	npc.visible = stand != null and not stand.frames.is_empty()
	if npc.visible:
		var frame: SpriteData = stand.frames[0]
		npc.texture = frame.texture
		npc.position = NPC_FEET - Vector2(frame.origin)
		npc.size = frame.texture.get_size()
	_show_pet()


## The shown pet's Cash slot (-1 with none).
func get_shown_slot() -> int:
	return int(pets[_index][0]) if not pets.is_empty() else -1


func _show_pet() -> void:
	if pets.is_empty():
		return
	var pet_id: int = int(pets[_index][1])
	var record: Dictionary = pets[_index][2]
	var data: PetData = Assets.pet(pet_id)
	var player: SpriteAnimationPlayer = get_node(PET)
	player.animation = data.animations.get(PetView.DEFAULT_ACTION) if data != null else null
	var item: ItemData = Assets.item(pet_id)
	var pet_name: String = str(record.get("name", ""))
	if pet_name.is_empty():
		pet_name = item.item_name if item != null else ""
	_center(PET_NAME, pet_name, NAME_SIZE, NAME_CENTER)
	_center(LEVEL, str(int(record.get("level", 1))), NUMBER_SIZE, LEVEL_CENTER)
	_center(CLOSENESS, str(int(record.get("closeness", 0))), NUMBER_SIZE, CLOSENESS_CENTER)


## Shows [param shown] in [param node], centered on [param center].x with its top at [param center].y.
func _center(node: NodePath, shown: String, font_size: int, center: Vector2) -> void:
	var label: UiText = get_node(node)
	label.text = shown
	var width: float = (
		label.font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if label.font != null else 0.0
	)
	label.position = Vector2(center.x - floorf(width / 2.0), center.y)


func _on_button(button_name: String) -> void:
	match button_name:
		"BtPrev":
			_index = posmod(_index - 1, maxi(pets.size(), 1))
			_show_pet()
		"BtNext":
			_index = posmod(_index + 1, maxi(pets.size(), 1))
			_show_pet()
		"BtOK":
			_answer(get_shown_slot())
		_:
			_answer(-1)


func _answer(cash_slot: int) -> void:
	answered.emit(cash_slot)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_answer(-1)
		get_viewport().set_input_as_handled()
