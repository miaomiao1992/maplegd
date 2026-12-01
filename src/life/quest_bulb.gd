@tool
## The head bulb (quests.md 14a): UI/QuestIcon.img "12" centered over the local character at
## y = max(−120, −20 − the avatar's height), shown while a selfStart quest can start.
class_name QuestBulb
extends SpriteAnimationPlayer

## The bulb's art and how high it hangs (quests.md 14a).
const QUEST_BULB_UI: String = "QuestIcon"
const QUEST_BULB: String = "12"
const QUEST_BULB_TOP: int = -120
const QUEST_BULB_RISE: int = -20


## A bulb showing the icon, or null when the art is missing.
static func create() -> QuestBulb:
	var icons: UiLayoutData = Assets.ui_layout(QUEST_BULB_UI)
	# The bulb's controller-mode variant (ui.md "Controller" 6: 12 → 41).
	var bulb: String = str(ClientQuests.CONTROLLER_ICONS[int(QUEST_BULB)]) if ControllerInput.mode else QUEST_BULB
	var animation_shown: SpriteAnimationData = icons.get_animation(bulb) if icons != null else null
	if animation_shown == null:
		return null
	var shown := QuestBulb.new()
	shown.animation = animation_shown
	return shown


## Hangs the bulb over an avatar [param avatar_height] px tall.
func place(avatar_height: int) -> void:
	position = Vector2(0, maxi(QUEST_BULB_TOP, QUEST_BULB_RISE - avatar_height))


## The bulb's current frame bounds in the field, for a character at [param character_position]; empty without art.
func get_field_rect(character_position: Vector2) -> Rect2:
	if animation == null or animation.frames.is_empty():
		return Rect2()
	var first: SpriteData = animation.frames[0]
	return Rect2(character_position + position - Vector2(first.origin), first.texture.get_size())
