## A reactor template (Reactor/<id>.img, converted as a [UiLayoutData]; decomp/spec/field.md "Reactors"): its
## states with their idle frames ("<state>/<i>"), their hit events ("<state>/event/<i>": "type", "state") and hit
## animations. A state without events is the last one.
class_name ReactorTemplate
extends RefCounted

## Event types and what a hit must be to fire them (field.md "Reactors" 4).
const TYPE_ANY: int = 0
const TYPE_RIGHT: int = 1
const TYPE_LEFT: int = 2
const TYPE_AIR_RIGHT: int = 3
const TYPE_AIR_LEFT: int = 4
const TYPE_ALSO_HIT: int = 13
const MAX_STATES: int = 64
## A reactor fades in over this long on entering and can't be hit before it ends (field.md "Reactors").
const ENTER_FADE_MS: int = 800
## The server's removal plays the old state's hit this long after it arrives (field.md "Reactors").
const LEAVE_HIT_MS: int = 400

var id: int
var layout: UiLayoutData


static func load_template(reactor_id: int) -> ReactorTemplate:
	var image: UiLayoutData = Assets.reactor(reactor_id)
	if image == null:
		return null
	# A template with info/link takes the linked one's states and art (the Magic Library's maple codex 0000002 →
	# the wooden box 0000001; Phase 3 audit LIF-03).
	var link: int = int(str(image.values.get("info/link", "0")))
	if link > 0 and link != reactor_id and Assets.reactor(link) != null:
		image = Assets.reactor(link)
	var template := ReactorTemplate.new()
	template.id = reactor_id
	template.layout = image
	return template


## [param state]'s events in order: {"type", "state"}.
func get_events(state: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for index: int in MAX_STATES:
		var key: String = "%d/event/%d/" % [state, index]
		if not layout.values.has(key + "type"):
			break
		events.append({ "type": int(layout.values[key + "type"]), "state": int(layout.values.get(key + "state", 0)) })
	return events


## Whether [param state] can be hit (it has a hit event: types 0–4 or 13).
func is_hittable(state: int) -> bool:
	for event: Dictionary in get_events(state):
		var type: int = event["type"]
		if (type >= TYPE_ANY and type <= TYPE_AIR_LEFT) or type == TYPE_ALSO_HIT:
			return true
	return false


## The event of [param state] a hit fires: the first whose type matches the hit's facing and footing (−1 for none).
func get_fired_event(state: int, facing_left: bool, on_foothold: bool) -> int:
	var events: Array[Dictionary] = get_events(state)
	for index: int in events.size():
		match int(events[index]["type"]):
			TYPE_ANY, TYPE_ALSO_HIT:
				return index
			TYPE_RIGHT:
				if not facing_left:
					return index
			TYPE_LEFT:
				if facing_left:
					return index
			TYPE_AIR_RIGHT:
				if not facing_left and not on_foothold:
					return index
			TYPE_AIR_LEFT:
				if facing_left and not on_foothold:
					return index
	return -1


## [param state]'s idle frames ("<state>/0", "1", …).
func get_idle(state: int) -> Array[SpriteData]:
	var frames: Array[SpriteData] = []
	for index: int in MAX_STATES:
		var canvas: SpriteData = layout.get_canvas("%d/%d" % [state, index])
		if canvas == null:
			break
		frames.append(canvas)
	return frames


## How long after its removal a reactor broken out of [param state] finishes its hit animation (its drops wait
## for it: the user, live 2026-10-27).
func get_leave_ms(state: int) -> int:
	var hit: SpriteAnimationData = get_hit(state, 0)
	var total: int = LEAVE_HIT_MS
	for frame: SpriteData in (hit.frames if hit != null else []):
		total += maxi(frame.delay, 1)
	return total


## The hit animation of [param state] for event [param event]: "<state>/event/<i>/hit", else "<state>/hit", else
## the root "hit"; null for none.
func get_hit(state: int, event: int) -> SpriteAnimationData:
	for path: String in ["%d/event/%d/hit" % [state, event], "%d/hit" % state, "hit"]:
		var animation: SpriteAnimationData = layout.get_animation(path)
		if animation != null and not animation.frames.is_empty():
			return animation
	return null
