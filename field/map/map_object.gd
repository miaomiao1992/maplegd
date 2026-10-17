@tool
## An object placed in a map layer, playing its animation from a Map/Obj set at the node's position (mirrored
## when the node's x scale is negative).
class_name MapObject
extends SpriteAnimationPlayer

## Object set (WZ "oS"), i.e. the Map/Obj image the animation lives in.
@export var object_set_name: String:
	set(value):
		object_set_name = value
		_update_animation()
## Path of the animation inside the set (WZ "l0/l1/l2").
@export var animation_path: String:
	set(value):
		animation_path = value
		_update_animation()
## Draw order within the layer (WZ "z").
@export var z: int
## Secondary draw order (WZ "zM").
@export var z_m: int
## Every other object property (e.g. "r", "reactor", "name"), keyed by its WZ name.
@export var properties: Dictionary = {}


func _ready() -> void:
	_update_animation()


func _validate_property(property: Dictionary) -> void:
	super(property)
	# The animation comes from the set and path; the scene doesn't store it.
	if property.name in [&"animation", &"zigzag"]:
		property.usage = PROPERTY_USAGE_NONE


## The object as [MapObjectData].
func to_data() -> MapObjectData:
	var data := MapObjectData.new()
	data.object_set_name = object_set_name
	data.animation_path = animation_path
	data.x = roundi(position.x)
	data.y = roundi(position.y)
	data.z = z
	data.z_m = z_m
	data.flipped = scale.x < 0.0
	data.properties = properties
	return data


func _update_animation() -> void:
	if not is_inside_tree():
		return
	MapScene.use_assets_of(self)
	var object_set: MapObjectSetData = Assets.object_set(object_set_name) if not object_set_name.is_empty() else null
	animation = object_set.get_animation(animation_path) if object_set != null else null
