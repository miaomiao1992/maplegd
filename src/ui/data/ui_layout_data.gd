@tool
## A declarative UI window image (UI/<name>.img, e.g. the status bar), converted. Every piece is keyed by its path
## in the image, e.g. "gauge/layer:gaugeHp". A piece is drawn at −(its origin) from the window's top-left
## (decomp/spec/ui.md "Layout" 1).
class_name UiLayoutData
extends Resource

## Single canvases, numbered-canvas animations, named-canvas sets (fonts such as "gauge/number"), buttons (state
## name → animation, plus their ids) and "vector:" points.
@export var canvases: Dictionary = { }
@export var animations: Dictionary = { }
@export var sets: Dictionary = { }
@export var buttons: Dictionary = { }
@export var button_ids: Dictionary = { }
@export var vectors: Dictionary = { }
## Plain values (numbers and strings) by path, e.g. KeyBindings.img's palette "pid/0".
@export var values: Dictionary = { }
## Every path in the image's order, which is also the draw order (back to front).
@export var order: PackedStringArray = PackedStringArray()


## The canvas at [param path], or null.
func get_canvas(path: String) -> SpriteData:
	return canvases.get(path) as SpriteData


## The animation at [param path], or null.
func get_animation(path: String) -> SpriteAnimationData:
	return animations.get(path) as SpriteAnimationData


## The named canvases at [param path] (e.g. a digit font: "0".."9", "slash"), empty when none.
func get_set(path: String) -> Dictionary:
	return sets.get(path, { })


## The "vector:" point at [param path], or [param default].
func get_vector(path: String, default := Vector2i.ZERO) -> Vector2i:
	return vectors.get(path, default)


## The canvas named [param frame_name] under [param path]: from a set (sparse digit names, e.g. KeyBindings'
## "icon/46", or any names), or the frame of that name in an animation (found through the image's order); null when
## missing.
func get_named_frame(path: String, frame_name: String) -> SpriteData:
	if sets.has(path):
		return get_set(path).get(frame_name) as SpriteData
	var animation: SpriteAnimationData = get_animation(path)
	if animation == null:
		return null
	var index: int = 0
	for entry: String in order:
		if entry.get_base_dir() == path:
			if entry.get_file() == frame_name:
				return animation.frames[index] if index < animation.frames.size() else null
			index += 1
	return null


## The plain value at [param path], or [param default].
func get_value(path: String, default: Variant = null) -> Variant:
	return values.get(path, default)


## Button [param path]'s state animations ("normal", "pressed", "disabled", "mouseOver" …), empty when none.
func get_button(path: String) -> Dictionary:
	return buttons.get(path, { })
