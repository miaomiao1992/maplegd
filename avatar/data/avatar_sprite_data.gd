## One body-part sprite of an avatar animation frame (e.g. "body", "arm", "hair", "face").
class_name AvatarSpriteData
extends Resource

## Part name inside the frame (the WZ child name, e.g. "body", "arm", "hairOverHead").
@export var part_name: StringName
@export var texture: Texture2D
## Anchor point inside the texture (WZ "origin").
@export var origin: Vector2i
## Layer name used for draw ordering against the zmap (WZ "z"), e.g. "body" or "hairOverHead".
@export var layer: StringName
## Attachment points relative to the origin (WZ "map"), e.g. "navel", "neck", "brow", "hand".
@export var map_points: Dictionary = {}
## Optional group tag (WZ "group"), e.g. "skin" for parts recoloured by skin tone.
@export var group: StringName
