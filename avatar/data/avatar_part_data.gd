## Every animation a body, head, face, hair or equipment item contributes to an avatar.
##
## Converted from a "Character/..." image. Actions are keyed by WZ action name ("stand1", "walk1",
## "jump", ...) or, for faces, by expression name ("default", "blink", ...).
class_name AvatarPartData
extends Resource

## Item or body id (e.g. 2000 for the default body, 30000 for a hair).
@export var id: int
## Its String name ("Toben Hair", "Defiant Face", "Light Skin" on a head; "" for most parts).
@export var item_name: String = ""
## The image's "info" properties (e.g. "islot", "vslot", "cash"), keyed by WZ name.
@export var info: Dictionary = { }
## Frames by action name, each an [Array] of [AvatarFrameData].
@export var actions: Dictionary = { }


## Returns the frames of [param action], or an empty array when this part does not animate it.
func get_frames(action: StringName) -> Array:
	return actions.get(action, [])


## Returns frame [param index] of [param action], or null when it does not exist.
func get_frame(action: StringName, index: int) -> AvatarFrameData:
	var frames: Array = get_frames(action)
	if index < 0 or index >= frames.size():
		return null
	return frames[index] as AvatarFrameData
