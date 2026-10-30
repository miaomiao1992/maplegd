## Mr. Thunder, Perion's Weaponcrafting master (CW script "mr_thunder_503"). Once his apprenticeship (quest 80011) is
## done, his weaponcrafting questions menu and its five answers are CW's (the user's live screenshots, 2026-10-30;
## docs/dialogue/503.md); before it he says his String line ([CraftingMaster]).
extends CraftingMaster


func _init() -> void:
	done_quest = 80011
	prompt = (
		"I trust you've been keeping up with your weaponcrafting, eh? If there's anything you're curious about, just "
		+ "ask this old craftsman."
	)
	questions = [
		"What exactly is weaponcrafting?",
		"How can I level up my weaponcrafting skill?",
		"How do I get materials for weaponcrafting?",
		"Tell me about the Weaponcrafting Station.",
		"Tell me about One-Handed Weapon Crafting Catalyst.",
	]
	answers = [
		(
			"Weaponcrafting is the skill of forging powerful metal weapons using refined metals. A strong adventurer "
			+ "needs a strong weapon, wouldn't you agree?"
		),
		(
			"If you want to level up your Weaponcrafting, the basics never change--keep crafting, keep practicing, and "
			+ "keep building experience. There's no better teacher than repetition. And sometimes, lending a hand to "
			+ "the townsfolk might earn you a bit of knowledge in return."
		),
		(
			"Most of the refined metals you need for Weaponcrafting come from Smithing. In other words, Weaponcrafting "
			+ "and Smithing go hand in hand. You can also get materials as rewards for helping the townsfolk. But if "
			+ "all that gathering feels like too much trouble, well...buying from other adventurers isn't a bad idea "
			+ "either, haha!"
		),
		(
			"To craft anything with your production skills, you need the right tools. For weaponcrafting, the "
			+ "#bWeaponcrafting Station#k is essential. Remember, on Victoria Island, the only places you can use a "
			+ "Weaponcrafting Station are here in Perion and in Kerning City."
		),
		(
			"Oh? You've already heard about One-Handed Weapon Crafting Catalyst? I like that enthusiasm. The "
			+ "One-Handed Weapon Crafting Catalyst is a special item that can alter equipment's stats when used during "
			+ "crafting. It's unstable, so sometimes the results can be disappointing--but if you handle it well, you "
			+ "just might create something beyond your wildest expectations."
		),
	]
