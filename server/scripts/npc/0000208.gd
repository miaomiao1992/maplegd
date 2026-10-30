## Vicious, Henesys's carpenter and the Woodcrafting master (CW script "vicious_208"). Once his apprenticeship (quest
## 80017) is done, his woodcrafting questions menu and its five answers are CW's (the user's live screenshots,
## 2026-10-30; docs/dialogue/208.md); before it he says his String line ([CraftingMaster]).
extends CraftingMaster


func _init() -> void:
	done_quest = 80017
	prompt = (
		"You've been keeping up with your woodcrafting, right? If there's anything you're curious about, feel free to "
		+ "ask."
	)
	questions = [
		"What exactly is woodcrafting?",
		"How do I level up my woodcrafting skill?",
		"How do I obtain materials for woodcrafting?",
		"Tell me about the Woodcrafting Station.",
		"Tell me about Two-Handed Weapon Crafting Catalyst.",
	]
	answers = [
		(
			"woodcrafting is a skill that lets you craft various consumables and weapons from processed wood. Soft yet "
			+ "sturdy--there's something almost magical about it."
		),
		(
			"If you want to raise your woodcrafting level, the basics are simple: keep crafting and build experience "
			+ "through steady practice. There's no more reliable path than repetition. Occasionally helping the "
			+ "townsfolk may also allow you to learn a bit of their knowledge."
		),
		(
			"Most of the wood materials needed for woodcrafting can be obtained by defeating monsters. You may also "
			+ "receive them as rewards for helping the townsfolk. Some materials can even be obtained through tailoring "
			+ "or weaponcrafting. And if all that feels like too much trouble, purchasing them from other adventurers is "
			+ "always an option."
		),
		(
			"To create anything using production skills, you'll need the proper tools. For woodcrafting, the "
			+ "#bWoodcrafting Station#k is essential. On Victoria Island, you can use a Woodcrafting Station here in "
			+ "Henesys and also in Ellinia."
		),
		(
			"You've already heard about Two-Handed Weapon Crafting Catalyst, have you? You're quite well-informed. The "
			+ "Two-Handed Weapon Crafting Catalyst is a special item that can alter equipment's abilities when used "
			+ "during crafting. It's very unstable, so the results may sometimes be disappointing--but if handled well, "
			+ "it could produce something beyond your expectations."
		),
	]
