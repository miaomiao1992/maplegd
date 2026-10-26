## The One Who Sealed the Darkness, the end (CW script "q500002e"): Dances with Balrog says little, and gives 3 Maple
## Point coupons (CW's Leaf Point ones) and 50 Elixirs (the reward summary). A permanent event quest
## (docs/roadmap/features.md §18): CW's script is server-side, so this stand-in follows the quest's own text and reward
## summary (M). Lines tagged TODO_DIALOG.
extends EventQuestScript

const COUPON: int = 2430004
const ELIXIR: int = 2010005


func talk() -> void:
	if await say(
		todo("...The World Tree. Long ago, I fought something beneath it. That is all you need to know."),
		false,
		true,
	) != NEXT:
		return
	complete_with([[COUPON, 3], [ELIXIR, 50]])
