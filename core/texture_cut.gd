@tool
## Cuts parts out of textures and copies them. Converted textures are already regions of sprite sheets
## ([AtlasTexture]s shared by everything that loads them), so a cut is made on the underlying sheet and never
## changes the texture it comes from.
class_name TextureCut
extends RefCounted

## Standalone copies made by [method standalone], by texture.
static var _standalone: Dictionary[Texture2D, Texture2D] = { }


## Forgets the copies (at a field change: the textures they came from may be freed).
static func clear() -> void:
	_standalone.clear()


## [param texture] as a texture of its own (not a sprite sheet region), for drawing turned to any angle: a region
## of a sheet can then round a sample on a texel edge differently. Copies are made once and kept.
static func standalone(texture: Texture2D) -> Texture2D:
	if texture == null or not texture is AtlasTexture:
		return texture
	if not _standalone.has(texture):
		var image: Image = texture.get_image()
		_standalone[texture] = ImageTexture.create_from_image(image) if image != null else texture
	return _standalone[texture]


## The part [param region] (in [param texture]'s own pixels) of [param texture]. Updates [param reuse] when given
## (a cut made by an earlier call), else makes a new [AtlasTexture].
static func cut(texture: Texture2D, region: Rect2, reuse: AtlasTexture = null) -> AtlasTexture:
	var result: AtlasTexture = reuse if reuse != null else AtlasTexture.new()
	var sheet_region := texture as AtlasTexture
	if sheet_region != null:
		result.atlas = sheet_region.atlas
		result.region = Rect2(sheet_region.region.position + region.position, region.size)
	else:
		result.atlas = texture
		result.region = region
	return result
