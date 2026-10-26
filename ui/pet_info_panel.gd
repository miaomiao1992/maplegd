## The Character Info window's pet panel (ui-windows.md 37; UI/CharacterInfo.img/PetInfo, live 2026-10-24_12-49-43):
## docked at the window's "wndOffset" (0, 155) over its tall background. Its "backgrnd_detail" at (8, 7); the pet
## standing (stand0, facing left) with its feet at "pet" (67, 90) and its name centered on x 67 at "name" y 100 (Arial
## 12 white); type (the kind's name), level, closeness and fullness at x 208 on rows 8 / 27 / 46 / 65 (Arial 12 black)
## with "TYPE", "LEVEL", "CLOSENESS", "FULLNESS" centered on x 163 ("labelOffset" −45; Arial 11 white, as the window's
## own labels); the pet's equip at "equip" (129, 85), laid out as an item-list entry (the box is in the detail art; the
## icon centered on x 18 with its base at y 33, the name at (43, 1), "ReqLv" at (43, 19) and the level at (79, 19));
## "button:hide" (245, 133) folds the panel. Its scene (res://ui/<client>/PetInfoPanel.tscn, made by
## [method build_extras]) holds every node; [method show_pet] fills them.
class_name PetInfoPanel
extends Control

signal hide_requested

const UI_NAME: String = "CharacterInfo"
const SCENE_NAME: String = "PetInfoPanel"
const ROOT: String = "PetInfo/"
const LABELS: Array[String] = ["TYPE", "LEVEL", "CLOSENESS", "FULLNESS"]
const ROWS: Array[String] = ["type", "level", "closeness", "fullness"]
const LABEL_SIZE: int = 11
const VALUE_SIZE: int = 12
const NAME_WIDTH: float = 84.0
const ICON_HALF_WIDTH: float = 16.0
const LEVEL_LABEL: String = "ReqLv"
const LEVEL_LABEL_COLOR := Color8(0x4A, 0x6A, 0xAF)
const STAND: StringName = &"stand0"
const PET: NodePath = ^"Pet"
const PET_NAME: NodePath = ^"Name"
const EQUIP: NodePath = ^"Equip"


static func create() -> PetInfoPanel:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as PetInfoPanel
	var panel := PetInfoPanel.new()
	panel.build_extras()
	return panel


## Adds the panel's nodes (saved with its scene): the detail back, the pet, its name, the rows with their labels,
## the equip entry and the hide button.
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var detail: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd_detail")
	detail.name = "Detail"
	detail.position = -Vector2(layout.get_canvas(ROOT + "backgrnd_detail").origin)
	add_child(detail)
	var pet := SpriteAnimationPlayer.new()
	pet.name = String(PET)
	pet.position = Vector2(layout.get_vector(ROOT + "vector:pet"))
	add_child(pet)
	var name_at := Vector2(layout.get_vector(ROOT + "vector:name"))
	var pet_name: UiText = _make_text(String(PET_NAME), VALUE_SIZE, Color.WHITE)
	pet_name.position = Vector2(name_at.x - NAME_WIDTH / 2.0, name_at.y)
	pet_name.size = Vector2(NAME_WIDTH, VALUE_SIZE + 4)
	pet_name.max_width = int(NAME_WIDTH)
	add_child(pet_name)
	var label_offset: float = float(layout.get_value(ROOT + "labelOffset", -45))
	for index: int in ROWS.size():
		var at := Vector2(layout.get_vector(ROOT + "vector:" + ROWS[index]))
		var label: UiText = _make_text("Label%d" % index, LABEL_SIZE, Color.WHITE, LABELS[index])
		var width: float = (
			label.font.get_string_size(LABELS[index], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x if label.font != null else 0.0
		)
		label.position = Vector2(floorf(at.x + label_offset - width / 2.0), at.y)
		add_child(label)
		var value: UiText = _make_text(ROWS[index].capitalize(), VALUE_SIZE, Color.BLACK)
		value.position = at
		add_child(value)
	var equip := Control.new()
	equip.name = String(EQUIP)
	equip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	equip.position = Vector2(layout.get_vector(ROOT + "vector:equip"))
	add_child(equip)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	equip.add_child(icon)
	var item_name: UiText = _make_text("ItemName", VALUE_SIZE, Color.BLACK)
	item_name.position = Vector2(layout.get_vector(ROOT + "Equip/posName"))
	equip.add_child(item_name)
	var level_label: UiText = _make_text("LevelLabel", LABEL_SIZE, LEVEL_LABEL_COLOR, LEVEL_LABEL)
	level_label.position = Vector2(layout.get_vector(ROOT + "Equip/posLevelLabel"))
	equip.add_child(level_label)
	var required: UiText = _make_text("Required", VALUE_SIZE, Color.BLACK)
	required.position = Vector2(layout.get_vector(ROOT + "Equip/posLevel"))
	equip.add_child(required)
	var hide_button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:hide")
	hide_button.name = "Hide"
	add_child(hide_button)
	size = detail.position + detail.size


func _ready() -> void:
	var hide_button: TextureButton = get_node_or_null(^"Hide")
	if hide_button != null:
		Hud.add_button_sounds(hide_button)
		hide_button.pressed.connect(
			func() -> void:
				hide_requested.emit(),
		)


## Shows pet [param pet] ({"item_id", "name", "level", "closeness", "fullness", "equip"}).
func show_pet(pet: Dictionary) -> void:
	if not has_node(PET):
		return
	var data: PetData = Assets.pet(int(pet.get("item_id", 0)))
	var sprite: SpriteAnimationPlayer = get_node(PET)
	sprite.animation = data.animations.get(STAND) if data != null else null
	var pet_name: UiText = get_node(PET_NAME)
	pet_name.text = str(pet.get("name", ""))
	if pet_name.font != null:
		var width: float = minf(
			pet_name.font.get_string_size(pet_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, VALUE_SIZE).x,
			NAME_WIDTH,
		)
		pet_name.position.x = floorf(_name_center() - width / 2.0)
	var values: Array[String] = [
		data.pet_name if data != null else "",
		str(int(pet.get("level", 1))),
		str(int(pet.get("closeness", 0))),
		str(int(pet.get("fullness", 0))),
	]
	for index: int in ROWS.size():
		(get_node(ROWS[index].capitalize()) as UiText).text = values[index]
	var equip_id: int = int(pet.get("equip", 0))
	var equip: Control = get_node(EQUIP)
	equip.visible = equip_id != 0
	if equip_id == 0:
		return
	var item: ItemData = Assets.item(equip_id)
	(equip.get_node(^"ItemName") as UiText).text = item.item_name if item != null else ""
	(equip.get_node(^"Required") as UiText).text = str(int(item.info.get("reqLevel", 0)) if item != null else 0)
	var icon: TextureRect = equip.get_node(^"Icon")
	var art: SpriteData = ItemSlot.get_icon(equip_id)
	icon.texture = art.texture if art != null else null
	if art != null:
		var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
		var base := Vector2(layout.get_vector(ROOT + "Equip/posIcon")) - Vector2(ICON_HALF_WIDTH, 0)
		icon.position = base - Vector2(art.origin)
		icon.size = art.texture.get_size()


func _name_center() -> float:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	return float(layout.get_vector(ROOT + "vector:name").x) if layout != null else 67.0


static func _make_text(text_name: String, font_size: int, color: Color, text: String = "") -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size)
	line.font_size = font_size
	line.color = color
	line.text = text
	return line
