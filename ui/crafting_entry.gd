## One Crafting Journal entry (UI/Crafting.img "ItemEntry", 160 × 35): a recipe of the list, the additive or a
## required item. Its art, the item shadow and icon at posIcon (the icon's bottom 32 px below), the lock at (3, 3)
## and the name and value lines at posName / posValue (Arial 12 black), all saved nodes of the window's scene. A
## disabled icon (and a faded shadow) draws through the gray material: grayscale at a low alpha.
class_name CraftingEntry
extends Control

const ART: NodePath = ^"Art"
const SHADOW: NodePath = ^"Shadow"
const ICON: NodePath = ^"Icon"
const LOCK: NodePath = ^"Lock"
const NAME: NodePath = ^"Name"
const VALUE: NodePath = ^"Value"
const LOCK_AT := Vector2(3, 3)
const FONT_SIZE: int = 12
## The icon shadow is lighter here than in the inventory (fitted to the live screenshot: about 0.57 of its alpha, L).
const SHADOW_TINT := Color(1, 1, 1, 0.57)
const GRAY_SHADER: Shader = preload("res://ui/crafting_disabled.gdshader")


## The item the entry shows, for its tooltip (0: none, the meso entry or an empty one).
var item_id: int = 0


## A new entry of [param layout]'s ItemEntry art with its nodes, empty.
static func make(layout: UiLayoutData) -> CraftingEntry:
	var entry := CraftingEntry.new()
	entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art: SpriteData = layout.get_canvas("ItemEntry/empty")
	entry.size = art.texture.get_size() if art != null else Vector2(160, 35)
	var icon_at := Vector2(layout.get_vector("ItemEntry/posIcon"))
	for node_name: NodePath in [ART, SHADOW, ICON, LOCK]:
		var rect := TextureRect.new()
		rect.name = String(node_name)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(rect)
	var shadow: TextureRect = entry.get_node(SHADOW)
	var item_layout: UiLayoutData = Assets.ui_layout("Item")
	var shadow_art: SpriteData = item_layout.get_canvas("canvas:shadow") if item_layout != null else null
	if shadow_art != null:
		place(shadow, shadow_art, icon_at + ItemSlot.SHADOW_OFFSET)
	var lock: TextureRect = entry.get_node(LOCK)
	place(lock, layout.get_canvas("Icon/unlock"), LOCK_AT)
	for entry_line: Array in [[NAME, "ItemEntry/posName"], [VALUE, "ItemEntry/posValue"]]:
		var line := UiText.new()
		line.name = String(entry_line[0])
		line.font = Assets.ui_font(FONT_SIZE)
		line.font_size = FONT_SIZE
		line.color = Color.BLACK
		line.position = Vector2(layout.get_vector(entry_line[1]))
		entry.add_child(line)
	entry.clear(layout, "empty")
	return entry


## The gray material disabled icons draw through (the client copies the icon at alpha 100 / 255 through Gr2D;
## out ≈ 0.68 × box + 0.32 × luma, L).
static func make_gray_material() -> ShaderMaterial:
	var gray := ShaderMaterial.new()
	gray.shader = GRAY_SHADER
	return gray


## Shows [param sprite] at its own size with its top-left at [param at] (nothing for null).
static func place(rect: TextureRect, sprite: SpriteData, at: Vector2) -> void:
	rect.texture = sprite.texture if sprite != null else null
	rect.position = at
	rect.size = sprite.texture.get_size() if sprite != null else Vector2.ZERO


## Shows only [param state]'s art ("empty", "enabled", "selected", "disabled").
func clear(layout: UiLayoutData, state: String) -> void:
	item_id = 0
	place(get_node(ART), layout.get_canvas("ItemEntry/" + state), Vector2.ZERO)
	(get_node(SHADOW) as CanvasItem).visible = false
	(get_node(ICON) as CanvasItem).visible = false
	(get_node(LOCK) as CanvasItem).visible = false
	(get_node(NAME) as UiText).text = ""
	(get_node(VALUE) as UiText).text = ""


## Shows [param icon] over the shadow at posIcon of [param layout]; [param disabled] grays it through
## [param gray], with the shadow too when [param faded_shadow] (the required items; a locked recipe's shadow stays).
func show_icon(
	layout: UiLayoutData,
	icon: SpriteData,
	gray: Material,
	disabled: bool = false,
	faded_shadow: bool = true,
) -> void:
	if icon == null:
		return
	var icon_rect: TextureRect = get_node(ICON)
	place(icon_rect, icon, Vector2(layout.get_vector("ItemEntry/posIcon")) + ItemSlot.ICON_BASE - Vector2(icon.origin))
	icon_rect.material = gray if disabled else null
	icon_rect.visible = true
	var shadow: TextureRect = get_node(SHADOW)
	var gray_shadow: bool = disabled and faded_shadow
	shadow.material = gray if gray_shadow else null
	shadow.self_modulate = Color.WHITE if gray_shadow else SHADOW_TINT
	shadow.visible = shadow.texture != null


func set_lines(name_text: String, value_text: String) -> void:
	(get_node(NAME) as UiText).text = name_text
	(get_node(VALUE) as UiText).text = value_text


func set_locked(locked: bool) -> void:
	(get_node(LOCK) as CanvasItem).visible = locked
