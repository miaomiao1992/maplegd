## The map art's "blend" (map-rendering.md 5a): 1 draws additively (src · a + dst, Godot's BLEND_MODE_ADD); any
## other value draws normally. Read from an object's art node and a back's canvas or "ani" node.
class_name MapBlend
extends RefCounted

const ADDITIVE: int = 1

static var _additive: CanvasItemMaterial


## The material for art with [param properties]: the shared additive one for "blend" 1, else null (normal).
static func material_for(properties: Dictionary) -> Material:
	if int(properties.get("blend", 0)) != ADDITIVE:
		return null
	if _additive == null:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive
