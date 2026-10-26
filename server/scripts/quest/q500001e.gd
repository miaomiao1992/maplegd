## Beyond the Unknown, the end (CW script "q500001e"): the Glowing Mushroom for the Glowing Mushroom Ring. A permanent
## event quest (docs/roadmap/features.md §18): CW's script is server-side, so this stand-in follows the quest's own text
## and reward summary (M). Lines tagged TODO_DIALOG.
extends EventQuestScript

const GLOWING_MUSHROOM: int = 4031081
const RING: int = 1112219


func talk() -> void:
	if await say(
		todo(
			"You found a #b#i%d# #t%d##k at the cave entrance? It's glowing so brightly..."
			% [GLOWING_MUSHROOM, GLOWING_MUSHROOM]
		),
		false,
		true,
	) != NEXT:
		return
	# The complete check needs the mushroom held, so it's taken after.
	if complete_with([[RING, 1]]):
		take_item(GLOWING_MUSHROOM)
