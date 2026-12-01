## A New Adventure Awaits, the end (CW script "q500008e"): Cherry takes the report and gives a Maple Point coupon (CW's
## Leaf Point one) and 30 Blue Potions. A permanent event quest (docs/roadmap/features.md §18): CW's script is server-
## side, so this stand-in follows the quest's own text and reward summary (M). Lines tagged TODO_DIALOG.
extends EventQuestScript

const COUPON: int = 2430005
const BLUE_POTION: int = 2000003


func talk() -> void:
	if await say(
		todo("A report for Ossyria? I'll make sure it gets there. Thanks for bringing it all this way!"),
		false,
		true,
	) != NEXT:
		return
	complete_with([[COUPON, 1], [BLUE_POTION, 30]])
