@tool
## A mob or NPC spawn point at the node's position; the field spawns it. The editor previews the mob's or NPC's
## standing frame (mirrored when it faces right) as the [Sprite2D]'s texture, so the spawn can be selected by
## clicking on it.
class_name MapLife
extends Sprite2D

const EDITOR_COLOR := Color(0.4, 0.7, 1.0)
const EDITOR_PREVIEW_ACTION: StringName = &"stand"

@export var type: LifeData.Type:
	set(value):
		type = value
		_update_preview()
## Mob or NPC template id (WZ "id").
@export var template_id: int:
	set(value):
		template_id = value
		_update_preview()
## Index of the spawn within its map.
@export var id: int
## The spawn's own height (WZ "y"), a little above the ground; the node stands on the ground (WZ "cy").
@export var spawn_y: int
## Foothold the spawn stands on (WZ "fh").
@export var foothold_id: int
## Faces right (WZ "f").
@export var flipped: bool:
	set(value):
		flipped = value
		_update_preview()
## Left and right bounds of an NPC's roaming range (WZ "rx0", "rx1").
@export var range_left: int
@export var range_right: int
## Respawn delay in seconds (WZ "mobTime").
@export var respawn_time: int
## Hidden spawns aren't spawned (WZ "hide").
@export var spawn_hidden: bool

func _init() -> void:
	centered = false


func _ready() -> void:
	_update_preview()


func _validate_property(property: Dictionary) -> void:
	# The preview comes from the template.
	if property.name in [&"texture", &"offset", &"centered", &"flip_h"]:
		property.usage = PROPERTY_USAGE_NONE


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	if texture == null:
		draw_circle(Vector2.ZERO, 4.0, EDITOR_COLOR)
	draw_string(ThemeDB.fallback_font, Vector2(6.0, 12.0), str(template_id), HORIZONTAL_ALIGNMENT_LEFT, -1.0,
			ThemeDB.fallback_font_size, EDITOR_COLOR)


## The spawn as [LifeData].
func to_data() -> LifeData:
	var data := LifeData.new()
	data.id = id
	data.type = type
	data.template_id = template_id
	data.x = roundi(position.x)
	data.y = spawn_y
	data.cy = roundi(position.y)
	data.foothold_id = foothold_id
	data.flipped = flipped
	data.range_left = range_left
	data.range_right = range_right
	data.respawn_time = respawn_time
	data.hidden = spawn_hidden
	return data


func _update_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	MapScene.use_assets_of(self)
	var animation: SpriteAnimationData = null
	if type == LifeData.Type.MOB:
		var mob: MobData = Assets.mob(template_id)
		animation = mob.get_animation(EDITOR_PREVIEW_ACTION) if mob != null else null
	else:
		var npc: NpcData = Assets.npc(template_id)
		animation = npc.get_animation(EDITOR_PREVIEW_ACTION) if npc != null else null
	var preview: SpriteData = animation.frames[0] if animation != null and not animation.frames.is_empty() else null
	texture = preview.texture if preview != null else null
	queue_redraw()
	if preview == null or texture == null:
		return
	# Mirrored about the spawn point, which is the sprite's origin.
	flip_h = flipped
	offset = Vector2(preview.origin.x - texture.get_width() if flipped else -preview.origin.x, -preview.origin.y)
