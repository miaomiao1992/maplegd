@tool
## A portal at the node's position. Visible types loop their animation (by the portal's "image") above every map
## layer, the characters included (Gr2D z 0xC0041F78, 0x71165A); the others are only marked in the editor.
class_name MapPortal
extends SpriteAnimationPlayer

## Animation of visible portals without an "image" of their own.
const DEFAULT_IMAGE: String = "default"
const EDITOR_COLOR := Color(1.0, 0.5, 0.0)

## Index of the portal within its map.
@export var id: int
## Portal name (WZ "pn"); "sp" marks spawn points.
@export var portal_name: String
## Portal type (WZ "pt"), a [enum PortalList.Type].
@export var type: PortalList.Type:
	set(value):
		type = value
		_update_animation()
## Destination map id (WZ "tm"); [constant PortalList.NO_MAP] when the portal leads nowhere.
@export var target_map: int = PortalList.NO_MAP
## Name of the destination portal (WZ "tn").
@export var target_portal_name: String
## Server script name, if any (WZ "script").
@export var script_name: String
## Every other portal property (e.g. "image", "hRange"), keyed by its WZ name.
@export var properties: Dictionary = {}


func _ready() -> void:
	_update_animation()


func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name in [&"animation", &"zigzag"]:
		property.usage = PROPERTY_USAGE_NONE


func _draw() -> void:
	# Drawn over the sprite: a marker for every portal, visible or not.
	if Engine.is_editor_hint():
		draw_rect(Rect2(-4.0, -4.0, 8.0, 8.0), EDITOR_COLOR, false)
		draw_string(ThemeDB.fallback_font, Vector2(6.0, -6.0), portal_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
				ThemeDB.fallback_font_size, EDITOR_COLOR)


## The portal as [PortalData].
func to_data() -> PortalData:
	var data := PortalData.new()
	data.id = id
	data.portal_name = portal_name
	data.type = type
	data.x = roundi(position.x)
	data.y = roundi(position.y)
	data.target_map = target_map
	data.target_portal_name = target_portal_name
	data.script_name = script_name
	data.properties = properties
	return data


func _update_animation() -> void:
	if not is_inside_tree():
		return
	MapScene.use_assets_of(self)
	var sprites: SpriteAnimationSetData = Assets.portal_sprites() if type in PortalList.VISIBLE_TYPES else null
	if sprites == null:
		animation = null
		return
	var shown: SpriteAnimationData = sprites.get_animation(str(properties.get("image", DEFAULT_IMAGE)))
	animation = shown if shown != null else sprites.get_animation(DEFAULT_IMAGE)
